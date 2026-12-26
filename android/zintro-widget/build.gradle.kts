import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
    id("maven-publish")
    id("signing")
}

group = "space.zintro"
version = "1.1.5"

android {
    namespace = "space.zintro.widget"
    compileSdk = 36

    defaultConfig {
        minSdk = 24
        consumerProguardFiles("consumer-rules.pro")
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    testOptions {
        unitTests.isReturnDefaultValues = true
    }

    publishing {
        singleVariant("release") {
            withSourcesJar()
            withJavadocJar()
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

dependencies {
    implementation("androidx.activity:activity-ktx:1.9.3")
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.webkit:webkit:1.12.1")

    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20240303")
}

afterEvaluate {
    publishing {
        publications {
            create<MavenPublication>("release") {
                from(components["release"])
                artifactId = "zintro-widget"
                groupId = "space.zintro"
                version = project.version.toString()
                pom {
                    name.set("Zintro Widget SDK")
                    description.set("Native Android host for the ZinTro support widget.")
                    url.set("https://doc.zintro.space/widget-sdk")
                    licenses {
                        license {
                            name.set("MIT License")
                            url.set("https://opensource.org/licenses/MIT")
                        }
                    }
                    developers {
                        developer {
                            id.set("zintro")
                            name.set("ZinTro")
                            email.set("zintro@zintrust.com")
                        }
                    }
                    scm {
                        connection.set("scm:git:https://github.com/zintro-space/zintro-sdk.git")
                        developerConnection.set("scm:git:ssh://git@github.com/zintro-space/zintro-sdk.git")
                        url.set("https://github.com/zintro-space/zintro-sdk")
                    }
                }
            }
        }
        repositories {
            maven {
                name = "Central"
                url = uri(
                    providers.environmentVariable("MAVEN_RELEASE_URL").orElse(
                        "https://ossrh-staging-api.central.sonatype.com/service/local/staging/deploy/maven2/"
                    ).get()
                )
                credentials {
                    username = providers.environmentVariable("MAVEN_CENTRAL_USERNAME").orNull
                    password = providers.environmentVariable("MAVEN_CENTRAL_PASSWORD").orNull
                }
            }
        }
    }
    signing {
        val signingKey = providers.environmentVariable("MAVEN_SIGNING_KEY").orNull
        val signingPassword = providers.environmentVariable("MAVEN_SIGNING_PASSWORD").orNull ?: ""
        if (!signingKey.isNullOrBlank()) {
            useInMemoryPgpKeys(signingKey, signingPassword)
            sign(publishing.publications["release"])
        }
    }
}
