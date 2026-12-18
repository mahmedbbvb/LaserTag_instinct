allprojects {
    repositories {
        google()
        // Google's published copy of Maven Central, tried first. Maven Central
        // itself answers shared CI machines with HTTP 429 often enough that a
        // build fails for no reason of ours; this mirror serves the same
        // artifacts and Gradle falls through to the real thing if it lacks one.
        maven { url = uri("https://maven-central.storage-download.googleapis.com/maven2/") }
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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
