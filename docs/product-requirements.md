# PennyPal - Product Requirements Document

**Version:** 1.0
**Status:** Initial requirements
**Project:** PennyPal

## 1. Product Overview

PennyPal is a student-focused personal finance and shared-expense management platform. It helps students keep track of their money, manage everyday spending, save toward personal goals, and handle expenses with friends.

The goal is to make financial tracking simple enough to become a regular habit while making the experience feel personal, engaging, and enjoyable.

PennyPal combines four main areas:

- Personal finance and expense tracking
- Budgeting and financial awareness
- Shared expenses and group management
- Personal and collaborative savings goals

## 2. Target Users

The primary audience is college students, including:

- Students living in dorms or hostels
- Students living independently or with roommates
- Day scholars managing daily expenses
- Students receiving allowances or earning through internships and part-time work
- Groups of friends who regularly share expenses

The platform should be approachable for users who have little experience with budgeting or financial planning.

## 3. Core Problems

PennyPal aims to address the following problems:

1. Students often forget to record small everyday expenses.
2. It can be difficult to understand how much money is actually available to spend.
3. Students may run out of money earlier than expected because they do not monitor their spending.
4. Shared expenses and informal borrowing can be difficult to track.
5. Following up on repayments between friends can feel awkward.
6. Saving toward goals can feel disconnected from everyday spending.
7. Existing finance tools can feel too complicated or impersonal for students.

## 4. Functional Requirements

### 4.1 User Accounts and Profiles

Users should be able to:

- Create an account and sign in securely.
- Set up a profile with a unique username.
- Update basic profile information.
- Search for other PennyPal users by username.
- Manage their account settings and preferences.

### 4.2 Personal Finance Dashboard

The dashboard should provide an overview of the user's financial activity.

It should display:

- Current tracked balance
- Spendable balance
- Total income
- Total expenses
- Outstanding amounts owed to others
- Outstanding amounts owed by others
- Budget progress
- Active savings goals
- Recent transactions

Users should be able to hide sensitive financial figures when needed.

The dashboard should keep essential financial information visible while allowing some secondary sections to be rearranged or customized.

### 4.3 Income and Expense Tracking

Users should be able to manually record income and expenses.

Each transaction should support:

- Amount
- Transaction type
- Category
- Date
- Optional description or note

Expense recording should be quick and require as little input as possible.

Additional functionality may include:

- Recently used categories
- Frequently used transaction templates
- Editing and deleting transactions
- Transaction history
- Filtering by category, date, and transaction type
- Basic spending summaries

PennyPal will use manually recorded financial information. It will not represent the user's actual bank or UPI balance.

### 4.4 Budget Management

Users should be able to:

- Create monthly or custom-period budgets.
- Set an overall spending limit.
- Create category-specific budgets.
- View spending against their budgets.
- Receive reminders when approaching or exceeding a budget.
- Review previous budgeting periods.

### 4.5 Friends and Shared Expenses

Users should be able to connect with other PennyPal users through usernames.

They should also be able to add people who do not have PennyPal accounts as guest participants.

Shared-expense functionality should support:

- Creating groups for trips, celebrations, roommates, and other activities.
- Adding registered users and guest participants.
- Recording group expenses.
- Splitting expenses equally or using custom amounts.
- Tracking who paid and who owes each share.
- Recording partial and complete repayments.
- Viewing outstanding balances.
- Confirming settlements.

Guest participants should not need an account to be included in a group. A registered member can record a guest's contribution, but the record must clearly identify who entered it.

Users should only be able to access information relevant to their groups. Private personal financial information must remain private.

### 4.6 Group Wallets and Savings

Groups should be able to create shared savings goals.

Each group goal should support:

- A goal name
- Target amount
- Optional deadline
- Member contributions
- Contribution history
- Visual progress tracking

Groups may use their savings toward shared expenses.

Group savings and personal expenses must be tracked separately to prevent the same money from being counted twice.

### 4.7 Personal Savings Goals

Users should be able to create personal savings goals with:

- Goal name
- Target amount
- Current saved amount
- Optional deadline
- Contribution history
- Visual progress indicator

Savings goals should act as earmarked portions of the user's tracked balance, rather than creating additional money.

### 4.8 Savings Jars and Personalization

Each savings goal should have a visual representation.

Users should be able to choose from different jar styles and personalize them using decorations and occasion-based designs.

Possible designs include:

- Traditional piggy banks
- Glass jars
- Coffee cups
- Travel-themed containers
- Birthday cakes
- Seasonal and celebration-themed designs

Jars should visually change as users make progress toward their goals.

Progress milestones may include 10%, 25%, 50%, 75%, and 100%.

