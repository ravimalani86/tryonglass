# Try On Glass – Android Flutter project

Original implementation of the approved six-screen blue-and-white UI. Version 1.6.0+7. Flutter UI and Dart application logic, with Flutter plugins for Android camera, face detection, ads and media access. No backend, account, Firebase or paid AI API.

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
- Splash, Home, Live 3D Try-On, Try from Photo, Preview, Find My Style, Compare Glasses, My Looks, Settings.
- Default front camera, switch to back, HD-preferred preview with medium-resolution fallback, auto-focus/exposure where supported, NV21/YUV420 streams and on-device ML Kit eye/nose landmarks, eye and face contours, and Euler yaw/pitch/roll. No Internet required for face fitting.
- Multi-Face AR: detects up to four people in live front/back camera and still photos. The four largest detectable faces are selected; each person has an independent local tracking ID, adaptive pose filter, lighting, glasses frame, colors and adjustments. Numbered markers and an All / Person selector control the visible group. IDs and individual looks are session-local; no face recognition or identity storage. Leaving the camera or restarting a session clears live individual assignments. Group tracking uses ML Kit landmark mode; actual contour refinement is retained periodically for single faces and for the prominent face in still photos. Other group members use a conservative estimated silhouette.
- Capture re-detects the still photo and reassociates live styles by approximate center-crop position and scale; unmatched faces use the default. Edit each person in Preview before saving. The full group is rendered into the original-size image without numbers or controls, and can be saved, shared or stored in My Looks.
- Advanced AR fit: eye distance, face width and eye-level contour cross-section, nose bridge and head angle are blended with bounded estimates for profile views. Time-based adaptive smoothing, independently repainted/interpolated overlay (up to ~30 Hz), adaptive detection interval, stale-face expiry, cached mesh projections and stride-aware Y-plane copying. Preview/stream center-crop correction preserves alignment when aspect ratios differ.
- Scene-aware rendering: face-region luminance and left/right light balance alter rim shading, subtle lens reflections and contact shadows. Detected face contours or estimated group silhouettes clip rear temples, with a yaw-based fallback when contours are unavailable. Photo export uses the same fit, lighting and silhouette renderer.
- 117 local 3D designs: five original frames, 96 new procedural designs (12 silhouettes in eight material/color combinations), and 16 weekly variants. 103 designs are available immediately at the first weekly drop. All have extruded rims, bridges, translucent lenses and temple arms; procedural thumbnails are rendered locally.
- Searchable frame catalog with category filters. Frame and lens customization: 12 rim colors and 10 lens tints including clear, plus original and reset. Preferences persist per design on the device and apply to live camera, photo, preview, comparison and exported images.
- Automatic fitting, manual size, X/Y position and rotation, reset. Perspective projection rotates each mesh in three dimensions; near/far temple visibility is estimated from yaw and the 2D face contour. No ARCore or device depth sensor is required. This is not a calibrated optical measurement, physically based lighting simulation, or complete 3D depth/face-mesh occlusion.
- Gallery imports, capture, preview, Save to "Try On Glass" album and native sharing. Full photo export rather than a screenshot of the UI.
- Favorite frames saved locally; no login.
- Find My Style: take a frontal camera photo or pick one from the gallery. On-device ML Kit contour detection estimates one of six face shapes (oval, round, square, heart, diamond, oblong). A rule-based ranking suggests unlocked frames, optionally filtered by preferred category. The user can correct the estimate, choose manually, and clear their local style profile. This is a style suggestion, not a biometric identity system or a calibrated measurement.
- Weekly New Collection: eight local drops of two bundled designs each. First drop unlocks at the first launch of this version; another unlocks after every seven elapsed days using the device clock. Unlocked styles stay available. After eight drops, all 117 designs remain available and featured pairs rotate weekly; genuinely new styles then require an app update. Device-clock changes/reinstallation can affect the local schedule. No downloads, server, or account.
- Side-by-side comparison: select a camera/gallery photo or open Compare from the preview, choose two unlocked frames independently (each comparison frame applies to every detected person), swap them, save a full-resolution composite to My Looks or share it.
- My Looks: explicitly save single/group previews and comparison PNGs to app-private local storage, revisit them, save to gallery, share or delete. It does not automatically store every camera frame or every unsaved try-on.
- Weekly reminders: optional (off by default) under Settings. A Flutter method channel bridges to the Android AlarmManager and NotificationManager, with runtime notification permission on Android 13+ and rescheduling on reboot/app update. The next reminder aligns with the weekly unlock schedule, including featured pairs after week eight. Uses inexact alarms without exact-alarm or Internet permission for notifications; Android power management, permission changes and force-stop can delay or prevent delivery.
- Google UMP consent and AdMob sample test app ID and test ad units. Banner on home, optional native template instead of banner, cold-start-only app-open and interstitial after completed sessions. No ads over live capture, during adjustments, or while saving/sharing.
- In-app privacy notice and terms draft; publisher links remain configurable until publication.

