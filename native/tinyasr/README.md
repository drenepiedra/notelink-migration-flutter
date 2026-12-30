# TinyASR for the offline dictation (Android)

[TinyASR](https://github.com/dkaraush/tinyasr) (Apache 2.0, see `LICENSE`) turns speech into text on the phone.

- `build.sh` rebuilds `android/app/src/main/jniLibs/*/libnotelink_asr.so`. The app build uses the committed files and needs no Rust.
- `notelink-alternatives.patch` is our only change to the engine: it exposes the readings it hesitated between. `lib/core/dictation_text.dart` uses them to give back the zero that "taxi ocho mil" loses ("Taxi 800").
- The model is not in the app: `lib/services/offline_dictation.dart` downloads it on first use (33 MB) from the same commit as the engine. If you change the commit, change both, with the new checksums.
