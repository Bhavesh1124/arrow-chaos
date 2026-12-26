#!/usr/bin/env python3
"""Mirrors BoardModel & PuzzleSolver (BFS) to verify every level in data/levels.json."""
import json
import sys
from collections import deque
from copy import deepcopy
from pathlib import Path

DIRS = {"U": (0, -1), "D": (0, 1), "L": (-1, 0), "R": (1, 0)}
SLASH = {"R": "U", "U": "R", "L": "D", "D": "L"}
BACKSLASH = {"R": "D", "D": "R", "L": "U", "U": "L"}
ROT_CW = {"U": "R", "R": "D", "D": "L", "L": "U"}
ROT_CCW = {"U": "L", "L": "D", "D": "R", "R": "U"}
MAX_BOUNCES = 12
MAX_STEPS = 48
MAX_STATES = 3500


class Board:
    def __init__(self, d):
        self.id = d["id"]
        self.title = d["title"]
        self.size = d["size"]
        self.strict_gates = bool(d.get("strict_gates", False))
        self.arrows = deepcopy(d.get("arrows", []))
        self.bumpers = deepcopy(d.get("bumpers", []))
        self.rotators = deepcopy(d.get("rotators", []))
        self.portals = deepcopy(d.get("portals", []))
        self.switches = deepcopy(d.get("switches", []))
        self.gates = deepcopy(d.get("gates", []))
        self.walls = set(tuple(w) for w in d.get("walls", []))

    def clone(self):
        b = Board.__new__(Board)
        b.id = self.id
        b.title = self.title
        b.size = self.size
        b.strict_gates = self.strict_gates
        b.arrows = deepcopy(self.arrows)
        b.bumpers = deepcopy(self.bumpers)
        b.rotators = deepcopy(self.rotators)
        b.portals = deepcopy(self.portals)
        b.switches = deepcopy(self.switches)
        b.gates = deepcopy(self.gates)
        b.walls = set(self.walls)
        return b

    def key(self):
        ap = sorted(
            f"{a['id']}:{a['x']},{a['y']}:{a['dir']}:{int(bool(a.get('locked', False)))}"
            for a in self.arrows
        )
        bp = sorted(f"{x['id']}:{x['kind']}" for x in self.bumpers)
        return "|".join(ap) + "#" + "|".join(bp)

    def arrow_cells(self, a):
        dx, dy = DIRS[a["dir"]]
        return [(a["x"] - dx * i, a["y"] - dy * i) for i in range(a.get("length", 1))]

    def in_bounds(self, c):
        return 0 <= c[0] < self.size and 0 <= c[1] < self.size

    def bumper_at(self, c):
        for b in self.bumpers:
            if (b["x"], b["y"]) == c:
                return b
        return None

    def rotator_at(self, c):
        for r in self.rotators:
            if (r["x"], r["y"]) == c:
                return r
        return None

    def portal_at(self, c):
        for p in self.portals:
            if (p["x"], p["y"]) == c:
                return p
        return None

    def portal_by_id(self, pid):
        for p in self.portals:
            if p["id"] == pid:
                return p
        return None

    def switch_at(self, c):
        for s in self.switches:
            if (s["x"], s["y"]) == c:
                return s
        return None

    def gate_at(self, edge, idx):
        for g in self.gates:
            if g["edge"] == edge and g["index"] == idx:
                return g
        return None

    def static_obstacle(self, c):
        return c in self.walls or self.bumper_at(c) or self.rotator_at(c) or self.portal_at(c)

    def validate_no_overlaps(self):
        seen = {}
        for a in self.arrows:
            for c in self.arrow_cells(a):
                if not self.in_bounds(c):
                    return f"Arrow {a['id']} out of bounds at {c}"
                if c in seen:
                    return f"Overlap between {seen[c]} and {a['id']} at {c}"
                if self.static_obstacle(c):
                    return f"Arrow {a['id']} overlaps static obstacle at {c}"
                seen[c] = a["id"]
        return None

    def can_slide(self, aid, delta):
        a = next((x for x in self.arrows if x["id"] == aid), None)
        if not a or a.get("locked", False):
            return False
        dx, dy = DIRS[a["dir"]]
        s = 1 if delta > 0 else -1
        occupied = set()
        for o in self.arrows:
            if o["id"] != aid:
                occupied.update(self.arrow_cells(o))
        cur_cells = self.arrow_cells(a)
        for k in range(1, abs(delta) + 1):
            for cx, cy in cur_cells:
                t = (cx + dx * s * k, cy + dy * s * k)
                if not self.in_bounds(t) or t in occupied or self.static_obstacle(t):
                    return False
        return True

    def apply_slide(self, aid, delta):
        a = next(x for x in self.arrows if x["id"] == aid)
        dx, dy = DIRS[a["dir"]]
        a["x"] += dx * delta
        a["y"] += dy * delta

    def simulate_launch(self, aid):
        a = next((x for x in self.arrows if x["id"] == aid), None)
        if not a or a.get("locked", False):
            return False, "locked", 0, []
        cur = (a["x"], a["y"])
        d = a["dir"]
        col = a["color"]
        bounces = 0
        sw_hit = []
        occupied = set()
        for o in self.arrows:
            if o["id"] != aid:
                occupied.update(self.arrow_cells(o))
        for _ in range(MAX_STEPS):
            dx, dy = DIRS[d]
            nxt = (cur[0] + dx, cur[1] + dy)
            if not self.in_bounds(nxt):
                if nxt[1] < 0:
                    edge, idx = "top", cur[0]
                elif nxt[1] >= self.size:
                    edge, idx = "bottom", cur[0]
                elif nxt[0] < 0:
                    edge, idx = "left", cur[1]
                else:
                    edge, idx = "right", cur[1]
                g = self.gate_at(edge, idx)
                if g:
                    if g["color"] != "any" and g["color"] != col:
                        return False, "wrong_gate", bounces, sw_hit
                elif self.strict_gates:
                    return False, "wrong_gate", bounces, sw_hit
                return True, "ok", bounces, sw_hit
            if nxt in self.walls:
                return False, "wall", bounces, sw_hit
            if nxt in occupied:
                return False, "arrow", bounces, sw_hit
            cur = nxt
            sw = self.switch_at(cur)
            if sw:
                sw_hit.extend(sw.get("targets", []))
            b = self.bumper_at(cur)
            if b:
                bounces += 1
                if bounces > MAX_BOUNCES:
                    return False, "max_bounces", bounces, sw_hit
                d = SLASH[d] if b["kind"] == "slash" else BACKSLASH[d]
                continue
            r = self.rotator_at(cur)
            if r:
                bounces += 1
                if bounces > MAX_BOUNCES:
                    return False, "max_bounces", bounces, sw_hit
                d = ROT_CW[d] if r["turn"] == "cw" else ROT_CCW[d]
                continue
            p = self.portal_at(cur)
            if p:
                dest = self.portal_by_id(p["pair_id"])
                if dest:
                    cur = (dest["x"], dest["y"])
                    ex = p.get("exit_dir", "same")
                    if ex != "same":
                        d = ex
                    continue
        return False, "loop", bounces, sw_hit

    def apply_launch(self, aid):
        ok, reason, bounces, sw_hit = self.simulate_launch(aid)
        if not ok:
            return False, reason, bounces
        a = next(x for x in self.arrows if x["id"] == aid)
        self.arrows = [x for x in self.arrows if x["id"] != aid]
        trigs = list(dict.fromkeys(sw_hit + a.get("triggers", [])))
        for b in self.bumpers:
            if b["id"] in trigs:
                b["kind"] = "backslash" if b["kind"] == "slash" else "slash"
        if a.get("is_key", False):
            for o in self.arrows:
                if o.get("locked", False) and o.get("lock_color", "") == a["color"]:
                    o["locked"] = False
        return True, "ok", bounces


