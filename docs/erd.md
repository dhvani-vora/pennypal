# PennyPal Database Architecture and ERD

## 1. Overview

PennyPal uses PostgreSQL through Supabase.

The database is designed around a ledger-based financial system. Financial balances are derived from posted journal entries rather than manually updated balance fields.

The system supports:
- Personal income and expense tracking.
- Multiple financial accounts.
- Multiple currencies, with INR as the default.
- Budgets and savings goals.
- Lending, borrowing, and repayments.
- Friends and shared expenses.
- Group wallets and settlements.
- Individual and group savings goals.
- Themes, notifications, and user preferences.

### Core principles

1. Financial events must be recorded consistently.
2. Every posted journal entry must balance.
3. Financial history must not be silently overwritten.
4. Personal financial information must remain private.
5. Group information must only be accessible to authorized participants.
6. Amounts must use PostgreSQL `NUMERIC`, never floating-point types.
7. Transactions in different currencies must never be added together without an explicit conversion.
8. Savings goals represent allocated money, not additional money.
9. Group expenses and group wallet transactions are separate concepts.
10. All financial changes must be traceable.

---

## 2. Database modules

| Module | Purpose |
|---|---|
| User Management | Profiles, settings, and friendships |
| Ledger | Accounts, journal entries, and journal lines |
| Personal Finance | Transactions and financial obligations |
| Budgeting | Budgets and spending limits |
| Personal Savings | Savings goals and contributions |
| Groups | Groups, participants, and invitations |
| Shared Expenses | Expenses, splits, and settlements |
| Group Wallets | Group funds and wallet entries |
| Group Savings | Shared savings goals and contributions |
| Personalization | Themes and mascot preferences |
| Notifications | Notifications and user preferences |

---

## 3. Complete Entity Relationship Diagram

