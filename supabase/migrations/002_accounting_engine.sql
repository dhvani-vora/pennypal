

-- ============================================================
-- PENNYPAL
-- Migration 002: Accounting Engine
-- ============================================================

-- 1. JOURNAL ENTRIES
-- Each financial event gets one journal entry.

CREATE TABLE public.journal_entries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES auth.users(id) ON DELETE RESTRICT,

    description TEXT NOT NULL
        CHECK (LENGTH(TRIM(description)) > 0),

    entry_date DATE NOT NULL DEFAULT CURRENT_DATE,

    currency CHAR(3) NOT NULL DEFAULT 'INR'
        CHECK (currency ~ '^[A-Z]{3}$'),

    status TEXT NOT NULL DEFAULT 'draft'
        CHECK (status IN ('draft', 'posted')),

    reference_type TEXT,
    reference_id UUID,

    reversal_of_id UUID
        REFERENCES public.journal_entries(id) ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    posted_at TIMESTAMPTZ,

    CONSTRAINT journal_entry_posting_state CHECK (
        (status = 'draft' AND posted_at IS NULL)
        OR
        (status = 'posted' AND posted_at IS NOT NULL)
    )
);

-- An entry can only be reversed once.
CREATE UNIQUE INDEX one_reversal_per_entry
ON public.journal_entries(reversal_of_id)
WHERE reversal_of_id IS NOT NULL;

CREATE INDEX idx_journal_entries_user_date
ON public.journal_entries(user_id, entry_date DESC);

CREATE INDEX idx_journal_entries_status
ON public.journal_entries(user_id, status);


-- 2. JOURNAL LINES
-- Each line represents a debit or credit against an account.
-- Amounts use NUMERIC to avoid floating-point errors.

CREATE TABLE public.journal_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    journal_entry_id UUID NOT NULL
        REFERENCES public.journal_entries(id) ON DELETE RESTRICT,

    ledger_account_id UUID NOT NULL
        REFERENCES public.ledger_accounts(id) ON DELETE RESTRICT,

    debit NUMERIC(20, 4) NOT NULL DEFAULT 0
        CHECK (debit >= 0),

    credit NUMERIC(20, 4) NOT NULL DEFAULT 0
        CHECK (credit >= 0),

    description TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT journal_line_one_side_only CHECK (
        (debit > 0 AND credit = 0)
        OR
        (credit > 0 AND debit = 0)
    )
);

CREATE INDEX idx_journal_lines_entry
ON public.journal_lines(journal_entry_id);

CREATE INDEX idx_journal_lines_account
ON public.journal_lines(ledger_account_id);


-- 3. VALIDATE JOURNAL LINES
-- Lines can only be added to a draft entry.
-- The account must belong to the same user and currency.


CREATE OR REPLACE FUNCTION public.validate_journal_line()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_entry_user UUID;
    v_entry_currency CHAR(3);
    v_entry_status TEXT;
    v_reversal_of UUID;

    v_account_user UUID;
    v_account_currency CHAR(3);
    v_account_active BOOLEAN;
BEGIN
    SELECT user_id, currency, status, reversal_of_id
    INTO v_entry_user, v_entry_currency, v_entry_status, v_reversal_of
    FROM public.journal_entries
    WHERE id = NEW.journal_entry_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Journal entry does not exist.';
    END IF;

    IF v_entry_status <> 'draft' THEN
        RAISE EXCEPTION 'Cannot add lines to a posted journal entry.';
    END IF;

    IF v_entry_user <> auth.uid() THEN
        RAISE EXCEPTION 'You cannot modify another user''s journal entry.';
    END IF;

    SELECT owner_user_id, currency, is_active
    INTO v_account_user, v_account_currency, v_account_active
    FROM public.ledger_accounts
    WHERE id = NEW.ledger_account_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Ledger account does not exist.';
    END IF;

    IF v_account_user <> v_entry_user THEN
        RAISE EXCEPTION 'Ledger account does not belong to this user.';
    END IF;

    IF v_account_currency <> v_entry_currency THEN
        RAISE EXCEPTION 'Journal entry and ledger account currencies must match.';
    END IF;

    IF NOT v_account_active AND NOT (
        v_reversal_of IS NOT NULL
        AND EXISTS (
            SELECT 1
            FROM public.journal_lines original_line
            JOIN public.journal_entries original_entry
                ON original_entry.id = original_line.journal_entry_id
            WHERE original_line.journal_entry_id = v_reversal_of
              AND original_line.ledger_account_id = NEW.ledger_account_id
              AND original_entry.user_id = v_entry_user
              AND original_entry.status = 'posted'
        )
    ) THEN
        RAISE EXCEPTION 'Cannot use an inactive ledger account.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER validate_journal_line_before_insert
