# The native side of ONNX Runtime (the scanner's text reader) looks up these
# classes, constructors and fields by name. Without this rule the scanner works
# in debug builds and fails on every photo in release builds.
-keep class ai.onnxruntime.** { *; }
