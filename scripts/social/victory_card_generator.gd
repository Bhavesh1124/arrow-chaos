class_name VictoryCardGenerator
extends RefCounted
## Generates a 9:16 Story Card PNG (1080x1920) styled with the active theme and mini-board art.

const CARD_W: int = 1080
const CARD_H: int = 1920


static func build_share_caption(level_num: int, title: String, stars: int, moves: int, par: int, hearts_left: int, max_bounces: int, score: int) -> String:
	var star_str: String = "★".repeat(stars) + "☆".repeat(max(0, 3 - stars))
	var heart_str: String = "❤".repeat(hearts_left) + "♡".repeat(max(0, 3 - hearts_left))
	return "ARROW CHAOS — Level %d: %s\n%s  |  %s\nMoves: %d (Par %d)  •  Max Bounce: %d  •  Score: %d" % [
		level_num, title, star_str, heart_str, moves, par, max_bounces, score
	]


static func generate_png_async(host: Node, initial_model: BoardModel, stats: Dictionary) -> String:
	var vp := SubViewport.new()
	vp.size = Vector2i(CARD_W, CARD_H)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.transparent_bg = false
	host.add_child(vp)

	var canvas := _CardCanvas.new()
	canvas.size = Vector2(CARD_W, CARD_H)
	canvas.model = initial_model.clone()
	canvas.stats = stats.duplicate(true)
	vp.add_child(canvas)

	# Allow Godot 2 frames to render the SubViewport cleanly
	await host.get_tree().process_frame
	await host.get_tree().process_frame

	var img: Image = vp.get_texture().get_image()
	var out_path: String = "user://arrow_chaos_card_L%d.png" % initial_model.id
	if img != null:
		img.save_png(out_path)
	vp.queue_free()
	return out_path


