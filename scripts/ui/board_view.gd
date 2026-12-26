class_name BoardView
extends Control
## Interactive 2D renderer and touch controller for the Arrow Chaos puzzle grid.

signal move_succeeded(report: Dictionary)
signal move_blocked(reason: String)
signal arrow_slid(arrow_id: String, delta: int)
signal board_cleared()

var model: BoardModel
var interactable: bool = true
var hint_arrow_id: String = ""

var _board_rect: Rect2
var _cell_size: float = 100.0
var _gap: float = 10.0
var _pad: float = 22.0

var _dragging_id: String = ""
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_axis_accum: float = 0.0
var _drag_moved: bool = false

var _animating: bool = false
var _anim_color: Color = Color.WHITE
var _anim_points: Array[Vector2] = []
var _anim_progress: float = 0.0
var _anim_duration: float = 0.25
var _pending_particles: Array[Dictionary] = []
var _floating_texts: Array[Dictionary] = []
var _shake_time: float = 0.0
var _shake_amp: float = 0.0
var _pulse_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	ThemeManager.theme_changed.connect(func(_t): queue_redraw())
	ThemeManager.colorblind_changed.connect(func(_c): queue_redraw())


func set_model(new_model: BoardModel) -> void:
	model = new_model
	hint_arrow_id = ""
	_animating = false
	_anim_points.clear()
	_pending_particles.clear()
	_floating_texts.clear()
	_dragging_id = ""
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_time += delta
	var dirty: bool = false

	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		dirty = true

	if _animating:
		_anim_progress += delta / maxf(0.08, _anim_duration)
		if _anim_progress >= 1.0:
			_animating = false
			_anim_points.clear()
		dirty = true

	for i in range(_pending_particles.size() - 1, -1, -1):
		var p: Dictionary = _pending_particles[i]
		p["life"] = float(p["life"]) - delta
		p["pos"] = p["pos"] + p["vel"] * delta
		if float(p["life"]) <= 0.0:
			_pending_particles.remove_at(i)
		dirty = true

	for i in range(_floating_texts.size() - 1, -1, -1):
		var ft: Dictionary = _floating_texts[i]
		ft["life"] = float(ft["life"]) - delta
		ft["pos"] = ft["pos"] + Vector2(0, -55.0 * delta)
		if float(ft["life"]) <= 0.0:
			_floating_texts.remove_at(i)
		dirty = true

	if hint_arrow_id != "" or (model != null and _has_timed_arrows()):
		dirty = true

	if dirty:
		queue_redraw()


func _has_timed_arrows() -> bool:
	for a in model.arrows:
		if float(a.get("timer", 0.0)) > 0.0:
			return true
	return false


func _compute_layout() -> void:
	if model == null:
		return
	var side: float = minf(size.x, size.y) - 24.0
	var ox: float = (size.x - side) * 0.5
	var oy: float = (size.y - side) * 0.5
	_board_rect = Rect2(ox, oy, side, side)
	_pad = side * 0.045
	_gap = maxf(6.0, side * 0.015)
	_cell_size = (side - _pad * 2.0 - _gap * float(model.size - 1)) / float(model.size)


func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(
		_board_rect.position.x + _pad + float(cell.x) * (_cell_size + _gap),
		_board_rect.position.y + _pad + float(cell.y) * (_cell_size + _gap),
		_cell_size,
		_cell_size
	)


func _cell_center(cell: Vector2i) -> Vector2:
	return _cell_rect(cell).get_center()


func _pos_to_cell(pos: Vector2) -> Vector2i:
	if model == null:
		return Vector2i(-1, -1)
	var local: Vector2 = pos - _board_rect.position - Vector2(_pad, _pad)
	var stride: float = _cell_size + _gap
	var cx: int = int(floor(local.x / stride))
	var cy: int = int(floor(local.y / stride))
	var c := Vector2i(cx, cy)
	if model.in_bounds(c):
		return c
	return Vector2i(-1, -1)


