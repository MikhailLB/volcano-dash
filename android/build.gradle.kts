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

    // Pitfalls §2: force every Android library plugin to compile
    // against compileSdk = 36 so plugins that ship with older
    // AAR metadata (webview_flutter_android, flutter_plugin_
    // android_lifecycle, etc.) don't abort the build.
    //
    // Registered here — BEFORE the `evaluationDependsOn(":app")`
    // block below — so the callback attaches while target
    // subprojects are still un-evaluated (pitfalls §7).
    afterEvaluate {
        extensions
            .findByType(com.android.build.gradle.LibraryExtension::class.java)
            ?.apply {
                if ((compileSdk ?: 0) < 36) {
                    compileSdk = 36
                }
            }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
