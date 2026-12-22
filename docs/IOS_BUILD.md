# Building Tankful for iPhone (handoff guide)

For whoever compiles the iOS app. Everything Android-side is done and tested.
The iOS side is written but has **never been compiled** (it was built on Linux),
so expect possible small fixes in Xcode. Please report them back.

## You need

* A Mac with **Xcode 16+**, and an iPhone with a cable (or TestFlight, below).
* **Flutter 3.50.x** (`flutter --version`). The project uses the new
  `material_ui` package layout, so older Flutter won't build it.
* An **Apple Developer Program** membership (paid) for the full app. App Groups,
  which the home-screen widget needs, aren't available to free Apple IDs. With a
  free Apple ID the app runs without the widget, and Apple makes it stop
  working after 7 days until reinstalled.

## 1. Get it running

```sh
unzip tankful-source.zip && cd tankful
flutter pub get
open ios/Runner.xcworkspace
```

In Xcode, select the **Runner** target → *Signing & Capabilities*:
* **Team:** your team.
* **Bundle Identifier:** keep `com.techknights.tankful` if you can (see
  "Changing IDs" below).

Then, with the iPhone plugged in (Developer Mode on):

```sh
flutter run --release --dart-define-from-file=google_config.json
```

Flutter fetches iOS dependencies with Swift Package Manager by default. If it
asks for CocoaPods, run `brew install cocoapods` and retry.

**Always build with `--dart-define-from-file=google_config.json`.** That file
holds the Google client IDs for Drive backup. Without it the app works, but
Settings says backup isn't set up.

## 2. Add the home-screen widget

Follow [`ios/WIDGET_SETUP.md`](../ios/WIDGET_SETUP.md). In short:
* add a Widget Extension target named **MileageWidget**
* copy in `ios/widget_template/MileageWidget.swift`
* turn on App Groups `group.com.techknights.tankful` on **both** targets
* move "Embed Foundation Extensions" above "Thin Binary"

## 3. Check these work

1. The app opens. In a debug build, **Explore with demo data** fills the dashboard. Release builds hide that button.
2. **Settings → Backup & sync → Sign in with Google** shows Google's sign-in,
   then "Backed up just now". The owner's Google project is in *Testing*, so
   only accounts listed as test users can sign in. Use the owner's account, or
   ask them to add yours.
3. Add the **Tankful** widget (small or medium) to the Home Screen. It shows the
   latest mileage, and tapping it opens the "Log a fill-up" form.
4. **Settings → Data → Export a backup file** opens the share sheet.

## 4. Getting it onto the owner's iPhone

* **Cable:** `flutter run --release` (step 1) on their phone, signed with your
  team or theirs.
* **TestFlight** (better if the owner isn't near you):
  1. In Xcode: Product → Archive, then Distribute App → App Store Connect.
  2. Add the owner as a tester in App Store Connect.
  3. They install from Apple's TestFlight app. Builds last 90 days.

## Changing IDs

Already set up for **`com.techknights.tankful`**:
* the Google **iOS client ID** in `google_config.json`
* its URL scheme in `ios/Runner/Info.plist` (`com.googleusercontent.apps.267139862635-…` from tankful-app-pal)

If you must use another bundle ID (for example, `com.example.*` is refused for
TestFlight):
1. In the owner's Google Cloud project (Google Auth Platform → Clients), create
   a new **iOS** client for the new bundle ID.
2. Put its client ID in `google_config.json` (`TANKFUL_GOOGLE_IOS_CLIENT_ID`).
3. Replace the `com.googleusercontent.apps…` URL scheme in `Info.plist` with
   the new client's "iOS URL scheme".
4. Change the App Group to `group.<new bundle id>` in Xcode,
   `lib/services/widget_sync.dart` (`appGroupId`) and `MileageWidget.swift`
   (`appGroupId`).

## Where things are

* Flutter app: `lib/` (unit-tested: `flutter test`, 86 tests)
* iOS widget source: `ios/widget_template/MileageWidget.swift`
* Google Drive backup: `lib/sync/`, setup in `docs/GOOGLE_DRIVE_SETUP.md`
* Native iOS config already done:
  * `tankful://` URL scheme
  * `FlutterDeepLinkingEnabled = false`, so widget taps are handled once
  * the Google sign-in URL scheme