func _gui_input(event: InputEvent) -> void:
	if model == null or not interactable or _animating:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var cell := _pos_to_cell(event.position)
			if cell.x >= 0:
				var a := model.get_arrow_at(cell)
				if not a.is_empty():
					_dragging_id = str(a["id"])
					_drag_start_pos = event.position
					_drag_axis_accum = 0.0
					_drag_moved = false
		else:
			if _dragging_id != "":
				var tap_id: String = _dragging_id
				var was_drag: bool = _drag_moved
				_dragging_id = ""
				_drag_moved = false
				if not was_drag:
					_attempt_launch(tap_id)

	elif event is InputEventMouseMotion and _dragging_id != "":
		var a := model.get_arrow_by_id(_dragging_id)
		if a.is_empty():
			_dragging_id = ""
			return
		var total_dist: float = event.position.distance_to(_drag_start_pos)
		if int(a.get("length", 1)) >= 2 and total_dist > 18.0:
			var dir_vec: Vector2 = Vector2(BoardModel.DIRS[str(a["dir"])])
			var proj: float = event.relative.dot(dir_vec)
			_drag_axis_accum += proj
			var step_px: float = _cell_size * 0.72
			if absf(_drag_axis_accum) >= step_px:
				var step_dir: int = 1 if _drag_axis_accum > 0.0 else -1
				if model.apply_slide(_dragging_id, step_dir):
					_drag_moved = true
					_drag_axis_accum -= float(step_dir) * step_px
					AudioManager.play_slide()
					arrow_slid.emit(_dragging_id, step_dir)
					queue_redraw()
				else:
					_drag_axis_accum = 0.0


func _attempt_launch(arrow_id: String) -> void:
	var a := model.get_arrow_by_id(arrow_id)
	if a.is_empty():
		return
	var col: Color = ThemeManager.get_arrow_color(str(a["color"]))
	var head_center: Vector2 = _cell_center(Vector2i(int(a["x"]), int(a["y"])))
	var sim := model.simulate_launch(arrow_id)

	if not bool(sim.get("can_escape", false)):
		AudioManager.play_blocked()
		_shake_time = 0.24
		_shake_amp = 10.0
		var reason: String = str(sim.get("reason", "blocked"))
		var label_txt: String = "LOCKED!" if reason == "locked" else ("WRONG GATE!" if reason == "wrong_gate" else "BLOCKED!")
		_spawn_floating_text(head_center, label_txt, ThemeManager.get_color("danger"))
		_spawn_burst(head_center, ThemeManager.get_color("danger"), 8)
		move_blocked.emit(reason)
		queue_redraw()
		return

	# Valid escape!
	hint_arrow_id = ""
	var events: Array = sim.get("events", [])
	_anim_points.clear()
	for ev in events:
		if ev.has("pos"):
			_anim_points.append(_cell_center(ev["pos"]))
	_anim_color = col
	_anim_progress = 0.0
	_anim_duration = 0.16 if bool(SaveManager.get_setting("reduced_motion", false)) else clampf(0.18 + 0.05 * float(events.size()), 0.20, 0.52)
	_animating = true

	var applied := model.apply_launch(arrow_id)
	AudioManager.play_launch()

	var bounces: int = int(applied.get("bounces", 0))
	if bounces > 0:
		for b_i in range(bounces):
			AudioManager.play_ricochet(b_i)
		_spawn_floating_text(head_center + Vector2(0, -16), "BANK ×%d!" % bounces, ThemeManager.get_color("flipper"))
	else:
		_spawn_floating_text(head_center, "+100", col)

	if bool(applied.get("unlocked_any", false)):
		AudioManager.play_unlock()
		_spawn_floating_text(head_center + Vector2(0, -56), "UNLOCKED!", Color("#FFB703"))

	for ev in events:
		if str(ev.get("type", "")) == "bounce":
			_spawn_burst(_cell_center(ev["pos"]), ThemeManager.get_color("flipper"), 7)
		elif str(ev.get("type", "")) == "portal":
			AudioManager.play_portal()
			_spawn_burst(_cell_center(ev["pos"]), Color("#9B72CF"), 10)
		elif str(ev.get("type", "")) == "rotate":
			AudioManager.play_rotate()

	if not applied.get("triggers", []).is_empty():
		_spawn_floating_text(head_center + Vector2(0, -40), "FLIPPED!", ThemeManager.get_color("flipper"))

	move_succeeded.emit(applied)
	if model.is_solved():
		board_cleared.emit()
	queue_redraw()


