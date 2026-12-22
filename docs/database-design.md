# PennyPal - Database Design

**Version:** 1.0  
**Status:** Proposed  
**Database:** PostgreSQL  
**Backend:** Supabase

## 1. Overview

PennyPal uses a relational database built with PostgreSQL through Supabase.

The database is designed to support personal financial tracking, budgeting, savings goals, friends, shared expenses, group wallets, and application personalization.

The design prioritizes:

- Data consistency across financial operations.
- Clear relationships between users and their records.
- Accurate tracking of shared expenses and repayments.
- Support for registered users and guest participants.
- Privacy and secure access to financial information.
- Future expansion without requiring major structural changes.

## 2. Database Design Principles

The following principles will guide implementation:

1. **Relational structure:** Use primary keys, foreign keys, and constraints to maintain relationships between records.
2. **UUID identifiers:** Use UUIDs as primary keys for application entities.
3. **Financial precision:** Use PostgreSQL `NUMERIC` for monetary values instead of floating-point types.
4. **Data integrity:** Validate amounts, transaction types, statuses, and relationships at the database level wherever possible.
5. **Auditability:** Preserve information about who created or modified important financial records.
6. **Security:** Use Supabase Row Level Security (RLS) to control access to private data.
7. **Atomic operations:** Financial operations involving multiple records should execute within database transactions.
8. **Calculated balances:** Derive financial balances from recorded activity instead of allowing users to edit balance totals directly.

## 3. Database Modules

The database is divided into six modules:

| Module | Responsibility |
|---|---|
| User Management | Profiles, settings, and friendships |
| Personal Finance | Transactions, categories, and obligations |
| Budgeting and Savings | Budgets, savings goals, and contributions |
| Group Management | Groups, participants, and invitations |
| Shared Expenses | Expenses, splits, settlements, and group wallets |
| Personalization | Themes, jar designs, and notifications |

## 4. Table Definitions

### 4.1 User Management

#### `profiles`

Stores public profile information associated with Supabase Auth accounts.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key, references `auth.users.id` |
| `username` | TEXT | Unique, not null |
| `display_name` | TEXT | Not null |
| `avatar_url` | TEXT | Nullable |
| `created_at` | TIMESTAMPTZ | Default now() |
| `updated_at` | TIMESTAMPTZ | Default now() |

#### `user_settings`

Stores individual application preferences.

| Column | Type | Constraints |
|---|---|---|
| `user_id` | UUID | Primary key, references `profiles.id` |
| `default_currency` | CHAR(3) | Not null, default INR |
| `theme_id` | UUID | References `themes.id` |
| `notification_style` | TEXT | Default friendly |
| `hide_balance` | BOOLEAN | Default false |
| `created_at` | TIMESTAMPTZ | Default now() |
| `updated_at` | TIMESTAMPTZ | Default now() |

Currency is stored using a three-letter ISO currency code. Each user has a default currency, and financial records should preserve their own currency where necessary.

#### `friendships`

Stores connection requests and accepted friendships.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `requester_id` | UUID | References `profiles.id` |
| `addressee_id` | UUID | References `profiles.id` |
| `status` | TEXT | Pending, accepted, rejected, blocked |
| `created_at` | TIMESTAMPTZ | Default now() |
| `updated_at` | TIMESTAMPTZ | Default now() |

A user cannot send a friendship request to themselves. Duplicate relationships should be prevented.

### 4.2 Personal Finance

#### `categories`

Stores transaction categories.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `user_id` | UUID | Nullable, references `profiles.id` |
| `name` | TEXT | Not null |
| `type` | TEXT | Income or expense |
| `icon` | TEXT | Nullable |
| `is_default` | BOOLEAN | Default false |
| `created_at` | TIMESTAMPTZ | Default now() |

Default categories can be shared across users. Custom categories belong to individual users.

#### `accounts`

Represents manually tracked sources of money, such as cash or a bank account.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `user_id` | UUID | References `profiles.id` |
| `name` | TEXT | Not null |
| `account_type` | TEXT | Cash, bank, other |
| `opening_balance` | NUMERIC(14,2) | Default 0 |
| `currency` | CHAR(3) | Not null |
| `created_at` | TIMESTAMPTZ | Default now() |

Accounts are manual tracking categories, not connected bank accounts. Their balances are calculated from opening balances and recorded financial activity.

#### `transactions`

