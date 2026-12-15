# Steal a Chip v0

The Chipmaster Foundry sends chips down a shared conveyor. Up to eight players buy them with Cash, build income on base pads, and carry rivals' chips home to claim them.

## First five minutes

- **0:00–1:00** · Spawn inside your protected base with $120. Walk through your gate and buy an affordable chip at the foundry. It goes straight to an empty home pad and starts generating Cash.
- **1:00–2:00** · Buy more chips or save for a rarer one. Keep a pad empty if you want to steal.
- **2:00–5:00** · Welcome protection expires. Use the manual lock to secure your base, tag a thief, or make a run for a rival chip.

## Steal and defend

Inside an unlocked rival base, hold a chip prompt for 1.5 seconds. The chip rides overhead and you walk at 80% speed. It reserves its original pad and pauses its income. The owner can tag you up close to send it home. Carrier death or departure also returns it. Step onto an empty home pad to claim it. If the victim leaves before delivery, their chip returns to their inventory.

Owners can walk through their own solid gates. Welcome protection starts on join. The manual cooldown starts when the manual lock expires. A successful lift starts the victim cooldown, even if they recover the chip. Cash and owned chips save by UserId. A chip in transit belongs to its original owner until delivery.

Delivery checkpoints the original owner's slot and stages the receiver's slot. A single ownership update commits the transfer. On rejoin, the ownership record decides which slot counts, even if the crash left a slot entry in both saves.

## Numbers

| Setting | Value |
|---|---:|
| Players / pads per base | 8 / 8 |
| Starting Cash | $120 |
| Conveyor spawn / offer lifetime | 4 s / 20 s |
| Welcome lock / manual lock / manual cooldown | 120 s / 45 s / 90 s |
| Steal hold / victim cooldown / carry speed | 1.5 s / 30 s / 80% |

| Rarity | Odds | Cost | Cash/sec |
|---|---:|---:|---:|
| Common | 65% | $25 | 1 |
| Rare | 25% | $85 | 3 |
| Epic | 8% | $200 | 8 |
| Legendary | 2% | $550 | 22 |

## Open questions

See the [arcade progression proposal and pacing simulation](PROGRESSION.md) for an experiment to try after v0.

- How often does the shared conveyor leave new players waiting for an affordable offer?
- When all eight pads are full, should players recycle a chip, trade it, or upgrade a pad?
- Is the trip home long enough for the owner to intercept a carrier?

Gate skins are a future cosmetic-only option. v0 has no monetization.
