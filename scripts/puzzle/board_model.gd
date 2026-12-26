class_name BoardModel
extends RefCounted
## Pure, deterministic puzzle state and simulation rules shared by gameplay and solver.

const MAX_BOUNCES: int = 12
const MAX_STEPS: int = 48

const DIRS: Dictionary = {
	"U": Vector2i(0, -1),
	"D": Vector2i(0, 1),
	"L": Vector2i(-1, 0),
	"R": Vector2i(1, 0),
}

const SLASH_REFLECT: Dictionary = {"R": "U", "U": "R", "L": "D", "D": "L"}
const BACKSLASH_REFLECT: Dictionary = {"R": "D", "D": "R", "L": "U", "U": "L"}
const ROT_CW: Dictionary = {"U": "R", "R": "D", "D": "L", "L": "U"}
const ROT_CCW: Dictionary = {"U": "L", "L": "D", "D": "R", "R": "U"}

var id: int = 1
var title: String = ""
var mechanic_tag: String = ""
var size: int = 4
var par: int = 1
var strict_gates: bool = false
var time_limit: float = 0.0
var is_boss: bool = false

var arrows: Array[Dictionary] = []
var bumpers: Array[Dictionary] = []
var rotators: Array[Dictionary] = []
var portals: Array[Dictionary] = []
var switches: Array[Dictionary] = []
var gates: Array[Dictionary] = []
var walls: Array[Vector2i] = []


static func from_dict(d: Dictionary) -> BoardModel:
	var m := BoardModel.new()
	m.id = int(d.get("id", 1))
	m.title = str(d.get("title", "Level"))
	m.mechanic_tag = str(d.get("mechanic_tag", "Classic"))
	m.size = int(d.get("size", 4))
	m.par = int(d.get("par", 1))
	m.strict_gates = bool(d.get("strict_gates", false))
	m.time_limit = float(d.get("time_limit", 0.0))
	m.is_boss = bool(d.get("is_boss", false))

	for a in d.get("arrows", []):
		var copy_a: Dictionary = a.duplicate(true)
		copy_a["x"] = int(copy_a.get("x", 0))
		copy_a["y"] = int(copy_a.get("y", 0))
		copy_a["length"] = int(copy_a.get("length", 1))
		copy_a["is_key"] = bool(copy_a.get("is_key", false))
		copy_a["locked"] = bool(copy_a.get("locked", false))
		copy_a["lock_color"] = str(copy_a.get("lock_color", ""))
		copy_a["timer"] = float(copy_a.get("timer", 0.0))
		copy_a["triggers"] = copy_a.get("triggers", []).duplicate()
		m.arrows.append(copy_a)

	for b in d.get("bumpers", []):
		var copy_b: Dictionary = b.duplicate(true)
		copy_b["x"] = int(copy_b.get("x", 0))
		copy_b["y"] = int(copy_b.get("y", 0))
		copy_b["rotatable"] = bool(copy_b.get("rotatable", false))
		m.bumpers.append(copy_b)

	for r in d.get("rotators", []):
		var copy_r: Dictionary = r.duplicate(true)
		copy_r["x"] = int(copy_r.get("x", 0))
		copy_r["y"] = int(copy_r.get("y", 0))
		m.rotators.append(copy_r)

	for p in d.get("portals", []):
		var copy_p: Dictionary = p.duplicate(true)
		copy_p["x"] = int(copy_p.get("x", 0))
		copy_p["y"] = int(copy_p.get("y", 0))
		copy_p["exit_dir"] = str(copy_p.get("exit_dir", "same"))
		m.portals.append(copy_p)

	for s in d.get("switches", []):
		var copy_s: Dictionary = s.duplicate(true)
		copy_s["x"] = int(copy_s.get("x", 0))
		copy_s["y"] = int(copy_s.get("y", 0))
		copy_s["targets"] = copy_s.get("targets", []).duplicate()
		m.switches.append(copy_s)

	for g in d.get("gates", []):
		var copy_g: Dictionary = g.duplicate(true)
		copy_g["index"] = int(copy_g.get("index", 0))
		m.gates.append(copy_g)

	for w in d.get("walls", []):
		if typeof(w) == TYPE_ARRAY and w.size() >= 2:
			m.walls.append(Vector2i(int(w[0]), int(w[1])))
		elif typeof(w) == TYPE_DICTIONARY:
			m.walls.append(Vector2i(int(w.get("x", 0)), int(w.get("y", 0))))

	return m


