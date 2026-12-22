# Tankful

An accurate, playful fuel-mileage tracker for Android and iOS, built with
Flutter. A home-screen widget shows your latest mileage; tap it and you're
straight in the refuel form.

| Dashboard | Log a fill-up | The payoff | Your garage |
|---|---|---|---|
| ![](docs/screenshots/2-dashboard.png) | ![](docs/screenshots/11-bike-refuel.png) | ![](docs/screenshots/5-result-new-best.png) | ![](docs/screenshots/9-garage.png) |

More in [`docs/screenshots/`](docs/screenshots). The design rationale and
research are in [`docs/DESIGN.md`](docs/DESIGN.md).

## Features

* **Accurate mileage**, full tank to full tank (see below), with partial top-ups
  and "I skipped logging one" handled properly.
* **Multiple vehicles:** cars, bikes, scooters, trucks. Each has its own log,
  numbers and sanity checks. Switch with one tap; manage them in the garage.
* **Configurable units:** km or miles; litres, US gallons or imperial gallons;
  mileage shown as distance-per-volume (km/L, mpg, mpg UK, mi/L…) or
  volume-per-100 (L/100km, gal/100mi). History is stored in exact metric
  values, so switching units never changes a past entry.
* **Home-screen widget** (Android 2×2 and 4×2; iOS small, medium and three Lock
  Screen styles). Shows the selected vehicle's latest mileage on a gauge, how it
  compares to the average, and when you last filled up. Tap it to log fuel.
* **Fast refuel form:** two big fields (odometer, fuel), live mileage preview as
  you type, instant warnings for a reading that goes backwards or a number that's
  implausible *for that vehicle type*.
* **Optional extras:** price (unlocks running cost per km/mi), date and time,
  notes.
* Dashboard with trend bars, personal best, average, distance, fuel and money
  stats; history grouped by month with swipe-to-delete and undo.
