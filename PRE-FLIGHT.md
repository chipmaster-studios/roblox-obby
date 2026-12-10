# Pre-flight (Studio)

## You do these
1. **New → Baseplate.** Add 4 Scripts in ServerScriptService and paste in each file from
   `ServerScriptService/`: BuildLevel, GameManager, Companions, GiantMouth.
2. **Companion rigs:** Avatar tab → Rig Builder → R15. Dress each rig in a normal, non-suggestive outfit.
   Drag it into `ServerStorage/Companions` and name it `1`, `2`, `3`… (one per checkpoint after
   the first). Each rig needs its Humanoid and HumanoidRootPart, which Rig Builder includes.
3. **ChipmasterSpot rotation:** only if you move the spot or build your own course.
   His face points the way the Part's front faces, so turn the front toward the course.
   On the test course the default rotation is already correct.
4. **API Services:** only if DataStore saving is added later.
   Game Settings → Security → Enable Studio Access to API Services.

## Handled by BuildLevel.server.lua
- Workspace folders Checkpoints, KillBricks, Coins
- ServerStorage folder Companions (empty; you add the rigs)
- ChipmasterSpot at the end of the test course
- Test course: 6 platforms, 2 checkpoints, 1 lava floor, 5 coins
- The Chipmaster himself (built by GiantMouth.server.lua)
