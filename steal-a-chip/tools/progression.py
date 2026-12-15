"""Reproduce the pacing table in PROGRESSION.md. Python 3.10+, standard library."""
import math
from pathlib import Path
import random
import re
from statistics import median

CONFIG = (Path(__file__).resolve().parents[1] / "ReplicatedStorage/ChipConfig.lua").read_text()
TRIALS = 500
LIMIT = 1200
FALLBACK = 20
# Cumulative board count, fee for each board in this phase.
PROJECTS = ((2, 60), (6, 250), (14, 900))


def setting(name):
    return int(re.search(rf"\b{name}\s*=\s*(\d+)", CONFIG)[1])


RARITIES = [tuple(map(int, row)) for row in
            re.findall(r"Odds = (\d+), Price = (\d+), Income = (\d+)", CONFIG)]
assert sum(row[0] for row in RARITIES) == 100
COMMON = RARITIES[0]
SLOTS = setting("Slots")
INTERVAL = setting("OfferInterval")
STARTING_CASH = setting("StartingCash")


def run(players, reserve, trial, fallback=True):
    """reserve=None is v0. A pair gives reserves before and after cabinet one."""
    # Same offers and tie breaks in each scenario, irrespective of player behavior.
    offers = random.Random(trial)
    buyers = random.Random(100000 + trial)
    cash = [STARTING_CASH] * players
    pads = [[] for _ in cash]
    boards = [0] * players
    times = [dict() for _ in cash]

    def buy(i, price, income):
        cash[i] -= price
        pads[i].append(income)
        times[i].setdefault("buy", t)
        if len(pads[i]) == SLOTS:
            times[i].setdefault("full", t)

    for t in range(0, LIMIT + 1, INTERVAL):
        roll = offers.randrange(100)
        for odds, price, income in RARITIES:
            if roll < odds:
                break
            roll -= odds
        priority = buyers.random()
        eligible = [i for i in range(players) if len(pads[i]) < SLOTS and cash[i] >= price]
        if eligible:
            buy(eligible[int(priority * len(eligible))], price, income)

        for i, rack in enumerate(pads):
            if (fallback and reserve is not None and t >= FALLBACK
                    and "buy" not in times[i] and cash[i] >= COMMON[1]):
                buy(i, COMMON[1], COMMON[2])
            if reserve is None:
                keep = SLOTS
            elif isinstance(reserve, tuple):
                keep = reserve[int(boards[i] >= PROJECTS[0][0])]
            else:
                keep = reserve
            if len(rack) > keep:
                for goal, fee in PROJECTS:
                    if boards[i] < goal:
                        if cash[i] >= fee:
                            cash[i] -= fee
                            rack.remove(min(rack))
                            boards[i] += 1
                            times[i][boards[i]] = t
                        break
            assert 0 <= len(rack) <= SLOTS and cash[i] >= 0
            cash[i] += INTERVAL * sum(rack)
        stop = "full" if reserve is None else PROJECTS[-1][0]
        if all(stop in record for record in times):
            break
    return times


def summary(rows, key):
    values = sorted(r.get(key, math.inf) for r in rows)
    p90 = values[math.ceil(len(values) * .90) - 1]
    return "/".join(f"{v:g}" if math.isfinite(v) else f">{LIMIT}"
                    for v in (median(values), p90))


if __name__ == "__main__":
    print("players | reserve | first buy | first full | board 1 | board 2 | board 6 | board 14")
    for count in (1, 4, setting("PlotCount")):
        for label, keep, fallback in (("v0", None, False), ("1 no starter", 1, False),
                                      ("1", 1, True), ("3", 3, True), ("1 then 3", (1, 3), True)):
            results = [row for trial in range(TRIALS) for row in run(count, keep, trial, fallback)]
            print(count, label, summary(results, "buy"),
                  summary(results, "full") if keep is None else "-",
                  *(summary(results, k) if keep else "-" for k in (1, 2, 6, 14)), sep=" | ")
