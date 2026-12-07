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
}

// Keep every plugin compatible with the SDK/NDK versions installed on this
// build machine. Runs once every project's android block has been evaluated.
gradle.projectsEvaluated {
    subprojects.forEach { subproject ->
        val androidExt = subproject.extensions.findByName("android") ?: return@forEach
        try {
            androidExt.javaClass.methods
                .firstOrNull { it.name == "setNdkVersion" }
                ?.invoke(androidExt, "27.1.12297006")
        } catch (_: Throwable) {
            // Ignore: plugin is not an Android project or uses another DSL.
        }
        try {
            val setString = androidExt.javaClass.methods.firstOrNull {
                it.name == "setCompileSdkVersion" &&
                    it.parameterTypes.size == 1 &&
                    it.parameterTypes[0] == String::class.java
            }
            if (setString != null) {
                setString.invoke(androidExt, "android-36")
            } else {
                androidExt.javaClass.methods.firstOrNull {
                    it.name == "setCompileSdkVersion" &&
                        it.parameterTypes.size == 1 &&
                        it.parameterTypes[0] == Int::class.javaPrimitiveType
                }?.invoke(androidExt, 36)
            }
        } catch (_: Throwable) {
            // Ignore: plugin may already be compiled against another SDK.
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
