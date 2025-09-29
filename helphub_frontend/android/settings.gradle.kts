pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }

    dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }

}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"

    // Keep AGP unified:
    id("com.android.application") version "8.9.1" apply false
    id("com.android.library") version "8.9.1" apply false

    // Kotlin: use 1.9.24 (safe with Flutter templates)
    id("org.jetbrains.kotlin.android") version "1.9.24" apply false

    // Google Services: bump to 4.4.2
    id("com.google.gms.google-services") version "4.4.2" apply false
}


include(":app")
