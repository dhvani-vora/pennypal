# PennyPal - Entity Relationship Diagram

**Version:** 1.0  
**Status:** Proposed  
**Database:** PostgreSQL (Supabase)

## 1. Overview

This diagram represents the relationships between PennyPal's main database entities.

It covers:
- User accounts and profiles
- Personal finance
- Budgeting and savings
- Friends and groups
- Shared expenses and repayments
- Group wallets
- Themes and notifications

## 2. Entity Relationship Diagram

```mermaid
erDiagram

    PROFILES ||--o{ ACCOUNTS : owns
    PROFILES ||--o{ TRANSACTIONS : records
    PROFILES ||--o{ CATEGORIES : creates
    PROFILES ||--o{ BUDGETS : creates
    PROFILES ||--o{ SAVINGS_GOALS : creates
    PROFILES ||--o{ FINANCIAL_OBLIGATIONS : has
    PROFILES ||--o| USER_SETTINGS : configures
    PROFILES ||--o{ FRIENDSHIPS : participates
    PROFILES ||--o{ GROUPS : creates
    PROFILES ||--o{ NOTIFICATIONS : receives

    THEMES ||--o{ USER_SETTINGS : selected_by

    ACCOUNTS ||--o{ TRANSACTIONS : contains
    CATEGORIES ||--o{ TRANSACTIONS : categorizes

    BUDGETS ||--o{ BUDGET_CATEGORIES : contains
    CATEGORIES ||--o{ BUDGET_CATEGORIES : assigned_to

    FINANCIAL_OBLIGATIONS ||--o{ OBLIGATION_PAYMENTS : receives

    SAVINGS_GOALS ||--o{ SAVINGS_CONTRIBUTIONS : receives
    JAR_DESIGNS ||--o{ SAVINGS_GOALS : styles

    GROUPS ||--o{ GROUP_PARTICIPANTS : contains
    GROUPS ||--o{ GROUP_INVITATIONS : sends
    PROFILES ||--o{ GROUP_INVITATIONS : receives

    GROUPS ||--o{ GROUP_EXPENSES : contains
    GROUPS ||--o| GROUP_WALLETS : has

    GROUP_PARTICIPANTS ||--o{ GROUP_EXPENSES : pays
    GROUP_PARTICIPANTS ||--o{ EXPENSE_SPLITS : owes
    GROUP_PARTICIPANTS ||--o{ SETTLEMENTS : participates

    GROUP_EXPENSES ||--o{ EXPENSE_SPLITS : divided_into
    GROUP_EXPENSES ||--o{ SETTLEMENTS : settled_through

    GROUP_WALLETS ||--o{ GROUP_WALLET_ENTRIES : contains
    GROUP_PARTICIPANTS ||--o{ GROUP_WALLET_ENTRIES : contributes

    PROFILES ||--o{ GROUP_PARTICIPANTS : linked_to

    PROFILES ||--o| NOTIFICATION_PREFERENCES : configures

    PROFILES {
        uuid id PK
        string username UK
        string display_name
        string avatar_url
        timestamp created_at
    }

    USER_SETTINGS {
        uuid user_id PK, FK
        string default_currency
        uuid theme_id FK
        string notification_style
        boolean hide_balance
    }

    ACCOUNTS {
        uuid id PK
        uuid user_id FK
        string name
        string account_type
        decimal opening_balance
        string currency
    }

    CATEGORIES {
        uuid id PK
        uuid user_id FK
        string name
        string type
        string icon
    }

    TRANSACTIONS {
        uuid id PK
        uuid user_id FK
        uuid account_id FK
        uuid category_id FK
        string type
        decimal amount
        string currency
        string description
        timestamp transaction_date
    }

    FINANCIAL_OBLIGATIONS {
        uuid id PK
        uuid user_id FK
        string counterparty_name
        string type
        decimal original_amount
        string currency
        string status
    }

    OBLIGATION_PAYMENTS {
        uuid id PK
        uuid obligation_id FK
        decimal amount
        timestamp payment_date
    }

    BUDGETS {
        uuid id PK
        uuid user_id FK
        string name
        decimal amount
        string currency
        date start_date
        date end_date
    }

    BUDGET_CATEGORIES {
        uuid id PK
        uuid budget_id FK
        uuid category_id FK
        decimal limit_amount
    }

    SAVINGS_GOALS {
        uuid id PK
        uuid user_id FK
        string name
        decimal target_amount
        string currency
        date deadline
        uuid jar_design_id FK
        string status
    }

    SAVINGS_CONTRIBUTIONS {
        uuid id PK
        uuid goal_id FK
        decimal amount
        timestamp contributed_at
    }

    JAR_DESIGNS {
        uuid id PK
        string name
        string occasion
        string asset_path
        boolean is_seasonal
    }

    FRIENDSHIPS {
        uuid id PK
        uuid requester_id FK
        uuid addressee_id FK
        string status
    }

    GROUPS {
        uuid id PK
        string name
        string description
        uuid created_by FK
        timestamp created_at
    }

    GROUP_PARTICIPANTS {
        uuid id PK
        uuid group_id FK
        uuid user_id FK
        string display_name
        string participant_type
    }

    GROUP_INVITATIONS {
        uuid id PK
        uuid group_id FK
        uuid invited_user_id FK
        uuid invited_by FK
        string status
    }

    GROUP_EXPENSES {
        uuid id PK
        uuid group_id FK
        string description
        decimal total_amount
        string currency
        uuid paid_by FK
        string funding_source
        uuid recorded_by FK
    }

    EXPENSE_SPLITS {
        uuid id PK
        uuid expense_id FK
        uuid participant_id FK
        decimal share_amount
    }

    SETTLEMENTS {
        uuid id PK
        uuid expense_id FK
        uuid from_participant FK
        uuid to_participant FK
        decimal amount
        string status
        uuid recorded_by FK
    }

    GROUP_WALLETS {
        uuid id PK
        uuid group_id FK
        string currency
    }

    GROUP_WALLET_ENTRIES {
        uuid id PK
        uuid wallet_id FK
        uuid participant_id FK
        string type
        decimal amount
        uuid recorded_by FK
    }

    THEMES {
        uuid id PK
        string name UK
        json theme_config
        boolean is_active
    }

    NOTIFICATIONS {
        uuid id PK
        uuid user_id FK
        string title
        string message
        string type
        timestamp read_at
    }

    NOTIFICATION_PREFERENCES {
        uuid user_id PK, FK
        boolean expense_reminders
        boolean budget_alerts
        boolean savings_reminders
        boolean group_updates
    }
```

## 3. Important Relationship Notes

### User relationships

- One user can own multiple financial accounts.
- One user can record multiple transactions.
- One user can create multiple budgets and savings goals.
- One user can participate in multiple groups.
- One user can have multiple friendships.

### Group relationships

- One group can contain multiple participants.
- Participants may be registered users or guests.
- One group can have multiple expenses.
- Each expense can have multiple expense splits.
- Each expense can have multiple settlement records.
- A group can have one shared wallet.

### Financial relationships

- An account contains multiple transactions.
- A financial obligation can have multiple repayment records.
- A savings goal can have multiple contributions.
- A group wallet can have multiple contribution and withdrawal records.

## 4. Important Implementation Constraints

The diagram describes relationships, but additional database constraints will be required.

1. Expense splits must add up to the expense's total amount.
2. A group expense, its payer, and all participants in its splits must belong to the same group.
3. A settlement must involve participants from the same group.
4. A guest participant must not require a registered user ID.
5. A group wallet expense must be funded by an existing wallet balance.
6. A user's private financial records must not be accessible to other users.
7. A guest's contribution must identify the registered user who recorded it.

## 5. Design Status

This ERD represents the proposed database structure. It will be reviewed and refined before the creation of PostgreSQL tables and Supabase migrations.