Stores personal income and expense records.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `user_id` | UUID | References `profiles.id` |
| `account_id` | UUID | References `accounts.id` |
| `category_id` | UUID | References `categories.id` |
| `type` | TEXT | Income or expense |
| `amount` | NUMERIC(14,2) | Greater than 0 |
| `currency` | CHAR(3) | Not null |
| `description` | TEXT | Nullable |
| `transaction_date` | TIMESTAMPTZ | Not null |
| `created_at` | TIMESTAMPTZ | Default now() |
| `updated_at` | TIMESTAMPTZ | Default now() |

Transactions should not use negative amounts. The transaction type determines whether an amount increases or decreases the account balance.

#### `financial_obligations`

Tracks money borrowed from or lent to another person.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `user_id` | UUID | References `profiles.id` |
| `counterparty_name` | TEXT | Not null |
| `type` | TEXT | Borrowed or lent |
| `original_amount` | NUMERIC(14,2) | Greater than 0 |
| `currency` | CHAR(3) | Not null |
| `description` | TEXT | Nullable |
| `status` | TEXT | Active, settled |
| `created_at` | TIMESTAMPTZ | Default now() |

#### `obligation_payments`

Records repayments against financial obligations.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `obligation_id` | UUID | References `financial_obligations.id` |
| `amount` | NUMERIC(14,2) | Greater than 0 |
| `payment_date` | TIMESTAMPTZ | Not null |
| `recorded_at` | TIMESTAMPTZ | Default now() |

The outstanding amount is calculated as the original amount minus recorded repayments.

### 4.3 Budgeting and Savings

#### `budgets`

Stores personal budgets.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `user_id` | UUID | References `profiles.id` |
| `name` | TEXT | Not null |
| `amount` | NUMERIC(14,2) | Greater than 0 |
| `currency` | CHAR(3) | Not null |
| `start_date` | DATE | Not null |
| `end_date` | DATE | Not null |
| `created_at` | TIMESTAMPTZ | Default now() |

#### `budget_categories`

Connects budgets to spending categories.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `budget_id` | UUID | References `budgets.id` |
| `category_id` | UUID | References `categories.id` |
| `limit_amount` | NUMERIC(14,2) | Greater than 0 |

#### `jar_designs`

Stores available visual designs for savings goals.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `name` | TEXT | Not null |
| `occasion` | TEXT | Nullable |
| `asset_path` | TEXT | Not null |
| `is_seasonal` | BOOLEAN | Default false |
| `is_active` | BOOLEAN | Default true |

#### `savings_goals`

Stores personal savings goals.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `user_id` | UUID | References `profiles.id` |
| `name` | TEXT | Not null |
| `description` | TEXT | Nullable |
| `target_amount` | NUMERIC(14,2) | Greater than 0 |
| `currency` | CHAR(3) | Not null |
| `deadline` | DATE | Nullable |
| `jar_design_id` | UUID | References `jar_designs.id` |
| `status` | TEXT | Active, completed, archived |
| `created_at` | TIMESTAMPTZ | Default now() |

#### `savings_contributions`

Records contributions toward personal savings goals.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `goal_id` | UUID | References `savings_goals.id` |
| `amount` | NUMERIC(14,2) | Greater than 0 |
| `contributed_at` | TIMESTAMPTZ | Not null |
| `created_at` | TIMESTAMPTZ | Default now() |

Contributions represent allocations of existing money. They must not be counted as new income or deducted from tracked cash a second time.

### 4.4 Group Management

#### `groups`

Stores shared groups created by users.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `name` | TEXT | Not null |
| `description` | TEXT | Nullable |
| `created_by` | UUID | References `profiles.id` |
| `created_at` | TIMESTAMPTZ | Default now() |

#### `group_participants`

Stores registered users and guest participants in groups.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `group_id` | UUID | References `groups.id` |
| `user_id` | UUID | Nullable, references `profiles.id` |
| `display_name` | TEXT | Not null |
| `participant_type` | TEXT | Registered or guest |
| `joined_at` | TIMESTAMPTZ | Default now() |

For registered participants, `user_id` references their PennyPal account. Guest participants do not need an account.

A participant should have a stable identity within a group. When a guest later joins PennyPal, their existing participant record can be linked to their account after appropriate verification.

#### `group_invitations`

Stores invitations sent to registered users.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `group_id` | UUID | References `groups.id` |
| `invited_user_id` | UUID | References `profiles.id` |
| `invited_by` | UUID | References `profiles.id` |
| `status` | TEXT | Pending, accepted, declined |
| `created_at` | TIMESTAMPTZ | Default now() |

### 4.5 Shared Expenses and Group Wallets

#### `group_expenses`

