# iOS widget setup (about 10 minutes, one time)

Android's widget works as soon as you build. On iOS, Apple requires the widget
to be its own *extension target*, and targets can only be created in Xcode. The
widget code is ready in `ios/widget_template/`. These steps plug it in.

You need a Mac with Xcode 16 or newer and a **paid** Apple Developer Program
membership: App Groups, which the widget uses to read the app's data, aren't
available to free Apple accounts. With a free Apple ID you can still run the
app itself on your own iPhone from Xcode (without the widget); Apple makes such
installs stop working after 7 days until you reinstall them.

## 1. Pick your IDs

The project uses placeholder IDs. Replace them everywhere before you start:

| Placeholder | Example replacement | Where |
|---|---|---|
| `com.techknights.tankful` | `com.yourname.tankful` | Xcode bundle IDs, `android/app/build.gradle.kts` (`applicationId`) |
| `group.com.techknights.tankful` | `group.com.yourname.tankful` | `lib/services/widget_sync.dart`, `ios/widget_template/MileageWidget.swift`, `ios/widget_template/MileageWidget.entitlements` |

## 2. Create the widget target

1. `open ios/Runner.xcworkspace`
2. **File → New → Target… → Widget Extension**.
3. Product name: **`MileageWidget`** (exactly; the Flutter code refers to it by this name).
   Untick *Include Live Activity*, *Include Control* and *Include Configuration App Intent*.
4. When Xcode asks to activate the new scheme, choose **Don't Activate** (keep `Runner`).

## 3. Swap in Tankful's widget code

Xcode generated sample files in `ios/MileageWidget/`. Replace them:

```sh
cd ios
cp widget_template/MileageWidget.swift MileageWidget/MileageWidget.swift
cp widget_template/MileageWidget.entitlements MileageWidget/
rm -f MileageWidget/MileageWidgetBundle.swift   # our file already has the @main bundle
```

## 4. Turn on App Groups (both targets)

The app and the widget share data through an App Group.

1. Select the **Runner** target → *Signing & Capabilities* → **+ Capability → App Groups** →
   add your group ID (for example `group.com.yourname.tankful`).
2. Select the **MileageWidget** target and do the same, ticking the **same** group.
   If Xcode created its own `.entitlements` file, keep it; it should list the group.
3. Make sure both targets use the same *Team*.

## 5. Target settings

* **MileageWidget** target → *General* → *Minimum Deployments*: **iOS 17.0**.
* **Runner** target → *Build Phases*: drag **Embed Foundation Extensions** so it sits
  **above** *Thin Binary*. Without this, Flutter projects fail with
  "Cycle inside Runner; building could produce unreliable results".

## 6. Run it

```sh
flutter run
```

Log a couple of fill-ups, go to the Home Screen, long-press → **Edit → Add Widget →
Tankful**. Small and medium sizes go on the Home Screen. Circular, rectangular and
inline sizes go on the Lock Screen. Tapping any of them opens the refuel form.

## Already done for you

* `tankful://` URL scheme registered in `Runner/Info.plist`.
* `FlutterDeepLinkingEnabled = false` in `Runner/Info.plist`, so widget taps are
  handled once, by the `home_widget` plugin, instead of twice.
* Widget background uses `containerBackground`, so iOS 26's tinted and clear
  (Liquid Glass) Home Screen styles render correctly. Key elements are marked
  `widgetAccentable()` for tinted mode.

## Troubleshooting

* **Widget shows "--" forever:** the App Group IDs don't match. Check all three
  places in step 1 and both targets in step 4.
* **Tapping the widget opens the app but not the form:** confirm the URL in
  `MileageWidget.swift` still contains `?homeWidget`. The plugin ignores taps
  without it.
