# Architecture

- `project.godot`: Godot 4.3 native project, landscape mobile, compatibility renderer.
- `scenes/main.tscn`: root scene.
- `scripts/gravity_zero.gd`: procedural materials/environment, deterministic tower generation, highway segment recycling, custom tapered vehicle mesh, twin engines, rain surface updates, camera, mobile controls, HUD and pure run loop.
- `export_presets.cfg`: Android APK export preset. `.github/workflows/build-apk.yml` provides the CI export pipeline.

All scene assets are generated in Godot at startup; there are no runtime CDN or remote-asset dependencies. City architecture uses deterministic RNG, repeated shared material families and a bounded number of segment roots. Road, city and rain are recycled/updated instead of spawning indefinitely.

Touch input: left half drag steers; right-side hold buttons control thrust, brake, boost and drift. Landscape orientation is intentional. Keyboard controls remain for desktop development.
