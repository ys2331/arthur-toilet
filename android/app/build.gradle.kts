import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// v1.4.0 固定 release 签名：keystore 与 key.properties 放在工程外的
// ~/workspace/yaya-house-signing/（不进工程、不进版本库）。
// key.properties 格式：storeFile / storePassword / keyAlias / keyPassword。
// 缺失时 release 构建直接报错，绝不静默退回 debug 签名（debug 证书每台
// 机器不同，会导致无法覆盖安装、数据丢失）。debug 构建不受影响。
// 注意：Gradle daemon 的 user.home 可能是 /root，不能只靠它定位。
// 优先按工程相对路径找（android/ 上两级 = workspace/），再退回 HOME。
val keyPropertiesCandidates = listOf(
    File(rootDir, "../../yaya-house-signing/key.properties"),
    File(System.getenv("HOME") ?: "", "workspace/yaya-house-signing/key.properties"),
    File(System.getProperty("user.home"), "workspace/yaya-house-signing/key.properties")
)
val keyPropertiesFile = keyPropertiesCandidates.firstOrNull { it.exists() }
    ?: keyPropertiesCandidates.first()
val keyProperties = Properties()
val hasReleaseSigning = keyPropertiesFile.exists()
if (hasReleaseSigning) {
    keyProperties.load(FileInputStream(keyPropertiesFile))
} else {
    val wantsRelease = gradle.startParameter.taskNames.any {
        it.contains("release", ignoreCase = true)
    }
    if (wantsRelease) {
        throw GradleException(
            "缺少固定签名配置，key.properties 在以下位置都不存在：" +
                keyPropertiesCandidates.joinToString("、") { it.absolutePath } + "。" +
                "release 构建必须使用 ~/workspace/yaya-house-signing/ 下的固定 keystore，" +
                "禁止退回 debug 签名（会导致无法覆盖安装）。" +
                "请恢复该目录（yayahouse-release.jks + key.properties）后重试。"
        )
    }
}

