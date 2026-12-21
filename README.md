# GRAVITY ZERO — NEON DESCENT

Native Godot 4 mobile arcade-racing vertical slice. The main project is the Godot app (`project.godot`); it is not a WebView wrapper. Android export is configured in `export_presets.cfg` and the repository workflow builds a native APK.

## Run
Open this folder with Godot 4.3, press Play, then tap **START DESCENT**. Set the launch scene to `scenes/main.tscn` if needed.

## Phone controls
Landscape orientation. Left thumb drag steers; right-side **THRUST**, **BRAKE**, **BOOST**, and **DRIFT** buttons are pressure-sensitive. Tap the pause control at the top right. Desktop keys remain available for development: WASD/arrows steer and accelerate/brake, Shift boosts, Space drifts, Escape pauses, C cycles camera.

## Current vertical slice
Procedural multilayer night skyline, recycled elevated highway modules, custom tapered racer and twin plasma engines, animated rain, cinematic chase camera, speed/boost/integrity HUD and Android touch controls. This is a playable first slice—not a claim of AAA completion. Traffic, impact-based damage, audio and sustained device performance validation remain follow-up work.

See `docs/ROADMAP.md`, `docs/ART_DIRECTION.md`, `docs/ARCHITECTURE.md`, and `docs/TESTING.md`. Build and test logs run in GitHub Actions; Godot is not installed locally in this environment, so local visual/device verification is not available.
