# Text reader of the scanner (Android)

`SheetReader.kt` runs two models with ONNX Runtime, offline:

- `android/app/src/main/assets/ocr/detect.onnx`: finds the text (PP-OCRv6 det small).
- `android/app/src/main/assets/ocr/read.onnx`: reads each piece (PP-OCRv6 rec small), cut down to
  the letters of Spanish, English and the other western European languages.

Both come from PaddleOCR (Apache 2.0), in the ONNX version of the `rapidocr` 3.10.1 package on PyPI,
and are stored in half precision. To make them again:

    pip install rapidocr==3.10.1 onnxruntime onnx
    python native/ocr/prepare_models.py
