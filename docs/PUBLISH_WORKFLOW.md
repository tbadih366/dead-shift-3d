# Dead Shift — publish workflow

This document is a **practical release program** for a small commercial Godot title. It does not pretend that “industry grade” is a single patch: it is **scope control + iteration + gates** until each gate is green.

## 0. Define “done” for *this* game

Write down (one page) for *Dead Shift*:

- **Pillar**: what the player should feel in the first 60 seconds and at the ending.
- **Audience / platform**: Windows only vs macOS/Linux; min GPU; target 60 FPS at which resolution.
- **Scope freeze**: what you will **not** do before 1.0 (e.g. no new endings, no new biome).
- **Definition of Done**: e.g. “no script errors in a full playthrough”, “all three endings reachable”, “credits roll”, “boot → menu → load → quit works”.

Revisit this page when tempted to expand scope.

## 1. Engineering gates (automate what you can)

### 1.1 Continuous integration (CI)

On every push / PR, the repo runs GitHub Actions (see `.github/workflows/ci.yml`):

1. Download Godot **4.6.x** (matches `project.godot` features).
2. `godot --headless --path . --import --quit` — warms imports, catches broken references early.
3. `godot --headless --path . -s res://tools/ci_validate.gd` — fails if critical scenes/resources are missing or `main.tscn` does not load as a `PackedScene`.
4. `godot --headless --path . --quit-after …` — boots the configured main scene for a few seconds without hanging CI.

**Local:** install Godot 4.6.x, then from the project root:

```text
Godot.exe --headless --path . --import --quit
Godot.exe --headless --path . -s res://tools/ci_validate.gd
Godot.exe --headless --path . --quit-after 180 --display-driver headless --audio-driver Dummy
```

### 1.2 Export presets and builds

Your `.gitignore` currently lists `export_presets.cfg`. That is fine for **solo** work if you never lose the file, but for **publish + CI** you usually want one of:

- **Track** `export_presets.cfg` with **no secrets** (paths like `./export/DeadShift.exe` are fine), or  
- Keep it private but add a **`export_presets.cfg.example`** and document how to copy it in CI.

Release build checklist:

- [ ] `Project → Export…` has a **Release** preset; debug features off.
- [ ] Version in `project.godot` (`config/version`) matches store build.
- [ ] One clean export folder; smoke-run the `.exe` on a machine that never had the repo.
- [ ] Confirm **third-party licenses** ship (Kenney packs already include `License.txt` under `assets/models/...`).

## 2. Gameplay and narrative QA (human gates)

Use a **matrix** (build × route × platform). Minimum for Dead Shift:

| Build | Boot menu | New game | Mid-game save N/A | Ending A | Ending B | Ending C |
|------|-------------|----------|-------------------|----------|----------|----------|
| Release |  |  |  |  |  |  |

For each cell: “no errors in Output”, “no soft-lock”, “frame time acceptable”.

## 3. “Industry grade” assets (realistic pipeline)

Art quality is mostly **direction + consistency + iteration**, not raw poly count.

- **Look bible**: reference moodboard + 10 palette rules + one poster frame you want the game to match.
- **Master materials**: few shared shaders; avoid one-off materials per prop where possible.
- **Audio pass**: loudness targets, footstep layers, UI clicks, mix bus (music −6 to −10 dB under VO/SFX depending on taste).
- **Performance budget**: target MS per frame; use Profiler on worst scene; fix top 3 spikes only, repeat.

## 4. Store / distribution readiness

Even for itch.io:

- [ ] Store page: GIF/video, capsule art, short honest description.
- [ ] Credits file: see repository `CREDITS.txt` (extend with fonts/audio you add later).
- [ ] Privacy: if you have no analytics, say so; if you add Steamworks, update policy.
- [ ] Support contact or forum link.

## 5. Ship day

- Tag release `v0.3.0` (or your version).
- Upload build + release notes (player-facing, not dev diary).
- Keep one previous build archived for rollback.

## 6. After launch

- Crash reports / player feedback triage (one backlog column “next patch”).
- Hotfix process: cherry-pick → CI green → rebuild → re-upload.

---

**Bottom line:** treat “publish-ready” as **all gates green**, not “every possible feature”. CI handles **regression**; humans handle **fun** and **taste**.
