
-- PENNYPAL
-- Migration 001: Database Foundation
-- ============================================================

-- ------------------------------------------------------------
-- 1. THEMES
-- ------------------------------------------------------------

CREATE TABLE public.themes (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL UNIQUE,
    description TEXT,
    theme_config JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO public.themes (id, name, description)
VALUES
    ('minimal', 'Minimal', 'A simple and uncluttered interface.'),
    ('clean-girl', 'Clean Girl', 'A light and clean aesthetic.'),
    ('dark-academia', 'Dark Academia', 'A warm, academic-inspired aesthetic.'),
    ('pink-dream', 'Pink Dream', 'A soft pink aesthetic.'),
    ('ocean-breeze', 'Ocean Breeze', 'A cool, ocean-inspired aesthetic.'),
    ('earthy', 'Earthy', 'A natural and warm aesthetic.'),
    ('lavender-love', 'Lavender Love', 'A soft lavender aesthetic.'),
    ('y2k', 'Y2K', 'A playful retro-inspired aesthetic.'),
    ('cyberpunk', 'Cyberpunk', 'A futuristic, high-contrast aesthetic.'),
    ('cafe', 'Café', 'A cozy café-inspired aesthetic.')
ON CONFLICT (id) DO NOTHING;


-- ------------------------------------------------------------
-- 2. USER PROFILES
-- Supabase Auth remains the authentication provider.
-- ------------------------------------------------------------

CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id)
        ON DELETE CASCADE,

    display_name TEXT NOT NULL,
    avatar_url TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT profiles_display_name_not_empty
        CHECK (LENGTH(TRIM(display_name)) > 0)
);


-- ------------------------------------------------------------
-- 3. USER SETTINGS
-- ------------------------------------------------------------

CREATE TABLE public.user_settings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL UNIQUE
        REFERENCES public.profiles(id) ON DELETE CASCADE,

    theme_id TEXT NOT NULL DEFAULT 'minimal'
        REFERENCES public.themes(id),

    preferred_currency CHAR(3) NOT NULL DEFAULT 'INR',

    hide_balances BOOLEAN NOT NULL DEFAULT FALSE,

    notification_style TEXT NOT NULL DEFAULT 'friendly',

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT user_settings_currency_format
        CHECK (preferred_currency ~ '^[A-Z]{3}$'),

    CONSTRAINT user_settings_notification_style
        CHECK (
            notification_style IN (
                'friendly',
                'sassy',
                'minimal'
            )
        )
);


-- ------------------------------------------------------------
-- 4. AUTOMATIC PROFILE CREATION
-- Create a profile and default settings when a user registers.
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    chosen_name TEXT;
BEGIN
    chosen_name := COALESCE(
        NULLIF(
            TRIM(NEW.raw_user_meta_data ->> 'display_name'),
            ''
        ),
        NULLIF(
            SPLIT_PART(NEW.email, '@', 1),
            ''
        ),
        'PennyPal User'
    );

    INSERT INTO public.profiles (
        id,
        display_name
    )
    VALUES (
        NEW.id,
        chosen_name
    );

    INSERT INTO public.user_settings (
        user_id
    )
    VALUES (
        NEW.id
    );

    RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
AFTER INSERT ON auth.users
FOR EACH ROW
EXECUTE FUNCTION public.handle_new_user();


-- ------------------------------------------------------------
-- 5. CATEGORIES
-- Global categories have a NULL user_id.
-- Custom categories belong to individual users.
-- ------------------------------------------------------------

CREATE TABLE public.categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID
        REFERENCES public.profiles(id) ON DELETE CASCADE,

    name TEXT NOT NULL,

    category_type TEXT NOT NULL,

    icon TEXT,

    is_default BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT categories_type_check
        CHECK (category_type IN ('income', 'expense')),

    CONSTRAINT categories_name_not_empty
        CHECK (LENGTH(TRIM(name)) > 0),

    CONSTRAINT categories_default_scope
        CHECK (
            (user_id IS NULL AND is_default = TRUE)
            OR
            (user_id IS NOT NULL AND is_default = FALSE)
        )
);

CREATE UNIQUE INDEX categories_global_unique
ON public.categories (LOWER(name), category_type)
WHERE user_id IS NULL;

CREATE UNIQUE INDEX categories_user_unique
ON public.categories (
    user_id,
    LOWER(name),
    category_type
)
WHERE user_id IS NOT NULL;

CREATE INDEX categories_user_id_idx
ON public.categories (user_id);


-- ------------------------------------------------------------
-- 6. DEFAULT CATEGORIES
-- ------------------------------------------------------------

INSERT INTO public.categories (
    name,
    category_type,
    icon,
    is_default
)
VALUES
    ('Food', 'expense', 'utensils', TRUE),
    ('Transport', 'expense', 'bus', TRUE),
    ('Shopping', 'expense', 'shopping-bag', TRUE),
    ('Entertainment', 'expense', 'film', TRUE),
    ('Education', 'expense', 'book-open', TRUE),
    ('Groceries', 'expense', 'shopping-cart', TRUE),
    ('Health', 'expense', 'heart-pulse', TRUE),
    ('Subscriptions', 'expense', 'repeat', TRUE),
    ('Personal Care', 'expense', 'sparkles', TRUE),
    ('Other Expense', 'expense', 'circle-ellipsis', TRUE),

    ('Allowance', 'income', 'wallet', TRUE),
    ('Salary', 'income', 'briefcase', TRUE),
    ('Scholarship', 'income', 'graduation-cap', TRUE),
    ('Gift', 'income', 'gift', TRUE),
    ('Other Income', 'income', 'circle-plus', TRUE)
