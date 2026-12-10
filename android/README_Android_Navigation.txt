SoloMate Android in-app navigation — integration candidate

Requires the Screen14 cumulative workflow source and Google Save/Start backend
migration already installed. Back up local changes before copying the two Dart
files. This replaces trip_navigation_view.dart from Screen14. No database or
backend code is modified. No keys are included.

1. Enable Navigation SDK and Maps SDK for Android in the billing-enabled Google
   Cloud project. Create a dedicated Android key restricted to those APIs and
   com.solomate.solomate_flutter + debug signing SHA-1. Save locally as
   %USERPROFILE%\.solomate\google-maps-android-key.txt. Do not commit the key.
2. Run flutter pub add google_navigation_flutter:0.13.0
3. In android/app/build.gradle.kts, set minSdk = maxOf(24, flutter.minSdkVersion)
   and compileSdk = maxOf(36, flutter.compileSdkVersion). Inside compileOptions,
   set isCoreLibraryDesugaringEnabled = true. Add at top-level:

   dependencies {
       coreLibraryDesugaring("com.android.tools:desugar_jdk_libs_nio:2.1.5")
   }
   configurations.configureEach {
       exclude(group = "com.google.android.gms", module = "play-services-maps")
   }

   The exclusion avoids including two native map libraries in the Android app.
   Existing google_maps_flutter may still have native API compatibility issues;
   test every existing Android map screen. Do not remove the Flutter package.
   Existing Android manifest has location and Google Maps key placeholder.
   Ensure INTERNET is declared in main manifest for non-debug builds.
4. Format/analyze and compile debug APK. Existing backend HTTPS localhost needs
   USB reverse plus a trusted development certificate on the phone (or a trusted
   HTTPS development host). adb reverse alone does not fix certificate errors.
   Never bypass TLS checks globally or expose backend secrets.
5. In a saved active trip tap Start Navigation or a stop's Navigate button.
   It opens a separate full-screen native navigation view inside SoloMate.
   Grant precise foreground location and accept Google's terms. SDK supplies
   route, instructions, GPS, traffic reroutes and voice guidance. Arrival stops
   guidance and the return action selects the next stop. Stop navigation returns
   to the active trip without ending it. End Trip remains server lifecycle action.
   Current location is handled by the SDK, not posted to the SoloMate backend.
   Stop progress is not persisted, no background tracking guarantee, no Web/iOS
   navigation in this build, no exact visual match to custom turn-instruction UI.
   SDK legal notices and privacy disclosures need review before distribution.

Tests: static source/API signatures inspected; no Flutter, Android build or live
navigation execution was available here. Test parked or using emulator location
simulation; do not operate phone while driving. Confirm route, voice, reroute,
arrival, close/reopen, all earlier map screens and backend connectivity.
