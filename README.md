# Try On Glass – Android Flutter project

Original implementation of the approved six-screen blue-and-white UI. Version 1.1.0+2. Flutter UI and Dart application logic, with Flutter plugins for Android camera, face detection, ads and media access. No backend, account, Firebase or paid AI API.

## Run on Windows

1. Open the project folder (the one containing pubspec.yaml) in Android Studio or VS Code.
2. Install Flutter 3.38.9 or a compatible stable version, Android SDK (API 36), JDK 17 or 21, and accept Android licenses. Verify with `flutter doctor -v`.
3. In PowerShell, in the project folder:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\setup_android.ps1
   flutter analyze
   flutter test
   flutter devices
   flutter run
   ```

   The bootstrap uses the local Flutter SDK to generate missing Gradle wrapper scripts/JAR and project metadata, then downloads dependencies. Existing source/config files are not intentionally overwritten. Do not use the --overwrite switch. On Linux/macOS use `bash setup_android.sh`.
4. Enable USB debugging on an Android device. The camera works best on a physical device. Accept the camera permission prompt.

For local APK: `flutter build apk --debug`. Output: `build/app/outputs/flutter-apk/app-debug.apk`.
For Play release: configure a private upload key, real app ID and ad units, final policy disclosures, and current Play target SDK requirements; then use `flutter build appbundle --release`. The supplied release configuration uses debug signing for development only.

## Included
- Splash, Home, Live Try-On, Try from Photo, Preview, Settings.
- Default front camera, switch to back, 3D head-pose tracking with NV21/YUV420 camera streams, ML Kit eye landmarks and Euler yaw/pitch/roll; no Internet required for face fitting.
- Five local 3D frame meshes with extruded rims, bridges, translucent lenses and temple arms; original PNG thumbnails retained (2 sunglasses, 2 optical, 1 aviator).
- Automatic fitting, manual size, X/Y position and rotation, reset. Perspective projection rotates each mesh in three dimensions; near/far temple visibility is approximated from yaw. No ARCore or device depth sensor is required. Not calibrated for optical measurements or full face-mesh occlusion.
- Gallery imports, capture, preview, Save to "Try On Glass" album and native sharing. Full photo export rather than a screenshot of the UI.
- Favorite frames saved locally; no login.
- Google UMP consent and AdMob sample test app ID and test ad units. Banner on home, optional native template instead of banner, cold-start-only app-open and interstitial after completed sessions. No ads over live capture, during adjustments, or while saving/sharing.
- In-app privacy notice and terms draft; publisher links remain configurable until publication.

## Configuration
- App label and AdMob test app ID: `android/app/src/main/AndroidManifest.xml`
- Proposed application ID: `com.tryonglass.try_on_glass` in Android Gradle config and `StoreConfig` in `lib/screens/settings_screen.dart`. Change consistently before publication if needed.
- Ad units and frequency: `lib/services/ads.dart` (AdConfig). Test ads by default. Native home ad off by default, mutually exclusive with banner. Do not use live ad IDs for development.
- Rate/share store link and More Apps: `lib/screens/settings_screen.dart` (StoreConfig). Set published=true and developerPageUrl after the store listing exists.
- Frame catalog: `lib/models/glasses.dart`; 3D mesh geometry and rendering in `lib/widgets/glasses_3d.dart`; thumbnails in `assets/glasses/`. A regenerating tool is included, but Python is not required to build/run the app.
- Hero asset is original generated photographic artwork; app launcher icon and frame artwork are original.

## Before release – device QA
1. Start the app online and offline, verify Home and all navigation. Deny/regrant camera permission and test no-camera fallback.
2. Verify front camera mirror alignment and back camera alignment with straight/tilted head and different distances; verify the glasses disappear when no face is visible. Check image delay on a lower-end device.
3. Change all five frames, switch cameras, background/resume, return from gallery and preview. Test capture orientation and compare the capture's fit with the live preview.
4. Import portrait and landscape photos and one without a face. Verify adjustment/reset, save to gallery and share output with no UI controls.
5. Verify favorites persist after restarting. Test settings links once configured.
6. Confirm only test ads appear, Consent/Privacy Choices work where required, ad failure/offline does not block use, and full-screen ads do not interrupt camera or editing.
7. Run flutter analyze, flutter test, debug APK build, and physical-device tests. Complete the Play Store Data safety form, host the final privacy policy, finalize app signing and replace all test IDs before production.

## Verification status
Verified with Flutter 3.38.9: analyzer reported no errors or warnings (10 informational lints); all 12 automated tests passed, including five-model 3D rendering and head-pose projection; the Android ARM64 debug APK built successfully and its signature and archive integrity were verified. The minimum Android version for that build is Android 7.0 (API 24). Physical-device testing of camera, face tracking, gallery, save/share and ads is still pending. Build outputs are not committed to Git.
