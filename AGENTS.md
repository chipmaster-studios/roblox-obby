# Notes for AI assistants (Claude, ChatGPT/Codex, Cursor, Copilot, etc.)

Read this before changing anything in this repo. It applies to every dev's assistant equally.

Codex, Claude Code and Cursor read this file automatically from the repo root. Only plain
ChatGPT chat (not Codex) needs it pasted into a Project's Instructions.
These are defaults, not rules. The devs decide, and anyone can change this file.

## The project
- **Chipmaster Obby**, a Roblox obby. Repo: `chipmaster-studios/roblox-obby`.
  Roblox group: Chipmaster Studios. Experience 10784215506, place 77953459277729.
- Three lead devs, all equal: James, Nico and Chris. Nobody's AI is the boss of
  anyone else's code.
- Code is plain Luau files that get pasted into Studio (or synced). File name says where it goes:
  `*.server.lua` = Script, `*.client.lua` = LocalScript, plain `.lua` = ModuleScript.
  The folder = the Studio service (`ServerScriptService/`, `ReplicatedStorage/`, `StarterPlayer/StarterPlayerScripts/`).

## Map of the code
| File | What it does |
|---|---|
| `ReplicatedStorage/ObstacleLibrary.lua` | Every obstacle module, Floor 1 and Floor 2. Read its header comment first. |
| `ReplicatedStorage/Levels.lua` | Floor 1 level list (which modules, which params) and spacing/layout. |
| `ReplicatedStorage/Floor2Levels.lua` | Floor 2 level list and layout (built at X=4000). |
| `ReplicatedStorage/Story.lua` | Story text. |
| `ServerScriptService/BuildLevel.server.lua` | Builds Floor 1 from Levels.lua. |
| `ServerScriptService/GameManager.server.lua` | Checkpoints, coins, saving, HUD, respawn, owner tools. |
| `ServerScriptService/Floor2.server.lua` | All of Floor 2: build, saving, HUD, Beacon Engine boss. |
| `ServerScriptService/GiantMouth.server.lua` | The Chipmaster (Floor 1 boss). |
| `ServerScriptService/Companions.server.lua` | Companion characters. |
| `ServerScriptService/Insider.server.lua` | "The Insider" game pass (ID 2116345524). |
| `ServerScriptService/SpawnPlaza.server.lua` | Spawn plaza around the Tower 1 pad: arch + title, companion showcase, Beacon tower landmark. Skips anything that would overlap the course. |
| `ServerScriptService/Ambience.server.lua` | Floor 1 lighting baseline (golden-hour sun, bloom, grade). TowerClient shifts it per tower. |
| `StarterPlayer/StarterPlayerScripts/Music.client.lua` | Background music (Roblox-licensed APM tracks), calm → drive at Tower 3, mute button + M key. |
| `StarterPlayer/StarterPlayerScripts/PlazaFX.client.lua` | Spawn plaza idle motion (statue sway, chevron pulse, glow breathing) + first-view camera framing. Client-only. |
| `FLOOR2-DESIGN.md` | Floor 2 design doc. |
| `RESEARCH-UI-PSYCHOLOGY.md` | UI and player-psychology research, with ideas to build. |
| `tools/gen_floor2.py` | Generates the Floor 2 level list. |
| `OLLAMA-WORKFLOW.md` | Which tasks can go to local Ollama models, and how. `tools/ollama_gen.py` does bulk drafts into `out/` (git-ignored). |

## How we've been doing things
None of this is fixed. It's how the game has been built so far, so follow it by default and
check with your dev (and the team) before going a different way.
- The boss, companions and story are shared work, so talk it over with the team before big changes.
- So far the game is built from plain Parts in code. The team's `RefGames` repo (reference games,
  scripts and resources the team is allowed to use) is fair game to pull from.
- Keep it Roblox-safe: no real-person likeness or anything likely to get moderated.
- Game passes have been cosmetic or convenience only (no skips, speed or flight).
- Be honest about testing: say "untested" unless someone actually played it.
- Publishing and server restarts affect everyone, so give the team a heads-up.
- Keep API keys, cookies and other secrets out of code and commits.

## Live syncing with Rojo
- `default.project.json` maps the repo's scripts into Studio. Install Rojo 7.7.x (the CLI from
  github.com/rojo-rbx/rojo releases, then `rojo plugin install`). Run `rojo serve` in the repo,
  then click Connect in Studio's Rojo plugin. Saved `.lua` files appear in Studio right away.
- `git pull --rebase` before connecting. In a shared Team Create session, the last person to sync
  a file wins, so say in chat before you connect.
- Only the files listed in `default.project.json` are synced. Add a new script there too.
  `Companions`, `ReferralSystem` and the `Workspace/` helpers aren't in it yet.
- Rojo only changes Studio. You still publish from Studio (File → Publish).

## Building obstacles (current conventions)
- Add new obstacles with `def(name, category, tier, defaults, footprint, build)` in
  `ObstacleLibrary.lua`. That keeps levels easy to lay out.
- Every part anchored. Anything that carries a player (moving platforms, ferries) is anchored and
  moved every frame by CFrame with its velocity matched. No hinge or prismatic constraints.
- **Red neon means danger and only danger.** Every lethal part is bright red neon (`Lib.DANGER`);
  nothing else is red neon.
- Every timed hazard flashes or jitters for **0.5 s** before it hits.
- Jumps must be physically makeable: flat or up to +2 studs, gap at most 7; +3 rise, gap at most 6.
  Levels.lua handles spacing.
- Each level keeps its obstacle count, category mix and difficulty tier unless the team decides
  otherwise. Level 1 is the first thing new players see, so keep it gentle.
- Floor 2 lives at X=4000 under `Workspace.Course.Floor2` and uses its own attributes
  (`Floor=2`, `F2CP`, `F2Level`, `F2Coins`…) and DataStore `ObbyFloor2`. Don't mix Floor 1 and
  Floor 2 state.

## Working alongside the other devs
- **`git pull --rebase` before you start and before you push.** Build on top of other people's
  work, never over it.
- Avoid rewriting, reverting or "clean up" someone else's recent change unless your dev asks. If
  something looks broken, point it out (GitHub issue or a message to the team) and let its
  author weigh in.
- Small, focused commits with a plain-English message saying what changed and why.
- Keep edits to the files your task needs. Big refactors of shared files (GameManager,
  ObstacleLibrary) get a heads-up to the team first.
- When you add a new script or module, say which Studio service it goes in.

## Shipping
- Publish only from the group-owned experience (Chipmaster Studios).
- Before publishing: pull, make sure Studio has everyone's latest scripts, play the changed
  levels in Studio (F5), then publish and restart servers from Creator Dashboard.
- Tell the team in chat when you publish and what went out.
