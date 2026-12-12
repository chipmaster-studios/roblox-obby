# Steal a Chip Studio checklist

## Setup

1. Build the standalone place from this directory with `rojo build -o StealAChip.rbxlx` and open it in Studio. Use an isolated copy for persistence tests, with Studio API access enabled there and fresh test records.
2. Keep Server Output visible. For gameplay with temporary Studio progress, leave API access disabled and confirm the temporary-progress warning. Restart with API access enabled for the save and recovery checks.

## Solo

1. Start **Play** with a fresh profile. Confirm that you spawn inside your assigned base with eight empty pads, $120, zero income, and a 120-second welcome lock. Walk out and back through your solid gate. Reset mid-countdown and verify the original timer continues.
2. Watch the shared conveyor. Confirm offers appear roughly every four seconds, show their rarity and price, and expire after 20 seconds unless bought first. Record the wait to the first affordable offer. Check the displayed odds and spot-check the prices and income against the table. A short playtest cannot establish the actual distribution.

   | Rarity | Odds | Cost | Cash/sec |
   | --- | ---: | ---: | ---: |
   | Common | 65% | $25 | 1 |
   | Rare | 25% | $85 | 3 |
   | Epic | 8% | $200 | 8 |
   | Legendary | 2% | $550 | 22 |

3. Try buying an offer you cannot afford. Cash and slots should stay unchanged. Buy an affordable offer and check that it disappears, the price is deducted once, the chip lands on an empty home pad immediately, and the HUD shows the chip's income. Buy more chips and verify income adds up. Fill all eight pads, then try another purchase and verify that it leaves cash and the offer unchanged. Check that there are no recycle, trade, pad upgrade, paid purchase, or gate skin controls in v0.
4. After welcome protection expires, activate the manual lock from the button. Check that the solid gate lasts 45 seconds and still lets you through. Try relocking during those 45 seconds and throughout the next 90 seconds. Confirm the button works again after the cooldown, measured from when the gate opens.
5. With API access enabled, note cash and chip rarities/slots, then stop and rejoin with the same UserId. Confirm they reload, with a fresh welcome lock for the join. Repeat with a test record using the old slot-to-rarity format and confirm those chips survive a save and another rejoin.

## Two clients

1. Start **Server & Clients** with two players, A and B. Verify each gets a distinct base and both see the same offers. Have both try to buy the same affordable offer and confirm at most one buyer is charged and receives it. In a separate capacity check with eight clients, verify all eight plots can be assigned once each and that no extra plot is assigned.
2. Put at least two chips on A's pads and leave a pad empty for B. As B, try to enter or lift a chip during A's welcome lock, and repeat during A's manual lock. Verify the gate blocks B, A can pass, and A retains both chips and their income. As A, check that you cannot lift your own chips. As B, check that A's lock button cannot be operated.
3. When A is unlocked, enter A's base as B. Release a lift early, then try again while moving out of range before the hold finishes. Verify neither lifts the chip. Complete an uninterrupted 1.5-second hold while inside and in range. Verify the chip follows overhead, B's walk speed is 80% of its previous value, A's original pad stays reserved, and A loses only that chip's income while it is carried. B should earn no income from it yet and should be unable to buy or lift a second chip while carrying.
4. As A, try tagging from outside tag range or through a wall, then tag in range with clear line of sight. Verify the chip returns to its original pad, income resumes, and B's speed recovers. Try to lift either A chip again before 30 seconds have elapsed from the successful lift, including after recovery. Retry after 30 seconds. Record whether the route gives A enough time to intercept B.
5. Repeat with a fresh lift for each case. Reset or kill B before reaching a pad, disconnect B mid-carry, and disconnect A mid-carry. Verify A retains the chip in each case, including after rejoining. For the death case, also die at the receiving pad before ownership commits and confirm that death cannot claim it.
6. Try lifting while all eight B pads are occupied. Then use a fresh B profile or a test save with an empty pad. Make a successful lift, cross an occupied home pad, then step onto an empty home pad alive. Verify only the empty pad claims the chip, it now pays B, A's old pad is free, and B's speed recovers. Rejoin both and check the same ownership. Repeat in reverse with the same chip to check that it can change hands again.
7. With server-side observation, check that the intent handler rejects missing or wrong-type fields, non-finite numeric arguments, invented slot indexes, unregistered or expired prompts, invalid phases, and remote requests beyond range or behind solid geometry. Check that a finish without a valid hold grants nothing and that bursts are throttled. Repeat the locked-base, own-chip, full-base, and dead-carrier checks at the server boundary. Expect no unintended cash, inventory, or gate changes and no server handler errors.

## Transfer recovery with persistent test saves

1. In the disposable place, use a temporary server-side fault at each checkpoint in `deliver`: after the source save, after the receiver save, and after the ownership commit. Exercise one checkpoint per run with a fresh test chip. To simulate a crash, preserve the records at that checkpoint by preventing subsequent player saves and shutdown saves in the disposable copy. Stop the session and remove the fault. Allow up to three minutes for abandoned leases to expire before rejoining.
2. Rejoin both UserIds. After either pre-commit stop, only A should own the chip in its original slot. After the post-commit stop, only B should own it in the receiving slot, even though A's last save still contains its old entry. Test both rejoin orders and compare each player's income and subsequent saves. Verify that the chip can be transferred again.
3. Repeat with a receiver-save error and with an ownership update that writes successfully but reports an error to the caller. Confirm the session fails closed, then rejoin and verify the persisted ownership decision. Restore the unmodified scripts and stop using the disposable records.
