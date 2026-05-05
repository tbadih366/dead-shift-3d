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
- Runtime visualizer toggle (`F9`) for in-engine debugging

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

Headless startup check:

```powershell
& "C:\Users\EGHI0\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.6.2-stable_win64_console.exe" --headless --path . --quit
```

Expected result includes:

```text
Godot Engine v4.6.2.stable...
```

## Recommended GitHub Repo Setup (for launch)

When creating the new repo, use:
- Name: `dead-shift-3d`
- Description: `Narrative first-person horror prototype built in Godot 4`
- Topics: `godot`, `godot4`, `horror-game`, `indie-game`, `first-person`, `game-dev`, `3d`

Then pin this README at root and add screenshots/GIFs under `docs/media/` for a stronger portfolio presentation.

## Credits

See [CREDITS.txt](C:/Users/EGHI0/Projects/dead-shift-3d/CREDITS.txt) for third-party assets and attribution.

---

If you want, I can also generate a matching `LICENSE`, `CONTRIBUTING.md`, and a one-click release checklist so the repo looks fully production-ready on GitHub.