Stores expenses associated with a group.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `group_id` | UUID | References `groups.id` |
| `description` | TEXT | Not null |
| `total_amount` | NUMERIC(14,2) | Greater than 0 |
| `currency` | CHAR(3) | Not null |
| `paid_by` | UUID | References `group_participants.id` |
| `funding_source` | TEXT | Personal or group_wallet |
| `recorded_by` | UUID | References `profiles.id` |
| `expense_date` | TIMESTAMPTZ | Not null |
| `created_at` | TIMESTAMPTZ | Default now() |

The funding source determines how the expense affects the group's finances.

#### `expense_splits`

Stores each participant's share of an expense.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `expense_id` | UUID | References `group_expenses.id` |
| `participant_id` | UUID | References `group_participants.id` |
| `share_amount` | NUMERIC(14,2) | Greater than or equal to 0 |
| `created_at` | TIMESTAMPTZ | Default now() |

The sum of all participant shares must equal the total expense amount.

#### `settlements`

Stores repayments between group participants.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `expense_id` | UUID | References `group_expenses.id` |
| `from_participant` | UUID | References `group_participants.id` |
| `to_participant` | UUID | References `group_participants.id` |
| `amount` | NUMERIC(14,2) | Greater than 0 |
| `status` | TEXT | Pending, confirmed, rejected |
| `recorded_by` | UUID | References `profiles.id` |
| `created_at` | TIMESTAMPTZ | Default now() |
| `confirmed_at` | TIMESTAMPTZ | Nullable |

A settlement should not be treated as complete until the required confirmation process is satisfied.

#### `group_wallets`

Stores group savings wallets.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `group_id` | UUID | Unique, references `groups.id` |
| `currency` | CHAR(3) | Not null |
| `created_at` | TIMESTAMPTZ | Default now() |

The current wallet balance should be derived from its entries rather than treated as an independently editable value.

#### `group_wallet_entries`

Stores contributions and withdrawals from group wallets.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `wallet_id` | UUID | References `group_wallets.id` |
| `participant_id` | UUID | References `group_participants.id` |
| `type` | TEXT | Contribution, withdrawal |
| `amount` | NUMERIC(14,2) | Greater than 0 |
| `recorded_by` | UUID | References `profiles.id` |
| `description` | TEXT | Nullable |
| `created_at` | TIMESTAMPTZ | Default now() |

For guest contributions, `recorded_by` identifies the registered user who entered the contribution. The record must not imply that PennyPal independently verified a real-world payment.

### 4.6 Personalization and Notifications

#### `themes`

Stores curated application themes.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `name` | TEXT | Unique, not null |
| `theme_config` | JSONB | Not null |
| `is_active` | BOOLEAN | Default true |

The `theme_config` field stores design tokens such as colors, typography, borders, and other theme-specific properties.

#### `notifications`

Stores in-app notifications.

| Column | Type | Constraints |
|---|---|---|
| `id` | UUID | Primary key |
| `user_id` | UUID | References `profiles.id` |
| `title` | TEXT | Not null |
| `message` | TEXT | Not null |
| `type` | TEXT | Not null |
| `read_at` | TIMESTAMPTZ | Nullable |
| `created_at` | TIMESTAMPTZ | Default now() |

#### `notification_preferences`

Stores notification preferences.

| Column | Type | Constraints |
|---|---|---|
| `user_id` | UUID | Primary key, references `profiles.id` |
| `expense_reminders` | BOOLEAN | Default true |
| `budget_alerts` | BOOLEAN | Default true |
| `savings_reminders` | BOOLEAN | Default true |
| `group_updates` | BOOLEAN | Default true |

## 5. Entity Relationships

The following relationships describe how the tables connect.

| Relationship | Type |
|---|---|
| Profile to transactions | One-to-many |
| Profile to accounts | One-to-many |
| Profile to budgets | One-to-many |
| Profile to savings goals | One-to-many |
| Profile to friendships | One-to-many |
| Budget to budget categories | One-to-many |
| Savings goal to contributions | One-to-many |
| Group to participants | One-to-many |
| Group to expenses | One-to-many |
| Group to wallet | One-to-one |
| Group expense to splits | One-to-many |
| Group expense to settlements | One-to-many |
| Group wallet to entries | One-to-many |
| Financial obligation to payments | One-to-many |

## 6. Financial Calculation Rules

Financial calculations must remain consistent throughout the application.

### 6.1 Personal Tracked Balance

For an individual account:

`Tracked Balance = Opening Balance + Income - Expenses + Borrowed Money - Lent Money`

Repayments must also be reflected correctly:

- Repayment received increases tracked cash.
- Repayment made decreases tracked cash.

These repayment entries must not be counted as new income or ordinary expenses.

### 6.2 Spendable Balance

`Spendable Balance = Tracked Balance - Reserved Savings`

Budget limits should be used to monitor spending, not automatically treated as money removed from the account.

