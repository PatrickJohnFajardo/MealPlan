# Chomp Chef (MealPlan)

**Flutter (Android & Web)** meal planning, menu management, and kitchen workflow app for Chefs, synced in real time via Firebase with **Chomp User**.

## Features

- **Google Auth Login**: Passwordless **Continue with Google** sign-in featuring the animated `LoginFlameHero` (upright mascot, radial glow, floating outline food icons, and twinkling diamond stars).
- **Clock-In for Today**: Post-login shift check-in (**Full Day** / **Half Day** / **No, but Continue**) with animated embers, automatic Calendar shift sync, and Time-In logging.
- **Home (`Lunch` / `Dinner`)**:
  - Curved deep-navy header with animated `FlameMascot`, live date pill, notification bell with unread indicator, and profile avatar.
  - Meal Tier cards (**Fast Food**, **Standard**, **Premium**) showing locked-in dishes or tap-to-plan.
  - Active **Kitchen Request Status** card and interactive **Choose Meal Slot** (`Lunch` / `Dinner`) selector with smooth vertical roller headline animation.
- **Meal Planner (`VotingScreen`)**:
  - Slot-machine reel reroll for **Main Course** and **Side Dish** with 8-day dish family lockout and saucy-main optional side dish handling.
  - Independent **Reroll** and **Lock In** / **Unlock** controls, live cross-device lock sync, and a **Meal plan locked in** celebration view.
- **Menu Catalog**:
  - Searchable master dish catalog with Google Sheets auto-sync, course (`All Courses`, `Mains`, `Sides`) & tier filters, active-only filter, and automatic dish-specific **Lucide** icons.
  - White & deep-navy **Add / Edit Dish** bottom sheet (`Dish Name`, `Dish Family`, `Course Category`, `Saucy dish`, `Available Tiers`, `Protein`, `Cooking Style`).
- **Calendar**: Month view with tap-to-cycle **Full Time** / **Half Day** shift dots and legend.
- **Meal History**: Past locked-in meals filtered by tier, with one-tap delete to release dishes back into the reroll pool.
- **Notifications**: 24-hour locked-meal notification feed with animated flame/ember empty state and push notification toggle.
- **Profile & Admin**: Chef profile card, **Daily Time In**, **Push Notifications** toggle, Admin **Manage Chefs**, and clean **Log out**.
- **OTA Android Updates**: Built-in APK update checker via Firestore (`app_config/android_update`).

## Shared Firebase Sync

| Collection | Purpose |
| --- | --- |
| `chefs` | Chef accounts, profiles, admin flags, and active status |
| `dishes` | Master menu catalog (tiers, families, active & saucy flags) |
| `meal_plans` | Daily locked-in meal plans per tier (`{date}_{tier}`) |
| `winning_meals` | Locked-in meal history and 8-day dish family lockout |
| `voting_sessions/{date}` & `votes/{userId}` | Dinner voting shortlists and household member votes |
| `app_config` | `timesheet_config` (attendance webhook) and `android_update` (OTA APK) |

## Getting Started

```powershell
cd MealPlan
flutter pub get
```

### Run Locally (Web)
```powershell
flutter run -d web-server --web-port 8080 --web-hostname localhost
```
Open `http://localhost:8080` in your browser.

### Run on Android
```powershell
flutter run
```

### Build Release APK
```powershell
flutter build apk --release
```
Output: `build/app/outputs/flutter-apk/app-release.apk`

### Run Analyzer & Tests
```powershell
flutter analyze
flutter test
```
