"""Rebuild the report plots from daily.csv with matplotlib."""
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.ticker import FuncFormatter

INK, MUTED, BLUE, GREEN = "#102945", "#49647c", "#165bc0", "#007268"
PALE, GRID, ORANGE = "#eaf2fa", "#d9e3ec", "#b44b1e"


def frame(ax):
    ax.spines[:].set_visible(False)
    ax.tick_params(axis="both", length=0, labelsize=9, colors=MUTED, pad=5)
    ax.set_axisbelow(True)


def plot(games, scores, folder):
    fig, axes = plt.subplots(2, 4, figsize=(12, 6.3), dpi=130)
    fig.subplots_adjust(left=.045, right=.985, top=.73, bottom=.14, wspace=.25, hspace=.78)
    fig.text(.026, .914, "How much of the weekend surge lasted into Monday?",
             size=20, weight="bold", color=INK)
    fig.text(.027, .854, "Average concurrent players, Dec 1–14, 2026 UTC     /     Weekends shaded"
             "     /     Dots compare Dec 7 and 14", size=11, color=MUTED)
    for i, (ax, (name, rows)) in enumerate(zip(axes.flat, games.items())):
        frame(ax)
        players = [p / 1000 for p, _ in rows]
        for edge in (4.5, 11.5):
            ax.axvspan(edge, edge + 2, color=PALE, zorder=-1)
        ax.set_xlim(.6, 14.65)
        ax.set_ylim(0, max(players) * 1.08)
        ax.set_yticks([0, max(players)])
        ax.yaxis.set_major_formatter(FuncFormatter(lambda v, _: f"{v:.0f}k" if v else "0"))
        ax.set_xticks([1, 7, 14])
        ax.grid(axis="y", color=GRID)
        color = BLUE if i == 0 else MUTED
        ax.plot(range(1, 15), players, lw=2.5, color=color)
        change = scores[name][3] - 1
        accent = GREEN if change > 0 else ORANGE
        ax.scatter([7, 14], [players[6], players[13]], color=accent, s=43, zorder=4,
                   edgecolor="white", linewidth=.9)
        ax.text(0, 1.28, name, transform=ax.transAxes, size=11, color=color, weight="bold")
        ax.text(0, 1.09, f"Monday {change:+.0%}", transform=ax.transAxes, size=10, color=accent)
    fig.text(.027, .035, "Source   RoVitals daily history     /     Each game has its own vertical scale."
             " Monday change compares daily averages.", color=MUTED, size=9)
    fig.savefig(folder / "trends.png")
    plt.close(fig)

    fig, axes = plt.subplots(1, 3, figsize=(11.7, 5.8), dpi=130, sharey=True)
    fig.subplots_adjust(left=.23, right=.965, top=.725, bottom=.145, wspace=.21)
    fig.text(.03, .905, "Road to Area 51 led growth across all three measures", size=18, weight="bold", color=INK)
    fig.text(.031, .837, "Dec 12–13 divided by Dec 5–6, 2026 UTC    /    1× means unchanged"
             "    /    Each panel uses its own scale", size=11, color=MUTED)
    order = sorted(scores, key=lambda n: scores[n][0], reverse=True)
    for j, (ax, title, limit, ticks) in enumerate(zip(
            axes, ["Average players", "Visits", "Est. minutes per visit"],
            [8.4, 7.4, 1.34], [[0, 1, 3, 5, 7], [0, 1, 3, 5], [0, .5, 1]])):
        frame(ax)
        ax.set_title(title, color=INK, size=12, weight="bold", pad=10, loc="left")
        ax.set_xlim(0, limit)
        ax.set_xticks(ticks, [f"{v:g}×" for v in ticks])
        ax.axvline(1, color=MUTED, ls=":", lw=1.2, zorder=2)
        for i, name in enumerate(order):
            val = scores[name][j]
            color = BLUE if i == 0 else (GREEN if val >= 1 else ORANGE)
            ax.barh(i, val, height=.5, color=color)
            ax.text(val + limit * .022, i, f"{val:.2f}×", va="center", color=INK, size=10,
                    bbox=dict(facecolor="white", edgecolor="none", pad=.4))
    axes[0].set_yticks(range(len(order)), order, color=INK, size=10.5)
    axes[0].invert_yaxis()
    fig.text(.031, .045, "Source   RoVitals daily history   /   Average players = visits × estimated"
             " minutes per visit ÷ 2,880 minutes. Visits may include repeat entries.", size=9, color=MUTED)
    fig.savefig(folder / "weekends.png")
    plt.close(fig)
    # Compare the two games with nearly identical Dec 7 audiences.
    fig, axes = plt.subplots(1, 3, figsize=(11.8, 4.65), dpi=130)
    fig.subplots_adjust(left=.068, right=.961, top=.67, bottom=.21, wspace=.38)
    fig.text(.034, .884, "A week apart, two journeys diverged", size=21, weight="bold", color=INK)
    fig.text(.035, .78, "Road to Area 51", color=BLUE, size=12, weight="bold")
    fig.text(.206, .78, "Dead Rails", color=GREEN, size=12, weight="bold")
    fig.text(.385, .78, "Daily averages and totals, December 7–14, 2026 UTC", color=MUTED, size=11)
    for j, (ax, title, unit, top) in enumerate(zip(axes,
            ["Concurrent players", "Daily visits", "Est. minutes per visit"],
            ["k", "M", ""], [125, 14, 21])):
        frame(ax)
        ax.set_title(title, fontsize=12, weight="bold", loc="left", pad=9, color=INK)
        ax.axvspan(11.5, 13.5, color=PALE, zorder=-1)
        ax.set_xticks([7, 9, 11, 13, 14])
        ax.set_xlim(6.8, 15.6)
        ax.set_ylim(0, top)
        ax.yaxis.set_major_formatter(FuncFormatter(lambda v, _, u=unit: f"{v:g}{u}" if v else "0"))
        ax.grid(axis="y", color=GRID)
        for game, color in [("Road to Area 51", BLUE), ("Dead Rails", GREEN)]:
            y = [(p / 1000, v / 1e6, p * 1440 / v)[j] for p, v in games[game][6:]]
            ax.plot(range(7, 15), y, color=color, lw=2.6, marker="o", ms=4)
            ax.text(14.21, y[-1], f"{y[-1]:.1f}{unit}", va="center", color=color,
                    fontsize=10, weight="bold")
    fig.text(.035, .058, "Source   RoVitals daily history     /     Weekend shaded. Estimated"
             " minutes use public visit counts, which include repeat entries.", size=9.5, color=MUTED)
    fig.savefig(folder / "journeys.png")
    plt.close(fig)
