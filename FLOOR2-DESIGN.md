# Floor 2 Design — "Storm Harbor"

Design only. Nothing here is built or tested. Floor 2 must not be built unless every gate in section 7 passes.

---

## 1. Pillars

Floor 2 is about being **pushed by the world**: tides, swinging ropes, a wall that chases you, a pier that falls away behind you, and gravity that flips.
Floor 1 tested whether you could read a fixed machine and time it. Floor 2 adds forces that react to where you are, plus a companion who helps once per level.
It should feel like a storm you are racing through: tense but readable, with short breaks of calm where the weather drops.

---

## 2. New obstacle modules (12)

None of these exist in Floor 1. Floor 1 already has wind, low gravity, rising lava and darkness, so those were cut from this list.

Rules every module follows (carried over from Floor 1):
- **Moving platforms:** anything that carries a player (lifts, rafts, rotating parts) is an anchored platform moved every frame, with its velocity matched to that movement, the same way as `pendulum_chain`. No HingeConstraint carrying.
- **Hazards:** lethal parts are bright red neon, and every timed hazard gets a 0.5 s warning.
- **Gaps:** gap limits are the same as Floor 1.

| Name | Category | Tier | TeachSafe | Combines with | Implementation note (primitives only) |
|---|---|---|---|---|---|
| `buoy_hop` | Movement | 2 | true | `jump_pad`, `water_pool` | A line of anchored buoys that bob up and down on a server-time sine (each a different phase), with velocity matched each frame. You hop buoy to buoy over water. |
| `water_pool` | Movement | 2 | true | `ladder`, `falling_platform` | `Terrain:FillBlock` with Water between platforms, so Roblox's built-in swimming handles it. The exit is a ladder out of the pool. |
| `rope_swing` | Platform | 2 | true | `thin_platform`, `water_pool` | A rope hanging from a mast arm, swung on a server-time sine. Touching it welds you to it (client), Space lets go with the rope's velocity. A light ring shows the release window. |
| `elevator_lift` | Verticality | 2 | true | `laser_sweep`, `ladder` | An anchored platform moved up and down by a sine on server time, with its velocity matched each frame (the pendulum pattern). |
| `companion_switch` | Utility | 2 | true | `button` | Press a ProximityPrompt and the existing companion NPC walks (`Humanoid:MoveTo`) to a switch and holds a gate open for 6 s. Its walk is the countdown. |
| `chase_wall` | Hazard | 3 | true | `conveyor`, `beat_block` | An anchored red neon wall that moves along the path behind you at a set speed (from Timing). It starts when you leave the checkpoint and resets when you respawn. Lethal on touch, checked by position. |
| `current_channel` | Platform | 3 | true | `water_pool`, `falling_platform` | A water strip where the client pushes swimmers along the channel with a `VectorForce`. Islands in the channel are falling platforms. |
| `ferry_raft` | Platform | 3 | true | `water_pool`, `chase_wall` | An anchored raft that runs across water on a server-time path, with its velocity matched each frame. You can ride it or swim. |
| `companion_boost` | Utility | 3 | true | `pendulum_chain`, `head_hitter` | Once per level, a ProximityPrompt on the companion grants a double jump for 10 s (handled on the client with JumpRequest). An icon on screen shows it's been used. |
| `drawbridge_cycle` | Timing | 4 | true | `rope_swing`, `beat_block` | Bridge halves that rotate up and down on a beat, moved and velocity-matched each frame. Lamps flash 0.5 s before they lift. |
| `gravity_flip_zone` | Movement | 4 | true | `head_hitter`, `transparent_pathway` | Inside the zone, the client applies a `VectorForce` of 2× gravity upward, so ceilings become floors. The zone glows purple, and the edges flash 0.5 s before it lets you go. |
| `collapsing_pier` | Hazard | 4 | true | `ladder`, `ferry_raft`, `elevator_lift` | Pier planks drop into the sea one by one behind you, starting when you leave the checkpoint. Each shakes and turns red for 0.5 s before falling. Resets on respawn. |

**Biggest technical risk:** gravity flip, currents and the rope weld run on the player's device, so they can be exploited. That's acceptable for an obby, but the server-side checkpoint checks still have to hold.

---

## 3. Setting — exterior storm coast

All three areas are outdoors and use the real sky. Floor 1 was all indoors and lit with neon, so the change should be obvious at a glance.