ON CONFLICT DO NOTHING;


-- ------------------------------------------------------------
-- 7. PERSONAL LEDGER ACCOUNTS
-- Group-owned accounts will be added in a later migration.
-- ------------------------------------------------------------

CREATE TABLE public.ledger_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    owner_user_id UUID NOT NULL
        REFERENCES public.profiles(id) ON DELETE CASCADE,

    account_name TEXT NOT NULL,

    account_type TEXT NOT NULL,

    account_subtype TEXT,

    currency CHAR(3) NOT NULL DEFAULT 'INR',

    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    is_system BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT ledger_accounts_type_check
        CHECK (
            account_type IN (
                'asset',
                'liability',
                'equity',
                'income',
                'expense'
            )
        ),

    CONSTRAINT ledger_accounts_currency_format
        CHECK (currency ~ '^[A-Z]{3}$'),

    CONSTRAINT ledger_accounts_name_not_empty
        CHECK (LENGTH(TRIM(account_name)) > 0)
);

CREATE INDEX ledger_accounts_owner_idx
ON public.ledger_accounts (owner_user_id);

CREATE INDEX ledger_accounts_owner_currency_idx
ON public.ledger_accounts (
    owner_user_id,
    currency
);

CREATE UNIQUE INDEX ledger_accounts_unique_name
ON public.ledger_accounts (
    owner_user_id,
    LOWER(account_name),
    currency
);


-- ------------------------------------------------------------
-- 8. UPDATED_AT FUNCTION
-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

CREATE TRIGGER profiles_updated_at
BEFORE UPDATE ON public.profiles
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER user_settings_updated_at
BEFORE UPDATE ON public.user_settings
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER ledger_accounts_updated_at
BEFORE UPDATE ON public.ledger_accounts
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at();


-- ------------------------------------------------------------
-- 9. ROW LEVEL SECURITY
-- ------------------------------------------------------------

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.themes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ledger_accounts ENABLE ROW LEVEL SECURITY;


-- PROFILES

CREATE POLICY "Users can view their own profile"
ON public.profiles
FOR SELECT
TO authenticated
USING (id = (SELECT auth.uid()));

CREATE POLICY "Users can update their own profile"
ON public.profiles
FOR UPDATE
TO authenticated
USING (id = (SELECT auth.uid()))
WITH CHECK (id = (SELECT auth.uid()));


-- USER SETTINGS

CREATE POLICY "Users can view their own settings"
ON public.user_settings
FOR SELECT
TO authenticated
USING (user_id = (SELECT auth.uid()));

CREATE POLICY "Users can insert their own settings"
ON public.user_settings
FOR INSERT
TO authenticated
WITH CHECK (user_id = (SELECT auth.uid()));

CREATE POLICY "Users can update their own settings"
ON public.user_settings
FOR UPDATE
TO authenticated
USING (user_id = (SELECT auth.uid()))
WITH CHECK (user_id = (SELECT auth.uid()));


-- THEMES

CREATE POLICY "Authenticated users can view themes"
ON public.themes
FOR SELECT
TO authenticated
USING (TRUE);


-- CATEGORIES

CREATE POLICY "Users can view global and own categories"
ON public.categories
FOR SELECT
TO authenticated
USING (
    user_id IS NULL
    OR user_id = (SELECT auth.uid())
);

CREATE POLICY "Users can create their own categories"
ON public.categories
FOR INSERT
TO authenticated
WITH CHECK (
    user_id = (SELECT auth.uid())
    AND is_default = FALSE
);

CREATE POLICY "Users can update their own categories"
ON public.categories
FOR UPDATE
TO authenticated
USING (user_id = (SELECT auth.uid()))
WITH CHECK (
    user_id = (SELECT auth.uid())
    AND is_default = FALSE
);

CREATE POLICY "Users can delete their own categories"
ON public.categories
FOR DELETE
TO authenticated
USING (
    user_id = (SELECT auth.uid())
    AND is_default = FALSE
);


-- LEDGER ACCOUNTS

CREATE POLICY "Users can view their own ledger accounts"
ON public.ledger_accounts
FOR SELECT
TO authenticated
USING (owner_user_id = (SELECT auth.uid()));

CREATE POLICY "Users can create their own ledger accounts"
ON public.ledger_accounts
FOR INSERT
TO authenticated
WITH CHECK (owner_user_id = (SELECT auth.uid()));

CREATE POLICY "Users can update their own ledger accounts"
ON public.ledger_accounts
FOR UPDATE
TO authenticated
USING (owner_user_id = (SELECT auth.uid()))
WITH CHECK (owner_user_id = (SELECT auth.uid()));

CREATE POLICY "Users can delete their own ledger accounts"
ON public.ledger_accounts
FOR DELETE
TO authenticated
USING (owner_user_id = (SELECT auth.uid()));


-- ------------------------------------------------------------
-- 10. GRANTS
-- ------------------------------------------------------------

GRANT SELECT ON public.themes TO authenticated;

GRANT SELECT, UPDATE (
    display_name,
    avatar_url
)
ON public.profiles TO authenticated;

GRANT SELECT, INSERT, UPDATE
ON public.user_settings TO authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE
ON public.categories TO authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE
ON public.ledger_accounts TO authenticated;


-- ============================================================
-- END OF MIGRATION 001
-- ============================================================