BEFORE INSERT ON public.journal_lines
FOR EACH ROW
EXECUTE FUNCTION public.validate_journal_line();


-- 4. PREVENT CHANGES TO POSTED ENTRIES AND LINES

CREATE OR REPLACE FUNCTION public.protect_posted_journal_entry()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    IF OLD.status = 'posted' THEN
        RAISE EXCEPTION
            'Posted journal entries cannot be modified or deleted.';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    IF NEW.user_id IS DISTINCT FROM OLD.user_id
       OR NEW.currency IS DISTINCT FROM OLD.currency
       OR NEW.reversal_of_id IS DISTINCT FROM OLD.reversal_of_id
    THEN
        RAISE EXCEPTION
            'Protected journal entry fields cannot be changed directly.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_journal_entry
BEFORE UPDATE OR DELETE ON public.journal_entries
FOR EACH ROW
EXECUTE FUNCTION public.protect_posted_journal_entry();


CREATE OR REPLACE FUNCTION public.protect_posted_journal_line()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
    v_status TEXT;
BEGIN
    SELECT status
    INTO v_status
    FROM public.journal_entries
    WHERE id = OLD.journal_entry_id;

    IF v_status = 'posted' THEN
        RAISE EXCEPTION 'Lines belonging to posted entries cannot be modified or deleted.';
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_journal_line
BEFORE UPDATE OR DELETE ON public.journal_lines
FOR EACH ROW
EXECUTE FUNCTION public.protect_posted_journal_line();


-- 5. POST A JOURNAL ENTRY
-- A posted entry must contain at least two lines.
-- Total debits must equal total credits.

