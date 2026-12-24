import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("com.google.gms.google-services") apply false
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// google-services.json مستبعد من Git؛ لا نطبّق Google Services plugin إلا عند
// وجود الملف محليًا أو عند حقنه من GitHub Secrets في CI حتى لا يفشل بناء
// Android في المستودع العام، بينما تبقى خيارات Firebase في Dart كما هي.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// توقيع الإصدار: يُقرأ من android/key.properties (مستبعد من Git) عند وجوده فقط.
// إن غاب الملف نبقى على توقيع debug حتى لا يفشل البناء المحلي.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "com.noorapp.noor"
    // flutter.compileSdkVersion هو 36، لكن flutter_local_notifications و
    // permission_handler_android يحتاجان 37 على الأقل.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications 23 يطلب تفعيل core library desugaring.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.noorapp.noor"
        // 24 هو الحد الأدنى الذي تطلبه إضافات الإشعارات والتنزيل في الخلفية.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // لا نفعّل R8: إقلاع التطبيق يعتمد على كلاسات الإضافات الأصلية
            // GeneratedPluginRegistrant والمشغّل والإشعارات دون قواعد keep مخصصة.
            isMinifyEnabled = false
            isShrinkResources = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            // توقيع الإصدار الحقيقي عند وجود key.properties، وإلا debug فقط.
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    jvmToolchain(17)
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}


