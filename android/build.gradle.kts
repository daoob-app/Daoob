allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// The Moyasar plugin is compiled against Android 33, but the libraries it
// uses need 34 or newer, so the build refuses to run. Raise only that
// plugin to 36. This block must stay ABOVE the evaluationDependsOn block
// further down, or Gradle fails with "project is already evaluated".
subprojects {
    afterEvaluate {
        if (project.name == "moyasar") {
            extensions.findByName("android")?.let { android ->
                (android as com.android.build.gradle.BaseExtension)
                    .compileSdkVersion(36)
            }
        }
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
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
