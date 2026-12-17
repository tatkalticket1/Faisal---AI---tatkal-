# Build Android APK and Windows EXE

This project now includes a GitHub Actions workflow at `.github/workflows/build.yml`.
It builds both targets on their appropriate runners and publishes downloadable build artifacts.

## Easiest route (online build)

1. Create a **private** GitHub repository.
2. Upload the contents of this project folder to the repository root (including `.github`).
3. Open the repository's **Actions** tab and run **Build Faisal AI Tatkal** (or push to `main`).
4. When both jobs finish, open that workflow run and download:
   - `faisal-ai-tatkal-android-apk` — the release APK.
   - `faisal-ai-tatkal-windows-exe` — ZIP containing the EXE and required runtime files.

Do not add API secrets to the repository. Provider master credentials belong on a secure server, not in source code or an APK.

## Build locally

### Android (Windows, macOS or Linux)

Install Flutter SDK and Android Studio/Android SDK, then run:

```bash
scripts/build_android.sh
```

Output: `build/app/outputs/flutter-apk/app-release.apk`.

### Windows desktop

On Windows, install Flutter and Visual Studio with **Desktop development with C++**, then run PowerShell:

```powershell
.\scripts\build_windows.ps1
```

Output folder: `build\windows\x64\runner\Release`. Share the whole folder or the generated ZIP; the EXE alone is not sufficient.

## Build status

The current chat execution environment does not include Flutter, Android SDK, or Visual Studio C++ build tools. Therefore APK/EXE binaries cannot be compiled or verified here. The workflow automates compilation on GitHub-hosted build machines; it does not mean a build has already run.
