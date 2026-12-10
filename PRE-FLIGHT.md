# Pre-flight (Studio)

## You do these
1. **New → Baseplate.** Add 4 Scripts in ServerScriptService (BuildLevel, GameManager, Companions,
   GiantMouth) and 2 ModuleScripts in ReplicatedStorage (Levels, Story), pasting in each file.
2. **Companion rigs (optional):** Companions.server.lua generates 5 default companions if
   `ServerStorage/Companions` is empty. To use your own, Rig Builder → R15, normal outfit, name `1`, `2`, `3`…
3. **ChipmasterSpot rotation:** only if you move the spot or build your own course.
   His face points the way the Part's front faces, so turn the front toward the course.
   On the test course the default rotation is already correct.
4. **API Services:** only if DataStore saving is added later.
   Game Settings → Security → Enable Studio Access to API Services.

## Handled by BuildLevel.server.lua
- Workspace folders Checkpoints, KillBricks, Coins
- ServerStorage folder Companions (empty; you add the rigs)
- ChipmasterSpot at the end of the test course
- The 18-level course from ReplicatedStorage/Levels.lua, plus the abyss under it
- The Chipmaster himself (built by GiantMouth.server.lua)
