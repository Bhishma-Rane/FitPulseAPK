# Changes — batch 2 (music downloads, guided tour, dashboard trends)

## Add these NEW files to the Xcode target (drag them in, tick the app target)
- `Models/SongCatalogEntry.swift`
- `Models/DashboardTrends.swift`
- `Config/MusicCatalog.swift`
- `Services/DownloadedSongsManager.swift`
- `Services/TutorialManager.swift`
- `Views/Tutorial/TutorialOverlay.swift`
- `Views/Dashboard/TrendsSection.swift`

## REPLACED files (overwrite)
- `App/RootTabView.swift` — tab selection now lives in `TutorialManager`; tour overlay on top
- `Services/MusicPlayerManager.swift` — can now play downloaded MP3s (AVPlayer) as well as Apple Music
- `Views/Music/MusicPlayerView.swift` — numbered "Downloaded Songs" list + "Apple Music & Library" card

## EDITED files
- `Services/HealthKitManager.swift` — see "Apple Health correction" below; adds step/weight history
- `App/WorkoutTrackerApp.swift` — registers `DownloadedSongsManager` + `TutorialManager`, syncs Health auth state at launch
- `Views/Nutrition/NutritionHomeView.swift`, `Views/Workout/DaySelectView.swift` — tour hooks
- `Views/Dashboard/DashboardView.swift` — Highlights section, loads trend data
- `Views/Settings/SettingsView.swift` — "Help > Replay App Tour"

## Outside the Workout Tracker folder
- `../Music/songs.json` + `../Music/README.md` — copy the `Music/` folder to the **repo root**
  (next to `Workout Tracker/`) and commit it. **Add your own royalty-free `workout-beats.mp3` there**
  (none is included). The repo must be public, or the in-app download gets a 404.

## Xcode settings to add
- **Signing & Capabilities → Background Modes → "Audio, AirPlay, and Picture in Picture"** — so downloaded
  songs keep playing with the screen locked.
- `NSAppleMusicUsageDescription` (Info) — only needed for the "Choose from Library" button; the app now
  checks for it and shows a message instead of crashing if it's missing.

## Features
- **Downloaded Songs**: Music tab shows `1. Workout Beats` etc. Tap the download button once; the file is
  saved in the app's storage and plays offline. The list comes from `Music/songs.json` on GitHub (cached
  for offline), so adding songs doesn't need an app update. Apple Music permission is no longer requested
  on opening the tab — only when tapping "Choose from Library".
- **Guided tour**: starts once for a new account (skipped if cloud restore brings in existing data),
  walks the real tabs with a spotlight, and has one interactive step (tap ⊕, open Add Food, close it).
  Replay from Settings → Help. If a spotlight target can't be located, the card still shows and nothing
  is blocked.
- **Dashboard Highlights**: Workouts, Calories, Protein, plus Steps and Weight when Apple Health is
  connected. 7/30-day switch, change vs. the previous period, a plain-English line, and a chart each.
  Weight honors the kg/lb choice from the body-parameters form.

## Apple Health correction (my mistake in batch 1)
Batch 1 added `verifyPersistedAuthorization()` but never called it, and its logic could have reset the
"connected" flag for anyone who allowed reading but declined writing. It's gone. Replaced by
`syncAuthorizationState()`, which asks HealthKit whether the permission sheet was already answered and
is called at launch. The saved flag is never reset to "not connected" automatically.

## Not verified
None of this has been compiled or run (no Xcode in my environment). Expect to fix a few small compile
errors on first build.

---

# Changes in this batch

## New / rewritten files
- `Services/CloudSyncManager.swift` — auto-syncs everything (workouts, nutrition,
  profile, chat) to Firestore ~2s after any change, via `withObservationTracking`.
  No more manual "Sync Now" needed (button still there as a manual option too).
- `Views/Auth/AuthGateView.swift` — now the single place that pulls cloud data on
  sign-in and starts/stops auto-sync. Also gates on email verification.
- `Views/Auth/VerifyEmailView.swift` — new "verify your email" screen shown after
  signup until the Firebase verification link is clicked.
- `Views/Nutrition/NutritionCSVImportView.swift` — new CSV import flow (Nutrition
  tab > + menu > Import from CSV). Understands the app's own export format and is
  lenient about column order/date format for spreadsheet-built CSVs.
- `Views/Components/MeasurementInputRow.swift` — new `HeightInputRow` (cm/in/ft+in)
  and `WeightInputRow` (kg/lb) with an inline segmented unit switch. Wired into
  `ProfileGoalsView`.

## Fixed
- **Apple Health reconnect bug**: `HealthKitManager.isAuthorized` is now persisted
  (was resetting to `false` every launch, so it always asked to reconnect).
- **Photo-capture crash**: `CustomFoodView`'s "Snap Photo" now checks for
  `NSCameraUsageDescription` before presenting the camera (same crash class as the
  HealthKit one — missing Info.plist key = hard crash). **You still need to add
  `NSCameraUsageDescription` in Xcode > target > Info** for the camera button to
  actually appear/work; until then it just shows "Choose Photo."
- **Macro rounding**: protein/carb/fat goals now round to the nearest gram, not
  nearest 10 (`Models/UserProfile.swift`, Settings steppers).
- **AI meal-photo accuracy**: `MealVisionService` prompt now asks Gemini to
  identify items individually, use concrete visual size references (plate ~27cm,
  fist ~200g cooked rice, etc.), and sum per-item estimates instead of eyeballing
  the whole plate at once.

## Removed
- USDA FoodData Central search (`FoodSearchView`, `FoodDetailSheet`,
  `NutritionAPIService`, and the `apiKey` property on `NutritionStore`) — food is
  now added only via typed entry or Gemini AI quick-fill (photo/description).

## Still to build (not in this batch)
- MP3 "downloaded songs" picker from GitHub for people without Apple Music
- Interactive guided tutorial for new users
- Apple Health-style trends/highlights on the Dashboard

## One thing to do on your end
Add `NSCameraUsageDescription` to the target's Info settings in Xcode
(Target > Info > Custom iOS Target Properties, or `INFOPLIST_KEY_NSCameraUsageDescription`
in Build Settings) — same as the HealthKit keys already documented in SETUP.md.
Without it the in-app camera button stays hidden rather than crashing, but you'll
want it enabled.
