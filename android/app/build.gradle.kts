
plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.solomate.solomate_flutter"
    compileSdk = maxOf(36, flutter.compileSdkVersion)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Required by the Google Navigation SDK.
        isCoreLibraryDesugaringEnabled = true
    }

    
defaultConfig {
    applicationId = "com.solomate.solomate_flutter"
    minSdk = maxOf(24, flutter.minSdkVersion)
    targetSdk = flutter.targetSdkVersion

    versionCode = flutter.versionCode
    versionName = flutter.versionName

   
manifestPlaceholders["GOOGLE_MAPS_API_KEY"] =
    providers.environmentVariable("ORG_GRADLE_PROJECT_GOOGLE_MAPS_API_KEY")
        .orElse(providers.gradleProperty("GOOGLE_MAPS_API_KEY"))
        .getOrElse("")
        .trim()

}


    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
            // Keeps Google's navigation and map classes intact when shrinking.
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring(
        "com.android.tools:desugar_jdk_libs_nio:2.1.5"
    )
}

configurations.configureEach {
    exclude(
        group = "com.google.android.gms",
        module = "play-services-maps"
    )
}
