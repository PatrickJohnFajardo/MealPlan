# CHOMP Shared Firestore Contract (`mealplan-46f15`)

This document is the **single source of truth** between:
- **CHOMP Chef / Household App (`MealPlan`)** — Kitchen Staff only (`admin`, `chef`, `helper`)
- **CHOMP User App (Teammate's repo)** — Voters only (`voter`)
- **CHOMP Kitchen Merchant App (`Chomp-kitchen`)** — Optional Pantry / Smart Cook / Market Console (`admin`, `chef`, `helper`)

All apps connect to the same Firebase project: **`mealplan-46f15`**.

---

## 1. Accounts — `chefs/{accountId}`

Both Staff and Voter accounts live in the `chefs` collection so the backend can compute voter majority thresholds and enforce role separation.

| Field | Type | Required | Notes |
| --- | --- | --- | --- |
| `id` | `string` | Yes | Firebase Auth `uid` (Google) or generated doc ID (Phone+PIN) |
| `name` | `string` | Yes | Display name (e.g. `"Alex Santos"`) |
| `phone` | `string` | Optional | Normalized 10-digit PH mobile (no `+63` or leading `0`, e.g. `"9150411673"`) |
| `pin` | `string` | Optional | 4-digit PIN for Phone+PIN login (empty `""` for Google-only accounts) |
| `role` | `string` | Yes | **`"voter"`** for User App accounts; `"admin"` \| `"chef"` \| `"helper"` for Kitchen Staff |
| `isAdmin` | `bool` | Yes | `false` for all User App accounts |
| `isActive` | `bool` | Yes | `true` by default; if `false`, block login |
| `householdId` | `string` | Yes | Default: `"dish_family"` |
| `householdName` | `string` | Optional | Default: `"Dish Family"` |
| `firebaseUid` | `string` | Optional | Linked Firebase Auth UID |
| `pushNotificationsEnabled` | `bool` | Optional | Default: `true` |

### Role Enforcement Rules
- **CHOMP User App:**
  - Self sign-up **must** create `role: "voter"`, `isAdmin: false`, `isActive: true`, `householdId: "dish_family"`.
  - On Google or Phone+PIN login, **block** any existing account where `role in ["admin", "chef", "helper"]` or `isAdmin == true` (and **never** overwrite a staff account's `role` to `"voter"`).
- **CHOMP Chef App (`MealPlan`):**
  - Strictly allows `role in ["admin", "chef", "helper"]` and blocks `role == "voter"`.

---

## 2. Master Menu — `dishes/{dishId}`

Read-only for the User App; managed by Chefs in `MealPlan` / `Chomp-kitchen`.

| Field | Type | Notes |
| --- | --- | --- |
| `id` | `string` | Firestore doc ID |
| `name` | `string` | Dish name (e.g. `"Pork Sinigang"`) |
| `family` | `string` | Lockout family (e.g. `"Sinigang"`, `"Adobo"`) |
| `category` | `string` | `"Main"` \| `"Side"` |
| `tiers` | `string[]` | Subset of `["fastFood", "standard", "premium"]` |
| `isActive` | `bool` | Only show `isActive == true` dishes to voters |
| `isSaucy` | `bool` | Used by Chef Spinner for optional side dish rule |
| `requiredIngredients` | `string[]` | Optional ingredient names linked to `pantry_items` for auto-disable |

---

## 3. Public Polls — `voting_sessions/{sessionId}`

### Canonical Document ID
```text
{yyyy-MM-dd}_{mealSlot}_{tier}
```
Examples:
- `2026-12-18_lunch_standard`
- `2026-12-18_dinner_premium`
- `2026-12-18_lunch_fastFood`

Valid `mealSlot` values: `"lunch"`, `"dinner"`  
Valid `tier` values: `"fastFood"`, `"standard"`, `"premium"`

### Session Document Fields
| Field | Type | Notes |
| --- | --- | --- |
| `date` | `string` | `yyyy-MM-dd` |
| `mealSlot` | `string` | `"lunch"` \| `"dinner"` |
| `tier` | `string` | `"fastFood"` \| `"standard"` \| `"premium"` |
| `householdId` | `string` | `"dish_family"` |
| `isPublicPoll` | `bool` | Always `true` for user-requested polls |
| `status` | `string` | `"open"` \| `"locked"` \| `"closed"` |
| `eligibleVoterCount` | `int` | Count of active `role == "voter"` accounts in `householdId` |
| `majorityThreshold` | `int` | `floor(eligibleVoterCount / 2) + 1` (minimum `1`) |
| `votingClosesAt` | `Timestamp` | Default cutoffs: Lunch `10:30 AM`, Dinner `4:00 PM` (if opened after cutoff, `now + 2 hours`) |
| `winningOptionId` | `string?` | Set when locked |
| `winningDishName` | `string?` | Set when locked |
| `winningDishType` | `string?` | `"poll"` |
| `lockSource` | `string?` | `"majority_auto_lock"` \| `"cutoff_auto_lock"` \| `"chef_manual"` |
| `needsTieBreak` | `bool` | `true` if cutoff passed with a tie for #1 |
| `createdBy` | `string` | Name of user/chef who opened the poll |
| `createdAt` | `Timestamp` | Creation time |
| `closedAt` | `Timestamp?` | Lock/close time |

### Subcollection A — Poll Options: `voting_sessions/{sessionId}/options/{optionId}`
| Field | Type | Notes |
| --- | --- | --- |
| `dishName` | `string` | Trimmed dish name (menu pick or free-text craving) |
| `normalizedName` | `string` | Lowercase, collapsed whitespace — used to prevent duplicates |
| `dishId` | `string?` | Linked `dishes/{id}` if picked from Chef's menu; `null` for custom craving |
| `requestedById` | `string` | Account `id` of requester |
| `requestedByName` | `string` | Display name of requester |
| `notes` | `string` | Optional note (e.g. `"extra sabaw, less spicy"`) |
| `voteCount` | `int` | Live vote count (updated atomically in a transaction) |
| `isChefPick` | `bool` | `true` when seeded by a Chef |
| `isRemovedByChef` | `bool` | `true` if Chef moderated/removed it (hide or dim in UI) |
| `removedReason` | `string?` | Reason shown to voters (e.g. `"Ingredients unavailable"`) |
| `createdAt` | `Timestamp` | Creation timestamp |

### Subcollection B — User Votes: `voting_sessions/{sessionId}/votes/{userId}`
Using `{userId}` as the document ID guarantees **strictly 1 active vote per user per poll**.

| Field | Type | Notes |
| --- | --- | --- |
| `userId` | `string` | Must equal `{userId}` doc ID |
| `userName` | `string` | Voter display name |
| `optionId` | `string` | Currently voted `options/{optionId}` |
| `selectedDishId` | `string` | `option.dishId ?? optionId` |
| `selectedDishName` | `string` | Dish name |
| `selectedDishType` | `string` | `"poll"` |
| `votedAt` | `Timestamp` | Vote timestamp |

### Voting & Auto-Lock Transaction Rules
1. **Submit Food Request:**
   - Normalize `dishName`. If an active option with the same `normalizedName` already exists, switch/cast the user's vote to that option instead of creating a duplicate.
   - Limit each voter to **2 active requests** per `{sessionId}`.
2. **Cast / Switch Vote (Transactional):**
   - If `votes/{userId}` already points to a different `optionId`, decrement the previous option's `voteCount` by `1` (floor `0`) and increment the new option's `voteCount` by `1`.
   - If `newVoteCount >= session.majorityThreshold`, atomically:
     - Set `voting_sessions/{sessionId}.status = "locked"`, `winningOptionId`, `winningDishName`, `lockSource = "majority_auto_lock"`, `closedAt = now`.
     - Write `winning_meals/{sessionId}` with `kitchenStatus = "pending"`.
     - Write a document to `notifications`.
3. **Withdraw Own Request:**
   - Allowed only while `session.status == "open"`, `option.requestedById == userId`, and `option.voteCount <= 1`. Delete `votes/{userId}` (if pointing to that option) and delete `options/{optionId}` in one transaction.

---

## 4. Locked Winning Meals & Kitchen Status — `winning_meals/{docId}`

### Canonical Document ID
```text
{yyyy-MM-dd}_{mealSlot}_{tier}
```
(Exact same ID format as `voting_sessions/{sessionId}`.)

| Field | Type | Notes |
| --- | --- | --- |
| `date` | `string` | `yyyy-MM-dd` |
| `mealSlot` | `string` | `"lunch"` \| `"dinner"` |
| `tier` | `string` | `"fastFood"` \| `"standard"` \| `"premium"` |
| `householdId` | `string` | `"dish_family"` |
| `mainDish` | `string` | Winning main dish name |
| `sideDish` | `string` | Side dish name (or `""`) |
| `mainFamily` | `string` | Dish family (for 8-day lockout tracking) |
| `sideFamily` | `string` | Side family (or `""`) |
| `chefName` | `string` | Chef or requester name |
| `kitchenStatus` | `string` | **`"pending"` → `"cooking"` → `"ready"` → `"served"`** |
| `lockSource` | `string` | `"chef_manual"` \| `"majority_auto_lock"` \| `"cutoff_auto_lock"` |
| `lockedAt` | `Timestamp` | Lock timestamp |

### 8-Day Recent Dish Warning (Non-Blocking)
- Query `winning_meals` where `date > (today - 8 days)`.
- Collect `mainDish`, `sideDish`, `mainFamily`, `sideFamily`.
- In the User App / Chef Poll UI, show a `"Won in last 8 days"` / `"Recent"` warning badge on matching dishes (warning only — not strictly blocked).

---

## 5. Kitchen Pantry Inventory *(Optional Sync)* — `pantry_items/{itemId}`

Read-only for the User App; updated by Kitchen Staff in `Chomp-kitchen`.

| Field | Type | Notes |
| --- | --- | --- |
| `name` | `string` | Ingredient name (e.g. `"Pork Belly"`) |
| `normalizedName` | `string` | Lowercase/trimmed |
| `category` | `string` | `"vegetables"` \| `"fruits"` \| `"meat_seafood"` \| `"dairy_eggs"` \| `"condiments_dry"` \| `"frozen_ready"` \| `"other"` |
| `status` | `string` | `"in_stock"` \| `"low_stock"` \| `"out_of_stock"` |
| `quantity` | `number?` | Optional stock count |
| `unit` | `string` | Optional unit (`"kg"`, `"pcs"`, `"bunch"`) |
| `expiresAt` | `Timestamp?` | Optional expiry date |
| `householdId` | `string` | `"dish_family"` |

---

## 6. Live Notifications — `notifications/{notificationId}`

Stream where `createdAt >= (now - 24 hours)` ordered by `createdAt desc`, filtered client-side by `householdId == "dish_family"`.

| Field | Type | Notes |
| --- | --- | --- |
| `type` | `string` | `"meal_locked"` \| `"poll_locked"` \| `"poll_option_removed"` \| `"vote_opened"` |
| `title` | `string` | Notification headline |
| `body` | `string` | Notification summary |
| `householdId` | `string` | `"dish_family"` |
| `mainDish` | `string` | Dish name |
| `sideDish` | `string` | Side dish name or `""` |
| `chefName` | `string` | Actor name |
| `readBy` | `string[]` | Array of account IDs that marked it read (`FieldValue.arrayUnion([userId])`) |
| `createdAt` | `Timestamp` | Server timestamp |
