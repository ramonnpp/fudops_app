# PRD: FudOps Core (Sprint 1 — Foundation, Hybrid Auth, & Shift Management)

## 1. Product Overview & Context

- **Product Name:** FudOps (`fudops_app`)
- **System Type:** Single-Codebase, Multi-Role F&B Restaurant Management System (POS + Kitchen Display System).
- **Sprint 1 Goal:** Establish the Flutter project architecture, connect to Supabase backend, implement the 2-layer Hybrid Authentication (Outlet Device Activation + Staff 6-Digit PIN Login), execute Role-Based Routing, and enforce Cashier Shift Opening (`Buka Kasir`) before POS operations begin.
- **Target Platforms:** Android Tablet (Primary Landscape UI) & Mobile (Responsive).
- **Aesthetic & Branding:** Tech-Modern, Clean, High-Contrast Enterprise UI.
  - **Primary Color:** `#034694` (Deep Tech Blue)
  - **Accent Color:** `#FF8000` (Vibrant Culinary Orange)
  - **Background / Surface:** `#F8FAFC` (Light Slate) / `#FFFFFF` (Pure White cards)
  - **Typography:** `Plus Jakarta Sans` or `Inter` via `google_fonts`
  - **Logo Asset:** `assets/images/logo_fudops.png`

---

## 2. Tech Stack & Packages

- **Frontend:** Flutter (Dart SDK >= 3.x)
- **Backend / Database:** Supabase (PostgreSQL + Supabase Auth + Realtime)
- **Required Dependencies (`pubspec.yaml`):**
  - `supabase_flutter: ^2.8.0`
  - `flutter_dotenv: ^5.2.1`
  - `google_fonts: ^6.2.1`
  - `intl: ^0.20.2`
  - _(State Management: Use clean `ChangeNotifier` / `Provider` or `Riverpod` — keep it consistent across all files)._

---

## 3. Database Schema (Supabase / PostgreSQL)

_Note for AI: Assume the following tables already exist in Supabase `public` schema. Map Dart models strictly to these exact column names and types._

### Table: `staff_profiles`

| Column       | Type           | Constraints / Notes                                    |
| :----------- | :------------- | :----------------------------------------------------- |
| `id`         | `UUID`         | Primary Key                                            |
| `name`       | `VARCHAR(100)` | Not Null (e.g., "Sari (Kasir)")                        |
| `pin_code`   | `VARCHAR(6)`   | Not Null, 6-digit string (e.g., "123456")              |
| `role`       | `VARCHAR(20)`  | Enum: `'admin'`, `'manager'`, `'cashier'`, `'kitchen'` |
| `is_active`  | `BOOLEAN`      | Default `true`                                         |
| `created_at` | `TIMESTAMPTZ`  | Default `now()`                                        |

### Table: `cashier_shifts`

| Column                | Type            | Constraints / Notes                          |
| :-------------------- | :-------------- | :------------------------------------------- |
| `id`                  | `SERIAL (INT)`  | Primary Key                                  |
| `cashier_id`          | `UUID`          | Foreign Key -> `staff_profiles(id)`          |
| `opened_at`           | `TIMESTAMPTZ`   | Default `now()`                              |
| `closed_at`           | `TIMESTAMPTZ`   | Nullable                                     |
| `opening_cash`        | `NUMERIC(12,2)` | Not Null, Default `0`                        |
| `closing_cash_system` | `NUMERIC(12,2)` | Nullable                                     |
| `closing_cash_actual` | `NUMERIC(12,2)` | Nullable                                     |
| `status`              | `VARCHAR(20)`   | Enum: `'open'`, `'closed'`, Default `'open'` |

---

## 4. Folder Architecture (`lib/`)

Generate code strictly adhering to this feature-first directory structure:

```text
lib/
├── main.dart
├── core/
│   ├── theme/
│   │   └── app_theme.dart
│   └── utils/
│       └── currency_helper.dart
├── models/
│   ├── staff_model.dart
│   └── shift_model.dart
├── services/
│   ├── auth_service.dart
│   └── shift_service.dart
└── features/
    ├── auth/
    │   └── screens/
    │       ├── outlet_login_screen.dart
    │       └── staff_pin_screen.dart
    ├── pos/
    │   ├── screens/
    │   │   └── pos_home_screen.dart
    │   └── widgets/
    │       └── open_shift_dialog.dart
    └── kitchen/
        └── screens/
            └── kitchen_home_screen.dart
```

---

## 5. Functional Requirements & User Stories

### FR-01: App Initialization & Session Gatekeeper (`main.dart`)

- **Requirement:** Load `.env` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`) and initialize `Supabase.initialize(...)` before `runApp`.
- **Routing Logic on Launch:**
  - Check `Supabase.instance.client.auth.currentSession`.
  - If `session == null` -> Navigate to `OutletLoginScreen`.
  - If `session != null` -> Navigate to `StaffPinScreen`.

### FR-02: Layer 1 — Outlet Device Activation (`OutletLoginScreen`)

- **Purpose:** One-time authentication per restaurant device using Supabase Auth (Email & Password) so the device maintains an active authenticated session.
- **UI Elements:**
  - Centered modern card (`maxWidth: 420`) with `assets/images/logo_fudops.png`, title _"FudOps Outlet Activation"_, Email field, Password field (with visibility toggle), and primary `#034694` button _"Activate Device"_.
