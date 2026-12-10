# Google Navigation SDK (also provides the Google Maps used by google_maps_flutter
# here). The SDK reaches its internal classes by reflection; if R8 renames or
# moves them, navigation crashes with IllegalAccessException and maps stay blank.
-keep class com.google.android.libraries.navigation.** { *; }
-keep class com.google.android.libraries.geo.** { *; }
-keep class com.google.android.gms.maps.** { *; }
-keep interface com.google.android.gms.maps.** { *; }
-keep class com.google.maps.flutter.navigation.** { *; }
-keep class io.flutter.plugins.googlemaps.** { *; }
-dontwarn com.google.android.libraries.navigation.**
