# Ollama Integration Workflow

## Optional local research profile

See the [eight-game comparison](research/area51/README.md#run-it-locally) for setup and a table-reading test. The optional `chip-research` profile uses Qwen3.8 27B. Use `ollama run chip-research` for chat or `python tools/ollama_gen.py --model chip-research --prompt "Suggest a one-variable co-op replay test." --out out/research` for a draft. It has no web access through these scripts. Calculate metrics with Python and review its conclusions.

## Overview

Chipmaster Obby (`chipmaster-studios/roblox-obby`) is built with Claude Code and Codex. Ollama can run two local models on a dev machine:

| Model | Size | Strength | Speed |
|---|---|---|---|
| `qwen3:30b` | 18 GB | Better reasoning and Luau structure | Slower |
| `qwen3:8b` | 5.2 GB | Short text, simple edits | Fast |

**Goal:** move routine, low-risk work to the local models. That saves Claude/Codex usage and lets you work offline. Anything that can break the live game stays on Claude/Codex.

Local models run on your own machine and cost nothing per call. They are also more likely to use outdated or invented Roblox APIs. Treat everything they write as a draft until it has been reviewed (see **Review and Safety Protocol**).

## Task Delegation Matrix

- **Good for local models:** boilerplate Luau (new obstacle skeletons using a def() pattern), HUD layouts, Floor 2 level lists, TikTok story drafts, captions and hashtags, commit messages.
- **Keep on Claude/Codex:** anything that drives Roblox Studio (playtests, screenshots, recording), multi-file refactors, physics code (e.g., the galloping bridge), server security code (e.g., steal checks).

### Decision matrix

| Task | Use | Why |
|---|---|---|
| Commit message from a diff | `qwen3:8b` | Short, low risk |
| TikTok captions and hashtags | `qwen3:8b` | Short text, quick to iterate |
| TikTok story drafts (PG, original) | `qwen3:30b` | Needs better narrative quality |
| Floor 2 level list variants | `qwen3:30b` | Structured Lua tables, has to follow layout rules |
| New obstacle skeleton with `def(name, category, tier, defaults, footprint, build)` | `qwen3:30b`, then Claude/Codex review | Boilerplate is fine; API use needs checking |
| HUD layout (ScreenGui, frames, labels) | `qwen3:30b`, then Claude/Codex review | Layout is fine; check the property names |
| Anything that drives Studio (playtest, screenshots, recording) | Claude/Codex only | Needs the Studio connection tools |
| Multi-file refactor (GameManager, ObstacleLibrary, Floor2) | Claude/Codex only | Cross-file reasoning; shared files |
| Physics or moving platforms (anchored, CFrame, velocity-matched) | Claude/Codex only | Easy to get subtly wrong; affects game feel |
| Server security (steal checks, remotes, DataStore, ownership) | Claude/Codex only | Exploits and data loss |

### Quick rules

1. **Is it text that never runs as code?** Use `qwen3:8b`, or `qwen3:30b` if quality matters.
2. **Is it Luau confined to a single file that follows an existing pattern?** Draft with `qwen3:30b`, then review with Claude/Codex.
3. **Does it touch Studio, physics, security, saving, or more than one file?** Use Claude/Codex only.
4. **Bulk job (5+ similar outputs)?** Generate with the Method 2 script, then have Claude/Codex review the best few.
5. **Unsure?** Use Claude/Codex.

### Combining them

- **Local drafts, Claude/Codex finishes.** `qwen3:30b` writes a `def()` skeleton, then Claude/Codex fixes the API calls and wires it into `Levels.lua`.
- **Claude/Codex specs, local fills in.** Claude/Codex writes the format and rules once (for example, one sample level entry), then the Method 2 script generates 10 variants from it.
- **Local picks from many drafts.** `qwen3:8b` writes 20 caption options, and a human picks 3.

## Setup Instructions

Run these once per machine.

1. Check that Ollama is installed and both models are present:

```powershell
ollama list
```

If either model is missing:

```powershell
ollama pull qwen3:30b
```

```powershell
ollama pull qwen3:8b
```

2. Check that the API is reachable:

```powershell
(Invoke-RestMethod http://localhost:11434/api/tags).models.name
```

3. Check that the Codex CLI is installed:

```powershell
codex --version
```

4. Pull the repo before doing anything:

```powershell
git pull --rebase
```

5. Hardware: `qwen3:30b` needs about 18 GB of free RAM/VRAM. If it is slow or fails to load, use `qwen3:8b` for that task, or move the task to Claude/Codex.

## Method 1: Codex CLI on Ollama

This runs Codex against the local model. It uses no ChatGPT quota and works in the same repo.

> **Status (tested 2026-12-12 on James's machine): not working out of the box.** Two problems:
> 1. Plain `codex --oss` fails with "No default OSS provider configured". You must add `--local-provider ollama`.
> 2. Codex sends about **82,000 tokens** per request (its own instructions, tools and AGENTS.md), but Ollama's default context is **4,096 tokens**, so every request is rejected. Raising the context (for example, setting the `OLLAMA_CONTEXT_LENGTH` environment variable to `131072` and restarting Ollama) needs far more memory and makes each reply slow, especially on `qwen3:30b`.
>
> Until someone gets this running acceptably, **use Method 2** for local-model work.

### Start it

From the repo root (if `codex` isn't on PATH, a WinGet install puts it under `%LOCALAPPDATA%\Microsoft\WinGet\Packages\OpenAI.Codex_*\`):

```powershell
codex --oss --local-provider ollama -m qwen3:30b
```

For fast, simple jobs:

```powershell
codex --oss --local-provider ollama -m qwen3:8b
```

### First message to paste in every session

```
Read AGENTS.md first and follow it. You are running on a local model.
Only do the single task below. Edit only the file I name. Do not commit, do not push,
do not touch GameManager, Floor2.server.lua, or any server security code.
If you are unsure about a Roblox API, write "-- VERIFY API:" above that line instead of guessing.
Task: <your task here>
```

### Good uses

- Add an obstacle skeleton to `ReplicatedStorage/ObstacleLibrary.lua` with `def()`.
- Draft a new Floor 2 level entry in `ReplicatedStorage/Floor2Levels.lua`.
- Write a commit message for the staged diff.

### After it finishes

```powershell
git diff
```

Read every changed line. If the change touches Luau, follow **Review and Safety Protocol** before committing.

## Method 2: tools/ script calling Ollama API

Use this for bulk jobs, such as 10 TikTok stories or several level-list variants. [`tools/ollama_gen.py`](tools/ollama_gen.py) sends a prompt (plus an optional file) to `http://localhost:11434/api/generate` and writes each reply to `out/`. It needs only Python's standard library, and it turns qwen3's thinking mode off and strips any leftover `<think>` blocks.

### Run it

10 story drafts:

```powershell
python tools/ollama_gen.py --model qwen3:30b --prompt-file tools/prompts/story.txt --count 10 --out out/stories
```

Captions for one of those stories:

```powershell
python tools/ollama_gen.py --model qwen3:8b --prompt "Write 5 short TikTok captions and hashtags for this story." --context out/stories/01.md --out out/captions
```

Level variants from an existing file:

```powershell
python tools/ollama_gen.py --model qwen3:30b --prompt "Write 3 alternative entries for Level 11 in the same format. Output only Lua tables." --context ReplicatedStorage/Floor2Levels.lua --count 3 --out out/levels
```

Tested 2026-12-12: `qwen3:8b` wrote one 125-word story in about 100 s. It worked, but the writing was flat, so use `qwen3:30b` for stories you plan to post. If accented characters look garbled in the terminal, open the file in an editor instead: it is saved as UTF-8.

### Rules

- Output goes to `out/`, which is git-ignored. Generated drafts never go straight into the repo.
- Copy only the reviewed, chosen output into real files.
- Reusable prompts go in `tools/prompts/`.

## Example Prompts for Local Models

### Obstacle skeleton (`qwen3:30b`)

```
Read this file's header comment and the existing def() calls. Write ONE new obstacle using
def(name, category, tier, defaults, footprint, build) in the same style.
Name: spinning_gear_steps. Category: TIMING. Tier: 2.
Rules: every part Anchored = true. Anything that carries a player is moved by CFrame every
frame with AssemblyLinearVelocity matched. No HingeConstraint or PrismaticConstraint.
Lethal parts use Lib.DANGER (red neon); nothing else is red neon. Every timed hazard flashes
for 0.5 s before it hits. Jumps: flat or up to +2 studs with gap <= 7; +3 rise with gap <= 6.
Output only the Luau for the def() call. Mark any API you are not certain of with -- VERIFY API:
```

### Floor 2 level list variant (`qwen3:30b`)

```
Here is Floor2Levels.lua. Write 3 alternative entries for Level 11 that keep the same
obstacle count, category mix and difficulty tier, use only module names already used in
this file, and keep the same table format. Output only the Lua tables.
```

### HUD layout (`qwen3:30b`)

```
Write a LocalScript that builds a ScreenGui showing: coins (top left), current level (top
center), and a small mute button (top right). Use UDim2 scale for positions, UICorner on
frames, TextScaled labels. Orange/yellow accent colors only; no red. Do not create any
RemoteEvents or read DataStores. Mark uncertain APIs with -- VERIFY API:
```

### TikTok story draft (`qwen3:30b`)

This prompt is saved as [`tools/prompts/story.txt`](tools/prompts/story.txt).

```
Write an original, PG, first-person "Am I the jerk?" story, 110-130 words, about a
misunderstanding with a sibling or roommate. Start with a strong hook sentence. End with
"Am I the jerk for ...?" No real names, brands, or real people. Do not copy any existing post.
Output only the story text.
```

### Captions and hashtags (`qwen3:8b`)

```
Write 5 TikTok captions (under 100 characters each) for this story, each ending with a
question that invites comments. Then give 5 hashtags including #roblox and #storytime.
```

### Commit message (`qwen3:8b`)

```
Write a git commit message for this diff: a short imperative subject line under 60
characters, then 2-4 plain-English lines saying what changed and why.
```

## Review and Safety Protocol

**Main risk:** local models often use outdated, deprecated, or invented Roblox APIs (wrong property names, old services, made-up methods). The code can look right and still fail or misbehave in Studio.

### Required steps before merging local-model code

1. **Search for flagged lines.** Resolve every `-- VERIFY API:` line:

```powershell
git diff | Select-String "VERIFY API"
```

2. **Claude/Codex review is required** for any code that touches:
   - Roblox Studio behavior (anything you will playtest),
   - physics or moving parts (CFrame, velocity, platforms, pendulums),
   - server security (RemoteEvents, steal or ownership checks, DataStores, purchases).

   Paste this to Claude/Codex:

```
Review this diff written by a local model. Check every Roblox API call is current and real,
all parts are anchored, movers are CFrame-driven with matched velocity, no constraints,
red neon only for lethal parts, 0.5 s telegraph on timed hazards, and no server trust of
client input. Fix problems with minimal edits and list what you changed.
```

3. **Playtest in Studio (F5)** on the affected levels. Do not say "tested" unless someone actually played it.
4. **The human dev approves** the pull request before merging.

### Checklist (copy into the pull request description)

```
- [ ] Written with local model: qwen3:30b / qwen3:8b (circle one)
- [ ] No "VERIFY API" markers left
- [ ] Claude/Codex reviewed (required for Studio / physics / security code)
- [ ] Played in Studio (F5) — or marked UNTESTED
- [ ] No secrets, keys, or cookies in the diff
- [ ] Red neon = lethal only; moving parts anchored + velocity-matched
```

### Text content

- TikTok stories and captions must be PG, original, and contain no real people's names or likenesses.
- Label AI-generated content when posting.
- A human reads every story before it is voiced or posted.

## Team Coordination Rules

1. **Pull before starting work** and again before pushing:

```powershell
git pull --rebase
```

2. **Never force-push.** No `git push --force` or `--force-with-lease` on shared branches.
3. **Do not overwrite others' in-progress branches.** Work on your own branch, and don't commit to, rebase, or reset someone else's.

```powershell
git switch -c yourname/short-task-name
```

4. **Publish or merge only after local testing.** Play the changed levels in Studio first. Tell the team in chat before publishing or restarting servers.
5. **Leave short notes for the next developer/AI.** End each session with a short note in the pull request description or commit body:

```
NOTE: Generated obstacle skeleton with qwen3:30b; Claude reviewed APIs.
Untested in Studio. Next: wire into Levels.lua L14 and playtest.
```

6. **Keep commits small** with a plain-English message saying what changed and why.
7. **Big changes to shared files** (`GameManager`, `ObstacleLibrary`, `Floor2`) get a heads-up to the team before you start.
8. **Never commit model output folders** (`out/`) or secrets.
