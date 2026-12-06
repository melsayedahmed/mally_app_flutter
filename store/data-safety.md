# Google Play — Data safety answers (Mally 1.0.0)

Prepared from what the app and the API actually do (December 2026). Re-check it whenever a provider, a
permission or a kind of data changes.

Links for the form:

| Field | Value |
|---|---|
| Privacy policy | https://mally-finance.com/privacy |
| Delete account (web) | https://mally-finance.com/settings/account — sign in → «حذف الحساب» (password + typed confirmation) |
| Delete account (in the app) | More → الحساب والأمان → حذف الحساب نهائياً |

## Overview questions

| Question | Answer | Why |
|---|---|---|
| Does the app collect or share any of the required user data types? | **Yes** | Account and financial data are stored on Mally's server. |
| Is all user data encrypted in transit? | **Yes** | HTTPS only; release builds refuse plain HTTP (no cleartext network config in release). |
| Do you provide a way for users to request that their data is deleted? | **Yes** | In the app and on the website; deletion is immediate and permanent. |
| Data shared with third parties? | **No** | Firebase (notifications, crash reports), the database host, email and the AI provider process data **on Mally's behalf** (service providers), which Play does not count as sharing. Nothing is sold or used for ads. |

## Data types

All rows: **collected = Yes, shared = No, processed ephemerally = No**.

| Category → type | Required / optional | Purposes | What it is |
|---|---|---|---|
| Personal info → Email address | Required | Account management, Security & fraud prevention, App functionality | Sign-in, recovery, security alerts. |
| Personal info → Phone number | Required | Account management | Asked at registration. |
| Personal info → Name | Optional | Account management, App functionality | Full name / display name. |
| Financial info → Other financial info | Required (the app's purpose) | App functionality | Wallets, income, expenses, transfers, budgets, debts, cards (name, bank, last 4 digits only), installments, gold, certificates, investments — all entered by the user. No full card numbers, CVV or bank credentials. |
| Location → Approximate location | Required | Security & fraud prevention | City/country estimated by the hosting network for the "signed-in devices" list. No precise location, no location permission. |
| Photos and videos → Photos | Optional | App functionality | A profile picture, only if the user picks one. |
| App activity → App interactions | Required | Security & fraud prevention, App functionality | A short activity log (kind of operation and time, no amounts). |
| App activity → Other user-generated content | Optional | App functionality | Notes and descriptions; AI assistant conversations (only after explicit consent in the app). |
| Device or other IDs → Device or other IDs | Optional | App functionality | The Firebase Cloud Messaging token, only if notifications are allowed; removed on sign-out. |
| App info and performance → Crash logs | Required | App functionality (stability) | Firebase Crashlytics, release builds only: the error's **type** and stack (where in the code), device model and OS version. Never the error's message, amounts, names or records. |
| App info and performance → Diagnostics | Required | App functionality (stability) | Crashlytics' crash context (app version, free memory/disk, orientation). |

Not collected: contacts, precise location, calendar, SMS/call logs, audio, files and docs (imported files are
read to import rows and not kept), health, web browsing, advertising ID.

## Security practices (shown on the listing)

- Data encrypted in transit: yes.
- Users can request deletion: yes.
- On the phone: the session cookie and the offline read-only copy are encrypted with keys held by the Android
  Keystore; the offline copy is excluded from backups and wiped on sign-out, session expiry, another sign-in and
  account deletion.
- Not independently security-reviewed (MASA): leave unchecked.

## App content declarations (other Play Console forms)

| Form | Answer |
|---|---|
| Ads | The app contains no ads. |
| App access | Sign-in required → provide a reviewer account (email + password) with sample data; two-step verification **off** on it. |
| Target audience | 18 and over (the policy says the service is for adults). |
| Content rating (IARC) | Utility/finance: no violence, no user-to-user chat (the leaderboard shows display names and points only), no gambling. |
| Financial features | Personal finance tracking / budgeting. It is **not** a bank, a lender, a payment app, crypto or a trading broker (it records the user's own trades; it does not execute them). |
| Government app / health / news | No. |
| Permissions declared | INTERNET, ACCESS_NETWORK_STATE, WAKE_LOCK, POST_NOTIFICATIONS (+ Firebase's c2dm RECEIVE). No sensitive permissions. |