def solve(board):
    q = deque([(board.clone(), [], 0)])
    visited = {board.key()}
    explored = 0
    while q and explored < MAX_STATES:
        cur, moves, max_b = q.popleft()
        explored += 1
        for a in cur.arrows:
            if a.get("locked", False):
                continue
            aid = a["id"]
            ok, _, b = cur.simulate_launch(aid)[:3]
            if ok:
                nb = cur.clone()
                nb.apply_launch(aid)
                nm = moves + [("launch", aid)]
                nmax = max(max_b, b)
                if not nb.arrows:
                    return True, nm, nmax, explored
                k = nb.key()
                if k not in visited:
                    visited.add(k)
                    q.append((nb, nm, nmax))
        for a in cur.arrows:
            if a.get("locked", False) or a.get("length", 1) < 2:
                continue
            aid = a["id"]
            for delta in (-1, 1):
                if cur.can_slide(aid, delta):
                    nb = cur.clone()
                    nb.apply_slide(aid, delta)
                    k = nb.key()
                    if k not in visited:
                        visited.add(k)
                        q.append((nb, moves + [("slide", aid, delta)], max_b))
    return False, [], 0, explored


def main():
    path = Path(__file__).resolve().parent.parent / "data" / "levels.json"
    levels = json.loads(path.read_text())
    all_ok = True
    updated = False
    for lvl in levels:
        board = Board(lvl)
        ov = board.validate_no_overlaps()
        if ov:
            print(f"[FAIL] Level {lvl['id']} ({lvl['title']}): {ov}")
            all_ok = False
            continue
        ok, moves, max_b, explored = solve(board)
        if not ok:
            print(f"[FAIL] Level {lvl['id']} ({lvl['title']}): UNSOLVABLE (explored={explored})")
            all_ok = False
        else:
            par = len(moves)
            if lvl.get("par") != par:
                lvl["par"] = par
                updated = True
            print(f"[PASS] Level {lvl['id']:2d} ({lvl['title']:<16}) | size={lvl['size']}x{lvl['size']} | par={par} | max_bounce={max_b} | states={explored} | moves={moves}")
    if updated and "--write-par" in sys.argv:
        path.write_text(json.dumps(levels, indent=2) + "\n")
        print("Updated optimal par values in levels.json")
    sys.exit(0 if all_ok else 1)


if __name__ == "__main__":
    main()
