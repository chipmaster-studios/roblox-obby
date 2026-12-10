# House rules for AI assistants (Claude, ChatGPT/Codex, Cursor, Copilot, etc.)

Read this before changing anything in this repo. It applies to every dev's assistant equally.

**Using ChatGPT?** It won't read this file on its own. Make a ChatGPT **Project** for Chipmaster
Obby and paste this whole file into the Project's **Instructions** (or upload it as a Project
file). Re-paste it when it changes. Codex, Cursor and Claude Code pick it up automatically.
The humans on the team decide; these rules are what we've agreed so far. If a rule seems wrong,
say so to your dev instead of quietly ignoring it.

## The project
- **Chipmaster Obby**, a Roblox obby. Repo: `chipmaster-studios/roblox-obby`.
  Roblox group: Chipmaster Studios. Experience 10783706551, place 130363175351787.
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
| `ServerScriptService/Insider.server.lua` | "The Insider" game pass (ID 2117431340). |
| `FLOOR2-DESIGN.md` | Floor 2 design doc. |
| `tools/gen_floor2.py` | Generates the Floor 2 level list. |

## Hard rules (don't break these)
1. **Don't change the boss, the companions, the story, or moderation decisions** unless your dev
   explicitly asks for that specific change.
2. **No paid assets, no external/uploaded sounds, no free-model inserts.** Build from plain Parts in code.
3. **No real-person likeness** and nothing that risks Roblox moderation.
4. **Monetization stays fair:** no level skips, no speed or gravity boosts, no flight for buyers.
   Cosmetics and convenience only.
5. **Never say something is "tested" unless a human played it.** Say "untested" or "compiles".
6. **Don't publish to Roblox or restart servers** unless your dev tells you to, and tell the team
   (see "Shipping" below).
7. **Never paste secrets** (API keys, cookies, `.ROBLOSECURITY`) into code, commits or chat.

## Building obstacles
- Add new obstacles with `def(name, category, tier, defaults, footprint, build)` in
  `ObstacleLibrary.lua`. Don't build obstacles ad hoc inside level files.
- Every part anchored. Anything that carries a player (moving platforms, ferries) is anchored and
  moved every frame by CFrame with its velocity matched. No hinge or prismatic constraints.
- **Red neon means danger and only danger.** Every lethal part is bright red neon (`Lib.DANGER`);
  nothing else is red neon.
- Every timed hazard flashes or jitters for **0.5 s** before it hits.
- Jumps must be physically makeable: flat or up to +2 studs, gap at most 7; +3 rise, gap at most 6.
  Levels.lua enforces spacing; don't bypass it.
- Each level keeps its obstacle count, category mix and difficulty tier unless the team decides
  otherwise. Level 1 is the first thing new players see, so keep it gentle.
- Floor 2 lives at X=4000 under `Workspace.Course.Floor2` and uses its own attributes
  (`Floor=2`, `F2CP`, `F2Level`, `F2Coins`…) and DataStore `ObbyFloor2`. Don't mix Floor 1 and
  Floor 2 state.

## Working alongside the other devs
- **`git pull --rebase` before you start and before you push.** Build on top of other people's
  work, never over it.
- Don't rewrite, revert or "clean up" someone else's recent change unless your dev asks. If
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