## Configuration
- App label and AdMob test app ID: `android/app/src/main/AndroidManifest.xml`
- Proposed application ID: `com.tryonglass.try_on_glass` in Android Gradle config and `StoreConfig` in `lib/screens/settings_screen.dart`. Change consistently before publication if needed.
- Ad units and frequency: `lib/services/ads.dart` (AdConfig). Test ads by default. Native home ad off by default, mutually exclusive with banner. Do not use live ad IDs for development.
- Rate/share store link and More Apps: `lib/screens/settings_screen.dart` (StoreConfig). Set published=true and developerPageUrl after the store listing exists.
- Frame catalog: `lib/models/glasses.dart` and `lib/models/expanded_catalog.dart`; 3D mesh geometry and rendering in `lib/widgets/glasses_3d.dart`; thumbnails in `assets/glasses/`. A regenerating tool is included, but Python is not required to build/run the app.
- Hero asset is original generated photographic artwork; app launcher icon and frame artwork are original.

## Before release – device QA
1. Start the app online and offline, verify Home and all navigation. Deny/regrant camera permission and test no-camera fallback.
2. Verify front camera mirror alignment and back camera alignment with straight/tilted head and different distances; verify the glasses disappear when no face is visible. Test one, two, three and four people, entering/leaving/reordering the scene, selecting different frames, colors and adjustments, switching All, and capturing, editing and saving a group photo. Test a photo with more than four faces (only four selected). Check image delay, HD fallback, occlusion during sideways turns, glasses stability at rest and during head motion, lens tint/reflections in different lighting and re-fitting after leaving the camera on a lower-end device.
3. Change frames, including weekly unlocked ones, switch cameras, background/resume, return from gallery and preview. Test capture orientation and compare the capture's fit with the live preview. Search the expanded catalog and test custom rim and lens colors in live, gallery, comparison and exported images, including persistence after restart.
4. Import portrait and landscape photos and one without a face. Verify adjustment/reset, save to gallery and share output with no UI controls.
5. Verify Look history survives app restart; save a preview and comparison, share, export to gallery and delete the private copy. Check notification permission denial, toggle on/off, scheduled delivery and reboot on a physical Android device. Verify favorites and style profile persist after restarting. Scan a clear face with camera/gallery, try a recommended frame, reject unsuitable photos, correct the estimated shape, and clear the profile. Verify weekly unlocks and previously unlocked frames. Test settings links once configured.
6. Confirm only test ads appear, Consent/Privacy Choices work where required, ad failure/offline does not block use, and full-screen ads do not interrupt camera or editing.
7. Run flutter analyze, flutter test, debug APK build, and physical-device tests. Complete the Play Store Data safety form, host the final privacy policy, finalize app signing and replace all test IDs before production.

## Verification status
Verified with Flutter 3.38.9: analyzer reported no errors or warnings (45 informational lints); all 45 automated tests passed, including mocked multi-face detector cap and mirroring, stable track association, independent styles/adjustments, departure and replacement, capture reassociation, four-person export and preview selector, adaptive tracking and expiry, bounded multi-landmark fitting, luminance sampling and mirror/rotation/stride, angle wrapping, face-contour clipping, dynamic lighting, preview crop alignment, contour geometry, offline scheduling, profile persistence, recommendations, all 16 weekly variants, 96 procedural designs, independent rim/lens customization, color preference persistence, catalog search, comparison rendering, saved look persistence and notification channel contract; the Android ARM64 debug APK built successfully and its signature and archive integrity were verified. The minimum Android version for that build is Android 7.0 (API 24). Version 1.1.0 live 3D try-on was confirmed by the user. Physical-device QA of v1.6.0 is still pending; no connected Android device was available. Actual preview resolution, tracking accuracy and frame rate depend on device and lighting. Build outputs are not committed to Git.
