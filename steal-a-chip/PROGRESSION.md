# What happens after the eighth pad?

**Steal a Chip · Research proposal · 15 December 2026 · Untested in Studio**

Build one working arcade cabinet in the player's base. Let them turn a spare chip and Cash into a circuit board. The chip stops earning, a pad opens for a purchase or a raid, and the board stays even if the player gets robbed. Two boards turn on the machine. **Test whether people come back to play it before building a second one.**

This targets the standalone [Steal a Chip prototype](DESIGN.md) at `f607b7f`. All prices and unlocks below are experiments. Nothing here changes the obby or the live game.

## What the references suggest

| Public evidence | Design option for our game | Tradeoff and decision |
|---|---|---|
| [Steal a Brainrot](https://www.roblox.com/games/109983668079237/Steal-a-Brainrot) lists buying, stealing, income and rebirth. | Let owners retire a full rack in exchange for a permanent foundry title and a new base layout. | Cheap to explain and repeat. Sacrificing a favorite chip could feel punishing. Test an optional reset only if experienced players ask to start over. |
| [Steal An Egg by Arctic Byte Studios](https://www.roblox.com/games/140065639004110/Steal-An-Egg) describes hatching income-producing pets, upgrading the base and treadmill, and finding variations. | Stamp the first chip of each kind in a permanent catalog. A complete page unlocks a themed display case. | Gives collectors a record that survives theft. Four rarities make a short checklist with a long random wait at the end. Try this if players care most about what they found. |
| Our [v0 design](DESIGN.md#open-questions) asks what to do with a full base. | Spend one selected chip at a time on permanent, playable cabinets. | A player can keep a prize chip and make progress with duplicates. Each machine takes design and testing time. Start with one tap mechanic. |

These listings describe features. They give us no player retention figures or evidence that any one feature causes growth. Roblox's [onboarding guidance](https://create.roblox.com/docs/production/game-design/onboarding) suggests getting players into the main action quickly and showing a longer goal. Put the unlit cabinet beside the pads where players see it on the way to the belt.

## Where v0 runs out of decisions

- In the [server script](https://github.com/chipmaster-studios/roblox-obby/blob/f607b7fdda1a38c0e7d3364b3220b15c28eca30c/steal-a-chip/ServerScriptService/StealAChip.server.lua), buying and starting a theft both require an empty slot. When everyone has eight chips, nobody can start a raid. More pads would postpone the same problem.
- From [ChipConfig](https://github.com/chipmaster-studios/roblox-obby/blob/f607b7fdda1a38c0e7d3364b3220b15c28eca30c/steal-a-chip/ReplicatedStorage/ChipConfig.lua), Common, Epic and Legendary each repay their price in 25 seconds of uninterrupted production. Rare takes about 28 seconds. The real prize is income **per pad**. Replacing a Common with a Legendary is worth an extra $21/s.
- The initial $120 covers 90% of new rolls, but only one player can buy each offer. A Legendary has a 2% chance per roll. With 30 independent offers before the 120-second welcome lock ends, the chance of seeing **zero** is `0.98^30 ≈ 55%`. Keep the first project achievable solo with Commons.

## The first visit

1. **Get income.** Point to the shared conveyor. If a fresh player has no chip and has made no purchase after 20 seconds, offer a personal Common for the usual $25. Make the button disappear after a purchase or delivery. Check eligibility again on the server so two purchases cannot race.
2. **Make a choice.** After the second chip lands, light the printer. Show the lowest earner first. Require the player to choose a specific chip and confirm the loss. Explain the choice in the preview.

   > Print with this Common? It will be gone for good.
   > Cash $150 → $90 · Income $8/s → $7/s · Pads 8/8 → 7/8
   > Pulse 1/2 boards · **Print** / **Keep chip**
3. **Refill the open pad.** Buy another chip or try to bring one home. A bought chip and a successfully delivered chip have the same board value. A chip in transit has none. Never require a successful raid to advance.
4. **Play Pulse.** After the second print, the cabinet lights up. A marker sweeps across a strip. Tap anywhere, click or press one button when it crosses an outlined band. Five passes, one point per hit. Save the best score and light a star on the cabinet for 5/5. Let visitors try to beat it. Keep the gate timer visible, allow instant exit, and leave base protection unchanged.
5. **On return**, show the player's best score, the next unfinished machine and the cost of its next board. A returning player with a depleted base still owns their arcade.

### Candidate unlocks

| Total boards | Marginal cost | What changes |
|---:|---|---|
| 1–2 | One chip + $60 each | Pulse opens at 2. The first board already lights half the marquee. |
| 3–6 | One chip + $250 each | At 6, open Switchyard. Tap to route a line of chips into matching sockets. |
| 7–14 | One chip + $900 each | At 14, open Relay. Take turns with a visitor to build a streak, or alternate lanes solo. |

All three would consume 14 chips and $8,320 in fees. A Common and a Legendary each make one board. Show the income loss before confirming so players can reserve their best chips. At the end of the available projects, offer a confirmed **Retire spare** action that frees one pad with no refund. Ship this escape route even if Pulse is the only cabinet. No income multiplier or paid advantage.

**Keep recovery possible.** A print, retirement or lift must leave at least one chip at home earning Cash. Exclude chips already being carried and check again when the action completes. A player with one Common and $0 can afford a second Common after 25 seconds, subject to availability. For a legacy save with zero chips and less than $25, offer a one-time repair job at the foundry that earns just the shortfall and presents a $25 Common. Track this separately from first-time onboarding.

## Pacing check

Run `python -B steal-a-chip/tools/progression.py` from the repository root with Python 3.10+. The [model](tools/progression.py) reads v0 costs, odds, player cap, pad count, starting balance and offer interval from a [saved copy of ChipConfig](tools/ChipConfig.v0.txt). The project targets and starter delay are at the top of the script.

Each cell is **median / 90th percentile in seconds from join**, pooled across players in 500 seeded lobbies per row. These are simulated timings. The first table compares v0 with the proposed starter and printing whenever at least one chip would remain.

| Players | v0 first purchase | v0 first full rack | Proposed first purchase | First board | Pulse | Switchyard | Relay |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 0/0 | 40/48 | 0/0 | 8/36 | 60/72 | 204/220 | 932/1148 |
| 4 | 8/32 | 116/136 | 8/20 | 28/48 | 64/84 | 228/280 | 680/992 |
| 8 | 20/76 | 224/260 | 20/20 | 44/72 | 84/124 | 312/412 | 724/1004 |

### Which rule matters in a full lobby?

| Chips kept after printing, 8 players | First purchase | Pulse | Switchyard | Relay |
|---|---:|---:|---:|---:|
| One, no personal starter | 20/64 | 96/152 | 320/428 | 732/992 |
| One, with starter | 20/20 | 84/124 | 312/412 | 724/1004 |
| Three, with starter | 20/20 | 136/224 | 288/384 | 664/888 |
| One until Pulse, then three, with starter | 20/20 | 84/124 | 316/412 | 700/976 |

- **Try the starter and a one-chip minimum first.** Keeping three helps later earnings but pushes the median first unlock past welcome protection. Changing the minimum after Pulse saves only 24 seconds at the last median unlock and adds another rule.
- **Watch solo players.** The simulated solo buyer fills pads quickly with low earners, then waits for fees. Test whether players understand how to trade income for space. If they sit idle, try lowering the last fee before adding machines.
- **This is one session of content.** Even the last median unlock takes only about 12–16 minutes with a one-chip minimum. A return visit needs a reason. Measure repeat challenges and visits to friends' machines before investing in more cabinets.

**Assumptions.** All players arrive together. Every four seconds starting at zero, one affordable offer goes to a uniformly selected eligible buyer, if any. Unclaimed offers are skipped even though they actually stay visible for 20 seconds. Everyone buys whenever possible, takes the starter immediately if eligible, then prints at most once per tick with the lowest earner. Remaining chips earn until the next tick. Runs stop when everyone reaches the final target or at 1,200 seconds. Missing times count as infinity. The model omits walking, raids, hesitation, cabinet play and save delays. A zero-second purchase means winning the opening offer. Changes in buyer eligibility affect other players' waits.

## Smallest build and decision test

1. **Prototype Pulse only.** Add one cabinet beside each base in [ChipWorld](https://github.com/chipmaster-studios/roblox-obby/blob/f607b7fdda1a38c0e7d3364b3220b15c28eca30c/steal-a-chip/ServerScriptService/ChipWorld.lua), the fee and goal in [ChipConfig](https://github.com/chipmaster-studios/roblox-obby/blob/f607b7fdda1a38c0e7d3364b3220b15c28eca30c/steal-a-chip/ReplicatedStorage/ChipConfig.lua), and a next-action cue and confirmation in [ChipHUD](https://github.com/chipmaster-studios/roblox-obby/blob/f607b7fdda1a38c0e7d3364b3220b15c28eca30c/steal-a-chip/StarterPlayer/StarterPlayerScripts/ChipHUD.client.lua). Show the machine in world space so progress is visible across bases.
2. **Protect the save.** In [StealAChip.server.lua](https://github.com/chipmaster-studios/roblox-obby/blob/f607b7fdda1a38c0e7d3364b3220b15c28eca30c/steal-a-chip/ServerScriptService/StealAChip.server.lua), validate proximity, chip ID, version, ownership, fee and remaining earners on the server. Serialize against purchases, lifts, transfers and saves. Reject duplicate or stale requests. Stage the removed slot, new Cash balance and board count together. Show success only after saving. On an ambiguous failure, reconcile the stored record before allowing a retry.
3. **Preserve progress on every path.** Extend join, snapshot, delivery checkpoints and [ChipData.save](https://github.com/chipmaster-studios/roblox-obby/blob/f607b7fdda1a38c0e7d3364b3220b15c28eca30c/steal-a-chip/ServerScriptService/ChipData.lua), which builds a new record. Default missing boards and best score to zero. Preserve starter and repair eligibility across rejoins. Check that an old slot cannot restore a consumed chip after a transfer. Keep existing ownership and version checks.
4. **Test with people.** Start with the [v0 test checklist](https://github.com/chipmaster-studios/roblox-obby/blob/f607b7fdda1a38c0e7d3364b3220b15c28eca30c/steal-a-chip/TESTING.md). Use the following gates as proposed team decisions, not industry benchmarks.

| Session | What to try | Pass condition |
|---|---|---|
| Solo, fresh and returning | Fill eight pads, print, refill, finish Pulse, retire one spare, rejoin. Also load a broke legacy save. | The player can progress without a raid. Boards and score persist. The repair cannot be repeated for profit. |
| Two players | Race a lift against a print. Repeat after a delivery, double tap, disconnect during save, then reconnect both accounts. | The chip exists once or was consumed once with exactly one fee and board. A theft cannot take the last earner. No lost progress after a later delivery. |
| Eight players, include touch devices | Run two fresh lobbies without coaching. Time the first income, first print and first game. Ask what they gave up and what they kept. | At least 12 of 16 earn within 30 seconds and at least 10 of 16 play Pulse within three minutes. If either misses, inspect the first missed step before changing prices. |
| Second visit | Invite the same group back without promising rewards. Observe what they choose first. | Build Switchyard only if at least half the returners voluntarily replay Pulse or challenge a visitor. Report the count who came back separately. If few return, interview them before expanding. |

Track first join → first income → first print → Pulse unlocked → first completed round → voluntary replay in a [funnel](https://create.roblox.com/docs/production/analytics/funnel-events). Record lobby size, device group and starter use. Separately track time from losing a chip to buying or delivering a replacement, including exits before recovery. Compare pad earnings, chip costs, print fees and remaining Cash using [economy events](https://create.roblox.com/docs/production/analytics/economy-events).

If the small test passes, compare fresh lobbies with the same starter and retirement options, with and without Pulse. Assign whole lobbies because players compete on the same belt. Compare play after the first full rack, successful raids, exits after a loss, and [day-one and day-seven return rates](https://create.roblox.com/docs/production/analytics/retention). Separate invited testers from organic players. A small invited playtest can reveal confusion. It cannot establish a retention lift.
