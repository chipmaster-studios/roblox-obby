# Road to Area 51 and seven other games

[Original case study](../../RESEARCH-ROAD-TO-AREA-51.md) · [Daily data](daily.csv) · [Reproduce the comparisons](#run-it-locally)

**The useful comparison is Dead Rails.** On Monday, December 7, the games were only 257 average concurrent players apart. By December 14 they were 48,933 apart. Road to Area 51 had 8.9 million recorded visits that Monday compared with 2.5 million for Dead Rails. Dead Rails still had longer estimated visits, about 17 minutes versus 12.7. I'd investigate what makes someone start or repeat the trip before spending weeks making the map longer.

![Road to Area 51 and Dead Rails daily players, visits and estimated time per visit](journeys.png)

### Did it hold through Monday?

Every game in this set dipped on December 14 compared with Sunday. Looking back to the **previous Monday** gives a different picture. Road to Area 51 grew 248%, Dead Rails grew 30%, and 100 Miles Down the River fell 48%. Three travel games, three different results. Each chart below uses its own scale so you can see the direction of change.

![Eight game histories. Green and orange dots mark the Mondays being compared.](trends.png)

### What changed across the two weekends?

Speed Draw! is a useful warning. Average players went up 3.90× on the second weekend while estimated minutes per visit fell 16%. Its first Monday had already spiked, and its second Monday was down 21% from that high starting point. A weekend growth ranking on its own misses that.

Road to Area 51 led this sample in **growth** of both visits and estimated minutes per visit. The **longest** estimated visits on the later weekend were in 100 Miles Down the River at 17.58 minutes. It also lost roughly 40% of its weekend visits. More time per visit alone does not explain who grew.

![Weekend ratios for average concurrent players, recorded visits and estimated minutes per visit](weekends.png)

### What we should test

The public data leaves two plausible explanations for extra visits. More people may have tried the game, or the same players may have started more runs. To distinguish them in our own game, record first-time players separately from repeat runs and next-day returns.

For [Last Lift Before the Flood](../../RESEARCH-ROAD-TO-AREA-51.md#a-cheap-chipmaster-test), show each new pair the same choices and passengers. Randomly assign each pair to a version with automatic stops or optional stops. Let both players see the water level. Give solo players a separate test.

- Count pairs who voluntarily start a second run together within two minutes of the first run ending. Divide by **all pairs who started the first run** in that version, including early exits. Exclude forced retries from the numerator.
- Compare completion and early exits as well. Easier immediate failure can inflate restarts. Ask what they'd do differently on another trip.
- If optional stops don't improve replay or leave one partner idle, revisit the choice. A small playtest can identify confusion. It can't establish market demand.

### Data and limits

This is a fixed December 1–14, 2026 UTC snapshot, 14 daily observations per game. The selection includes three co-op comparisons and four games from our [breakout research](../../RESEARCH-ROBLOX-GAMES.md). It is a deliberately selected sample. Results do not establish causation or represent the whole platform.

[Road to Area 51](https://rovitals.com/game/115862955981341) · [Dead Rails](https://rovitals.com/game/116495829188952) · [100 Miles Down the River](https://rovitals.com/game/95105291546154) · [99 Nights in the Forest](https://rovitals.com/game/79546208627805) · [Flood a House](https://rovitals.com/game/137903283126131) · [Throw An Egg Into Space](https://rovitals.com/game/128516664027669) · [Speed Draw!](https://rovitals.com/game/7074772062) · [Realistic Bike Crashes](https://rovitals.com/game/86643068378208)

[RoVitals](https://rovitals.com/about) samples public player counts. Each daily record has the Roblox place ID, average and peak simultaneous players, and the approximate increase in the visit counter. Peak values are kept for reference. The charts compare averages. Rounded visit counts, sampling error, repeat entries and time boundaries limit precision.

For each weekend, sum the two daily averages, multiply by 1,440 and divide by weekend visits to estimate player-minutes per recorded visit. The weekend charts divide December 12–13 values by December 5–6 values. Monday ratios use December 14 divided by December 7. Time per visit is derived from the same inputs as the other bars, so those three bars are mathematically linked. None measures individual retention.

## Local model results

One run per model on the same three factual questions, December 15, 2026. All used a 4,096-token context on a laptop with 32 GB RAM and an 8 GB RTX 5070. Thinking was disabled where supported. The installed Qwen3 30B variant required thinking. Times include loading and unloading. These are task-specific observations and the runs used different output lengths.

| Model | Exact answers | Total seconds | Generated tokens per second |
|---|---:|---:|---:|
| Qwen3 8B | 1/3 | 20.5 | 61.4 |
| Qwen3 30B | 1/3 | 44.0 | 39.6 |
| Qwen3.8 27B | 2/3 | 57.4 | 3.9 |

All three found the highest minutes per visit. Only Qwen3.8 identified the Monday growth leader. All three missed Speed Draw! as the one game with a weekend increase and Monday decline. Use Python for rankings, ratios and graphs.

Given the computed observations, the new `chip-research` profile proposed testing five versus ten seconds of elevator pause time. That tests the length of a pause. To test whether players value making the choice at all, start with the optional versus automatic comparison above. Its draft also excluded early quitters from the replay denominator. Keep them in the test.

In a separate follow-up, the profile with thinking off confused finishing a run with replaying. With low thinking enabled it correctly counted new runs and included quitters. It chose its own five-minute window. Specify the time window and exclude automatic restarts when requesting a metric. The scripts use low thinking for profile drafts. This costs extra time.

## Run it locally

From the research branch root, Python 3.10+ can print the table offline. Matplotlib is only needed for `--graph`.

```powershell
python -B research/area51/compare.py
python -B research/area51/compare.py --graph
```

For an optional local experiment draft, use [Ollama](https://ollama.com/library/qwen3.8:27b) and the [research profile](Modelfile). On a machine where the profile already exists, only the last command is needed.

```powershell
ollama pull qwen3.8:27b
ollama create chip-research -f research/area51/Modelfile
python -B research/area51/compare.py --model chip-research:latest
```

The default draft receives three computed observations and the elevator concept. The script sends prompts to the local Ollama endpoint and saves responses in ignored `out/area51/` files. Repeating a model and mode replaces its previous draft. It never executes the response or uses it to draw the graphs. The profile uses a 4,096-token context. The script requests unloading after each run so large models can take turns.

Use the optional quiz to compare installed models on the same raw table. It checks the first three answers for the expected game names and exact two-decimal numbers in order. It can reject alternate wording or formatting, and it cannot judge the experimental design.

```powershell
python -B research/area51/compare.py --quiz --model qwen3:8b --model qwen3:30b --model qwen3.8:27b
```
