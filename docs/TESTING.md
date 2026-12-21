# Testing

## Available checks
- Godot 4.3 headless editor import and five-second scene startup smoke test run in `.github/workflows/build-apk.yml`.
- Android APK export runs in the same workflow.
- `gdlint scripts/gravity_zero.gd` can be used locally for GDScript syntax/style checks; long lines are currently intentionally compact and may trigger style warnings.

## Verification boundary
Godot is not installed locally in this workspace and the release binary download failed, so no local engine run, visual inspection, touch-device validation or FPS measurement is claimed. A successful CI import/export is required before distributing an APK. Real phone screenshots and touch testing are needed to assess rendering and layout.

## Feedback screenshots
Please provide (1) menu at phone landscape resolution, (2) rear chase view at moderate speed with HUD/touch controls, and (3) the same view during boost. Include phone model, Android version and any visible error text.