```mermaid
erDiagram

    USERS ||--|| USER_SETTINGS : has
    USERS ||--o{ FRIENDSHIPS : participates_in

    USERS ||--o{ LEDGER_ACCOUNTS : owns
    JOURNAL_ENTRIES ||--|{ JOURNAL_LINES : contains
    LEDGER_ACCOUNTS ||--o{ JOURNAL_LINES : receives

    USERS ||--o{ TRANSACTIONS : records
    JOURNAL_ENTRIES ||--o| TRANSACTIONS : represents

    USERS ||--o{ FINANCIAL_OBLIGATIONS : owns
    FINANCIAL_OBLIGATIONS ||--o{ OBLIGATION_PAYMENTS : receives
    JOURNAL_ENTRIES ||--o| OBLIGATION_PAYMENTS : records

    USERS ||--o{ BUDGETS : creates
    BUDGETS ||--o{ BUDGET_CATEGORIES : contains
    CATEGORIES ||--o{ BUDGET_CATEGORIES : assigned_to

    USERS ||--o{ SAVINGS_GOALS : creates
    SAVINGS_GOALS ||--o{ SAVINGS_CONTRIBUTIONS : receives
    LEDGER_ACCOUNTS ||--o{ SAVINGS_GOALS : funds
    JOURNAL_ENTRIES ||--o| SAVINGS_CONTRIBUTIONS : records

    USERS ||--o{ GROUPS : creates
    GROUPS ||--o{ GROUP_PARTICIPANTS : contains
    USERS ||--o{ GROUP_PARTICIPANTS : joins
    GROUPS ||--o{ GROUP_INVITATIONS : has

    GROUPS ||--o{ GROUP_EXPENSES : contains
    USERS ||--o{ GROUP_EXPENSES : pays
    GROUP_EXPENSES ||--|{ EXPENSE_SPLITS : contains
    GROUP_PARTICIPANTS ||--o{ EXPENSE_SPLITS : receives

    GROUPS ||--o{ SETTLEMENTS : contains
    USERS ||--o{ SETTLEMENTS : sends
    USERS ||--o{ SETTLEMENTS : receives
    SETTLEMENTS ||--|{ SETTLEMENT_ALLOCATIONS : contains
    GROUP_EXPENSES ||--o{ SETTLEMENT_ALLOCATIONS : settled_by
    JOURNAL_ENTRIES ||--o| SETTLEMENTS : records

    GROUPS ||--o| GROUP_WALLETS : owns
    GROUP_WALLETS ||--o{ GROUP_WALLET_ENTRIES : contains
    JOURNAL_ENTRIES ||--o| GROUP_WALLET_ENTRIES : records

    GROUPS ||--o{ GROUP_SAVINGS_GOALS : creates
    GROUP_SAVINGS_GOALS ||--o{ GROUP_GOAL_CONTRIBUTIONS : receives
    GROUP_PARTICIPANTS ||--o{ GROUP_GOAL_CONTRIBUTIONS : contributes
    GROUP_WALLET_ENTRIES ||--o| GROUP_GOAL_CONTRIBUTIONS : funds

    USERS ||--o{ NOTIFICATIONS : receives
    USERS ||--o{ NOTIFICATION_PREFERENCES : configures
    THEMES ||--o{ USER_SETTINGS : selected_by

    USERS {
        uuid id PK
        text email
        text display_name
        text avatar_url
        timestamp created_at
        timestamp updated_at
    }

    USER_SETTINGS {
        uuid id PK
        uuid user_id FK
        uuid theme_id FK
        text preferred_currency
        boolean hide_balances
        text notification_style
        timestamp updated_at
    }

    FRIENDSHIPS {
        uuid id PK
        uuid requester_id FK
        uuid addressee_id FK
        text status
        timestamp created_at
    }

    LEDGER_ACCOUNTS {
        uuid id PK
        uuid owner_user_id FK
        uuid group_id FK
        text account_name
        text account_type
        text currency
        boolean is_active
        timestamp created_at
    }

    JOURNAL_ENTRIES {
        uuid id PK
        uuid created_by FK
        text description
        text reference_type
        uuid reference_id
        text currency
        timestamp occurred_at
        timestamp posted_at
        uuid reversal_of_id FK
    }

    JOURNAL_LINES {
        uuid id PK
        uuid journal_entry_id FK
        uuid ledger_account_id FK
        numeric debit
        numeric credit
        text description
    }

    TRANSACTIONS {
        uuid id PK
        uuid user_id FK
        uuid journal_entry_id FK
        uuid category_id FK
        text transaction_type
        numeric amount
        text note
        timestamp occurred_at
    }

    FINANCIAL_OBLIGATIONS {
        uuid id PK
        uuid owner_user_id FK
        uuid counterparty_user_id FK
        text direction
        numeric original_amount
        text currency
        text status
        timestamp due_date
        timestamp created_at
    }

    OBLIGATION_PAYMENTS {
        uuid id PK
        uuid obligation_id FK
        uuid journal_entry_id FK
        numeric amount
        timestamp paid_at
    }

    CATEGORIES {
        uuid id PK
        uuid user_id FK
        text name
        text category_type
        boolean is_default
    }

    BUDGETS {
        uuid id PK
        uuid user_id FK
        text name
        numeric amount
        text currency
        date start_date
        date end_date
        text status
    }

    BUDGET_CATEGORIES {
        uuid id PK
        uuid budget_id FK
        uuid category_id FK
        numeric limit_amount
    }

    SAVINGS_GOALS {
        uuid id PK
        uuid user_id FK
        text name
        numeric target_amount
        text currency
        numeric target_date
        uuid jar_design_id FK
        text status
    }

    SAVINGS_CONTRIBUTIONS {
        uuid id PK
        uuid savings_goal_id FK
        uuid journal_entry_id FK
        numeric amount
        timestamp contributed_at
    }

    GROUPS {
        uuid id PK
        uuid created_by FK
        text name
        text description
        text currency
        timestamp created_at
    }

    GROUP_PARTICIPANTS {
        uuid id PK
        uuid group_id FK
        uuid user_id FK
        text guest_name
        text participant_type
        text role
        text status
        timestamp joined_at
    }

    GROUP_INVITATIONS {
        uuid id PK
        uuid group_id FK
        uuid invited_by FK
        text invitation_code
        text status
        timestamp expires_at
    }

    GROUP_EXPENSES {
        uuid id PK
        uuid group_id FK
        uuid paid_by_participant_id FK
        uuid journal_entry_id FK
        text description
        numeric total_amount
        text currency
        text split_type
        timestamp occurred_at
    }

    EXPENSE_SPLITS {
        uuid id PK
        uuid group_expense_id FK
        uuid participant_id FK
        numeric share_amount
        text status
    }

    SETTLEMENTS {
        uuid id PK
        uuid group_id FK
        uuid from_participant_id FK
        uuid to_participant_id FK
        uuid journal_entry_id FK
        numeric amount
        text currency
        text status
        timestamp settled_at
    }

    SETTLEMENT_ALLOCATIONS {
        uuid id PK
        uuid settlement_id FK
        uuid group_expense_id FK
        numeric allocated_amount
    }

    GROUP_WALLETS {
        uuid id PK
        uuid group_id FK
        text currency
        timestamp created_at
    }

    GROUP_WALLET_ENTRIES {
        uuid id PK
        uuid wallet_id FK
        uuid journal_entry_id FK
        uuid recorded_by FK
        text entry_type
        numeric amount
        timestamp occurred_at
    }

    GROUP_SAVINGS_GOALS {
        uuid id PK
        uuid group_id FK
        text name
        numeric target_amount
        text currency
        date target_date
        text status
    }

    GROUP_GOAL_CONTRIBUTIONS {
        uuid id PK
        uuid group_goal_id FK
        uuid participant_id FK
        uuid wallet_entry_id FK
        numeric amount
        timestamp contributed_at
    }

    THEMES {
        uuid id PK
        text name
        text description
        jsonb theme_config
    }

    NOTIFICATIONS {
        uuid id PK
        uuid user_id FK
        text title
        text message
        boolean is_read
        timestamp created_at
    }

    NOTIFICATION_PREFERENCES {
        uuid id PK
        uuid user_id FK
        text notification_type
        boolean enabled
    }
```