### 4.9 Themes

PennyPal should offer curated visual themes:

1. Minimal
2. Clean Girl
3. Dark Academia
4. Pink Dream
5. Ocean Breeze
6. Earthy
7. Lavender Love
8. Y2K
9. Cyberpunk
10. Café

Themes should affect the overall interface, including colors, typography, cards, buttons, borders, and decorative elements.

Themes must maintain good readability and accessibility.

### 4.10 Penny - The Mascot

Penny is PennyPal's mascot and visual companion.

Penny should appear in selected parts of the application, including:

- Onboarding
- Empty states
- Savings milestones
- Helpful reminders
- Celebratory interactions
- Selected dashboard interactions

Penny should have different expressions and occasional themed accessories while maintaining a consistent character design.

The mascot's personality should be playful, supportive, and occasionally cheeky.

### 4.11 Reminders and Notifications

The application should support reminders for:

- Recording recent expenses
- Budget progress
- Upcoming savings deadlines
- Group contributions
- Outstanding repayments

Notifications should be helpful rather than overwhelming.

Possible notification styles include friendly, sassy, and minimal.

## 5. Financial Logic and Rules

Financial calculations must follow consistent rules.

### 5.1 Tracked Balance

The tracked balance is calculated using the user's opening balance, recorded income, and recorded expenses.

Borrowing and lending must be represented separately from ordinary income and expenses.

### 5.2 Spendable Balance

Spendable balance should account for money the user has committed to relevant budgets or savings goals.

Money owed by other people must not be treated as money already received.

### 5.3 Borrowing and Lending

- Borrowing increases tracked cash but also creates a liability.
- Lending decreases tracked cash but creates a receivable.
- Repayments settle existing obligations rather than being counted as new income or expenses.

### 5.4 Shared Expenses

For every shared expense, the application must track:

- Original payer
- Total expense amount
- Participants
- Individual shares
- Outstanding amounts
- Repayments and settlement status

If one person pays for an expense on behalf of a group, the application should calculate what each participant owes.

If an expense is paid using an existing group wallet, the group savings balance should decrease accordingly. The application must not create additional personal debts for an expense already covered by group funds.

### 5.5 Savings

Personal and group savings goals represent allocations of existing money.

Contributions must not be counted as new income.

## 6. User Experience Requirements

PennyPal should be:

- Mobile-first and responsive.
- Easy to navigate.
- Quick to use for everyday expense tracking.
- Visually engaging without becoming cluttered.
- Consistent across different themes.
- Accessible, with readable text and clear visual hierarchy.
- Designed to encourage regular use without pressuring or shaming users.

## 7. MVP Scope

The first working version should prioritize the following:

1. User authentication and profiles
2. Personal finance dashboard
3. Income and expense tracking
4. Categories and transaction history
5. Basic budget management
6. Friends and group creation
7. Shared expense splitting
8. Outstanding balance and repayment tracking
9. Personal savings goals
10. Basic savings jar visuals
11. A small initial selection of themes
12. Basic Penny mascot integration

Advanced animations, extensive seasonal collections, sophisticated notifications, and additional personalization can be introduced after the core experience is stable.

## 8. Out of Scope for the Initial Version

The initial version will not include:

- Direct bank account integration
- Automatic UPI transaction synchronization
- Actual money transfers or payment processing
- Investment management
- Credit scoring or lending services
- Automatic receipt recognition
- AI-generated financial recommendations

These may be considered for future versions if they fit the product's direction.

## 9. Proposed Technology Stack

- Frontend: Next.js and React
- Styling: Tailwind CSS
- UI Components: shadcn/ui
- Backend and Database: Supabase and PostgreSQL
- Authentication: Supabase Auth
- Deployment: Vercel
- Version Control: Git and GitHub

## 10. Development Priorities

Development should follow this order:

1. Finalize requirements and user flows.
2. Design the database architecture.
3. Establish the visual design system.
4. Set up the application structure.
5. Implement authentication and profiles.
6. Build personal finance functionality.
7. Implement budgets and savings.
8. Build friends and shared-expense functionality.
9. Add personalization and mascot interactions.
10. Test, refine, and deploy.

## 11. Success Criteria

The initial version should allow a user to:

- Create an account and access their dashboard.
- Record income and expenses.
- Understand their tracked and spendable balances.
- Set and monitor budgets.
- Create a group and add participants.
- Record and split a shared expense.
- Track repayments and outstanding amounts.
- Create a savings goal and record contributions.
- View progress through a personalized savings jar.

The financial calculations should remain consistent across personal transactions, shared expenses, repayments, and savings.