func clone() -> BoardModel:
	var m := BoardModel.new()
	m.id = id
	m.title = title
	m.mechanic_tag = mechanic_tag
	m.size = size
	m.par = par
	m.strict_gates = strict_gates
	m.time_limit = time_limit
	m.is_boss = is_boss
	for a in arrows:
		m.arrows.append(a.duplicate(true))
	for b in bumpers:
		m.bumpers.append(b.duplicate(true))
	for r in rotators:
		m.rotators.append(r.duplicate(true))
	for p in portals:
		m.portals.append(p.duplicate(true))
	for s in switches:
		m.switches.append(s.duplicate(true))
	for g in gates:
		m.gates.append(g.duplicate(true))
	m.walls = walls.duplicate()
	return m


func state_key() -> String:
	var parts: Array[String] = []
	for a in arrows:
		parts.append("%s:%d,%d:%s:%d" % [a["id"], int(a["x"]), int(a["y"]), a["dir"], 1 if a["locked"] else 0])
	parts.sort()
	var bparts: Array[String] = []
	for b in bumpers:
		bparts.append("%s:%s" % [b["id"], b["kind"]])
	bparts.sort()
	return "|".join(parts) + "#" + "|".join(bparts)


func get_arrow_by_id(arrow_id: String) -> Dictionary:
	for a in arrows:
		if str(a["id"]) == arrow_id:
			return a
	return {}


