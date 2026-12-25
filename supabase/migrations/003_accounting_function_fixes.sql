
-- ============================================================
-- PENNYPAL
-- Migration 003: Accounting Function Corrections
-- ============================================================

-- ------------------------------------------------------------
-- 1. VALIDATE JOURNAL LINE
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.validate_journal_line()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_entry_user UUID;
    v_entry_currency TEXT;
    v_entry_status TEXT;
    v_reversal_of UUID;
    v_account_owner UUID;
    v_account_currency TEXT;
    v_account_active BOOLEAN;
BEGIN
    SELECT
        je.user_id,
        je.currency,
        je.status,
        je.reversal_of_id
    INTO
        v_entry_user,
        v_entry_currency,
        v_entry_status,
        v_reversal_of
    FROM public.journal_entries je
    WHERE je.id = NEW.journal_entry_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Journal entry does not exist.';
    END IF;

    IF v_entry_status <> 'draft' THEN
        RAISE EXCEPTION 'Journal lines can only be added to draft entries.';
    END IF;

    IF v_entry_user <> auth.uid() THEN
        RAISE EXCEPTION 'You cannot modify another user''s journal entry.';
    END IF;

    SELECT
        la.owner_user_id,
        la.currency,
        la.is_active
    INTO
        v_account_owner,
        v_account_currency,
        v_account_active
    FROM public.ledger_accounts la
    WHERE la.id = NEW.ledger_account_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Ledger account does not exist.';
    END IF;

    IF v_account_owner <> v_entry_user THEN
        RAISE EXCEPTION 'Ledger account does not belong to this user.';
    END IF;

    IF v_account_currency <> v_entry_currency THEN
        RAISE EXCEPTION 'Journal entry and ledger account currencies must match.';
    END IF;

    IF NOT v_account_active THEN
        IF v_reversal_of IS NULL OR NOT EXISTS (
            SELECT 1
            FROM public.journal_lines jl
            JOIN public.journal_entries original
              ON original.id = jl.journal_entry_id
            WHERE jl.journal_entry_id = v_reversal_of
              AND jl.ledger_account_id = NEW.ledger_account_id
              AND original.user_id = v_entry_user
              AND original.status = 'posted'
        ) THEN
            RAISE EXCEPTION 'Inactive accounts cannot be used for new transactions.';
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;


-- ------------------------------------------------------------
-- 2. POST JOURNAL ENTRY
-- Existing function return type: UUID
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.post_journal_entry(
    p_entry_id UUID
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_entry public.journal_entries%ROWTYPE;
    v_line_count INTEGER;
    v_total_debits NUMERIC(20,4);
    v_total_credits NUMERIC(20,4);
BEGIN
    SELECT *
    INTO v_entry
    FROM public.journal_entries
    WHERE id = p_entry_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Journal entry does not exist.';
    END IF;

    IF v_entry.user_id <> auth.uid() THEN
        RAISE EXCEPTION 'You cannot post another user''s journal entry.';
    END IF;

    IF v_entry.status <> 'draft' THEN
        RAISE EXCEPTION 'Only draft journal entries can be posted.';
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
        RAISE EXCEPTION 'Journal entry must contain positive debit and credit totals.';
    END IF;

    IF v_total_debits <> v_total_credits THEN
        RAISE EXCEPTION
            'Journal entry is unbalanced. Debits: %, Credits: %.',
            v_total_debits,
            v_total_credits;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.journal_lines jl
        JOIN public.ledger_accounts la
          ON la.id = jl.ledger_account_id
        WHERE jl.journal_entry_id = p_entry_id
          AND (
              la.owner_user_id <> v_entry.user_id
              OR la.currency <> v_entry.currency
              OR (
                  la.is_active = FALSE
                  AND (
                      v_entry.reversal_of_id IS NULL
                      OR NOT EXISTS (
                          SELECT 1
                          FROM public.journal_lines original_line
                          JOIN public.journal_entries original_entry
                            ON original_entry.id = original_line.journal_entry_id
                          WHERE original_line.journal_entry_id =
                                v_entry.reversal_of_id
                            AND original_line.ledger_account_id =
                                jl.ledger_account_id
                            AND original_entry.user_id = v_entry.user_id
                            AND original_entry.status = 'posted'
                      )
                  )
              )
          )
    ) THEN
        RAISE EXCEPTION
            'One or more ledger accounts are invalid, inactive, or do not belong to this entry.';
    END IF;

    UPDATE public.journal_entries
    SET
        status = 'posted',
        posted_at = NOW()
    WHERE id = p_entry_id;

    RETURN p_entry_id;
END;
$function$;
