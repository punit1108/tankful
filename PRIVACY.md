# Tankful Privacy Policy

**Effective date:** December 16, 2026

Tankful is a fuel-mileage tracker for Android and iOS, made by an independent
developer ([punit1108](https://github.com/punit1108) on GitHub). This policy
explains what the app stores, where, and how you stay in control. In short:
**your fill-up log stays on your phone, and, only if you turn on backup, in your
own Google Drive. The developer never receives your fuel log.**

## What Tankful stores

What you enter:

* **Fill-ups:** date and time, odometer reading, amount of fuel, whether the
  tank was filled to the brim, an optional price, an optional note, and which
  vehicle it belongs to.
* **Vehicles:** the name and type you give each one (car, bike, scooter, truck).
* **Settings:** your units, currency symbol, theme and selected vehicle.

If you turn on Google Drive backup, also:

* **The email address of the Google account you connect.** It is shown in
  Settings and kept on your phone so the app can reconnect to the same account.

Tankful does **not** collect your location, contacts, photos, or the contents of
your fill-up log for analytics. Optional services (below) may use standard
mobile advertising / crash identifiers when those features are on.

## Where your data is kept

* **On your device.** Everything is saved in the app's private storage on your
  phone. A small summary (latest mileage, trend, vehicle name, last fill-up
  date) is also saved where the home-screen widget can read it.
* **In your Google Drive, only if you turn on backup.** Tankful keeps a copy of
  your log in a hidden "app data" folder in *your* Google Drive: the current
  backup plus up to 7 dated copies used as restore points. This folder can only
  be read by Tankful, and only from your Google account. The files travel
  directly between your phone and Google over an encrypted connection; they
  never pass through any server run by the developer.
* **Where you choose to send it.** *Export* creates a backup file or spreadsheet
  and hands it to your phone's share menu. Where it goes from there (email,
  Files, Drive…) is up to you.

The developer does not operate a Tankful backend that stores your fuel log.

## Firebase Authentication, Analytics, Crashlytics, and AdMob

Tankful uses Google Firebase (project `tankful-app-pal`) and Google AdMob:

* **Firebase Authentication (Google sign-in)** — when you connect Drive backup,
  Google verifies your account. Firebase stores that you signed in; your fuel
  log still does not leave your phone / Drive appdata folder.
* **Firebase Analytics** — high-level product events only (for example: a
  rewarded ad was earned or dismissed, the unlock gate was shown, backup
  sign-in succeeded or was canceled). Events include platform / outcome style
  fields only. They **never** include odometer readings, fuel volumes, notes,
  prices, or your email.
* **Firebase Crashlytics** — crash and error reports in release builds so bugs
  can be fixed. No fill-up fields are attached as custom keys.
* **Google AdMob** — rewarded video unlocks and banner ads on Dashboard and
  History when ads are enabled. AdMob may use advertising identifiers as
  described in Google’s ads policies. You can limit ad personalization in your
  device settings.

These services are provided by Google. See the
[Google Privacy Policy](https://policies.google.com/privacy) and
[Google Ads policies](https://policies.google.com/technologies/ads).

## Google user data

When you turn on Google Drive backup, Tankful asks Google for one permission:
`https://www.googleapis.com/auth/drive.appdata` ("See, create, and delete its
own configuration data in your Google Drive"). With it, Tankful can only reach
its own hidden folder. It **cannot** see, open or change any of your other Drive
files. Tankful uses this access solely to save, read and restore your Tankful
backup, a feature you turn on yourself.

Data obtained through Google APIs is:

* used only to provide the backup and restore features you see in the app;
* never sold, never shared with or transferred to anyone else, and never used
  for advertising;
* never read by people;
* never used to develop, improve or train artificial-intelligence or
  machine-learning models.

Tankful's use and transfer of information received from Google APIs adheres to
the [Google API Services User Data Policy](https://developers.google.com/terms/api-services-user-data-policy),
including the Limited Use requirements.

Google's handling of your account and Drive is covered by the
[Google Privacy Policy](https://policies.google.com/privacy).

## Your choices and how to delete data

* **Edit or delete entries** at any time in the app. **Settings → Data → Clear
  all fill-ups** removes your whole log; deleting a vehicle removes its log.
* **Turn off backup:** **Settings → Backup & sync → Turn off**. Tankful stops
  syncing and gives up its access to your Drive. The backup already in Drive
  stays, so you can restore it later.
* **Delete the Drive backup:** in Google Drive on the web, open **Settings →
  Manage apps → Tankful → Options → Delete hidden app data**.
* **Remove Tankful's access** to your Google account at any time:
  <https://myaccount.google.com/permissions>.
* **Uninstalling** the app deletes everything stored on the phone. A Drive
  backup, if you made one, stays in your Drive until you delete it as above.
  Your phone's own system backup may also keep a copy of app data, as managed
  by Android or iOS.

## Children

Tankful is not directed at children under 13 and does not knowingly collect
information from them.

## Security

On the phone, your data is protected by your device's own app sandboxing and
lock screen. Backups are transferred to and stored by Google over encrypted
connections. No method of storage or transmission is perfectly secure, but
Tankful deliberately keeps your data in as few places as possible.

## Changes to this policy

If this policy changes, the new version will be published here with a new
effective date. The full history of changes is visible in this repository.

## Contact

Questions about this policy or your data:
[open an issue](https://github.com/punit1108/tankful/issues) on the Tankful
repository, or use the support email shown on Google's sign-in screen for
Tankful.
