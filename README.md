# My Tracker (Tamil / English)

Four pages: Tasks, Finance, Home Items, Budget. No streaks. Works offline.

## Build the APK
1. Extract this zip and push the CONTENTS to a new GitHub repository
   (pubspec.yaml must be in the repo root; keep the `.github` folder).
2. Actions -> Build APK -> Run workflow. Wait about 6 minutes.
3. Download `my-tracker-apk` from the run, extract it, install `app-release.apk`.

Updates install over the old version (a fixed signing key is included in
`android_overrides/tracker.keystore`). Keep the repo private if you do not
want others to be able to sign apps as you.

Tag a release (for example `v1.0.0`) to also publish the APK as a GitHub release.

## First run on the phone
Tap Allow in the setup dialog (notifications, exact alarms, battery).
Then use menu (three dots) -> "Test alarm" and lock the phone to check it rings.
On Xiaomi/Oppo/Vivo/Realme also enable Autostart in the app settings.