CREATE OR REPLACE FUNCTION public.post_journal_entry(
    p_entry_id UUID
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID;
    v_status TEXT;

    v_line_count INTEGER;
    v_total_debits NUMERIC(20, 4);
    v_total_credits NUMERIC(20, 4);

    v_invalid_accounts INTEGER;
BEGIN
    SELECT user_id, status
    INTO v_user_id, v_status
    FROM public.journal_entries
    WHERE id = p_entry_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Journal entry not found.';
    END IF;

    IF v_user_id <> auth.uid() THEN
        RAISE EXCEPTION 'You cannot post another user''s journal entry.';
    END IF;

    IF v_status <> 'draft' THEN
        RAISE EXCEPTION 'Only draft entries can be posted.';
    END IF;

    SELECT
        COUNT(*),
        COALESCE(SUM(debit), 0),
        COALESCE(SUM(credit), 0)
    INTO
        v_line_count,
        v_total_debits,
        v_total_credits
    FROM public.journal_lines
    WHERE journal_entry_id = p_entry_id;

    IF v_line_count < 2 THEN
        RAISE EXCEPTION 'A journal entry must contain at least two lines.';
    END IF;

    IF v_total_debits <= 0 OR v_total_credits <= 0 THEN
        RAISE EXCEPTION 'A journal entry must contain both debits and credits.';
    END IF;

    IF v_total_debits <> v_total_credits THEN
        RAISE EXCEPTION
            'Journal entry is unbalanced. Debits: %, Credits: %',
            v_total_debits,
            v_total_credits;
    END IF;

    -- Recheck account ownership, currency, and active status.
    SELECT COUNT(*)
    INTO v_invalid_accounts
    FROM public.journal_lines jl
    JOIN public.ledger_accounts la
        ON la.id = jl.ledger_account_id
    JOIN public.journal_entries je
        ON je.id = jl.journal_entry_id

    WHERE jl.journal_entry_id = p_entry_id
      AND (
          la.owner_user_id <> je.user_id
          OR la.currency <> je.currency
          OR (
              la.is_active = FALSE
              AND NOT (
                  je.reversal_of_id IS NOT NULL
                  AND EXISTS (
                      SELECT 1
                      FROM public.journal_lines original_line
                      JOIN public.journal_entries original_entry
                        ON original_entry.id = original_line.journal_entry_id
                      WHERE original_line.journal_entry_id = je.reversal_of_id
                        AND original_line.ledger_account_id = la.id
                        AND original_entry.user_id = je.user_id
                        AND original_entry.status = 'posted'
                  )
              )
          )
      );

    IF v_invalid_accounts > 0 THEN
        RAISE EXCEPTION 'One or more ledger accounts are invalid.';
    END IF;

    UPDATE public.journal_entries
    SET
        status = 'posted',
        posted_at = NOW()
    WHERE id = p_entry_id;

    RETURN p_entry_id;
END;
$$;


-- 6. REVERSE A POSTED JOURNAL ENTRY
-- Reversals create a new entry with debit and credit sides swapped.
-- The original entry remains unchanged.

CREATE OR REPLACE FUNCTION public.reverse_journal_entry(
    p_entry_id UUID,
    p_reason TEXT
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_original public.journal_entries%ROWTYPE;
    v_reversal_id UUID;
BEGIN
    SELECT *
    INTO v_original
    FROM public.journal_entries
    WHERE id = p_entry_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Original journal entry not found.';
    END IF;

    IF v_original.user_id <> auth.uid() THEN
        RAISE EXCEPTION 'You cannot reverse another user''s entry.';
    END IF;

    IF v_original.status <> 'posted' THEN
        RAISE EXCEPTION 'Only posted entries can be reversed.';
    END IF;

    IF p_reason IS NULL OR LENGTH(TRIM(p_reason)) = 0 THEN
        RAISE EXCEPTION 'A reversal reason is required.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.journal_entries
        WHERE reversal_of_id = p_entry_id
    ) THEN
        RAISE EXCEPTION 'This entry has already been reversed.';
    END IF;

    INSERT INTO public.journal_entries (
        user_id,
        description,
        entry_date,
        currency,
        reversal_of_id
    )
    VALUES (
        v_original.user_id,
        'Reversal: ' || TRIM(p_reason),
        CURRENT_DATE,
        v_original.currency,
        p_entry_id
    )
    RETURNING id INTO v_reversal_id;

    INSERT INTO public.journal_lines (
        journal_entry_id,
        ledger_account_id,
        debit,
        credit,
        description
    )
    SELECT
        v_reversal_id,
        ledger_account_id,
        credit,
        debit,
        'Reversal of original journal line'
    FROM public.journal_lines
    WHERE journal_entry_id = p_entry_id;

    PERFORM public.post_journal_entry(v_reversal_id);

    RETURN v_reversal_id;
END;
$$;


-- 7. ROW LEVEL SECURITY

ALTER TABLE public.journal_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.journal_lines ENABLE ROW LEVEL SECURITY;


-- Journal entry policies

CREATE POLICY "Users can view their own journal entries"
ON public.journal_entries
FOR SELECT
TO authenticated
USING (user_id = (SELECT auth.uid()));


CREATE POLICY "Users can create their own draft journal entries"
ON public.journal_entries
FOR INSERT
TO authenticated
WITH CHECK (
    user_id = (SELECT auth.uid())
    AND status = 'draft'
    AND posted_at IS NULL
    AND reversal_of_id IS NULL
);


CREATE POLICY "Users can update their own draft journal entries"
ON public.journal_entries
FOR UPDATE
TO authenticated
USING (
    user_id = (SELECT auth.uid())
    AND status = 'draft'
)
WITH CHECK (
    user_id = (SELECT auth.uid())
    AND status = 'draft'
);


CREATE POLICY "Users can delete their own draft journal entries"
ON public.journal_entries
FOR DELETE
TO authenticated
USING (
    user_id = (SELECT auth.uid())
    AND status = 'draft'
);


-- Journal line policies

CREATE POLICY "Users can view their own journal lines"
ON public.journal_lines
FOR SELECT
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.journal_entries je
        WHERE je.id = journal_lines.journal_entry_id
          AND je.user_id = (SELECT auth.uid())
    )
);


CREATE POLICY "Users can add lines to their own draft entries"
ON public.journal_lines
FOR INSERT
TO authenticated
WITH CHECK (
    EXISTS (
        SELECT 1
        FROM public.journal_entries je
        WHERE je.id = journal_lines.journal_entry_id
          AND je.user_id = (SELECT auth.uid())
          AND je.status = 'draft'
    )
);


CREATE POLICY "Users can delete lines from their own draft entries"
ON public.journal_lines
FOR DELETE
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.journal_entries je
        WHERE je.id = journal_lines.journal_entry_id
          AND je.user_id = (SELECT auth.uid())
          AND je.status = 'draft'
    )
);


-- 8. PERMISSIONS

GRANT SELECT, INSERT, DELETE
ON public.journal_entries
TO authenticated;

GRANT UPDATE (
    description,
    entry_date,
    reference_type,
    reference_id
)
ON public.journal_entries
TO authenticated;

GRANT SELECT, INSERT, DELETE
ON public.journal_lines
TO authenticated;

REVOKE ALL
ON FUNCTION public.post_journal_entry(UUID)
FROM PUBLIC;

REVOKE ALL
ON FUNCTION public.reverse_journal_entry(UUID, TEXT)
FROM PUBLIC;

GRANT EXECUTE
ON FUNCTION public.post_journal_entry(UUID)
TO authenticated;

GRANT EXECUTE
ON FUNCTION public.reverse_journal_entry(UUID, TEXT)
TO authenticated;


-- ============================================================
-- END OF MIGRATION 002
-- ============================================================
