# Tankful Privacy Policy

**Effective date:** December 22, 2026

This privacy policy applies to the Tankful app for Android and iOS
("Tankful"). Tankful is published by the Google Play developer **DroidGPT**.
The app is maintained by an independent developer
([punit1108](https://github.com/punit1108) on GitHub).

Tankful is a fuel-mileage tracker. In short:

**Your fill-up log stays on your phone. If you turn on backup, a copy is also
kept in your own Google Drive. The developer does not receive your fill-up
log.**

Tankful does show ads, and it uses Google services for sign-in, backup,
analytics, crash reports, and ads. Those services can receive device and usage
information, as described below.

## What stays on your phone

What you enter:

* **Fill-ups:** date and time, odometer reading, amount of fuel, whether the
  tank was filled to the brim, an optional price, an optional note, and which
  vehicle it belongs to.
* **Vehicles:** the name and type you give each one (car, bike, scooter, truck).
* **Settings:** your units, currency symbol, theme, and selected vehicle.
* **Ad unlock count:** how many free fill-up logs you have left. This stays on
  the phone.

If you turn on Google Drive backup, Tankful also keeps:

* **The email address of the Google account you connect.** It is shown in
  Settings and kept on your phone so the app can reconnect to the same account.

The home-screen widget can read a small summary saved on the phone: latest
mileage, trend, vehicle name, and last fill-up date.

Tankful does **not** ask for your precise location, contacts, photos,
microphone, camera, or biometric data. It does not read fingerprint or face
data.

## Where your data is kept

* **On your device.** Fill-ups, vehicles, and settings are saved in the app's
  private storage.
* **In your Google Drive, only if you turn on backup.** Tankful keeps a copy of
  your log in a hidden "app data" folder in *your* Google Drive: the current
  backup plus up to 7 dated restore points. Only Tankful can read that folder,
  and only from your Google account. The files travel between your phone and
  Google over an encrypted connection. They do not pass through a server run
  by the developer.
* **Where you choose to send it.** Export creates a backup file or spreadsheet
  and opens your phone's share menu. Where that file goes after that is up to
  you.

The developer does not operate a Tankful server that stores your fuel log.

## Permissions and network access

The Android release build can request these permissions. Tankful uses them
only for the purposes below:

* **Internet and network state** — Google sign-in, Drive backup, Firebase, and
  ads.
* **Advertising ID and Android ad-services permissions** — Google AdMob uses
  these to show and measure ads.
* **Wake lock** — used while ads load.
* **Install referrer** — used by Firebase Analytics.
* **Biometric permissions** — declared by an Android library. Tankful does not
  use fingerprint or face unlock.

On iPhone, Tankful does not ask for App Tracking Transparency permission. You
can limit ad tracking in iOS settings.

## Google services

Tankful uses Google Firebase (project `tankful-app-pal`) and Google AdMob.
Google may process the data below under the
[Google Privacy Policy](https://policies.google.com/privacy) and
[Google Ads policies](https://policies.google.com/technologies/ads).

* **Google Sign-In and Firebase Authentication** — only when you connect Drive
  backup. Google verifies the account you choose. Firebase records that sign-in
  happened. Your fill-up log is not sent to Firebase.
* **Google Drive** — only the hidden Tankful app-data folder described above.
* **Firebase Remote Config** — Tankful downloads ad settings, such as whether
  ads are on and how many free logs are allowed. This does not include your
  fill-up log.
* **Firebase Analytics** — Tankful sends a small set of product events, such
  as whether a rewarded ad was earned or dismissed, whether the unlock screen
  was shown, and whether backup sign-in succeeded or was canceled. Event
  details are limited to platform and outcome. They do not include odometer
  readings, fuel amounts, notes, prices, or your email. Google Analytics may
  also receive standard app and device information, such as an app instance
  identifier, device model, and operating system.
* **Firebase Crashlytics** — crash and error reports help fix bugs. Reports
  can include device and app state at the time of the crash. Tankful does not
  attach fill-up fields to those reports.
* **Google AdMob** — when ads are enabled, Tankful shows banner ads on
  Dashboard and History, and a rewarded ad when you need more fill-up logs.
  The Google Mobile Ads SDK automatically collects and shares the device's IP
  address (which can be used to estimate a general location), ad and app
  interactions, diagnostic information, the advertising ID, the app set ID,
  and, if applicable, identifiers related to signed-in accounts on the device.
  Google uses this for advertising, analytics, and fraud prevention. You can
  reset or delete the advertising ID, and limit ad personalization, in your
  device settings.

The developer does not sell your personal information.

## Google user data

When you turn on Google Drive backup, Tankful asks Google for one permission:
`https://www.googleapis.com/auth/drive.appdata` ("See, create, and delete its
own configuration data in your Google Drive"). With it, Tankful can only reach
its own hidden folder. It **cannot** see, open, or change any of your other
Drive files. Tankful uses this access only to save, read, and restore your
Tankful backup, a feature you turn on yourself.

Data obtained through Google APIs is:

* used only to provide the backup and restore features you see in the app;
* never sold, and never used for advertising;
* never read by people, except as needed for security, to comply with law, or
  with your agreement;
* never used to develop, improve, or train artificial-intelligence or
  machine-learning models.

Tankful's use and transfer of information received from Google APIs adheres to
the [Google API Services User Data Policy](https://developers.google.com/terms/api-services-user-data-policy),
including the Limited Use requirements.

## How long data is kept, and how to delete it

* **On the phone:** fill-ups stay until you delete them. **Settings → Data →
  Clear all fill-ups** removes the log. Deleting a vehicle removes that
  vehicle's log. Uninstalling the app deletes the app's data on that phone.
  Android or iOS system backup may keep a separate copy, under that system's
  rules.
* **In Google Drive:** the backup stays until you delete it. In Google Drive
  on the web, open **Settings → Manage apps → Tankful → Options → Delete
  hidden app data**.
* **Turn off backup:** **Settings → Backup & sync → Turn off**. Tankful stops
  syncing and gives up its Drive access. A backup already in Drive stays until
  you delete it. Turning backup off does not delete the Tankful account.
* **Remove Tankful's Google access:** <https://myaccount.google.com/permissions>.
* **Google services:** analytics, crash, and ad data held by Google are kept
  and deleted under Google's own retention rules. Tankful does not keep a
  separate copy of that Google data.

## Delete your Tankful account

Tankful, published by DroidGPT, lets you sign in with Google to turn on Drive
backup. That sign-in creates a Tankful account: the Google account email and
a Firebase Authentication user id.

**In the app:** open **Settings → Backup & sync → Delete account**. If backup
is off, Tankful asks you to sign in first. Deleting the account:

* deletes the Firebase Authentication user for that sign-in;
* deletes the Tankful backup and restore points in that Google Drive;
* signs Tankful out and removes its Drive access.

The fill-up log already on the phone stays. Clear it separately if you want
it gone: **Settings → Data → Clear all fill-ups**.

**Without the app:** request deletion by
[opening an issue](https://github.com/punit1108/tankful/issues) or by using
the support email on the Tankful listing in Google Play. Include the Google
account email you used for backup, and say that you want the Tankful account
deleted. DroidGPT will delete the Firebase Authentication user for that
email. Also delete the Drive backup with the Google Drive steps above. Only
your Google account can reach that hidden folder after the app is removed.

Analytics, crash, and ad data held by Google follow Google's retention rules.
Tankful does not keep a separate copy of that data.

## Children

Tankful is not directed at children under 13, and it is not designed for
children. The developer does not knowingly collect personal information from
children under 13.

## Security

On the phone, your data is protected by the app's private storage and your
device lock. Backups and Google service traffic use encrypted connections. No
method of storage or transmission is perfectly secure. Tankful keeps your
fuel log in as few places as possible.

## Changes to this policy

If this policy changes, the new version will be published at this address with
a new effective date.

## Contact

Questions about this policy or your data:
[open an issue](https://github.com/punit1108/tankful/issues) on the Tankful
repository, or use the support email shown on the Tankful listing in Google
Play.
