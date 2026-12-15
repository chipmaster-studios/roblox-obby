# First Game: Coin Obby

An obstacle course with checkpoints, kill bricks, coins, and a leaderboard.

[Game research and graphs](research/README.md) cover the games we studied, prototype ideas and playtests for the team.

## 1. Install Roblox Studio
Download it from https://create.roblox.com, sign in, then click **New → Baseplate**.

## 2. Build the course (in Workspace)
1. In **Explorer**, right-click **Workspace → Insert Object → Folder**. Make 3 folders named exactly:
   `Checkpoints`, `KillBricks`, `Coins`
2. **Checkpoints:** add Parts (Model tab → Part) inside `Checkpoints`. Name them `1`, `2`, `3`…
   Put `1` at the start. Set **Anchored** to on for each one.
3. **Platforms:** add Anchored Parts to jump across between the checkpoints (outside the folders).
4. **Kill bricks:** add Anchored Parts inside `KillBricks` and make them red (lava!).
5. **Coins:** add small yellow Parts (Shape = Cylinder looks nice) inside `Coins`. Turn **CanCollide** off.
6. Delete the default **SpawnLocation**, or move it onto checkpoint `1`.

## 3. Add the scripts
- Right-click **ServerScriptService → Insert Object → Script**, rename it `GameManager`,
  and paste in `ServerScriptService/GameManager.server.lua`.
- Optional: paste `Workspace/SpinCoin.server.lua` into a Script inside each coin.
- Optional: paste `Workspace/MovingPlatform.server.lua` into a Script inside a platform to make it move.

## 3b. The Mouth + your squad
**The Chipmaster (giant mouth finish)**
The script builds him for you: leather jacket, glasses, a glowing graphics card and a chomping jaw.
1. Put one Anchored Part named `ChipmasterSpot` in Workspace at the end of the course.
   Rotate it so its **front** faces the course. His face points that way.
2. Add a Script in ServerScriptService and paste in `ServerScriptService/GiantMouth.server.lua`.
3. Make the last platform end level with the bottom of his mouth (about 20 studs above the spot),
   so players can jump in while the jaw is open.

**Companions (one more joins every level)**
1. Avatar tab → **Rig Builder** → make an R15 rig. Give it clothes, hair, a name tag, and so on.
2. Make a Folder named `Companions` in **ServerStorage** and put the rigs in it, named `1`, `2`, `3`…
   You need one rig per checkpoint after the first.
3. Add a Script in ServerScriptService and paste in `ServerScriptService/Companions.server.lua`.

## 4. Test
Press **Play** (F5). Check that:
- Tower, level and coins show at the top of the screen
- Touching red parts makes you respawn at your last checkpoint
- Coins add +1, disappear, and come back 10 seconds later

## 5. Publish
**File → Publish to Roblox**, then set the game to Public in Game Settings.

## Ideas for next steps
- A shop where you spend coins (speed boost, trails)
- Saving progress with DataStores
- Spinning kill bars and disappearing platforms
- A win pad at the end with a badge
