# Google Drive backup: one-time setup (about 20 minutes)

Tankful can keep a private copy of your log in your own Google Drive, so
uninstalling the app or changing phones loses nothing. The app side is built.
What's missing is a Google Cloud project that lets Tankful ask for Drive
access. Only you can create it, because it belongs to your Google account.

Until this is done, the app's **Settings → Backup & sync** says backup isn't
set up in this build. **Settings → Data → Export a backup file** works
regardless: it saves a file you can import again on any phone.

## What Tankful asks Google for

Only `https://www.googleapis.com/auth/drive.appdata`: a hidden folder in your
Drive that only Tankful can see. Tankful can't see any of your other files.
Google rates this permission non-sensitive, so no security audit or review is
required.

## 1. Create the project

1. Open <https://console.cloud.google.com/> and sign in with your Google account.
2. Use the project picker (top bar) → **New project**. Name it `Tankful` → **Create**.
3. **APIs & Services → Library**, search **Google Drive API**, then **Enable**.

## 2. Consent screen (Google Auth Platform)

1. Go to **Google Auth Platform** (APIs & Services → OAuth consent screen)
   and click **Get started**.
2. **App information:** app name `Tankful`, and your email as user support email.
3. **Audience:** **External**.
4. **Contact information:** your email. Agree to the policy, then **Create**.
5. **Audience** page: while the status is **Testing**, add your own Gmail under
   **Test users**.
6. **Data Access** page: **Add or remove scopes**, search `drive.appdata`, tick
   `.../auth/drive.appdata` → **Update** → **Save**.

## 3. Create the client IDs

On the **Clients** page, click **Create client** for each of these:

| Application type | Settings | You need |
|---|---|---|
| **Android** | Package name `com.techknights.tankful`. SHA-1 fingerprint below | nothing to copy |
| **Web application** | Name `Tankful Android sign-in`. No URLs needed | its **Client ID** |
| **iOS** (only for iPhone) | Bundle ID `com.techknights.tankful` | its **Client ID** and **iOS URL scheme** |

Prefer the Firebase project `tankful-app-pal` (see `docs/FIREBASE_SETUP.md`):
enable Google Auth there and download `google-services.json` /
`GoogleService-Info.plist` instead of creating standalone OAuth clients.

SHA-1 of the debug keystore currently registered on that Android app:

```
AF:C0:97:53:9B:E9:66:4A:8B:75:20:D8:0A:81:09:32:1F:4E:2B:3F
```

Android sign-in needs the **Web** client even though Tankful has no website.
Google uses it to identify the app.

## 4. Build with your IDs

Copy `google_config.example.json` to `google_config.json` and paste in your IDs:

```json
{
  "TANKFUL_GOOGLE_WEB_CLIENT_ID": "<your web client id>.apps.googleusercontent.com",
  "TANKFUL_GOOGLE_IOS_CLIENT_ID": "<your ios client id>.apps.googleusercontent.com"
}
```

Then build:

```sh
flutter build apk --release --split-per-abi --target-platform android-arm64 \
  --dart-define-from-file=google_config.json
```

Client IDs aren't secrets; they're printed inside every app that uses them.
You can also just send the Web client ID to whoever builds the app.

**iPhone only:** in `ios/Runner/Info.plist`, add the **iOS URL scheme** shown
on the iOS client's page (it starts with `com.googleusercontent.apps.`) as a
second entry under `CFBundleURLTypes`, next to `tankful`.

## 5. Use it

Install the new APK over the old one (same signing key, so it updates and keeps
your data). Then go to **Settings → Backup & sync → Sign in with Google**.

* **New phone or reinstall:** tap **Restore from Google Drive** on the first
  screen.
* **Restore points:** the last 7 days you used the app are kept as dated
  copies. Use **Settings → Backup & sync → Restore points**.
* **Two phones** on the same Google account merge their logs.
* **Seeing or deleting it:** Google Drive on the web → **Settings → Manage
  apps → Tankful** shows the backup's size and lets you delete it.

## 6. Stop the weekly re-sign-in (publish the consent screen)

Branding page links for Tankful (the repository must be **public** for Google
and users to open them):

* Application home page: `https://github.com/punit1108/tankful`
* Privacy policy: `https://github.com/punit1108/tankful/blob/main/PRIVACY.md`
* Terms of service: `https://github.com/punit1108/tankful/blob/main/TERMS.md`
* Authorized domain: `github.com`


While the project is in **Testing**, Google asks you to sign in again every 7
days and only listed test users can sign in. To end that: **Google Auth
Platform → Audience → Publish app**. Because Tankful only uses a
non-sensitive permission, publishing needs no review. Users will see a plain
consent screen without a logo. Adding a logo requires a short "brand
verification", which needs your own domain, homepage and privacy policy.

## Troubleshooting

* **Sign-in closes right after picking an account** ("canceled"): the Android
  client's package name or SHA-1 doesn't match the installed app, or the Web
  client ID is missing from the build. Check steps 3 and 4.
* **"Access blocked: app has not completed verification"**: you're not listed
  as a test user (step 2.5), or the project is still in Testing for someone
  else.
* **Changing the app ID or signing key later:** add another Android client
  with the new package name or SHA-1. Old clients can stay.