---

## 4. Ledger architecture

The ledger is the financial source of truth.

### 4.1 `ledger_accounts`

Represents accounts used in the accounting system.

Possible account types:

- `cash`
- `bank`
- `expense`
- `income`
- `receivable`
- `payable`
- `savings`
- `group_wallet`
- `equity`

Accounts belong either to an individual user or to a group.

An account must have exactly one owner context:
- A personal account belongs to one user.
- A group account belongs to one group.

Personal and group ledger ownership must never be confused.

### 4.2 `journal_entries`

Represents a financial event.

Examples:
- Allowance received.
- Lunch purchased.
- Money lent.
- Repayment received.
- Savings transfer.
- Group wallet contribution.

Posted journal entries are immutable.

If an error occurs, the system creates a reversing journal entry and then records the corrected event.

### 4.3 `journal_lines`

Contains the individual debit and credit effects of a journal entry.

Each journal entry must satisfy:

`SUM(debit) = SUM(credit)`

For MVP:
- Each journal entry uses exactly one currency.
- Every journal line uses the same currency as its entry.
- Debit and credit cannot both be positive on the same line.
- Amounts cannot be negative.
- Every posted entry must contain at least two lines.

These rules must be enforced through database functions or triggers, not only frontend validation.

### 4.4 Balance calculations

For asset and expense accounts:

`Balance = Total debits - Total credits`

For liability, equity, and income accounts:

`Balance = Total credits - Total debits`

The account's normal balance depends on its type.

A user's tracked cash balance is calculated from their personal cash and bank accounts.

Spendable balance:

`Spendable balance = Tracked cash - Reserved savings`

Receivables and payables are displayed separately and are not included in tracked cash.

---

## 5. Financial transaction rules

| Event | Debit | Credit |
|---|---|---|
| Receive allowance | Cash | Income |
| Purchase lunch | Food expense | Cash |
| Transfer between accounts | Destination account | Source account |
| Lend money | Receivable | Cash |
| Borrow money | Cash | Payable |
| Receive repayment | Cash | Receivable |
| Make repayment | Payable | Cash |
| Allocate money to savings | Savings account | Spending account |
| Withdraw from savings | Spending account | Savings account |

A savings contribution is an internal transfer between accounts. It must not be recorded as a second income or expense.

---

## 6. Personal savings architecture

Savings jars are visual representations of money allocated toward specific goals.

A goal has:
- A target amount.
- A currency.
- A jar design.
- A target date, if applicable.
- A status.
- Contributions and withdrawals.

A contribution should generate a journal entry transferring money from a spending account to a savings account.

The goal's displayed progress is derived from its valid contributions and withdrawals.