func _spawn_burst(origin: Vector2, col: Color, count: int) -> void:
	if bool(SaveManager.get_setting("reduced_motion", false)):
		return
	for i in range(count):
		var angle: float = TAU * float(i) / float(max(1, count)) + randf() * 0.4
		var spd: float = randf_range(90.0, 220.0)
		_pending_particles.append({
			"pos": origin,
			"vel": Vector2(cos(angle), sin(angle)) * spd,
			"col": col,
			"life": randf_range(0.24, 0.42),
			"radius": randf_range(5.0, 10.0),
		})


func _spawn_floating_text(origin: Vector2, text: String, col: Color) -> void:
	_floating_texts.append({
		"pos": origin,
		"text": text,
		"col": col,
		"life": 0.72,
	})


func _draw() -> void:
	if model == null:
		return
	_compute_layout()

	var shake_offset := Vector2.ZERO
	if _shake_time > 0.0:
		shake_offset = Vector2(sin(_shake_time * 95.0) * _shake_amp, cos(_shake_time * 80.0) * _shake_amp * 0.35)

	draw_set_transform(shake_offset, 0.0, Vector2.ONE)

	var board_sb := StyleBoxFlat.new()
	board_sb.bg_color = ThemeManager.get_color("board_bg")
	board_sb.set_corner_radius_all(int(ThemeManager.get_theme().get("card_radius", 24)) + 8)
	board_sb.shadow_color = ThemeManager.get_color("shadow")
	board_sb.shadow_size = 20
	board_sb.shadow_offset = Vector2(0, 8)
	draw_style_box(board_sb, _board_rect)

	var font: Font = ThemeDB.fallback_font
	var cb_mode: bool = ThemeManager.colorblind_mode

	# Border Color Gates
	for g in model.gates:
		var edge: String = str(g["edge"])
		var idx: int = int(g["index"])
		var gcol_name: String = str(g.get("color", "any"))
		var gcol: Color = ThemeManager.get_arrow_color(gcol_name)
		var thickness: float = 16.0
		var gr: Rect2
		if edge == "top":
			var cr := _cell_rect(Vector2i(idx, 0))
			gr = Rect2(cr.position.x + 6, _board_rect.position.y - 6, cr.size.x - 12, thickness)
		elif edge == "bottom":
			var cr := _cell_rect(Vector2i(idx, model.size - 1))
			gr = Rect2(cr.position.x + 6, _board_rect.end.y - thickness + 6, cr.size.x - 12, thickness)
		elif edge == "left":
			var cr := _cell_rect(Vector2i(0, idx))
			gr = Rect2(_board_rect.position.x - 6, cr.position.y + 6, thickness, cr.size.y - 12)
		else:
			var cr := _cell_rect(Vector2i(model.size - 1, idx))
			gr = Rect2(_board_rect.end.x - thickness + 6, cr.position.y + 6, thickness, cr.size.y - 12)
		var gsb := StyleBoxFlat.new()
		gsb.bg_color = gcol
		gsb.set_corner_radius_all(8)
		draw_style_box(gsb, gr)
		if cb_mode:
			draw_string(font, gr.get_center() + Vector2(-10, 7), ThemeManager.get_shape_glyph(gcol_name), HORIZONTAL_ALIGNMENT_CENTER, 20, 18, Color.WHITE)

	# Grid cells
	for y in range(model.size):
		for x in range(model.size):
			var cr := _cell_rect(Vector2i(x, y))
			var csb := StyleBoxFlat.new()
			csb.bg_color = ThemeManager.get_color("cell_bg")
			csb.border_color = ThemeManager.get_color("cell_border")
			csb.set_border_width_all(2)
			csb.set_corner_radius_all(14)
			draw_style_box(csb, cr)

	# Walls
	for w in model.walls:
		var wr := _cell_rect(w)
		var wsb := StyleBoxFlat.new()
		wsb.bg_color = ThemeManager.get_color("wall")
		wsb.set_corner_radius_all(14)
		draw_style_box(wsb, wr)
		draw_line(wr.position + Vector2(18, 18), wr.end - Vector2(18, 18), Color(1, 1, 1, 0.25), 4.0, true)
		draw_line(Vector2(wr.end.x - 18, wr.position.y + 18), Vector2(wr.position.x + 18, wr.end.y - 18), Color(1, 1, 1, 0.25), 4.0, true)

	# Rotation Tiles
	for r in model.rotators:
		var rc := _cell_center(Vector2i(int(r["x"]), int(r["y"])))
		var rad: float = _cell_size * 0.34
		draw_circle(rc, rad, Color(0.61, 0.45, 0.81, 0.20))
		draw_arc(rc, rad * 0.72, 0.3, TAU - 0.5, 24, Color("#9B72CF"), 5.0, true)
		var sym: String = "↻" if str(r["turn"]) == "cw" else "↺"
		draw_string(font, rc + Vector2(-20, 12), sym, HORIZONTAL_ALIGNMENT_CENTER, 40, 34, Color("#9B72CF"))

	# Paired Portals
	for p in model.portals:
		var pc := _cell_center(Vector2i(int(p["x"]), int(p["y"])))
		var pcol_name: String = str(p.get("color", "purple"))
		var pcol: Color = ThemeManager.get_arrow_color(pcol_name)
		var pulse: float = 1.0 + sin(_pulse_time * 4.5) * 0.08
		draw_circle(pc, _cell_size * 0.36 * pulse, Color(pcol.r, pcol.g, pcol.b, 0.22))
		draw_arc(pc, _cell_size * 0.30 * pulse, 0.0, TAU, 32, pcol, 6.0, true)
		draw_circle(pc, _cell_size * 0.14, pcol)
		if cb_mode:
			draw_string(font, pc + Vector2(-10, 7), ThemeManager.get_shape_glyph(pcol_name), HORIZONTAL_ALIGNMENT_CENTER, 20, 18, Color.WHITE)

	# Bumpers (Static + Flipper)
	for b in model.bumpers:
		var cr := _cell_rect(Vector2i(int(b["x"]), int(b["y"])))
		var bc := cr.get_center()
		var is_flip: bool = bool(b.get("rotatable", false))
		var bcol: Color = ThemeManager.get_color("flipper") if is_flip else ThemeManager.get_color("bumper")
		if is_flip:
			draw_circle(bc, _cell_size * 0.39, Color(bcol.r, bcol.g, bcol.b, 0.18))
			draw_arc(bc, _cell_size * 0.39, 0.0, TAU, 24, bcol, 3.0, true)
		var rlen: float = _cell_size * 0.30
		if str(b["kind"]) == "slash":
			draw_line(Vector2(bc.x - rlen, bc.y + rlen), Vector2(bc.x + rlen, bc.y - rlen), bcol, 13.0, true)
		else:
			draw_line(Vector2(bc.x - rlen, bc.y - rlen), Vector2(bc.x + rlen, bc.y + rlen), bcol, 13.0, true)

	# Arrows
	for a in model.arrows:
		_draw_arrow_tile(a, font, cb_mode)

	# Animated launch trail
	if _animating and _anim_points.size() >= 2:
		var total_segs: int = _anim_points.size() - 1
		var scaled: float = _anim_progress * float(total_segs)
		var full_idx: int = mini(int(scaled), total_segs - 1)
		var frac: float = scaled - float(full_idx)
		var trail_col := Color(_anim_color.r, _anim_color.g, _anim_color.b, 0.72)
		for i in range(full_idx):
			draw_line(_anim_points[i], _anim_points[i + 1], trail_col, 16.0, true)
		var head_pt: Vector2 = _anim_points[full_idx].lerp(_anim_points[full_idx + 1], frac)
		draw_line(_anim_points[full_idx], head_pt, trail_col, 16.0, true)
		draw_circle(head_pt, 22.0, _anim_color)
		draw_circle(head_pt, 10.0, Color.WHITE)

	# Particles
	for p in _pending_particles:
		var alpha: float = clampf(float(p["life"]) / 0.4, 0.0, 1.0)
		var pcol: Color = p["col"]
		draw_circle(p["pos"], float(p["radius"]) * alpha, Color(pcol.r, pcol.g, pcol.b, alpha))

	# Floating feedback texts
	for ft in _floating_texts:
		var alpha: float = clampf(float(ft["life"]) / 0.5, 0.0, 1.0)
		var col: Color = ft["col"]
		draw_string(font, ft["pos"] + Vector2(-70, 0), str(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, 140, 26, Color(col.r, col.g, col.b, alpha))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_arrow_tile(a: Dictionary, font: Font, cb_mode: bool) -> void:
	var cells := model.get_arrow_cells(a)
	var min_x: int = 99
	var min_y: int = 99
	var max_x: int = -1
	var max_y: int = -1
	for c in cells:
		min_x = min(min_x, c.x)
		min_y = min(min_y, c.y)
		max_x = max(max_x, c.x)
		max_y = max(max_y, c.y)

	var tl := _cell_rect(Vector2i(min_x, min_y)).position
	var br := _cell_rect(Vector2i(max_x, max_y)).end
	var rect := Rect2(tl + Vector2(4, 4), br - tl - Vector2(8, 8))

	var col_name: String = str(a["color"])
	var base_col: Color = ThemeManager.get_arrow_color(col_name)
	var is_locked: bool = bool(a.get("locked", false))
	var is_hint: bool = str(a["id"]) == hint_arrow_id

	if is_hint:
		var glow := rect.grow(6.0 + sin(_pulse_time * 8.0) * 3.0)
		var hsb := StyleBoxFlat.new()
		hsb.bg_color = Color(1.0, 0.85, 0.2, 0.38)
		hsb.border_color = Color("#FFB703")
		hsb.set_border_width_all(5)
		hsb.set_corner_radius_all(22)
		draw_style_box(hsb, glow)

	var sb := StyleBoxFlat.new()
	sb.bg_color = base_col.darkened(0.28) if is_locked else base_col
	sb.set_corner_radius_all(20 if ThemeManager.is_glossy() else 16)
	sb.shadow_color = ThemeManager.get_color("shadow")
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	draw_style_box(sb, rect)

	# Glossy highlight strip in Candy Pop theme
	if ThemeManager.is_glossy() and not is_locked:
		var gloss_rect := Rect2(rect.position + Vector2(10, 6), Vector2(rect.size.x - 20, rect.size.y * 0.26))
		var gl_sb := StyleBoxFlat.new()
		gl_sb.bg_color = Color(1, 1, 1, 0.26)
		gl_sb.set_corner_radius_all(10)
		draw_style_box(gl_sb, gloss_rect)

	# Directional arrow glyph
	var glyph := "→"
	match str(a["dir"]):
		"U": glyph = "↑"
		"D": glyph = "↓"
		"L": glyph = "←"
	var center := rect.get_center()
	draw_string(font, center + Vector2(-28, 16), glyph, HORIZONTAL_ALIGNMENT_CENTER, 56, 48, Color.WHITE)

	# Key / Lock / Flipper Trigger badges
	if bool(a.get("is_key", false)):
		draw_string(font, Vector2(rect.position.x + 8, rect.position.y + 24), "KEY", HORIZONTAL_ALIGNMENT_LEFT, 56, 16, Color.WHITE)
	elif is_locked:
		var lcol := ThemeManager.get_arrow_color(str(a.get("lock_color", "yellow")))
		draw_circle(rect.position + Vector2(18, 18), 11.0, lcol)
		draw_string(font, Vector2(rect.position.x + 6, rect.position.y + 24), "L", HORIZONTAL_ALIGNMENT_CENTER, 24, 15, Color("#25283D"))
	elif not a.get("triggers", []).is_empty():
		draw_string(font, Vector2(rect.position.x + 8, rect.position.y + 24), "SW", HORIZONTAL_ALIGNMENT_LEFT, 48, 16, Color.WHITE)

	# Timed arrow countdown badge
	var t_val: float = float(a.get("timer", 0.0))
	if t_val > 0.0:
		var badge_col: Color = Color("#FF3B30") if t_val <= 10.0 else Color(0, 0, 0, 0.45)
		var br_rect := Rect2(rect.end.x - 48, rect.position.y + 6, 42, 24)
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = badge_col
		tsb.set_corner_radius_all(8)
		draw_style_box(tsb, br_rect)
		draw_string(font, br_rect.position + Vector2(0, 18), "%ds" % int(ceil(t_val)), HORIZONTAL_ALIGNMENT_CENTER, 42, 16, Color.WHITE)

	# Color-blind geometric badge (only when enabled in Settings)
	if cb_mode:
		draw_string(font, Vector2(rect.end.x - 26, rect.end.y - 8), ThemeManager.get_shape_glyph(col_name), HORIZONTAL_ALIGNMENT_CENTER, 22, 18, Color.WHITE)
