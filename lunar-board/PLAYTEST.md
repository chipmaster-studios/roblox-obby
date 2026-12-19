# Lunar Board playtest checklist

## Local verification

- [x] Compile all seven scripts and build a standalone place using Rojo 7.7.1.
- [x] Check placement of both RemoteEvents, one server Script, one LocalScript and five ModuleScripts.
- [x] Run the Luau rules tests. Verify charge and recovery, active sets, quarantine rent, trade acceptance, rejected actions, debt, insurance, loop crossing, acquisition and both victories.
- [x] Run 48 seeded simulations across two, three and four seats. Every game ended within 5,000 simulated actions using the test strategies.
- [x] Exercise lobby, navigation, turn ownership, checkpoint and resume code with mocked Roblox services. This does not test actual client replication or cloud writes.

## Studio checks still required

Use a fresh local copy of LunarBoard.rbxlx. Keep Output visible on both server and client.

- [ ] Press Play. Check for the Moon, craters, dark starfield, no sun and a readable 32-space loop. Switch to Long and count 48 spaces. Look for duplicate worlds after switching back.
- [ ] Confirm the camera fits the board and controls on desktop, a phone in portrait and a phone in landscape. Scroll all tabs and try touch input.
- [ ] Start practice. Make sure Rover takes its turn, responds to trades and returns control. Watch a token wrap directly from the last space to Launch without crossing the center.
- [ ] Run Server & Clients with two and four players. Verify only the host can adjust the lobby. Confirm each pilot sees the same rule settings and balances. A fifth client should observe.
- [ ] Toggle each rule independently and reset defaults in each mode. Check that noRentInJail on blocks the quarantined owner's rent and off permits it.
- [ ] Buy Frost's Rime Port and Ice Vein. Check 12 cr base rent at Rime Port, 24 cr with the active set bonus and 44 cr with one habitat. Try an uneven second build with evenBuild enabled.
- [ ] Sell the habitat. Mortgage Rime Port for 45 cr. Confirm zero rent and a recovery price of 50 cr normally or 45 cr with cheapRecovery.
- [ ] Offer a site and credits for another site. Check accept, decline, cancellation and timeout. Try a mortgaged site and a site with a built-up district.
- [ ] Land on Airlock Breach. Check the teleport, paid release, pass, free release, successful roll and two failed rolls. Confirm a normal visit to the Bay leaves the pilot free.
- [ ] Draw from both decks, collect a survey grant, pay a levy, claim the Lounge pot and land exactly on Launch with doubleLaunch enabled.
- [ ] In Standard, clear a debt by selling or mortgaging. Check bankruptcy transfers, skipping eliminated pilots and returning to the lobby after victory.
- [ ] In Long, exhaust cash. Verify insurance, a single acquisition per turn, compensation for habitats, round 61 priority, rotation and victory only after one player owns all 32 sites.
- [ ] Disconnect during a turn and an offer. Confirm automatic play after the grace period. Rejoin with the same identity and recover control.

## Cloud checks still required

Use an isolated published test experience. Follow [Roblox's Studio access instructions](https://create.roblox.com/docs/cloud-services/data-stores) and keep production data separate.

- [ ] Change both presets and start a match. Save after a trade and a mortgage. Leave, then rejoin a new server with the host first and the same roster. Compare cash, deeds, habitats, mortgages, quarantine, turn, pot, mode and preset settings.
- [ ] Verify missing pilots prevent resume. Check that a finished match clears the checkpoint and preserves presets. Confirm a new match replaces the previous checkpoint.
- [ ] Disable Studio API access. Check that the session remains playable and the status indicates session-only storage or a failed save.
