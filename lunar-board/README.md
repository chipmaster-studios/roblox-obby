# Lunar Board

A Roblox trading game for two to four pilots. Open **LunarBoard.rbxlx** in Roblox Studio and press **Play**. The table appears when the client starts. Choose **Practice with Rover** for a solo session, or use **Server & Clients** with two to four clients. The first pilot chooses the mode, adjusts the checkboxes and starts the game. The first four players take seats. Later arrivals observe.

## At the table

| Tab | Use |
|---|---|
| Turn | Roll, pay for release, buy the site you landed on, pass or end the turn. |
| Sites | Browse the full circuit, with your own sites first. Tap a site for rent, district ownership, habitats, loans and Long purchases. |
| Trade | Pick a pilot. Cycle through sites and add credits to either side. Tapping the amount resets it. The recipient can accept or decline. Rover declines trades. |
| Info | Check live rules, the Lounge pot, the longer event log and the host save status. |

The top stripe shows the district. The bottom stripe shows the owner. P2 means pilot 2, H3 means three habitats, and LOAN marks a mortgage. The [board atlas](BOARDS.md) lists both circuits, all rent tiers and the two decks.

### Standard

Start with 1,250 credits and roll two dice around 32 spaces. Collect 180 credits for crossing Launch. From round 21, upkeep rises by 15 credits each round to a maximum of 450 per turn. When you owe money, sell habitats and mortgage sites to cover it. Bankruptcy transfers bare sites to a creditor or returns them to the bank. The last solvent pilot wins.

### Long

Start with 1,900 credits. Roll one die around 48 spaces. Collect 480 credits and three permits for crossing Launch. Mutual insurance covers shortfalls and keeps every pilot in play. The winner must own all 32 sites across 12 districts. Mortgaged sites count toward ownership.

Once per turn, spend one permit to acquire an open or rival site under **Sites**. The price is twice the site cost plus the full construction cost of every habitat in its district. The owner receives payment, the district loses those habitats and the purchased site has no loan. An open site is paid to the bank. Ordinary landing purchases and voluntary trades remain available.

Beginning in round 61, the pilot with the most sites gets exclusive use of premium purchases for 40 rounds, plus 850 credits and one permit each turn. Ties go to the richer pilot and then the earlier seat. Priority rotates in seat order every 40 rounds. Everyone keeps rolling, buying on landing, building and trading.

### Shared rules

- Complete a district and clear its loans before building. Each site holds up to three habitats. Selling returns half the build cost, rounded down.
- Mortgaging a bare site pays half the purchase price. Clear every habitat in that district first. Recovery normally costs the loan plus 10% rounded up. Mortgaged sites earn no rent.
- Trades allow one site and credits on each side. Include at least one site. The site must be free of loans and its district free of habitats. Only the recipient can accept. The server checks ownership and balances again.
- Airlock Breach teleports the token to Quarantine Bay. Visiting normally is harmless. Wait out two failed attempts, roll doubles in Standard or a six in Long, use a release pass or pay 60 credits. A successful escape roll also moves the token.
- Oxygen Levy costs 90 credits. Crater Lounge pays 50 plus any pot. Survey Grant pays 85. Each deck shuffles independently without replacement. Forward movement across the loop pays Launch, backward travel does not.
- Each turn lasts up to 90 seconds. An expired turn declines pending deals, rolls if needed, passes on purchases and clears debts through sales, mortgages or bankruptcy. A disconnected seat follows the same process after a short grace period.

## HouseRules

The host can override each preset in the lobby. The server copies the selected rules into the match and reads them during play. A saved game keeps its original settings.

| Key | Standard | Long | Effect when enabled |
|---|---|---|---|
| noRentInJail | On | Off | Owners in quarantine collect no rent. |
| doubleLaunch | Off | On | Exact arrival doubles the Launch credits. |
| loungePot | Off | On | Levies accumulate at Crater Lounge. |
| setBonus | On | On | Double base rent in a complete, unmortgaged district. |
| evenBuild | On | Off | Build on the lowest level and sell from the highest. |
| freeRelease | Off | On | Leave quarantine without spending a pass or credits. |
| cheapRecovery | Off | On | Recover mortgages at principal. |

## Saves

The host owns one checkpoint in `LunarBoard_v1`, keyed by user ID. Starting a new match replaces that checkpoint. The server saves at start, approximately every minute after changes, on last departure and during shutdown. Manual saves have a ten-second cooldown. Finishing clears the match while keeping both rule presets. Pending offers are discarded. To resume, have the original host enter first and gather the same human pilots.

An unpublished place runs in session-only mode. Cloud testing requires a separate published test experience with Studio API access. See [Roblox data store guidance](https://create.roblox.com/docs/cloud-services/data-stores). No credentials or live experience IDs are included.

## Studio instance tree

```text
DataModel
├─ ReplicatedStorage
│  └─ Lunar
│     ├─ Board                  ModuleScript
│     ├─ HouseRules             ModuleScript
│     ├─ Command                RemoteEvent  client to server
│     └─ Snapshot               RemoteEvent  server to clients
├─ ServerScriptService
│  └─ Lunar
│     ├─ Session                Script
│     ├─ Match                  ModuleScript
│     └─ Profiles               ModuleScript
├─ StarterPlayer
│  └─ StarterPlayerScripts
│     └─ Lunar
│        ├─ Console             LocalScript
│        └─ Orbit               ModuleScript
├─ Workspace                    Gravity 32.5
│  └─ LunarOrbit                Client-generated board, Moon, stars and tokens
└─ Players
   └─ LocalPlayer
      └─ PlayerGui
         └─ LunarConsole        Client-generated ScreenGui
```

The game uses numbered tokens and a fixed camera. Avatar spawning is disabled. The board is generated at runtime, so a blank edit viewport is expected. The client draws the world and submits choices. The server owns the seats, turn, dice, decks, prices, payments and victory checks.

## Build from source

Run the following commands from the extracted folder containing this project's `default.project.json`. Within the obby repository that folder is `lunar-board/` on the local branch `lunar-board`. The repository root project remains separate.

```powershell
rojo build default.project.json -o LunarBoard.rbxlx
luau tests/match.luau
luau-analyze tests/match.luau tests/boards.luau
luau tests/boards.luau
```

Use Rojo 7.7.x and the Luau CLI. For live sync, run `rojo serve default.project.json` from this same folder and connect a fresh local place. Check the [playtest list](PLAYTEST.md) before publishing.
