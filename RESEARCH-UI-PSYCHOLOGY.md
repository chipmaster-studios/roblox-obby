# What makes game UI captivating: research notes for Chipmaster Obby

Compiled Dec 2026. Live, editable version: https://claude.ai/artifact/KwEHADdCfqtHRtGzsX9uFm
These come from Roblox docs, paper abstracts and search summaries, not full reads. Most game studies are small and use self-reports.

## Summary

The first few minutes decide whether a player comes back, and UI is most of what they see in those minutes. Roblox's own docs say confusing UI leads to poor retention. Captivating UI gets players to the fun fast, shows only what matters right now, and makes every action feel good through feedback ("juice").
Most Roblox players are on phones, so judge every idea on mobile first.

## UI principles

| Principle | What it means | Source |
| --- | --- | --- |
| Get to the fun fast | Skip long menus and text walls; teach with hints that appear when the player reaches the thing. | [Roblox: Onboarding](https://create.roblox.com/docs/production/game-design/onboarding), [Onboarding techniques](https://create.roblox.com/docs/production/game-design/onboarding-techniques) |
| Design for phones first | Big, thumb-reachable buttons that don't cover the action or Roblox's chat and menu buttons. | [Roblox: UI and UX design](https://create.roblox.com/docs/production/game-design/ui-ux-design) |
| Show only what matters now | Most important info first, always in the same spot. | [Roblox: UI and UX design](https://create.roblox.com/docs/production/game-design/ui-ux-design) |
| Add juice | Buttons squish, coins pop with a sound, things ease in. Feedback after an action raised engagement most. Too much shake makes the game hard to read. | [Juicy or Dry? (2025)](https://arxiv.org/pdf/2506.17011), [itch.io guide](https://itch.io/blog/1059831/making-a-game-feel-juicy-with-simple-effects) |
| Let players hide the UI | Streamers and recorders want a clean screen. | [Roblox: UI and UX design](https://create.roblox.com/docs/production/game-design/ui-ux-design) |
| Copy what players know | The genre's usual layout means less to explain. | [Roblox: Onboarding](https://create.roblox.com/docs/production/game-design/onboarding) |

## The psychology: why players keep playing

| Finding | What the papers say | How we use it | Paper |
| --- | --- | --- | --- |
| Three needs drive play | Players are pulled in by competence (getting better), autonomy (choices matter) and relatedness (connected to others). | Progress bar, checkpoints, deepening wall jumps; floor/level picker, optional coins; companions, invite-a-friend skin. | [Ryan, Rigby & Przybylski 2006](https://link.springer.com/content/pdf/10.1007%2Fs11031-006-9051-8.pdf) |
| Flow needs challenge matched to skill | Most absorbed near their level. Slightly too hard beats too easy. | Gentle Level 1, then ramp, with breather levels. | [Klarkowski et al., CHI 2016](https://www.cs.mcgill.ca/~jeromew/data/COMP766/CHI2016/p5583-klarkowski.pdf), [Candy Crush flow study](https://pmc.ncbi.nlm.nih.gov/articles/PMC8943660) |
| Enjoyment beats perfect balance | Balance is a means; fun, progress and novelty matter. | New obstacle types each level, not just harder ones. | [FPS enjoyment study](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC5954478/) |
| Almost winning pulls players back | Near misses raise the urge to retry when each try gets closer; failing the same way frustrates. | Show how far you got on death; mid-level checkpoints on long levels. | [Candy Crush near-miss](https://link.springer.com/article/10.1007/s10899-016-9633-7), [Wordle, Sci. Reports 2024](https://doaj.org/article/cdde8b4e865c4a929ed8887df870cf17), [difficulty and failure, 2019](https://link.springer.com/article/10.1007/s11469-019-00070-9) |
| Don't use dark patterns | Grinding, pay-to-skip and pressure to recruit work against players; kids are more susceptible. | Cosmetic passes only, no paid skips, no fake timers or guilt popups. | [Zagal, Björk & Lewis 2013](https://research.chalmers.se/en/publication/177148), [Frontiers: children's rights](https://www.frontiersin.org/journals/digital-health/articles/10.3389/fdgth.2022.822933/pdf) |

## Ideas for Chipmaster Obby (none built yet)

- [ ] Coin pickup: a quick pop, scale bounce and sound
- [ ] Checkpoint reached: a burst of particles and a short sound
- [ ] Squish animation on the Fly and Shift Lock buttons
- [ ] A "hide UI" toggle for recording
- [ ] Check mobile buttons don't overlap Roblox's chat, menu or jump buttons
- [ ] Level 1 hints in context instead of a text wall
- [ ] Level, coins and checkpoint in one fixed HUD spot
- [ ] On death, show how far you got ("72% of Level 9")
- [ ] A personal-best marker on each level

## More sources

- [Roblox: Design for Roblox](https://create.roblox.com/docs/production/game-design/design-for-roblox)
- [Juicy Interactive Visualization (arXiv)](https://arxiv.org/pdf/2610.08681)
- [Outlook Respawn: UI and UX in games](https://respawn.outlookindia.com/gaming/gaming-guides/ui-and-ux-in-games-building-menus-huds-and-feedback-systems)
- [DevForum: start menus and retention](https://devforum.roblox.com/t/does-having-an-in-game-start-menumain-menu-affect-player-retention/2701477)
