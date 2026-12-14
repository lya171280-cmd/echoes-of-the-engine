# Changelog

## 1.0.0 — 2026-12-14

First complete release.

### Game
- Endless run: procedural walls, shard clusters, combo multiplier, speed ramp, distance meter.
- Boss fight: *The Fracture* with a health bar and damage derived from relay stats.
- Three hearts with invulnerability frames, screen shake and hit flash.
- The Relay screen: seven-engine story cards + the live 16×7 world map.
- Settings: sound toggle, progress summary, erase-progress confirmation.
- Portable JSON save (best score, shards, victories, runs, mute, tutorial).
- Procedural audio: 8 synthesised sounds + looping pad, no external assets.
- Keyboard, mouse and touch input; auto-pause on focus loss; letterboxed scaling.

### Build
- `build_apk.sh`: one command → signed, zipaligned APK using the official LÖVE runtime.
- Automated self-test harness that walks every scene and screenshots it.
- All 12 Lua files syntax-checked through LÖVE's loader.
