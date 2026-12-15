# Movie Recap App (Flutter + Android)

This archive contains the project structure and starter implementations for **Movie_recap_app**.

## Before Building
1. Place your ONNX voice model at:
   `android/app/src/main/assets/nara_voice.onnx`
2. Configure your Android SDK / NDK / Media3 & FFmpeg / ONNX Runtime dependencies in `android/app/build.gradle.kts` as needed for your target environment.
3. Add your Gemini API key configuration securely (e.g., `--dart-define=GEMINI_API_KEY=...` or environment/config).
4. Run:
   ```bash
   flutter pub get
   flutter gen-l10n
   flutter run
   ```
