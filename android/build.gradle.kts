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
    afterEvaluate {
        if (project.hasProperty("android")) {
            val androidExt = project.extensions.findByName("android")
            if (androidExt is com.android.build.gradle.LibraryExtension) {
                // Only enforce compileSdk 34 for Firebase plugins to fix lStar attribute error
                // Allow other plugins (like sqflite) to use higher SDK versions
                val firebasePlugins = listOf(
                    "firebase_core",
                    "firebase_auth", 
                    "firebase_messaging",
                    "firebase_installations",
                    "firebase_storage",
                    "cloud_firestore"
                )
                
                if (project.name in firebasePlugins) {
                    if (androidExt.compileSdk == null || androidExt.compileSdk!! < 34) {
                        androidExt.compileSdk = 34
                    }
                }
                
                if (androidExt.namespace == null) {
                    androidExt.namespace = "com.${project.name.replace("-", "_")}"
                }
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