- **Behavior:**
  - Call `Supabase.instance.client.auth.signInWithPassword(email: email, password: password)`.
  - Show loading indicator during request; display clean error `SnackBar` on failure.
  - On success, replace route with `StaffPinScreen`.

### FR-03: Layer 2 — Staff Selection & 6-Digit PIN Login (`StaffPinScreen`)

- **Purpose:** Fast daily shift switching and role-based access without logging out of the outlet device.
- **UI Layout (Responsive Split-Screen on Tablet / Stacked on Mobile):**
  - **Top Bar:** FudOps logo, current date/time, and a subtle _"Deactivate Outlet"_ icon button (calls `auth.signOut()` and returns to `OutletLoginScreen` after confirmation).
  - **Left Panel (Staff Grid):** Fetch active staff from `staff_profiles` (`is_active == true`). Display selectable cards showing Avatar initials, Staff Name, and Role badge (color-coded by role). Highlight the selected staff card with `#034694` border.
  - **Right Panel (Touch Numpad):**
    - Display selected staff name prompt (e.g., _"Enter PIN for Sari (Kasir)"_).
    - 6 circular PIN dot indicators (filled with `#FF8000` as digits are entered).
    - Custom touch-friendly 3x4 Numpad (`1-9`, `Clear`, `0`, `Backspace`) — do NOT rely on the OS soft keyboard.
- **Authentication & Role-Based Routing Logic:**
  - Automatically trigger verification once the 6th digit is entered.
  - Compare entered 6-digit string against the selected `StaffModel.pinCode`.
  - **If Invalid:** Shake animation or red border feedback, show _"Incorrect PIN"_ message, and reset PIN input.
  - **If Valid:** Store active `StaffModel` in session state and route based on `role`:
    - `role == 'kitchen'` -> Navigate to `KitchenHomeScreen` (pass `currentStaff`).
    - `role` in `['cashier', 'manager', 'admin']` -> Navigate to `PosHomeScreen` (pass `currentStaff`).

### FR-04: Cashier Shift Gatekeeper (`PosHomeScreen` & `OpenShiftDialog`)

- **Purpose:** Ensure no POS transactions can occur without an open cash drawer shift.
- **Behavior on `PosHomeScreen` Mount:**
  - Query `cashier_shifts` where `status == 'open'` (ordered by `opened_at` descending, limit 1).
  - **If an open shift exists:** Store active `ShiftModel` in state and display shift info (Cashier opener name, opened time, opening cash) in the POS header.
  - **If NO open shift exists:** Immediately show `OpenShiftDialog` with `barrierDismissible: false`.
- **`OpenShiftDialog` Specifications:**
  - Title: _"Buka Kasir (Open Shift)"_
  - Subtitle: Display current logged-in staff name (`currentStaff.name`).
  - Input: Numeric currency field for **Modal Awal Laci Kasir (`opening_cash`)** formatted in IDR (`Rp`), plus quick-select preset chips (`Rp 0`, `Rp 200.000`, `Rp 500.000`, `Rp 1.000.000`).
  - Action Button (`#FF8000`): _"Mulai Shift Kasir"_ -> Inserts a new row into `cashier_shifts` (`cashier_id: currentStaff.id`, `opening_cash: amount`, `status: 'open'`), returns the created `ShiftModel`, and closes the dialog.
  - Secondary Action: _"Ganti Staf / Kembali"_ -> Pops back to `StaffPinScreen`.

### FR-05: Sprint 1 Placeholder Screens (`PosHomeScreen` & `KitchenHomeScreen`)

- **`PosHomeScreen` (Sprint 1 Scope):**
  - Clean AppBar showing FudOps logo, active staff name & role badge, active shift opening cash badge, and a **"Lock / Ganti Kasir"** button (navigates back to `StaffPinScreen`).
  - Body placeholder showing _"FudOps POS Workspace — Ready for Sprint 2"_ along with active `StaffModel` and `ShiftModel` debug/status summary card.
- **`KitchenHomeScreen` (Sprint 1 Scope):**
  - Dark/high-contrast header showing _"FudOps Kitchen Display System (KDS)"_, active chef name (`currentStaff.name`), and a **"Lock / Ganti Staf"** button (navigates back to `StaffPinScreen`).
  - Body placeholder showing _"Waiting for Kitchen Orders — Ready for Sprint 4"_.

---

## 6. Non-Functional & Code Quality Rules for AI

1. **Null Safety & Error Handling:** Wrap all Supabase network calls (`auth_service.dart`, `shift_service.dart`) in `try-catch` blocks and surface user-friendly error messages via UI feedback.
2. **Currency Formatting:** Implement `CurrencyHelper.formatIDR(num amount)` using `NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0)` in `lib/core/utils/currency_helper.dart`.
3. **Clean Modular Code:** Keep UI widgets decoupled from direct Supabase queries; all database operations must go through `AuthService` and `ShiftService`.
4. **No Placeholder Stubs:** Write complete, compilable, production-ready Dart code for every file listed in Section 4.
