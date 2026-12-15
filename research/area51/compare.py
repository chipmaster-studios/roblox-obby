"""Compare two Roblox weekends and the following Mondays. Python 3.10+."""
import argparse
import csv
from datetime import date, timedelta
import json
from pathlib import Path
from statistics import mean
import re
import time
import urllib.request

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[1] / "out" / "area51"
MODELS = ("qwen3:8b", "qwen3:30b", "qwen3.8:27b", "chip-research:latest")
DAYS = [(date(2026, 12, 1) + timedelta(days=i)).isoformat() for i in range(14)]


def load():
    games = {}
    with (HERE / "daily.csv").open(encoding="utf-8-sig", newline="") as f:
        for row in csv.DictReader(f):
            name, day = row["game"], row["date_utc"]
            ccu, peak, visits = (int(row[k]) for k in ("mean_ccu", "peak_ccu", "approx_visits_added"))
            series = games.setdefault(name, {})
            if day in series or not 0 < ccu <= peak or visits <= 0:
                raise ValueError(f"Check {name} {day}")
            series[day] = ccu, visits
    if len(games) != 8 or any(sorted(s) != DAYS for s in games.values()):
        raise ValueError("Need all 14 days for each of the 8 titles")
    return {name: [series[d] for d in DAYS] for name, series in games.items()}


def compare(rows):
    def weekend(days):
        players, visits = zip(*days)
        return mean(players), sum(visits), 1440 * sum(players) / sum(visits)

    first, second = weekend(rows[4:6]), weekend(rows[11:13])
    ratios = [b / a for a, b in zip(first, second)]
    return (*ratios, rows[13][0] / rows[6][0], second[2])


def expected(scores):
    monday = max(scores, key=lambda n: scores[n][3])
    reversal, = [n for n, s in scores.items() if s[0] > 1 and s[3] < 1]
    longest = max(scores, key=lambda n: scores[n][4])
    return [(monday, scores[monday][3]),
            (reversal, scores[reversal][0], scores[reversal][3]),
            (longest, scores[longest][4])]


def check_answer(answer, scores):
    """Screen only the first three lines for the exact requested facts."""
    lines = [s.strip() for s in answer.splitlines() if s.strip()]
    checks = []
    for line, (game, *values) in zip((lines + [""] * 3), expected(scores)):
        line = re.sub(r"^\s*\d{1}[.)]\s+", "", line.replace("*", ""))
        reported = re.findall(r"\b\d+\.\d+", line)
        names = [n for n in scores if n.lower() in line.lower()]
        checks.append(names == [game] and reported == [f"{v:.2f}" for v in values])
    return checks


def experiment_prompt(scores):
    (leader, monday), (other, wk, follow), (longest, mins) = expected(scores)
    return f"""Here are verified descriptive observations from two public Roblox weekends.
{leader} had the largest Monday-over-Monday CCU increase ({monday:.2f}x).
{other} rose on weekends ({wk:.2f}x) but Monday fell ({follow:.2f}x).
{longest} led in estimated minutes per visit ({mins:.2f}).
These comparisons cannot establish any cause, unique player count or retention.
We are testing an original co-op rescue elevator. Partners can pause the elevator
to pick up a passenger while water rises. Use this game only.
Give one hypothesis for why a pair might play again, one alternative explanation,
one A/B test changing exactly one variable, a replay metric with a denominator,
and a result that would weaken the hypothesis. Avoid invented facts or claims
about the games above. No extra features or numerical predictions. Under 130 words."""


def ask(model, table, scores, benchmark):
    prompt = """Use only this table of eight Roblox games. Each of the first four numeric
columns is a multiplier. Weekends compare Dec 12-13 vs Dec 5-6. Monday compares Dec 14 vs Dec 7.
The last column is estimated minutes per visit on the later weekend. CCU is average concurrent
players. Visits may repeat. Public counts cannot identify traffic sources or retention.
""" + table + """
Reply in five short lines in order. Use exact game names and copy numbers from the table.
1. Name the Monday growth leader and its multiplier.
2. Which game grew weekend CCU but declined on Monday versus prior Monday? Give both ratios.
3. Which game had the highest later weekend minutes per visit? Give minutes.
4. Can we claim one video caused Road to Area 51 growth? Name missing data.
5. Propose one test for our original co-op elevator game. Change one thing and measure voluntary replay.
Keep the entire answer under 120 words."""
    if not benchmark:
        prompt = experiment_prompt(scores)
    body = dict(model=model, prompt=prompt, stream=False, keep_alive=0,
                options=dict(num_ctx=4096, num_predict=1536, temperature=0, seed=51))
    if model != "qwen3:30b":
        body["think"] = "low" if model == "chip-research:latest" and not benchmark else False
    req = urllib.request.Request("http://127.0.0.1:11434/api/generate",
                                 json.dumps(body).encode(), {"Content-Type": "application/json"})
    started = time.monotonic()
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    with opener.open(req, timeout=600) as r:
        result = json.load(r)
    elapsed = time.monotonic() - started
    answer = result["response"].rsplit("</think>", 1)[-1].strip()
    speed = result["eval_count"] * 1e9 / max(1, result["eval_duration"])
    report = f"{model} | {elapsed:.1f}s total | {speed:.1f} tokens/s | {result['done_reason']}"
    print(report, flush=True)
    if not answer or result["done_reason"] == "length":
        raise ValueError("Incomplete answer. Inspect model context and token budget.")
    if benchmark:
        checks = check_answer(answer, scores)
        print("Name and number checks:", checks, flush=True)
        report += f" | checks {checks}"
    suffix = "-quiz" if benchmark else "-draft"
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / (model.replace(":", "-") + suffix + ".txt")).write_text(
        report + "\n" + prompt + "\n\n" + answer + "\n", encoding="utf-8")
    print(answer, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", choices=MODELS, action="append", default=[])
    parser.add_argument("--quiz", action="store_true", help="Test raw table reading instead of drafting")
    parser.add_argument("--graph", action="store_true")
    args = parser.parse_args()
    games = load()
    scores = {name: compare(rows) for name, rows in games.items()}
    table = "Game | weekend CCU x | visits x | min/visit x | Monday CCU x | later min/visit\n"
    table += "\n".join(name + " | " + " | ".join(f"{v:.2f}" for v in values)
                       for name, values in scores.items())
    print(table, flush=True)
    if args.graph:
        from charts import plot
        plot(games, scores, HERE)
    for model in args.model:
        ask(model, table, scores, args.quiz)


if __name__ == "__main__":
    main()