Savings reservations should only reduce spendable balance once, even if they are also displayed in a budget or dashboard.

### 6.3 Personal Savings

The amount saved toward a goal is:

`Total Contributions - Withdrawals`

Contributions allocate existing money. They do not increase tracked cash.

### 6.4 Shared Expense Calculation

For an expense paid personally:

`Outstanding Share = Participant Share - Confirmed Repayments`

The payer's own share is excluded from the amount they are owed.

For an expense paid from a group wallet:

`New Group Wallet Balance = Previous Balance - Expense Amount`

The expense must not generate additional participant debts when it is fully covered by group funds.

### 6.5 Currency Handling

Each account, transaction, obligation, group wallet, and financial goal should have an associated currency.

For the initial version:

- INR will be the default currency.
- Users may select another supported currency.
- Records must retain the currency in which they were created.
- Amounts in different currencies must not be added together without an explicit conversion process.

Automatic currency conversion is outside the initial scope.

## 7. Data Integrity and Validation

The following rules should be enforced:

- Monetary amounts must be positive unless a specific operation explicitly permits zero.
- Transaction types must use supported values.
- A group expense and all its splits must belong to the same group.
- The total of expense splits must equal the expense amount.
- A settlement must involve valid participants from the relevant group.
- Confirmed repayments cannot exceed the outstanding amount.
- A savings contribution must belong to a valid savings goal.
- Group wallet entries must belong to the correct group wallet.
- Users must not create duplicate friendships.
- A user must not modify financial records belonging to another user.
- Currency mismatches must be rejected unless explicitly supported.

Important multi-record operations should be implemented through database transactions or secure PostgreSQL functions.

## 8. Security and Access Control

Supabase Row Level Security (RLS) will be enabled on tables containing user or group data.

### Personal Data

Users should only be able to read and modify their own:

- Transactions
- Accounts
- Budgets
- Savings goals
- Financial obligations
- Personal settings

### Group Data

Group members should only be able to access groups in which they are participants.

Access should be checked using group membership, not merely the presence of a group ID in a request.

### Guest Participants

Guest participants do not have independent authentication credentials.

Only authorized group members should be able to create or update records on their behalf. The application should preserve the identity of the member who recorded each action.

### Financial Operations

Sensitive operations such as confirming settlements, recording wallet withdrawals, and changing expense splits should use backend validation.

Service-role credentials must never be exposed in frontend code.

## 9. Indexing and Performance

Indexes should be added to frequently queried columns.

Initial indexes should include:

- `profiles.username`
- `transactions.user_id`
- `transactions.transaction_date`
- `accounts.user_id`
- `budgets.user_id`
- `savings_goals.user_id`
- `group_participants.group_id`
- `group_participants.user_id`
- `group_expenses.group_id`
- `expense_splits.expense_id`
- `settlements.expense_id`
- `notifications.user_id`

Composite indexes may be introduced when query patterns become clearer.

## 10. Audit and Record Management

Financial records should preserve enough history to explain what happened.

For important operations, the system should record:

- Who created the record.
- Who last modified it.
- When it was created or modified.
- Whether a settlement was confirmed.
- Who recorded a guest contribution.
- Whether a financial record was edited or reversed.

Financial records should not be silently deleted when doing so would make previous balances or settlement history incorrect.

Where appropriate, use soft deletion or reversal records instead of permanent deletion.

## 11. Database Implementation Strategy

Database implementation will be divided into stages.

### Stage 1: Personal Finance

- Profiles
- User settings
- Categories
- Accounts
- Transactions
- Budgets
- Budget categories

### Stage 2: Savings

- Jar designs
- Savings goals
- Savings contributions

### Stage 3: Groups and Shared Expenses

- Friendships
- Groups
- Group participants
- Group invitations
- Group expenses
- Expense splits
- Settlements
- Group wallets
- Group wallet entries

### Stage 4: Personalization and Notifications

- Themes
- Notifications
- Notification preferences

Each stage should include schema validation, RLS policies, and basic tests before moving to the next.

## 12. Future Considerations

The database should leave room for future additions, including:

- Recurring transactions
- Transaction templates
- More detailed financial reports
- Group savings goals with deadlines
- Guest account claiming and verification
- Push notification subscriptions
- Additional jar designs and seasonal collections
- Currency conversion support
- Transaction attachments and receipt images

These features should be added only when their requirements are clear.

## 13. Design Status

This document describes the proposed database architecture for PennyPal.

The schema has not yet been implemented. Table definitions, constraints, relationships, and security policies will be validated during development.

The final implementation may introduce changes as the application and its financial workflows are tested.