| Sub-area | Sky / time | Ambient | Accent | Reads as |
|---|---|---|---|---|
| **Docks** (levels 1–6) | Overcast daylight, `ClockTime` 14, heavy clouds (`Clouds.Cover` 0.8) | Cool grey-blue `(150,165,180)` | **Teal** `(0,200,180)` | Wet planks, crates, cranes |
| **Cliffs** (levels 7–12) | Stormy sunset, `ClockTime` 17.8, haze | Warm amber `(200,150,100)` | **Amber** `(255,170,40)` | Rock ledges, rope bridges |
| **Lighthouse** (levels 13–18) | Night storm, `ClockTime` 0, lightning flashes (a brightness tween on a timer) | Dark navy `(50,60,90)` | **White-cyan** `(200,255,255)` | Searchlight beams, crashing water |

Red stays reserved for danger on every floor.

---

## 4. Level table

- **Obstacle counts:** 12 → 35. Every level uses at most 3 categories and drops at least one of the previous level's.
- **Tier curve:** 2,2,3,3,2,3 | 3,4,4,3,4,4 | 4,5,5,4,5,5. Each area has a breather dip at its level 5 (first area) or level 4 (other two).
- **New modules:** only debut in TeachSafe levels. Every module from Floor 1 can be reused.
- **Category key:** M = Movement, T = Timing, H = Hazard, P = Platform, V = Verticality, U = Utility.

| Level | Obstacles (count: mix) | Categories | MaxTier | TeachSafe | New module debuted |
|---|---|---|---|---|---|
| 1 | 12: buoy_hop ×3, companion_switch ×3, elevator_lift ×3, jump_pad ×2, ladder | M, U, V | 2 | Yes | buoy_hop, companion_switch, elevator_lift |
| 2 | 13: water_pool ×3, rope_swing ×3, vanishing_tile ×3, conveyor ×2, slide ×2 | M, P, T | 2 | Yes | water_pool, rope_swing |
| 3 | 15: chase_wall ×4, current_channel ×4, killbrick_wall ×3, ladder ×2, conveyor ×2 | H, P, V | 3 | Yes | chase_wall, current_channel |
| 4 | 16: water_pool ×4, beat_block ×4, companion_switch ×3, buoy_hop ×3, falling_platform ×2 | M, T, U | 3 | No | — |
| 5 | 17: elevator_lift ×5, rope_swing ×5, button ×4, thin_platform ×3 | P, V, U | 2 | No | — |
| 6 | 19: ferry_raft ×5, companion_boost ×4, chase_wall ×5, current_channel ×5 | P, U, H | 3 | Yes | ferry_raft, companion_boost |
| 7 | 20: water_pool ×6, pendulum_chain ×5, elevator_lift ×5, truss_flick ×4 | M, T, V | 3 | No | — |
| 8 | 21: gravity_flip_zone ×5, drawbridge_cycle ×5, chase_wall ×6, head_hitter ×5 | M, T, H | 4 | Yes | gravity_flip_zone, drawbridge_cycle |
| 9 | 23: ferry_raft ×6, elevator_lift ×6, companion_boost ×5, rope_swing ×6 | P, V, U | 4 | No | — |
| 10 | 24: buoy_hop ×6, beat_block ×6, current_channel ×6, conveyor ×6 | M, T, P | 3 | No | — |
| 11 | 25: collapsing_pier ×7, elevator_lift ×6, companion_switch ×6, ladder ×6 | H, V, U | 4 | Yes | collapsing_pier |
| 12 | 27: gravity_flip_zone ×7, drawbridge_cycle ×7, ferry_raft ×7, water_pool ×6 | M, T, P | 4 | No | — |
| 13 | 28: collapsing_pier ×7, chase_wall ×7, rope_swing ×7, transparent_pathway ×7 | H, P, V | 4 | No | — |
| 14 | 29: gravity_flip_zone ×8, pendulum_drift ×7, spinning_bar ×7, buoy_hop ×7 | M, T, H | 5 | No | — |
| 15 | 31: ferry_raft ×8, elevator_lift ×8, companion_boost ×7, rotating_ring ×8 | P, V, U | 5 | No | — |
| 16 | 32: water_pool ×8, drawbridge_cycle ×8, companion_switch ×8, pendulum_crescendo ×8 | M, T, U | 4 | No | — |
| 17 | 34: collapsing_pier ×9, current_channel ×9, elevator_lift ×8, spinning_bar ×8 | H, P, V | 5 | No | — |
| 18 | 35: chase_wall ×9, gravity_flip_zone ×9, pendulum_drift ×9, drawbridge_cycle ×8 | M, T, H | 5 | No | — |

When this is built, the counts above are targets. A generator script should check them the same way Floor 1's was checked: no module three times in a row, category and tier rules, and gap limits.

