class_name PuzzleSolver
extends RefCounted
## BFS puzzle solver using the exact same BoardModel simulation rules as gameplay.

const MAX_STATES: int = 3500


static func solve(start_model: BoardModel) -> Dictionary:
	if start_model.is_solved():
		return {"solvable": true, "moves": [], "par": 0, "states_explored": 1}

	var queue: Array[Dictionary] = [{"model": start_model.clone(), "moves": []}]
	var visited: Dictionary = {start_model.state_key(): true}
	var head: int = 0
	var explored: int = 0

	while head < queue.size() and explored < MAX_STATES:
		var item: Dictionary = queue[head]
		head += 1
		explored += 1
		var cur: BoardModel = item["model"]
		var path: Array = item["moves"]

		# 1. Try launching every unlocked arrow
		for a in cur.arrows:
			if bool(a.get("locked", false)):
				continue
			var aid: String = str(a["id"])
			var sim := cur.simulate_launch(aid)
			if bool(sim.get("can_escape", false)):
				var nxt_model := cur.clone()
				nxt_model.apply_launch(aid)
				var nxt_path: Array = path.duplicate()
				nxt_path.append({"type": "launch", "id": aid})
				if nxt_model.is_solved():
					return {
						"solvable": true,
						"moves": nxt_path,
						"par": nxt_path.size(),
						"states_explored": explored,
					}
				var key := nxt_model.state_key()
				if not visited.has(key):
					visited[key] = true
					queue.append({"model": nxt_model, "moves": nxt_path})

		# 2. Try 1-step forward/backward slides for length >= 2 sliders
		for a in cur.arrows:
			if bool(a.get("locked", false)):
				continue
			if int(a.get("length", 1)) < 2:
				continue
			var aid: String = str(a["id"])
			for delta in [-1, 1]:
				if cur.can_slide_arrow(aid, delta):
					var nxt_model := cur.clone()
					nxt_model.apply_slide(aid, delta)
					var key := nxt_model.state_key()
					if not visited.has(key):
						visited[key] = true
						var nxt_path: Array = path.duplicate()
						nxt_path.append({"type": "slide", "id": aid, "delta": delta})
						queue.append({"model": nxt_model, "moves": nxt_path})

	return {"solvable": false, "moves": [], "par": -1, "states_explored": explored}


static func get_hint(current_model: BoardModel) -> Dictionary:
	var result := solve(current_model)
	if bool(result.get("solvable", false)):
		var moves: Array = result.get("moves", [])
		if not moves.is_empty():
			return moves[0]
	return {}
