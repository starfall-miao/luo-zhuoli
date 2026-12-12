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
subprojects {
    project.evaluationDependsOn(":app")
    afterEvaluate {
        // 部分插件（如旧版 file_picker）以较低 compileSdk 编译，
        // 而其依赖要求 36 —— 统一强制提升，避免 checkReleaseAarMetadata 失败。
        @Suppress("UNCHECKED_CAST")
        val androidExt = extensions.findByType(com.android.build.api.dsl.CommonExtension::class.java)
        if (androidExt != null && (androidExt.compileSdk ?: 0) < 36) {
            androidExt.compileSdk = 36
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
