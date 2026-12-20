# Shop Book

Offline app for a gadgets and phone accessories business: daily sales, stock,
repair invoices, debts, receipts, IMEI and warranty tracking, backup, PIN lock
and a monthly report. Money is in Kwacha.

## Run it
You need the Flutter SDK and an Android phone (USB debugging on) or emulator.

1. `flutter create shop_book_app`
2. Copy this `lib` folder over the one in `shop_book_app`.
3. Delete `test/widget_test.dart` (it tests the default demo app).
4. `cd shop_book_app`
5. `flutter pub add shared_preferences pdf printing url_launcher path_provider local_auth qr_flutter mobile_scanner share_plus file_picker`
   This takes the newest version of each (file_picker 13 needs Flutter 3.38 or
   newer). Then open `pubspec.yaml` and check all 10 names appear under
   `dependencies:`. Running the command again is safe.
6. Android setup for fingerprint and camera (see below).
7. `flutter run`

To install without a cable: `flutter build apk --release`, then send
`build/app/outputs/flutter-apk/app-release.apk` to the phone.
(Uninstall the cable-installed version first. It deletes its test data.)

## iPhone setup (needs a Mac)
Apple only lets iPhone apps be built on a Mac with Xcode. You cannot build
for iPhone from Windows or Linux. The app code is the same for both.

1. On the Mac, install Flutter and Xcode, then do the Run it steps 1 to 5 above.
2. Open `ios_setup/Info_plist_additions.xml` and paste its lines into
   `ios/Runner/Info.plist` (the camera and Face ID reasons are required, or the
   app closes when it asks).
3. In Terminal: `cd ios && pod install && cd ..`. If it says the minimum iOS
   version is too low, open `ios/Podfile` and set `platform :ios, '15.5'`
   (or the version it asks for).
4. Open `ios/Runner.xcworkspace` in Xcode, choose Runner, then Signing and
   Capabilities, tick "Automatically manage signing" and pick your Apple ID team.
5. Plug in the iPhone, trust the Mac, then `flutter run`.
6. First launch: on the iPhone go to Settings, General, VPN and Device
   Management, and trust your developer profile.
A free Apple ID installs the app on your own iPhone, but it stops opening
after 7 days and must be installed again. To give the app to other people's
iPhones (shop owners, staff), you need a paid Apple Developer account and
TestFlight or the App Store.

## Android setup (fingerprint and camera, one time)
1. `android/app/src/main/AndroidManifest.xml`: add these two lines just above
   the `<application` tag:
   `<uses-permission android:name="android.permission.USE_BIOMETRIC"/>`
   `<uses-permission android:name="android.permission.CAMERA"/>`
2. `android/app/src/main/kotlin/.../MainActivity.kt`: make it read
   `import io.flutter.embedding.android.FlutterFragmentActivity`
   `class MainActivity : FlutterFragmentActivity()`
   (keep your existing `package` line at the top).
3. If the app crashes when asking for the fingerprint on an older phone, open
   `android/app/src/main/res/values/styles.xml` and change the parent of
   `LaunchTheme` to `Theme.AppCompat.DayNight`.
4. If the build complains about minSdk, set `minSdk = 24` in
   `android/app/build.gradle` (or `build.gradle.kts`).

## App icon (logo)
1. Copy the `assets` folder into `shop_book_app` (next to `lib`).
2. Open `pubspec_additions.yaml` and add its contents to your `pubspec.yaml`
   (under your existing `dev_dependencies:` add the `flutter_launcher_icons`
   line; paste the `flutter_launcher_icons:` block at the left edge).
3. Run `flutter pub get`, then `dart run flutter_launcher_icons`.
4. To show the name "Shop Book" under the icon, set `android:label="Shop Book"`
   in `android/app/src/main/AndroidManifest.xml`.
5. Uninstall the app and run it again (or build the APK) to see the new icon.
   The same command makes the iPhone icon.

`assets/icon/logo.svg` is the master artwork for printing or sharing.

## First-time setup (top-right menu)
1. Shop details: name, phone, address (printed on receipts).
2. Repair price list.
3. PIN and staff access: set an owner PIN, then a staff PIN, then optionally
   turn on fingerprint unlock for the owner.
4. Stock: for phones, switch on "Has IMEI / serial number" and set a warranty.
5. Backup and restore: back up every week.
6. Link another phone: copies everything to a second phone with QR codes.

## What staff can and cannot do
Staff: sell, take repairs, record payments, look up IMEIs.
Owner only: profit, buying prices, editing stock, cancelling sales, changing
repair prices, deleting repairs, expenses, reports, backup, settings.

## Notes
- Fingerprint or Face ID opens the OWNER view, and any fingerprint or face
  saved on the phone works. Turn it on only if all saved fingerprints are yours. Staff use their PIN.
- Link another phone is a one-time copy, not live sync. It takes about 30
  seconds for a new shop and minutes for a big one; use backup and restore by
  WhatsApp for large records.
- Data is on this phone only. Back up to WhatsApp, Gmail or Drive.
- The PIN is a convenience lock for staff, not strong security.
- The backup file does not contain the PINs.
- shared_preferences suits a small amount of data; move to SQLite (sqflite)
  as the shop grows.
- On iPhone, printing uses AirPrint printers; sharing and WhatsApp work as on
  Android.
- Printing uses the phone's print service; a Bluetooth thermal printer may
  need its maker's print service app.
- WhatsApp and SMS buttons open the apps with the message filled in. You
  press send.