* **Backup that survives uninstalls:** optional sync with a private, hidden
  folder in your own Google Drive, with merging across phones and 7 daily
  restore points. Plus **Export** (backup file or CSV spreadsheet) and **Import**,
  which need no account at all. See [Your data](#your-data).
* Night (default), Day and Auto themes. Locale-aware numbers ("12,345.6" or
  "12.345,6"); the first-run units and currency follow the phone's region.

## How mileage is calculated

```
mileage of a tank = distance since the previous FULL fill-up
                    ÷ all fuel added since then (including partial top-ups)
```

* A partial top-up produces no number on its own; its fuel is counted in the
  next full tank.
* If you forget to log a fill-up, tick **"I skipped logging a fill-up before
  this"** on the next one. Tankful restarts the measurement there instead of
  dividing a long distance by too little fuel.
* **Average** is total measured distance ÷ total measured fuel, not an average of
  per-tank numbers, so one short hop can't skew it.
* Readings are checked against their neighbours in time, so the odometer can
  never go backwards.

The logic lives in [`lib/logic/mileage.dart`](lib/logic/mileage.dart) and is
covered by [`test/mileage_test.dart`](test/mileage_test.dart).

## Your data

* **On the phone:** everything is saved locally (Android DataStore / iOS
  UserDefaults), so the app works fully offline.
* **Google Drive (optional):** turn on in **Settings → Backup & sync**. Each
  sync downloads the Drive copy, merges it with the phone's log, then uploads.
  Every record carries a "last changed" time and deletions leave a marker, so:
  * a fresh install restores instead of overwriting;
  * two phones on one account converge;
  * an unreadable Drive copy is never overwritten.

  The first sync of each day keeps a dated copy (last 7 kept) as a restore
  point. Tankful asks only for Drive's `drive.appdata` permission, its own
  hidden folder, which Google rates non-sensitive (no audit). It needs a
  one-time Google Cloud setup: [`docs/GOOGLE_DRIVE_SETUP.md`](docs/GOOGLE_DRIVE_SETUP.md).
  **Settings → Backup & sync → Delete account** deletes that sign-in and the
  Drive backup. The log on the phone stays.
* **Export / Import:** a backup file (lossless JSON) or a CSV spreadsheet via
  the share menu; importing merges, so nothing already in the app is lost.

Logic: [`lib/sync/`](lib/sync). Merge rules are in
[`snapshot.dart`](lib/sync/snapshot.dart) and tested in
[`test/sync_test.dart`](test/sync_test.dart) and
[`test/backup_test.dart`](test/backup_test.dart).

## Run it

```sh
flutter pub get
flutter run                 # Android or iOS device/emulator
flutter test                # 86 tests: maths, units, vehicles, sync, backup, UI flows
```

Requires Flutter 3.50+ (Material comes from the `material_ui` package).

**Android widget:** works out of the box. Long-press the home screen, open
Widgets, then pick **Tankful mileage**.

**iOS:** needs a Mac with Xcode; the widget needs a one-time setup there
(Apple only allows creating widget targets in Xcode). Whoever compiles it
should start with [`docs/IOS_BUILD.md`](docs/IOS_BUILD.md).

**Web preview:** `flutter build web` then serve `build/web`. Handy URL options:
`?demo=1`, `&tab=history|settings`, `&theme=light`, `&vehicle=demo-bike`,
`#/refuel`.

**With Google Drive backup:** add your client IDs to `google_config.json` (from
`google_config.example.json`) and build with
`--dart-define-from-file=google_config.json`. Without them, everything else
works and Settings explains that backup isn't set up.

**Signing:** builds are signed with `android/app/signing/tankful-dev.keystore`,
the same key as the first APKs. New builds install as updates and your data
stays. The key is deliberately **not in git** (signing keys shouldn't be
shared); keep your copy safe and put it back in `android/app/signing/` before
building. Without it, builds still work but are signed with that machine's
debug key, so they can't update an existing install. For the Play Store, create an upload key and point
`android/key.properties` at it (see `android/app/build.gradle.kts`).

### Before publishing

* Replace `com.techknights.tankful` (Android `applicationId`, iOS bundle IDs) and
  `group.com.techknights.tankful` (see `ios/WIDGET_SETUP.md`). Export a backup
  first: a new app ID is a new app, so import the backup into it.
* Create a Play upload key (`android/key.properties`); register its SHA-1 as
  another Android OAuth client.
* Publish the Google consent screen (`docs/GOOGLE_DRIVE_SETUP.md`, step 6) and
  add a privacy policy.
* Add an app icon.

## Project map

```
lib/
  models/      units, fill-ups, vehicles, settings (pure Dart)
  logic/       mileage engine, formatting/parsing, insights copy
  services/    storage (SharedPreferences JSON), home-widget sync
  sync/        snapshots + merge, Google Drive backup, export/import
  state/       AppState (ChangeNotifier) + AppScope
  ui/          theme ("Night Drive"), screens, widgets (gauge, rolling digits…)
android/app/src/main/
  kotlin/…/MileageWidgetProvider.kt     Android widget
  res/layout/mileage_widget_*.xml       2x2 and 4x2 layouts
ios/
  widget_template/MileageWidget.swift   iOS widget (WidgetKit + SwiftUI)
  WIDGET_SETUP.md
```

### How the widget stays in sync

The app writes a small, pre-formatted snapshot (`lib/services/widget_sync.dart`)
via the `home_widget` plugin whenever data, units or the selected vehicle
change. The native widgets only lay it out, so unit conversion lives in one
place. Taps open `tankful://refuel?homeWidget`. Flutter's built-in deep linking
is switched off on both platforms so the tap is handled once, by the plugin.

## Status

* ✅ `flutter analyze`: no issues. `flutter test`: 86/86 passing (backup logic
  against a simulated Drive; the Drive client against mocked Google endpoints).
* ✅ Android debug APK builds, including the Kotlin widget and its layouts.
* ✅ UI checked in a real browser (screenshots above).
* ⚠️ Not yet run on a physical phone or emulator, so the native widgets haven't
  been seen on a real home screen.
* ✅ Google client IDs configured (`google_config.json`) and confirmed to exist
  at Google; builds use `--dart-define-from-file=google_config.json`.
* ⚠️ Real Google sign-in and Drive upload not yet tried on a phone.
* ⚠️ The iOS app and Swift widget have not been compiled (no Mac in the build
  environment). The code follows current WidgetKit APIs; expect at most minor
  fixes in Xcode.

## Ideas for later

* Per-widget vehicle choice (today the widget follows the vehicle selected in
  the app).
* UK style: buy in litres, see mpg (UK). Today the mileage unit follows the fuel
  unit you enter.
* Service reminders, tyre-pressure nudges after a thirsty tank.

[Privacy Policy](PRIVACY.md) · [Terms of Use](TERMS.md)

Fonts: Space Grotesk and Inter, SIL Open Font License (`assets/fonts/`).
