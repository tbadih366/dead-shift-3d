# DEAD SHIFT 3D

A cinematic first-person horror prototype built in Godot 4, focused on atmosphere, pacing, and reactive in-world storytelling.

## Overview

You play Rook, a night-shift clerk trapped in a convenience store during a violent power event.  
What starts as routine restocking escalates into surveillance dread, stockroom clues, blackout tension, and an escape-driven ending sequence.

This project is designed to showcase:
- Environmental narrative and objective-driven flow
- Real-time scripted horror beats (lights, sound, window scares)
- Interactive props and physical world feedback
- Lightweight first-person combat easter egg (pickup + swing + breakables)

## Features

- Story intro and guided objective system
- Dynamic stockroom encounter chain and clue progression
- Power outage sequence with tension ramps and scare timing
- Front-door lock/exit logic and ending cinematic path
- Physical props with gravity and interaction polish
- Sword easter egg with pickup, hand view model, swing, and hit response
- VHS presentation layer for text, glitches, scare spikes, and blackout mood shifts
- Runtime visualizer toggle (`F9`) for in-engine debugging

## Design Architecture

Dead Shift is organized as a playable slice rather than a loose collection of test scenes:

- `StoryIntro` drives objective state, cinematic beats, dialogue pacing, and the final RUN ending.
- `LevelDressing` builds the store, stockroom, props, clues, breaker panel, doors, windows, breakables, and VHS-filtered asset imports.
- `PlayerController` owns first-person movement, view model state, sword pickup/swing events, and gravity.
- `DialoguePanel` owns HUD prompts, tape profiles, notices, audio stingers, fades, and end-card presentation.
- `tools/scene_probe.gd` validates that core markers exist, gravity props are present, and the stockroom has no suspicious thin dark panels.

## Tech Stack

- Engine: Godot `4.6.2`
- Language: `GDScript`
- Rendering: 3D forward workflow with stylized horror lighting
- Project Type: single-player narrative prototype

## Project Structure

```text
scenes/       Core gameplay scenes
scripts/      Player, story, dressing, UI, and systems logic
assets/       Models, textures, and imported resources
addons/       Editor/runtime helper plugins
tools/        Validation and scene probe scripts
docs/         Publish and workflow notes
```

## Quick Start

1. Install Godot `4.6.x`.
2. Open this folder as a Godot project.
3. Run the main scene from the editor, or use:

```powershell
.\PLAY.bat
```

## Controls

- `WASD` move
- `Mouse` look
- `E` interact / objective actions
- `Shift` sprint
- `LMB` sword swing (after pickup)
- `Esc` release/capture mouse
- `Alt+Enter` fullscreen toggle
- `F9` runtime visualizer

## Validation

Headless project checks:

```powershell
& "C:\Users\EGHI0\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.6.2-stable_win64_console.exe" --headless --path . --script res://tools/ci_validate.gd
& "C:\Users\EGHI0\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.6.2-stable_win64_console.exe" --headless --path . --script res://tools/scene_probe.gd
```

Expected result includes:

```text
CI validate: OK
scene_probe: suspicious_thin_dark_meshes=0
scene_probe: dynamic_rigid_bodies=18
```

## Recommended GitHub Repo Setup (for launch)

When creating the new repo, use:
- Name: `dead-shift-3d`
- Description: `Narrative first-person horror prototype built in Godot 4`
- Topics: `godot`, `godot4`, `horror-game`, `indie-game`, `first-person`, `game-dev`, `3d`

Then pin this README at root and add screenshots/GIFs under `docs/media/` for a stronger portfolio presentation.

## Credits

See [CREDITS.txt](CREDITS.txt) for third-party assets and attribution.