A goal must not increase total tracked cash merely because a contribution was recorded.

---

## 7. Financial obligations

`financial_obligations` represents money owed between people.

Direction values:
- `receivable`: another person owes the current user.
- `payable`: the current user owes another person.

An obligation stores:
- Owner.
- Counterparty.
- Original amount.
- Currency.
- Due date.
- Current status.

`obligation_payments` records partial or full repayments.

Each payment references a journal entry so that cash movements and obligation reductions stay synchronized.

Outstanding amount:

`Outstanding = Original amount - Valid payments`

The system must prevent repayments exceeding the remaining obligation.

Obligations originating from shared expenses must be linked to their corresponding expense split, rather than creating duplicate unrelated debt records.

---

## 8. Shared expenses

### 8.1 Groups and participants

A group contains registered users and guest participants.

A registered participant references a user account.

A guest participant has a display name and is recorded by a registered group member.

Guest contributions and expenses must clearly show who entered the information. They must not imply that a guest independently verified or processed a payment.

A guest may later claim or link their history to a verified account through a controlled process.

### 8.2 Group expenses

Each group expense stores:
- Group.
- Payer.
- Description.
- Total amount.
- Currency.
- Split method.
- Expense date.
- Associated journal entry when a personal financial event is recorded.

Each expense has one or more expense splits.

The sum of all splits must equal the total expense amount.

Supported split methods:
- Equal split.
- Custom amounts.
- Percentage split.

### 8.3 Expense example

Four participants share a dinner costing ₹1,000.

Each person's share is ₹250.

If participant A pays the full amount:
- A's personal expense is ₹250.
- A has receivables totaling ₹750 from the other participants.
- The other participants each owe ₹250.

The group expense records all four shares. A's personal journal records A's financial effects. Other participants' personal journals should only be updated through their own confirmed records or an explicitly authorized workflow.

---

## 9. Settlements

Settlements record money paid between group participants to resolve outstanding shared expenses.

A settlement contains:
- Sender.
- Receiver.
- Group.
- Amount.
- Currency.
- Status.
- Settlement date.

`settlement_allocations` connects a settlement to one or more group expenses.

This supports net settlements covering multiple expenses.

The sum of settlement allocations must equal the settlement amount.

A settlement must not be treated as new income or a new expense. It reduces the outstanding obligation and records the corresponding cash movement for the person whose personal ledger is being updated.

For the MVP, settlement confirmation must be recorded explicitly. PennyPal does not process payments or verify bank transfers.

---

## 10. Group wallets

A group wallet is a separate group-owned financial account.

It records:
- Contributions.
- Withdrawals.
- Expenses.
- Adjustments.

Wallet entries must reference journal entries.

When a group wallet pays for an expense:
- Group wallet cash decreases.
- The expense is recorded in the group ledger.
- No additional personal debts are created for the same expense.

When a member contributes money:
- The group wallet balance increases.
- The contribution is associated with the contributing participant.
- The contribution is not automatically counted as a personal expense or income in another member's ledger.

If the wallet contribution represents refundable money held on behalf of a member, the group ledger must record a corresponding member liability. If it is a nonrefundable contribution, the accounting treatment must instead reflect the group's contribution/equity policy.

This distinction must be finalized before SQL implementation.

---

## 11. Group savings goals

Group savings goals allow participants to contribute toward a shared target.

Examples:
- A group trip.
- A shared purchase.
- A celebration.
- A group event.

A goal contains:
- Group.
- Goal name.
- Target amount.
- Currency.
- Target date.
- Status.

Contributions reference group wallet entries.

Group savings goals are allocations of existing group funds. They do not create additional money or increase the wallet balance.

The sum allocated to active group goals cannot exceed the eligible available wallet funds.

---

## 12. Currency architecture

PennyPal supports multiple currencies.

Default user preference: `INR`.

Supported examples include:
- INR
- USD

Currency is stored with the relevant financial account, transaction, obligation, group, and goal.

Rules:
1. A personal account has one currency.
2. A journal entry uses one currency.
3. A group wallet has one currency.
4. A group expense and its splits use the group's currency.
5. A settlement must use the currency of the underlying group obligations.
6. Different currencies must not be added together directly.
7. Automatic exchange-rate conversion is outside the MVP.
8. Currency formatting is based on the user's preference and the actual currency of the amount being displayed.

