allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

// 部分插件（如旧版 file_picker）以较低 compileSdk 编译，
// 而其依赖（flutter_plugin_android_lifecycle 等）要求 36 ——
// 统一强制提升，避免 checkReleaseAarMetadata 失败。
// 注意：本块必须位于下方 evaluationDependsOn 块之前注册；
// 后者会立即触发 :app 求值，之后再注册 afterEvaluate 会抛
// "Cannot run Project.afterEvaluate(Action) when the project is already evaluated"。
subprojects {
    afterEvaluate {
        val androidExt = extensions.findByType(com.android.build.api.dsl.CommonExtension::class.java)
        if (androidExt != null && (androidExt.compileSdk ?: 0) < 36) {
            androidExt.compileSdk = 36
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
