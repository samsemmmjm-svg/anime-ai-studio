# PROJECT ABYSS

Native Godot 4.3 first-person underwater survival-horror project. Built for Android using the Mobile-compatible GL Compatibility renderer (no web runtime).

## Run locally
Install Godot 4.3, open this folder, and run `scenes/main.tscn`. Desktop controls: WASD, mouse, E interact, F flashlight, Shift sprint, C crouch, Esc pause. Android uses landscape touch-look, movement touch zone, and on-screen actions.

## Android build
The GitHub Actions workflow `.github/workflows/build-apk.yml` imports the project, installs Android API 34/build tools and Godot 4.3 export templates, then produces `build/PROJECT_ABYSS_NATIVE.apk`. Every workflow run uploads the APK artifact. Push a version tag (`v1.0.0` for example) to publish it as a GitHub Release asset. For a stable private signing identity set repository secret `ANDROID_KEYSTORE_PASSWORD`; absent that secret, CI creates a temporary key (not suitable for updating an existing Play Store install).

## Notes
Materials and geometry are generated procedurally at runtime, so missing CC0 texture downloads never block the build. Optional downloaded texture assets are kept in `assets/textures/`. This is a playable vertical-slice foundation: connected station compartments, mobile controls, environmental horror event, stalking AI, hide interactions, collectible logs, generator objective, escape ending, and pause/death/victory flows.
