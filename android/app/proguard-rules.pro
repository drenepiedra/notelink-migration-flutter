# Optional ML Kit text scripts (Chinese, Devanagari, Japanese, Korean) are
# compileOnly in google_mlkit_text_recognition. The app only uses the bundled
# Latin recognizer, so R8 must not fail on those missing optional classes.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# ML Kit finds its parts by class name and creates them with their empty
# constructor. R8 full mode (the default since Android Gradle Plugin 8) removes
# that constructor because the libraries' own rules only keep the class, and
# then every photo fails in release builds while debug builds work.
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    <init>();
}