func get_arrow_cells(a: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var head := Vector2i(int(a["x"]), int(a["y"]))
	var step: Vector2i = DIRS[str(a["dir"])]
	var length: int = int(a.get("length", 1))
	for i in range(length):
		cells.append(head - step * i)
	return cells


func get_arrow_at(cell: Vector2i) -> Dictionary:
	for a in arrows:
		for c in get_arrow_cells(a):
			if c == cell:
				return a
	return {}


func get_bumper_at(cell: Vector2i) -> Dictionary:
	for b in bumpers:
		if Vector2i(int(b["x"]), int(b["y"])) == cell:
			return b
	return {}


func get_rotator_at(cell: Vector2i) -> Dictionary:
	for r in rotators:
		if Vector2i(int(r["x"]), int(r["y"])) == cell:
			return r
	return {}


func get_portal_at(cell: Vector2i) -> Dictionary:
	for p in portals:
		if Vector2i(int(p["x"]), int(p["y"])) == cell:
			return p
	return {}


func get_portal_by_id(portal_id: String) -> Dictionary:
	for p in portals:
		if str(p["id"]) == portal_id:
			return p
	return {}


func get_switch_at(cell: Vector2i) -> Dictionary:
	for s in switches:
		if Vector2i(int(s["x"]), int(s["y"])) == cell:
			return s
	return {}


func get_gate_at(edge: String, index: int) -> Dictionary:
	for g in gates:
		if str(g["edge"]) == edge and int(g["index"]) == index:
			return g
	return {}


func is_wall(cell: Vector2i) -> bool:
	return walls.has(cell)


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < size and cell.y >= 0 and cell.y < size


func is_solved() -> bool:
	return arrows.is_empty()


func is_static_obstacle(cell: Vector2i) -> bool:
	if is_wall(cell):
		return true
	if not get_bumper_at(cell).is_empty():
		return true
	if not get_rotator_at(cell).is_empty():
		return true
	if not get_portal_at(cell).is_empty():
		return true
	return false


func can_slide_arrow(arrow_id: String, delta_steps: int) -> bool:
	if delta_steps == 0:
		return false
	var a := get_arrow_by_id(arrow_id)
	if a.is_empty():
		return false
	if bool(a.get("locked", false)):
		return false
	var step_dir: Vector2i = DIRS[str(a["dir"])]
	var sign_dir: int = 1 if delta_steps > 0 else -1
	var count: int = abs(delta_steps)
	var cur_cells := get_arrow_cells(a)
	var own_set: Dictionary = {}
	for c in cur_cells:
		own_set[c] = true
	var occupied: Dictionary = {}
	for other in arrows:
		if str(other["id"]) == arrow_id:
			continue
		for c in get_arrow_cells(other):
			occupied[c] = true
	for k in range(1, count + 1):
		var offset: Vector2i = step_dir * (sign_dir * k)
		for c in cur_cells:
			var target: Vector2i = c + offset
			if not in_bounds(target):
				return false
			if occupied.has(target):
				return false
			if is_static_obstacle(target):
				return false
	return true


func apply_slide(arrow_id: String, delta_steps: int) -> bool:
	if not can_slide_arrow(arrow_id, delta_steps):
		return false
	for a in arrows:
		if str(a["id"]) == arrow_id:
			var step_dir: Vector2i = DIRS[str(a["dir"])]
			var new_head: Vector2i = Vector2i(int(a["x"]), int(a["y"])) + step_dir * delta_steps
			a["x"] = new_head.x
			a["y"] = new_head.y
			return true
	return false


func get_exit_edge(inside_cell: Vector2i, dir_str: String) -> Dictionary:
	var nxt: Vector2i = inside_cell + DIRS[dir_str]
	if nxt.y < 0:
		return {"edge": "top", "index": inside_cell.x}
	if nxt.y >= size:
		return {"edge": "bottom", "index": inside_cell.x}
	if nxt.x < 0:
		return {"edge": "left", "index": inside_cell.y}
	if nxt.x >= size:
		return {"edge": "right", "index": inside_cell.y}
	return {}


func simulate_launch(arrow_id: String) -> Dictionary:
	var a := get_arrow_by_id(arrow_id)
	if a.is_empty():
		return {"can_escape": false, "reason": "missing", "events": [], "bounces": 0, "switches_hit": []}
	if bool(a.get("locked", false)):
		return {"can_escape": false, "reason": "locked", "events": [], "bounces": 0, "switches_hit": []}

	var cur := Vector2i(int(a["x"]), int(a["y"]))
	var dir_str: String = str(a["dir"])
	var color: String = str(a.get("color", "blue"))
	var events: Array[Dictionary] = [{"type": "start", "pos": cur, "dir": dir_str}]
	var bounces: int = 0
	var switches_hit: Array[String] = []
	var steps: int = 0

	var occupied: Dictionary = {}
	for other in arrows:
		if str(other["id"]) == arrow_id:
			continue
		for c in get_arrow_cells(other):
			occupied[c] = true

	while steps < MAX_STEPS:
		steps += 1
		var nxt: Vector2i = cur + DIRS[dir_str]
		if not in_bounds(nxt):
			var edge_info := get_exit_edge(cur, dir_str)
			var gate := get_gate_at(str(edge_info["edge"]), int(edge_info["index"]))
			if not gate.is_empty():
				var gcol: String = str(gate.get("color", "any"))
				if gcol != "any" and gcol != color:
					events.append({"type": "blocked", "pos": cur, "dir": dir_str, "reason": "wrong_gate"})
					return {"can_escape": false, "reason": "wrong_gate", "events": events, "bounces": bounces, "switches_hit": switches_hit}
			elif strict_gates:
				events.append({"type": "blocked", "pos": cur, "dir": dir_str, "reason": "wrong_gate"})
				return {"can_escape": false, "reason": "wrong_gate", "events": events, "bounces": bounces, "switches_hit": switches_hit}
			events.append({"type": "exit", "pos": nxt, "dir": dir_str, "edge": edge_info["edge"], "index": edge_info["index"]})
			return {
				"can_escape": true,
				"reason": "ok",
				"events": events,
				"bounces": bounces,
				"switches_hit": switches_hit,
				"triggers": a.get("triggers", []).duplicate(),
				"unlock_color": color if bool(a.get("is_key", false)) else "",
			}

		if is_wall(nxt):
			events.append({"type": "blocked", "pos": nxt, "dir": dir_str, "reason": "blocked_wall"})
			return {"can_escape": false, "reason": "blocked_wall", "events": events, "bounces": bounces, "switches_hit": switches_hit}

		if occupied.has(nxt):
			events.append({"type": "blocked", "pos": nxt, "dir": dir_str, "reason": "blocked_arrow"})
			return {"can_escape": false, "reason": "blocked_arrow", "events": events, "bounces": bounces, "switches_hit": switches_hit}

		cur = nxt
		events.append({"type": "step", "pos": cur, "dir": dir_str})

		var sw := get_switch_at(cur)
		if not sw.is_empty():
			for t_id in sw.get("targets", []):
				switches_hit.append(str(t_id))
			events.append({"type": "switch", "pos": cur, "dir": dir_str})

		var bump := get_bumper_at(cur)
		if not bump.is_empty():
			bounces += 1
			if bounces > MAX_BOUNCES:
				events.append({"type": "blocked", "pos": cur, "dir": dir_str, "reason": "max_bounces"})
				return {"can_escape": false, "reason": "max_bounces", "events": events, "bounces": bounces, "switches_hit": switches_hit}
			if str(bump["kind"]) == "slash":
				dir_str = SLASH_REFLECT[dir_str]
			else:
				dir_str = BACKSLASH_REFLECT[dir_str]
			events.append({"type": "bounce", "pos": cur, "dir": dir_str, "bounce_index": bounces})
			continue

		var rot := get_rotator_at(cur)
		if not rot.is_empty():
			bounces += 1
			if bounces > MAX_BOUNCES:
				events.append({"type": "blocked", "pos": cur, "dir": dir_str, "reason": "max_bounces"})
				return {"can_escape": false, "reason": "max_bounces", "events": events, "bounces": bounces, "switches_hit": switches_hit}
			if str(rot["turn"]) == "cw":
				dir_str = ROT_CW[dir_str]
			else:
				dir_str = ROT_CCW[dir_str]
			events.append({"type": "rotate", "pos": cur, "dir": dir_str, "bounce_index": bounces})
			continue

		var portal := get_portal_at(cur)
		if not portal.is_empty():
			var dest := get_portal_by_id(str(portal.get("pair_id", "")))
			if not dest.is_empty():
				cur = Vector2i(int(dest["x"]), int(dest["y"]))
				var exit_d: String = str(portal.get("exit_dir", "same"))
				if exit_d != "same" and DIRS.has(exit_d):
					dir_str = exit_d
				events.append({"type": "portal", "pos": cur, "dir": dir_str})
				continue

	events.append({"type": "blocked", "pos": cur, "dir": dir_str, "reason": "loop"})
	return {"can_escape": false, "reason": "loop", "events": events, "bounces": bounces, "switches_hit": switches_hit}


func toggle_flippers(target_ids: Array) -> void:
	for b in bumpers:
		if target_ids.has(str(b["id"])):
			b["kind"] = "backslash" if str(b["kind"]) == "slash" else "slash"


func apply_launch(arrow_id: String) -> Dictionary:
	var sim := simulate_launch(arrow_id)
	if not bool(sim.get("can_escape", false)):
		return sim
	var idx: int = -1
	for i in range(arrows.size()):
		if str(arrows[i]["id"]) == arrow_id:
			idx = i
			break
	if idx >= 0:
		arrows.remove_at(idx)

	var all_triggers: Array = []
	for t in sim.get("switches_hit", []):
		if not all_triggers.has(t):
			all_triggers.append(t)
	for t in sim.get("triggers", []):
		if not all_triggers.has(t):
			all_triggers.append(t)
	if not all_triggers.is_empty():
		toggle_flippers(all_triggers)

	var unlock_col: String = str(sim.get("unlock_color", ""))
	if unlock_col != "":
		var unlocked_any: bool = false
		for a in arrows:
			if bool(a.get("locked", false)) and str(a.get("lock_color", "")) == unlock_col:
				a["locked"] = false
				unlocked_any = true
		sim["unlocked_any"] = unlocked_any
	return sim