class _CardCanvas extends Control:
	var model: BoardModel
	var stats: Dictionary = {}

	func _draw() -> void:
		var bg: Color = ThemeManager.get_color("bg")
		var surface: Color = ThemeManager.get_color("surface")
		var text_col: Color = ThemeManager.get_color("text")
		var muted: Color = ThemeManager.get_color("text_muted")
		var accent: Color = ThemeManager.get_color("accent")
		var board_bg: Color = ThemeManager.get_color("board_bg")
		var cell_bg: Color = ThemeManager.get_color("cell_bg")
		var font: Font = ThemeDB.fallback_font

		draw_rect(Rect2(0, 0, size.x, size.y), bg)

		# Outer Story Card panel
		var panel := Rect2(72, 96, size.x - 144, size.y - 192)
		var sb := StyleBoxFlat.new()
		sb.bg_color = surface
		sb.set_corner_radius_all(48)
		sb.shadow_color = ThemeManager.get_color("shadow")
		sb.shadow_size = 28
		sb.shadow_offset = Vector2(0, 12)
		draw_style_box(sb, panel)

		# Brand Header
		draw_string(font, Vector2(0, 230), "ARROW CHAOS", HORIZONTAL_ALIGNMENT_CENTER, size.x, 76, text_col)
		var level_line := "LEVEL %d  •  %s" % [model.id, model.title.to_upper()]
		draw_string(font, Vector2(0, 300), level_line, HORIZONTAL_ALIGNMENT_CENTER, size.x, 36, accent)

		# Stars
		var stars: int = int(stats.get("stars", 3))
		var star_text: String = "★  ".repeat(stars).strip_edges() + ("  ☆".repeat(max(0, 3 - stars)))
		draw_string(font, Vector2(0, 405), star_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 82, Color("#FFB703"))

		# Mini-Board preview
		var board_size: float = 680.0
		var bx: float = (size.x - board_size) * 0.5
		var by: float = 470.0
		var b_style := StyleBoxFlat.new()
		b_style.bg_color = board_bg
		b_style.set_corner_radius_all(36)
		draw_style_box(b_style, Rect2(bx, by, board_size, board_size))

		var pad: float = 28.0
		var gap: float = 10.0
		var cell_px: float = (board_size - pad * 2.0 - gap * float(model.size - 1)) / float(model.size)

		for y in range(model.size):
			for x in range(model.size):
				var cr := Rect2(bx + pad + x * (cell_px + gap), by + pad + y * (cell_px + gap), cell_px, cell_px)
				var cs := StyleBoxFlat.new()
				cs.bg_color = cell_bg
				cs.set_corner_radius_all(14)
				draw_style_box(cs, cr)

		# Walls
		for w in model.walls:
			var wr := Rect2(bx + pad + w.x * (cell_px + gap), by + pad + w.y * (cell_px + gap), cell_px, cell_px)
			var ws := StyleBoxFlat.new()
			ws.bg_color = ThemeManager.get_color("wall")
			ws.set_corner_radius_all(14)
			draw_style_box(ws, wr)

		# Bumpers
		for b in model.bumpers:
			var cx: float = bx + pad + float(b["x"]) * (cell_px + gap) + cell_px * 0.5
			var cy: float = by + pad + float(b["y"]) * (cell_px + gap) + cell_px * 0.5
			var r: float = cell_px * 0.34
			var bcol: Color = ThemeManager.get_color("flipper") if bool(b.get("rotatable", false)) else ThemeManager.get_color("bumper")
			if str(b["kind"]) == "slash":
				draw_line(Vector2(cx - r, cy + r), Vector2(cx + r, cy - r), bcol, 14.0, true)
			else:
				draw_line(Vector2(cx - r, cy - r), Vector2(cx + r, cy + r), bcol, 14.0, true)

		# Arrows
		for a in model.arrows:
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
			var ar := Rect2(
				bx + pad + min_x * (cell_px + gap) + 5,
				by + pad + min_y * (cell_px + gap) + 5,
				(max_x - min_x + 1) * cell_px + (max_x - min_x) * gap - 10,
				(max_y - min_y + 1) * cell_px + (max_y - min_y) * gap - 10
			)
			var asb := StyleBoxFlat.new()
			asb.bg_color = ThemeManager.get_arrow_color(str(a["color"]))
			asb.set_corner_radius_all(18)
			draw_style_box(asb, ar)
			var center := ar.get_center()
			var glyph := "→"
			match str(a["dir"]):
				"U": glyph = "↑"
				"D": glyph = "↓"
				"L": glyph = "←"
			draw_string(font, Vector2(center.x - 24, center.y + 18), glyph, HORIZONTAL_ALIGNMENT_CENTER, 48, 48, Color.WHITE)

		# Stats grid
		var sy: float = 1235.0
		var items := [
			["SCORE", str(int(stats.get("score", 0)))],
			["MOVES", "%d / %d" % [int(stats.get("moves", 0)), int(stats.get("par", 0))]],
			["HEARTS", "%d / 3 ❤" % int(stats.get("hearts", 3))],
			["MAX BOUNCE", "%d×" % int(stats.get("max_bounces", 0))],
		]
		var col_w: float = (panel.size.x - 120.0) * 0.5
		for i in range(items.size()):
			var col_idx: int = i % 2
			var row_idx: int = i / 2
			var rx: float = panel.position.x + 48.0 + float(col_idx) * (col_w + 24.0)
			var ry: float = sy + float(row_idx) * 190.0
			var stat_rect := Rect2(rx, ry, col_w, 156.0)
			var ssb := StyleBoxFlat.new()
			ssb.bg_color = ThemeManager.get_color("surface_alt")
			ssb.set_corner_radius_all(28)
			draw_style_box(ssb, stat_rect)
			draw_string(font, Vector2(rx, ry + 56), items[i][0], HORIZONTAL_ALIGNMENT_CENTER, col_w, 26, muted)
			draw_string(font, Vector2(rx, ry + 118), items[i][1], HORIZONTAL_ALIGNMENT_CENTER, col_w, 50, text_col)

		# Theme & Footer CTA
		var footer := "Theme: %s  •  Can you beat my score?" % str(ThemeManager.get_theme().get("name", "Sunlit Cream"))
		draw_string(font, Vector2(0, 1710), footer, HORIZONTAL_ALIGNMENT_CENTER, size.x, 30, muted)
		draw_string(font, Vector2(0, 1765), "Play ARROW CHAOS on Android", HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, accent)
