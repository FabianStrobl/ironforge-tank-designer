# IronForge: Tank Designer

Android-only 3D tank-building and combat sandbox prototype built with **Godot 4.3 and GDScript**.

## Milestone 1

- Industrial main menu with a rotating hangar tank, warm spotlights, and dust particles
- Scenario selector with Proving Grounds playable; Desert and Crossroads cards reserved for Milestone 4
- Tank garage with hull, turret, armor, tracks, engine, gun, and cosmetic controls
- Live weight, power-to-weight, top-speed, ground-pressure, muzzle-velocity, and reload estimates
- Effective-armor heatmap, era presets, symmetry toggle, undo/redo, and JSON blueprint save/load/export
- Proving Grounds and infinite flat sandbox environments
- Differential tracked driving, mud slowdown, slope traction, suspension motion, recoil, turret aiming, and cannon fire
- Targets at 100m, 250m, 500m, and 800m with angle-dependent penetration and ricochet results
- Touch throttle/steering joystick, touch aim pad, fire, scope, gears, pause, and instant return to the garage
- Graphics, controls/audio, and sandbox cheat settings persisted to app storage
- Synthesized engine, cannon, and UI audio

## Run in the editor

Open `project.godot` with Godot 4.3 or newer and press F6/F5, or run:

```bash
godot --path .
```

The project uses the Compatibility renderer for broad Android device support. A landscape display is recommended.

## Android APK

Install Godot 4.3, its Android export templates, a JDK, and the Android SDK. Then export a debug APK:

```bash
godot --headless --path . --export-debug "Android" build/ironforge-debug.apk
```

The Android preset uses package ID `com.ironforge.tankdesigner`, minimum SDK 23, target SDK 34, and landscape orientation. Release signing is not configured; `build/` and APK files are ignored by git.

## Controls

- **Garage:** drag to orbit, pinch to zoom, use the category drawer and sliders
- **Battle:** left joystick drives and steers, right joystick aims, **FIRE** shoots
- **Scope:** toggles a 4x camera view
- **Designer:** returns immediately to the garage with the current blueprint
- **II / Escape:** pause menu

## Project layout

```text
project.godot
main.tscn
export_presets.cfg
assets/audio/
scripts/
  main.gd              Application flow, UI, cameras, shells
  game_state.gd        Blueprints, settings, cheats, undo/redo
  tank_factory.gd      Procedural tank meshes and performance estimates
  tank_controller.gd   Tracked movement, aiming, recoil, ammo
  world_builder.gd     Hangar environments and proving grounds
  ballistics.gd        Penetration, effective armor, ricochet
  touch_joystick.gd    Mobile touch input
  ui_factory.gd        Industrial UI theme and controls
```
