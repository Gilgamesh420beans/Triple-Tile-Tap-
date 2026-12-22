#!/usr/bin/env python3
"""Tune the Very hard levels with the exact solver (development tool).

    python3 tools/tune_levels.py [--godot PATH] [--iters 5000] [--jobs 2]

1. Godot exports every Very hard level's board (tools/export_boards.gd).
2. tools/solver.c improves each board by swapping animals between tiles,
   keeping swaps that leave it winnable with fewer safe choices.
3. The animals and one proven winning order are saved to data/level_seeds.json.
   The game replays that order when the level loads, to check it still works.

Re-run this whenever the board layouts or tier schedule change.
"""
import argparse, json, os, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--iters", type=int, default=5000)
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--first", type=int, default=1)
    ap.add_argument("--last", type=int, default=1000)
    ap.add_argument("--budget", type=int, default=30000, help="solver search limit per question")
    a = ap.parse_args()

    tmp = tempfile.mkdtemp()
    solver = os.path.join(tmp, "solver")
    subprocess.run(["gcc", "-O3", "-march=native", "-Wno-unused-result", "-o", solver,
                    os.path.join(ROOT, "tools", "solver.c")], check=True)
    boards = os.path.join(tmp, "boards.txt")
    subprocess.run([a.godot, "--headless", "--path", ROOT, "--script", "res://tools/export_boards.gd", "--",
                    boards, str(a.first), str(a.last), "1", "Very hard"], check=True, stdin=subprocess.DEVNULL)

    # split the boards between jobs
    chunks = open(boards).read().split("BOARD ")[1:]
    parts = [chunks[i::a.jobs] for i in range(a.jobs)]
    procs = []
    for i, part in enumerate(parts):
        f = os.path.join(tmp, "part%d.txt" % i)
        open(f, "w").write("".join("BOARD " + c for c in part))
        procs.append(subprocess.Popen([solver, str(a.budget), "opt", str(a.iters)], stdin=open(f),
                                      stdout=subprocess.PIPE, text=True))
    out = {}
    for p in procs:
        lines = p.communicate()[0].splitlines()
        for i in range(0, len(lines), 3):
            r = lines[i].split()
            level, ok, dec, before, after, mistakes, forced = int(r[1]), int(r[3]), int(r[4]), int(r[5]), int(r[6]), int(r[7]), int(r[8])
            if not ok:
                print("level %d: no tuned board (solver gave up)" % level, file=sys.stderr)
                continue
            out[str(level)] = {
                "types": [int(x) for x in lines[i + 1].split()[1:]],
                "order": [int(x) for x in lines[i + 2].split()[1:]],
                "decisions": dec, "safe_choices": after, "safe_choices_before": before,
                "decisions_with_losing_pick": mistakes, "forced_decisions": forced,
            }
    path = os.path.join(ROOT, "data", "level_seeds.json")
    old = {}
    if os.path.exists(path):
        old = json.load(open(path)).get("levels", {})
    old.update(out)
    data = {"about": "Very hard levels tuned by tools/tune_levels.py: animals per tile and a proven winning order. "
                     "safe_choices = times a player could pick a different tile and still win.",
            "levels": dict(sorted(old.items(), key=lambda kv: int(kv[0])))}
    with open(path, "w") as f:
        json.dump(data, f, separators=(",", ":"))
    n = len(out)
    if n:
        print("tuned %d levels: safe choices per game %.1f on average (was %.1f), %.0f%% of decisions have a losing pick" % (
            n, sum(v["safe_choices"] for v in out.values()) / n, sum(v["safe_choices_before"] for v in out.values()) / n,
            100 * sum(v["decisions_with_losing_pick"] for v in out.values()) / max(1, sum(v["decisions"] for v in out.values()))))


if __name__ == "__main__":
    main()