---

## 5. Boss 2 — "The Beacon Engine"

- **Concept:** a giant storm-lighthouse machine with one rotating searchlight eye, built from Roblox parts. It has been flooding the harbour to cover the escape route. There's no likeness to any real person and no brand.
- **Arena:** a round rock island ringed by water. A spiral path climbs around the lighthouse tower in 3 tiers. The tide (a slowly rising water plane, not lethal) slowly floods the bottom tier.
- **Mechanics:**
  - The searchlight beam sweeps the spiral and *follows* the nearest player at a capped turn speed. That's chase pressure.
  - Standing in the beam for 1 s knocks you down one tier (not death). The beam flashes 0.5 s before it locks on.
  - Each tier has a large switch. Your companion holds the first one, and you press the other two.
- **Win condition:** throw all 3 switches within 60 s of each other. The lamp shorts out, the tide drains, and the exit door at the top opens. Clearing the floor gives the title "Storm Breaker" and a teal trail.
- **How it differs from Chipmaster:** the Chipmaster is a fixed precision run into a mouth on a timer. The Beacon Engine reacts to you (its beam hunts you), takes up the whole arena (a climb, not a straight line), and needs your companion's help.

---

## 6. Meta layer (one mechanic) — "The Lift"

- **What it is:** between floors, the player rides a lift to a small hub platform, a 20–30 s stop.
- **The one mechanic:** spend 25 of the coins you collected to choose which companion joins you for the next floor. That choice decides how your `companion_switch` and `companion_boost` behave: one companion holds gates longer, another gives a longer double jump.
- **How it changes the rhythm:**
  - **Pacing:** a full floor becomes climb → breathe → choose → climb.
  - **Coins matter:** they now have a real use, so skipping them has a cost.
  - **Coming back:** returning players start at the Lift with a decision instead of being dropped mid-climb.
- **Floor 2 → Floor 3:** uses the same hub. No paid content: Robux is never involved.

---

## 7. Gate conditions — Floor 2 is NOT built unless ALL pass

| # | Condition | Threshold | How to measure |
|---|---|---|---|
| 1 | Real playtesters (not you or jolpu90) reach Floor 1 Level 12 without coaching | **≥ 3 players** | Watch over their shoulder or ask for screenshots; no tips given during the run |
| 2 | First-60-second retention from tomorrow's X traffic | **≥ 60%** of players still in the game at 60 s | Creator Hub → Analytics → Retention / session length, filtered to Dec 11 |
| 3 | A playtester finishes Floor 1 (beats the boss after Level 18) | **≥ 1 player** | Win banner or "Chip Thief" title seen on their screen |
| 4 | Floor 1 runs smoothly | No Level 1–6 complaints about fairness or bugs from those playtesters | Their notes |

**If any of these fails:** fix Floor 1 first, then measure again.

---

## 8. Cost estimate

| | Floor 1 (actual) | Floor 2 (estimate) |
|---|---|---|
| Commits | ~28 | **30–40** |
| Parts | 1,482 | **2,500–3,500** |
| Model tokens | — | **~3–6 M** (12 new modules, ~6 of which run on the client, plus a generator, boss, hub and several rework passes) |
| Wall-clock | ~1 day of sessions | **12–20 hours** of sessions over 3–5 days, plus your playtests between them |

**Highest-risk sections:**
1. **Gravity flip and rope swing (client-side):** these feel different on keyboard, controller and phone. They need the most playtest tuning.
2. **Water and currents:** Terrain water plus swimming is new to this codebase, and fall height and respawn have to handle being underwater.
3. **Chase wall and collapsing pier fairness:** speed against obstacle density decides whether a level can be beaten at all.
4. **Companion as a mechanism:** NPC pathing (`MoveTo`) can get stuck. It needs a teleport-to-switch fallback.
5. **Boss 2:** the beam tracking players, the 3 switches and the tide is the most complex single piece.

**Performance:** Floors 1 and 2 loaded together would be about 4,000–5,000 parts plus Terrain water. That's too heavy for low-end phones.
- **Recommendation:** build Floor 2 as its **own place**, reached via TeleportService from the Lift. Also turn on StreamingEnabled.
- **Budget:** each floor stays under about 3,500 parts.
- **Performance guard:** keep the existing guard, which switches off Touched on scenery above 3,000 parts.

---

**Biggest risk:** building Floor 2 before real players have shown that Floor 1 holds them (the section 7 gates). If Floor 1 doesn't keep people playing, Floor 2 multiplies the cost without fixing the reason they leave.
