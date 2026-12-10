# نادي البيت العربي الماليزي — club app

Flutter app + Firebase on the **free Spark plan**: no card, no Cloud Functions, no Node.js.
Firebase project: `malay-arab-house` (Firestore in Singapore, `asia-southeast1`).

## Login: one account per position, one phone per position
| Role | Can do |
|---|---|
| **owner** (you) | Everything, including adding positions |
| **admin** (e.g. رئيس النادي) | Create/assign/delete tasks, approve or reject new phones |
| **member** | See all tasks, update their own tasks |

- **First launch:** when no positions exist yet, the login screen shows "إنشاء حساب المالك".
  You set the owner password and your phone becomes the owner's phone.
- **Adding a position:** الإدارة → "إضافة منصب جديد" (name, English id, role, password).
- **One phone per position:** the first phone to sign in takes the position. Any other phone,
  even with the right password, waits on "بانتظار موافقة المسؤول" until an admin approves it.
  Approving it cuts the old phone off immediately.
- **Handover:** give the new person the password, approve their phone, and they change the
  password from "حسابي".
- **Lost phone (even the owner's):** sign in on the new phone, and any admin approves it.
  → Create at least one admin early, otherwise nobody can approve a new phone for the owner.

How it's enforced: every sign-in has a timestamp (`auth_time`). The position stores the timestamp of
the one approved sign-in, and the rules in `firestore.rules` compare them on every read and write.

## Pages
- **مهامي (My Tasks):** my position's tasks, urgent first; tabs for current and done.
- **كل المهام (All Tasks):** every task with status filters and who it belongs to.
- **الإشعارات:** the 🔔 bell. New items also pop up while the app is open.
- **الإدارة:** phone requests (with a badge), positions, add a position.

## Limits of the free plan
- No push notifications when the app is closed; people see them in the bell when they open the app.
- No photo uploads (Firebase Storage needs the paid plan).
- Forgotten passwords can't be reset by an admin. Keep a safe copy of each position's password.

## Files
- `firestore.rules`: paste into Firebase console → Firestore → Rules → Publish.
- `firestore.indexes.json`: the 2 composite indexes (also created from the console).
- `club_app/`: the Flutter app. `lib/firebase_options.dart` holds the project config.
