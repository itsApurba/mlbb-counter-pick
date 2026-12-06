# mlbb-counter-pick

An Android app (Flutter) with a floating bubble: tap it during the Mobile Legends draft and Gemini reads the screen and suggests counter picks for your lane.

See [docs/PLAN.md](docs/PLAN.md). Your Gemini key is entered in the app and never stored in this repository.

## Status

Step 1: Settings screen (Gemini key, model picker, "Test key") and automatic signed builds.

## Install

Open the [latest release](https://github.com/itsApurba/mlbb-counter-pick/releases/latest) on your phone, download the `.apk`, and open it. Android will ask you to allow installing apps from your browser or file manager the first time.

## Development

- `flutter analyze` and `flutter test` run on every pull request, together with a release APK build.
- Every push to `main` publishes a GitHub Release `v0.1.<run number>` with the signed APK.
- Release signing uses the repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. Local builds without them are signed with the debug key.
