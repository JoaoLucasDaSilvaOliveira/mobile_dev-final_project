plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "br.edu.ifrs.presenter"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "br.edu.ifrs.presenter"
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
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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

// Android extrai os binários do APK para o diretório nativo executável do app.
val goLibraries = layout.buildDirectory.dir("generated/goJni")
android {
    packaging.jniLibs.useLegacyPackaging = true
    sourceSets["main"].jniLibs.srcDir(goLibraries.get().asFile)
}

val goSource = rootProject.projectDir.resolve("../../mockup-server")
val goTargets = mapOf(
    "arm64-v8a" to Pair("arm64", "aarch64-linux-android"),
    "armeabi-v7a" to Pair("arm", "armv7a-linux-androideabi"),
    "x86_64" to Pair("amd64", "x86_64-linux-android"),
)
val ndkDirectory = androidComponents.sdkComponents.ndkDirectory
goTargets.forEach { (abi, target) ->
    val executable = goLibraries.map { it.file("$abi/libmockup_server.so") }
    val buildServer = tasks.register<Exec>("buildGoServer" + abi.replace("-", "_")) {
        inputs.files(fileTree(goSource) { include("*.go", "go.mod", "go.sum") })
        outputs.file(executable)
        workingDir(goSource)
        doFirst {
            val prebuilt = ndkDirectory.get().asFile.resolve("toolchains/llvm/prebuilt").listFiles()!!.single()
            val compiler = prebuilt.resolve("bin/${target.second}24-clang")
            executable.get().asFile.parentFile.mkdirs()
            environment("GOOS", "android")
            environment("GOARCH", target.first)
            environment("CGO_ENABLED", "1")
            environment("CC", compiler.absolutePath)
            commandLine("go", "build", "-buildmode=pie", "-trimpath", "-ldflags=-s -w -extldflags=-Wl,-z,max-page-size=16384",
                "-o", executable.get().asFile.absolutePath, ".")
        }
    }
    tasks.named("preBuild") { dependsOn(buildServer) }
}
