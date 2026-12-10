# Generates the DEFS block for ReplicatedStorage/Floor2Levels.lua from the FLOOR2-DESIGN.md level table.
# Rules: target counts scaled to Floor 1's proven caps (<=12 obstacles, <=4 per category, 3 categories),
# no module 3 times in a row, pendulums at most 1 per level, debuts first in their (TeachSafe) level.
CAT = dict(buoy_hop='M', water_pool='M', rope_swing='P', elevator_lift='V', companion_switch='U', chase_wall='H',
    current_channel='P', ferry_raft='P', companion_boost='U', drawbridge_cycle='T', gravity_flip_zone='M',
    collapsing_pier='H', jump_pad='U', ladder='V', vanishing_tile='T', conveyor='P', slide='M', killbrick_wall='H',
    beat_block='T', falling_platform='T', button='U', thin_platform='V', pendulum_chain='T', truss_flick='M',
    head_hitter='M', transparent_pathway='V', pendulum_drift='T', spinning_bar='H', rotating_ring='P')
T = [  # (mix, teachSafe, debuts) straight from the design doc table (crescendo -> pendulum_chain)
 ("buoy_hop 3, companion_switch 3, elevator_lift 3, jump_pad 2, ladder 1", 1, "buoy_hop companion_switch elevator_lift"),
 ("water_pool 3, rope_swing 3, vanishing_tile 3, conveyor 2, slide 2", 1, "water_pool rope_swing"),
 ("chase_wall 4, current_channel 4, killbrick_wall 3, ladder 2, conveyor 2", 1, "chase_wall current_channel"),
 ("water_pool 4, beat_block 4, companion_switch 3, buoy_hop 3, falling_platform 2", 0, ""),
 ("elevator_lift 5, rope_swing 5, button 4, thin_platform 3", 0, ""),
 ("ferry_raft 5, companion_boost 4, chase_wall 5, current_channel 5", 1, "ferry_raft companion_boost"),
 ("water_pool 6, pendulum_chain 5, elevator_lift 5, truss_flick 4", 0, ""),
 ("gravity_flip_zone 5, drawbridge_cycle 5, chase_wall 6, head_hitter 5", 1, "gravity_flip_zone drawbridge_cycle"),
 ("ferry_raft 6, elevator_lift 6, companion_boost 5, rope_swing 6", 0, ""),
 ("buoy_hop 6, beat_block 6, current_channel 6, conveyor 6", 0, ""),
 ("collapsing_pier 7, elevator_lift 6, companion_switch 6, ladder 6", 1, "collapsing_pier"),
 ("gravity_flip_zone 7, drawbridge_cycle 7, ferry_raft 7, water_pool 6", 0, ""),
 ("collapsing_pier 7, chase_wall 7, rope_swing 7, transparent_pathway 7", 0, ""),
 ("gravity_flip_zone 8, pendulum_drift 7, spinning_bar 7, buoy_hop 7", 0, ""),
 ("ferry_raft 8, elevator_lift 8, companion_boost 7, rotating_ring 8", 0, ""),
 ("water_pool 8, drawbridge_cycle 8, companion_switch 8, pendulum_chain 8", 0, ""),
 ("collapsing_pier 9, current_channel 9, elevator_lift 8, spinning_bar 8", 0, ""),
 ("chase_wall 9, gravity_flip_zone 9, pendulum_drift 9, drawbridge_cycle 8", 0, ""),
]
N = [5, 6, 6, 7, 6, 7, 7, 8, 8, 8, 9, 9, 9, 10, 10, 10, 11, 12]
AREA = ["Docks"] * 6 + ["Cliffs"] * 6 + ["Lighthouse"] * 6
out = []
for li, ((mix, safe, deb), n) in enumerate(zip(T, N), 1):
    items = [(s.split()[0], int(s.split()[1])) for s in mix.split(", ")]
    total = sum(c for _, c in items)
    want = {m: max(1, round(c * n / total)) for m, c in items}
    for m in want:
        if m.startswith("pendulum"): want[m] = 1
    # per-category cap 4
    for cat in set(CAT[m] for m in want):
        ms = [m for m in want if CAT[m] == cat]
        while sum(want[m] for m in ms) > 4:
            big = max(ms, key=lambda m: want[m]); want[big] -= 1
    while sum(want.values()) > n:
        big = max(want, key=lambda m: want[m]); want[big] -= 1
    while sum(want.values()) < n:
        cands = [m for m in want if not m.startswith("pendulum") and sum(want[x] for x in want if CAT[x] == CAT[m]) < 4]
        if not cands: break
        small = min(cands, key=lambda m: want[m]); want[small] += 1
    want = {m: c for m, c in want.items() if c > 0}
    # order: debuts first, then round-robin by remaining count, never 3 in a row
    seq, left = [], dict(want)
    for d in deb.split():
        if left.get(d): seq.append(d); left[d] -= 1
    while sum(left.values()):
        opts = sorted([m for m in left if left[m]], key=lambda m: -left[m])
        pick = next((m for m in opts if not (len(seq) >= 1 and seq[-1] == m)), opts[0])
        seq.append(pick); left[pick] -= 1
    for i in range(2, len(seq)):
        assert not (seq[i] == seq[i-1] == seq[i-2]), (li, seq)
    cats = set(CAT[m] for m in seq); assert len(cats) <= 3, (li, cats)
    if safe:
        w, t, g = 10, 1.5, 3
    else:
        w, t, g = max(5, round(8 - 0.2 * (li - 4), 1)), max(0.4, round(1.0 - 0.035 * (li - 4), 2)), (4 if li < 10 else 5 if li < 14 else 6)
    cp = [] if n <= 6 else [n // 2] if n <= 9 else [n // 3, 2 * n // 3]
    lines = [f'\t{{ Level = {li}, Area = "{AREA[li-1]}", TeachSafe = {"true" if safe else "false"},', "\t\tObstacles = {"]
    lines.append(",\n".join(f'\t\t\t{{ Name = "{m}", Params = {{ Width = {w}, Timing = {t}, Gap = {g} }} }}' for m in seq))
    lines.append("\t\t},")
    lines.append(f"\t\tCheckpointPositions = {{ {', '.join(map(str, cp))} }} }},")
    out.append("\n".join(lines))
    print(li, len(seq), sorted(cats), seq)
open(__import__("sys").argv[1], "w").write("\n".join(out) + "\n")