android {
    namespace = "com.yuan.yayahouse"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.yuan.yayahouse"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // v2.9.1 双 flavor：owner 本人版 / clean 干净版（独立包名，不覆盖本人数据）。
    flavorDimensions += "edition"
    productFlavors {
        create("owner") {
            dimension = "edition"
            applicationId = "com.yuan.yayahouse"
            manifestPlaceholders["appLabel"] = "娅娅小屋"
        }
        create("clean") {
            dimension = "edition"
            // 小屋干净版沿用原包名，覆盖升级保数据。
            applicationId = "com.yuan.yayahouse"
            manifestPlaceholders["appLabel"] = "娅娅小屋"
        }
        create("toilet") {
            dimension = "edition"
            applicationId = "com.yuan.arthurtoilet"
            manifestPlaceholders["appLabel"] = "arthur厕所"
            // 厕所版 slim 打包用 --split-per-abi --target-platform
            // android-arm64（插件预编译 .so 默认全 ABI，不拆会多带
            // 约 90MB 无用库；abiFilters 与 splits 冲突，不要加）。
        }
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                val storeFilePath = keyProperties.getProperty("storeFile")
                    ?: throw GradleException(
                        "key.properties 缺少 storeFile：${keyPropertiesFile.absolutePath}"
                    )
                storeFile = File(storeFilePath)
                if (!storeFile!!.exists()) {
                    throw GradleException(
                        "固定签名 keystore 不存在：$storeFilePath。" +
                            "请恢复 ~/workspace/yaya-house-signing/ 后重试，禁止改用 debug 签名。"
                    )
                }
                storePassword = keyProperties.getProperty("storePassword")
                    ?: throw GradleException("key.properties 缺少 storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                    ?: throw GradleException("key.properties 缺少 keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
                    ?: throw GradleException("key.properties 缺少 keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // 固定 release 签名（见文件头说明）；key.properties 缺失时
            // 上面已在配置阶段对 release 任务抛错，不会走到这里用 debug。
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

// arthur厕所 v1.1.1 瘦身：只瘦 toilet flavor，不伤小屋构建。
// 剔小屋专属原生库（ONNX 抠图 28.6MB、扫码 barhopper 4.9MB、
// 音乐插件 QuickJS 1.3MB）与小屋资产（images/data 约 16MB、
// MLKit 扫码模型）。保留 mpv/flutter/app 与 source-pack 隐藏源。
// 注意：flutter_onnxruntime 注册期就 OrtEnvironment.getEnvironment()
// 加载原生库，库被剔后靠 GeneratedPluginRegistrant 的
// catch (Throwable) 兜住 UnsatisfiedLinkError，否则启动崩；
// mobile_scanner/quickjs 注册期不加载 .so，厕所也不会调用。
androidComponents {
    onVariants(selector().withFlavor("edition" to "toilet")) { variant ->
        variant.packaging.jniLibs.excludes.addAll(
            listOf(
                "lib/**/libonnxruntime.so",
                "**/libonnxruntime.so",
                "lib/**/libonnxruntime4j_jni.so",
                "**/libonnxruntime4j_jni.so",
                "lib/**/libbarhopper_v3.so",
                "**/libbarhopper_v3.so",
                "lib/**/libflutter_qjs_next.so",
                "**/libflutter_qjs_next.so",
            )
        )
        variant.packaging.resources.excludes.addAll(
            listOf(
                "assets/flutter_assets/assets/data/**",
                "assets/flutter_assets/assets/images/**",
                "assets/mlkit_barcode_models/**",
            )
        )
    }
}

// packaging.resources.excludes 管不到 Android assets（实测 v1.1.1
// 首包 data/images/mlkit 还在），厕所版在 merge 资产后直接删
// 合并产物里的小屋资产目录，package 阶段自然不带。只挂 toilet
// 的 merge 任务，小屋资产不受影响；删的是 build 产物不是源文件。
tasks.matching { it.name == "mergeToiletReleaseAssets" }.configureEach {
    doLast {
        val merged = layout.buildDirectory
            .dir("intermediates/assets/toiletRelease/mergeToiletReleaseAssets")
            .get().asFile
        listOf(
            "flutter_assets/assets/data",
            "flutter_assets/assets/images",
            "mlkit_barcode_models",
        ).forEach { rel ->
            val target = File(merged, rel)
            if (target.exists()) target.deleteRecursively()
        }
    }
}
// flutter 资产不走 merge 产物，copyFlutterAssets 的输出直接进包
// （实测删 merge 目录 data/images 还在、mlkit 已没）。同样挂
// copy 任务删小屋 data/images，source-pack 不动。
tasks.matching { it.name == "copyFlutterAssetsToiletRelease" }.configureEach {
    doLast {
        val copied = layout.buildDirectory
            .dir(
                "intermediates/assets/toiletRelease/" +
                    "copyFlutterAssetsToiletRelease/flutter_assets/assets"
            )
            .get().asFile
        listOf("data", "images").forEach { rel ->
            val target = File(copied, rel)
            if (target.exists()) target.deleteRecursively()
        }
    }
}

// flutter 工具每次构建会重新生成 GeneratedPluginRegistrant
// （catch Exception），手改会被覆盖。ONNX 插件注册期加载已被
// 厕所版剔除的原生库，抛 UnsatisfiedLinkError（Error 不是
// Exception），不兜住启动就崩。厕所版编译前把 catch 改成
// Throwable 兜住；小屋包库都在，不受影响。
val patchToiletRegistrant by tasks.registering {
    doLast {
        val registrant = file(
            "src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java"
        )
        if (registrant.exists()) {
            val text = registrant.readText()
            val patched = text.replace(
                "catch (Exception e)",
                "catch (Throwable e)",
            )
            if (patched != text) registrant.writeText(patched)
        }
    }
}
tasks.matching {
    it.name == "compileToiletReleaseJavaWithJavac" ||
        it.name == "preToiletReleaseBuild"
}.configureEach {
    dependsOn(patchToiletRegistrant)
}

flutter {
    source = "../.."
}