The preferred display currency must not silently change the underlying stored amount.

---

## 13. Security and Row Level Security

Supabase Row Level Security must be enabled on all user-facing tables.

### Personal data

Users may access only:
- Their own profile and settings.
- Their personal ledger accounts.
- Their own journal entries and lines.
- Their transactions.
- Their budgets.
- Their savings goals.
- Their financial obligations and payments.
- Their notifications.

### Group data

Users may access group records only if they are authorized participants.

Additional rules:
- Only permitted roles can modify group settings.
- Guest participant records must be protected.
- Users cannot access unrelated groups.
- Users cannot modify another user's personal journal entries.
- Group access must not automatically expose personal accounts.
- Group wallet operations must use authorized server-side logic.

Sensitive financial mutations should be performed through controlled database functions or trusted server-side operations.

---

## 14. Indexing and performance

Recommended indexes:

- `ledger_accounts(owner_user_id)`
- `ledger_accounts(group_id)`
- `journal_entries(created_by, occurred_at)`
- `journal_lines(journal_entry_id)`
- `journal_lines(ledger_account_id)`
- `transactions(user_id, occurred_at)`
- `financial_obligations(owner_user_id, status)`
- `group_participants(group_id, user_id)`
- `group_expenses(group_id, occurred_at)`
- `expense_splits(participant_id)`
- `settlements(group_id, settled_at)`
- `settlement_allocations(group_expense_id)`
- `group_wallet_entries(wallet_id, occurred_at)`
- `notifications(user_id, is_read)`

Unique constraints should prevent duplicate friendships, duplicate group memberships, and duplicate invitation codes.

---

## 15. Data integrity and audit requirements

Before implementation, the following must be enforced:

- Journal entries balance before posting.
- Posted journal entries cannot be edited or deleted through normal application operations.
- Reversals reference the original journal entry.
- A transaction cannot reference a journal entry belonging to another user.
- Expense splits sum to the expense total.
- Settlement allocations sum to the settlement amount.
- Repayments cannot exceed outstanding obligations.
- Group savings allocations cannot exceed eligible wallet funds.
- Currency mismatches are rejected.
- All financial operations are atomic.
- Duplicate submissions are protected through idempotency keys or equivalent safeguards.
- Guest contributions identify the recording user.
- Financial changes have an audit trail.

---

## 16. Implementation sequence

### Stage 1: Database foundation
1. Users and settings.
2. Categories.
3. Ledger accounts.
4. Journal entries.
5. Journal lines.

### Stage 2: Personal finance
6. Transactions.
7. Financial obligations.
8. Obligation payments.
9. Budgets.
10. Personal savings goals.

### Stage 3: Group functionality
11. Groups.
12. Participants.
13. Invitations.
14. Group expenses.
15. Expense splits.
16. Settlements.
17. Settlement allocations.
18. Group wallets.
19. Group wallet entries.
20. Group savings goals.
21. Group goal contributions.

### Stage 4: Personalization
22. Themes.
23. Notifications.
24. Notification preferences.

### Stage 5: Security and validation
25. RLS policies.
26. Database functions.
27. Integrity constraints.
28. Financial calculation tests.
29. Access control tests.

---

## 17. Open decisions before SQL

The following details require explicit design decisions before implementation:

1. Whether group wallet contributions are refundable deposits or nonrefundable contributions.
2. Whether a user can maintain multiple personal accounts in the same currency.
3. How a group settlement is confirmed by both participants.
4. How guest history is claimed by a registered user.
5. Whether group savings goals can reserve only group wallet funds or also track money held outside the wallet.
6. How account opening balances are introduced through initial journal entries.

These should be resolved before production migrations are generated.

---

## 18. MVP scope

The first version should prioritize:

- Authentication.
- Personal accounts.
- Income and expense tracking.
- Ledger-based balances.
- Budgets.
- Personal savings goals.
- Basic borrowing and lending.
- Groups.
- Shared expenses and splits.
- Settlement tracking.
- Basic group wallets.
- Themes and mascot personalization.

Advanced analytics, automatic currency conversion, bank integrations, payment processing, and complex financial automation are outside the initial MVP.

**The database should be reliable first. Additional features can be introduced incrementally without compromising financial consistency.**
