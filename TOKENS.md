# Remaining features (one line each, plus the file it touches)

- Coin shop (spend Coins on speed boost / trails): new `ServerScriptService/Shop.server.lua` + a shop GUI in StarterGui
- Save progress (Stage + Coins between visits): `ServerScriptService/GameManager.server.lua` (DataStore; needs API Services on, see PRE-FLIGHT.md)
- Harder obstacles (spinning kill bars, disappearing platforms): new scripts in `Workspace/` like `MovingPlatform.server.lua`, plus `BuildLevel.server.lua` to place them
- Second course after The Chipmaster: `ServerScriptService/GiantMouth.server.lua` (teleport on win) + `BuildLevel.server.lua` (build course 2)
