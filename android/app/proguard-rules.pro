# Optional ML Kit text scripts (Chinese, Devanagari, Japanese, Korean) are
# compileOnly in google_mlkit_text_recognition. The app only uses the bundled
# Latin recognizer, so R8 must not fail on those missing optional classes.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
