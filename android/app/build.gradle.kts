import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The development signing key is kept out of git (see android/.gitignore).
// Copy it to android/app/signing/ to build APKs that update the installed app.
val devKeystore = file("signing/tankful-dev.keystore")

// Google's sample AdMob app id. The Mobile Ads SDK crashes on launch when
// APPLICATION_ID is missing, including builds that still use the fake gateway.
// This is not a production id. Override with -PTANKFUL_ADMOB_APP_ID=ca-app-pub-…~…
// before a store build. See docs/FIREBASE_SETUP.md.
val sampleAdMobAppId = "ca-app-pub-3940256099942544~3347511713"
val configuredAdMobAppId = (findProperty("TANKFUL_ADMOB_APP_ID") as String?)
    ?.trim()
    .orEmpty()
val adMobAppId = configuredAdMobAppId.ifEmpty { sampleAdMobAppId }

val uploadKey = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    namespace = "com.techknights.tankful"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.techknights.tankful"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["adMobAppId"] = adMobAppId
    }

    signingConfigs {
        // The key that signed the first Tankful APKs. Keeping it in the project
        // means every build installs as an update over the app on your phone,
        // so your data stays. Its SHA-1 is registered for Google sign-in
        // (docs/GOOGLE_DRIVE_SETUP.md). It is a development key: fine for
        // sideloading, not for the Play Store.
        if (devKeystore.exists()) {
            create("tankfulDev") {
                storeFile = devKeystore
                storePassword = "android"
                keyAlias = "androiddebugkey"
                keyPassword = "android"
            }
        } else {
            logger.warn(
                "Tankful: android/app/signing/tankful-dev.keystore not found; signing with this " +
                    "machine's debug key. The APK won't install as an update over existing installs.",
            )
        }
        // For the Play Store: create an upload key and describe it in
        // android/key.properties (storeFile, storePassword, keyAlias,
        // keyPassword). Never share that file or the key.
        if (uploadKey.isNotEmpty()) {
            create("upload") {
                storeFile = file(uploadKey.getProperty("storeFile"))
                storePassword = uploadKey.getProperty("storePassword")
                keyAlias = uploadKey.getProperty("keyAlias")
                keyPassword = uploadKey.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        debug {
            if (devKeystore.exists()) signingConfig = signingConfigs.getByName("tankfulDev")
        }
        release {
            signingConfig = signingConfigs.getByName(
                when {
                    uploadKey.isNotEmpty() -> "upload"
                    devKeystore.exists() -> "tankfulDev"
                    else -> "debug"
                },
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
