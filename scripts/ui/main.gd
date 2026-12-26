extends Control
## Root controller for ARROW CHAOS: Menu, Level Select, Gameplay, Victory, Failure, Settings, and Share Card.

const CONTINUE_COST: int = 40

enum Screen { MENU, LEVELS, GAME }

var _screen: Screen = Screen.MENU
var _levels: Array[Dictionary] = []
var _current_level_idx: int = 0
var _initial_model: BoardModel
var _model: BoardModel
var _undo_stack: Array[BoardModel] = []

var _hearts: int = 3
var _moves: int = 0
var _score: int = 0
var _combo: int = 0
var _max_bounces: int = 0
var _elapsed: float = 0.0
var _level_time_left: float = 0.0
var _game_active: bool = false
var _last_win_stats: Dictionary = {}

var _bg_rect: ColorRect
var _screen_root: MarginContainer
var _overlay_root: Control
var _board_view: BoardView
var _hud_hearts: Label
var _hud_score: Label
var _hud_moves: Label
var _hud_timer: Label
var _toast_label: Label
var _toast_timer: float = 0.0


func _ready() -> void:
	_levels = LevelLoader.load_all()
	_build_shell()
	ThemeManager.theme_changed.connect(_on_theme_changed)
	_show_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _overlay_root.visible:
			_close_overlay()
		elif _screen == Screen.GAME:
			_show_levels()
		elif _screen == Screen.LEVELS:
			_show_menu()


func _build_shell() -> void:
	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.color = ThemeManager.get_color("bg")
	add_child(_bg_rect)

	_screen_root = MarginContainer.new()
	_screen_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen_root.add_theme_constant_override("margin_left", 40)
	_screen_root.add_theme_constant_override("margin_right", 40)
	_screen_root.add_theme_constant_override("margin_top", 56)
	_screen_root.add_theme_constant_override("margin_bottom", 48)
	add_child(_screen_root)

	_overlay_root = Control.new()
	_overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_root.visible = false
	add_child(_overlay_root)

	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_toast_label.offset_top = -170
	_toast_label.offset_bottom = -110
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 28)
	_toast_label.visible = false
	add_child(_toast_label)


func _on_theme_changed(_theme_id: String) -> void:
	_bg_rect.color = ThemeManager.get_color("bg")
	if _screen == Screen.MENU:
		_show_menu()
	elif _screen == Screen.LEVELS:
		_show_levels()
	elif _screen == Screen.GAME:
		_refresh_hud_colors()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false

	if _screen != Screen.GAME or not _game_active or _model == null:
		return

	_elapsed += delta
	var expired_reason: String = ""

	if _model.time_limit > 0.0:
		_level_time_left = maxf(0.0, _level_time_left - delta)
		if _level_time_left <= 0.0:
			expired_reason = "Time's Up!"
	for a in _model.arrows:
		var t_val: float = float(a.get("timer", 0.0))
		if t_val > 0.0:
			t_val = maxf(0.0, t_val - delta)
			a["timer"] = t_val
			if t_val <= 0.0:
				expired_reason = "A Timed Arrow Expired!"

	_update_hud_labels()
	if expired_reason != "":
		_trigger_failure(expired_reason)


func _clear_screen() -> void:
	for child in _screen_root.get_children():
		child.queue_free()
	_board_view = null
	_close_overlay()


func _close_overlay() -> void:
	for child in _overlay_root.get_children():
		child.queue_free()
	_overlay_root.visible = false


func _show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", ThemeManager.get_color("text"))
	_toast_label.visible = true
	_toast_timer = 2.4


func _make_button(text: String, bg_col: Color, fg_col: Color = Color.WHITE, font_size: int = 32, min_h: int = 96) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, min_h)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", fg_col)
	btn.add_theme_color_override("font_hover_color", fg_col)
	btn.add_theme_color_override("font_pressed_color", fg_col)
	var radius: int = int(ThemeManager.get_theme().get("card_radius", 24))
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.set_corner_radius_all(radius)
	sb.shadow_color = ThemeManager.get_color("shadow")
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	btn.add_theme_stylebox_override("normal", sb)
	var hover_sb := sb.duplicate() as StyleBoxFlat
	hover_sb.bg_color = bg_col.lightened(0.06)
	btn.add_theme_stylebox_override("hover", hover_sb)
	var press_sb := sb.duplicate() as StyleBoxFlat
	press_sb.bg_color = bg_col.darkened(0.08)
	btn.add_theme_stylebox_override("pressed", press_sb)
	return btn


func _make_panel(bg_col: Color, pad: int = 32) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.set_corner_radius_all(int(ThemeManager.get_theme().get("card_radius", 24)) + 8)
	sb.shadow_color = ThemeManager.get_color("shadow")
	sb.shadow_size = 24
	sb.shadow_offset = Vector2(0, 10)
	sb.set_content_margin_all(pad)
	p.add_theme_stylebox_override("panel", sb)
	return p


# ── MAIN MENU ──────────────────────────────────────────────────────────────────

func _show_menu() -> void:
	_screen = Screen.MENU
	_game_active = false
	_clear_screen()
	_bg_rect.color = ThemeManager.get_color("bg")

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 28)
	_screen_root.add_child(vbox)

	# Top Coins + Theme chip row
	var top := HBoxContainer.new()
	var coins_lbl := Label.new()
	coins_lbl.text = "● %d COINS" % SaveManager.get_coins()
	coins_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coins_lbl.add_theme_font_size_override("font_size", 28)
	coins_lbl.add_theme_color_override("font_color", ThemeManager.get_color("text"))
	top.add_child(coins_lbl)

	var theme_btn := _make_button(
		"Theme: %s" % str(ThemeManager.get_theme().get("name", "")),
		ThemeManager.get_color("surface"),
		ThemeManager.get_color("text"),
		24, 64
	)
	theme_btn.custom_minimum_size = Vector2(280, 64)
	theme_btn.pressed.connect(func():
		AudioManager.play_click()
		ThemeManager.toggle_theme()
	)
	top.add_child(theme_btn)
	vbox.add_child(top)

	var spacer1 := Control.new()
	spacer1.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer1)

	# Hero Title Card
	var hero := _make_panel(ThemeManager.get_color("surface"), 48)
	var hero_v := VBoxContainer.new()
	hero_v.add_theme_constant_override("separation", 16)
	hero.add_child(hero_v)

	var badge := Label.new()
	badge.text = "RICOCHET PUZZLE PROTOTYPE"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 24)
	badge.add_theme_color_override("font_color", ThemeManager.get_color("accent"))
	hero_v.add_child(badge)

	var title := Label.new()
	title.text = "ARROW\nCHAOS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 96)
	title.add_theme_color_override("font_color", ThemeManager.get_color("text"))
	hero_v.add_child(title)

	var sub := Label.new()
	sub.text = "Bank • Slide • Unlock • Warp • Escape"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 28)
	sub.add_theme_color_override("font_color", ThemeManager.get_color("text_muted"))
	hero_v.add_child(sub)

	vbox.add_child(hero)

	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 32)
	vbox.add_child(spacer2)

	var play_lvl: int = clampi(SaveManager.get_unlocked_level(), 1, max(1, _levels.size()))
	var play_btn := _make_button("PLAY  •  LEVEL %d" % play_lvl, ThemeManager.get_color("accent"), Color.WHITE, 38, 118)
	play_btn.pressed.connect(func():
		AudioManager.play_click()
		_start_level(play_lvl - 1)
	)
	vbox.add_child(play_btn)

	var levels_btn := _make_button("LEVEL SELECT (%d)" % _levels.size(), ThemeManager.get_color("surface"), ThemeManager.get_color("text"), 32, 96)
	levels_btn.pressed.connect(func():
		AudioManager.play_click()
		_show_levels()
	)
	vbox.add_child(levels_btn)

	var settings_btn := _make_button("SETTINGS", ThemeManager.get_color("surface_alt"), ThemeManager.get_color("text"), 30, 88)
	settings_btn.pressed.connect(func():
		AudioManager.play_click()
		_open_settings_overlay()
	)
	vbox.add_child(settings_btn)

	var spacer3 := Control.new()
	spacer3.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer3)


# ── LEVEL SELECT ───────────────────────────────────────────────────────────────

func _show_levels() -> void:
	_screen = Screen.LEVELS
	_game_active = false
	_clear_screen()

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 24)
	_screen_root.add_child(vbox)

	var top := HBoxContainer.new()
	var back_btn := _make_button("← MENU", ThemeManager.get_color("surface"), ThemeManager.get_color("text"), 26, 72)
	back_btn.custom_minimum_size = Vector2(180, 72)
	back_btn.pressed.connect(func():
		AudioManager.play_click()
		_show_menu()
	)
	top.add_child(back_btn)

	var header := Label.new()
	header.text = "LEVELS"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 42)
	header.add_theme_color_override("font_color", ThemeManager.get_color("text"))
	top.add_child(header)

	var dummy := Control.new()
	dummy.custom_minimum_size = Vector2(180, 72)
	top.add_child(dummy)
	vbox.add_child(top)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	scroll.add_child(grid)

	var unlocked: int = SaveManager.get_unlocked_level()
	for i in range(_levels.size()):
		var lvl: Dictionary = _levels[i]
		var num: int = int(lvl["id"])
		var is_open: bool = num <= unlocked
		var is_boss: bool = bool(lvl.get("is_boss", false))
		var stars: int = SaveManager.get_level_stars(num)
		var star_line: String = "★".repeat(stars) + "☆".repeat(3 - stars) if is_open else "LOCKED"
		var btn_bg: Color = ThemeManager.get_color("flipper") if (is_boss and is_open) else (ThemeManager.get_color("surface") if is_open else ThemeManager.get_color("surface_alt"))
		var fg: Color = Color.WHITE if (is_boss and is_open) else ThemeManager.get_color("text")
		var btn := _make_button("%d\n%s\n%s" % [num, str(lvl.get("mechanic_tag", "")), star_line], btn_bg, fg, 22, 180)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.disabled = not is_open
		var idx_copy: int = i
		btn.pressed.connect(func():
			AudioManager.play_click()
			_start_level(idx_copy)
		)
		grid.add_child(btn)


# ── GAMEPLAY SCREEN ────────────────────────────────────────────────────────────

func _start_level(level_idx: int) -> void:
	if _levels.is_empty():
		return
	_current_level_idx = clampi(level_idx, 0, _levels.size() - 1)
	_initial_model = BoardModel.from_dict(_levels[_current_level_idx])
	_model = _initial_model.clone()
	_undo_stack.clear()
	_undo_stack.append(_initial_model.clone())

	_hearts = 3
	_moves = 0
	_score = 0
	_combo = 0
	_max_bounces = 0
	_elapsed = 0.0
	_level_time_left = _model.time_limit
	_game_active = true

	_screen = Screen.GAME
	_clear_screen()
	_build_gameplay_ui()
	_board_view.set_model(_model)
	_update_hud_labels()


func _build_gameplay_ui() -> void:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	_screen_root.add_child(vbox)

	# Top Bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	var back_btn := _make_button("←", ThemeManager.get_color("surface"), ThemeManager.get_color("text"), 36, 76)
	back_btn.custom_minimum_size = Vector2(88, 76)
	back_btn.pressed.connect(func():
		AudioManager.play_click()
		_show_levels()
	)
	top.add_child(back_btn)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lnum := Label.new()
	lnum.text = "LEVEL %d • %s" % [_model.id, _model.title]
	lnum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lnum.add_theme_font_size_override("font_size", 30)
	lnum.add_theme_color_override("font_color", ThemeManager.get_color("text"))
	title_box.add_child(lnum)

	var ltag := Label.new()
	ltag.text = _model.mechanic_tag.to_upper()
	ltag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ltag.add_theme_font_size_override("font_size", 20)
	ltag.add_theme_color_override("font_color", ThemeManager.get_color("accent"))
	title_box.add_child(ltag)
	top.add_child(title_box)

	var pause_btn := _make_button("❚❚", ThemeManager.get_color("surface"), ThemeManager.get_color("text"), 28, 76)
	pause_btn.custom_minimum_size = Vector2(88, 76)
	pause_btn.pressed.connect(func():
		AudioManager.play_click()
		_open_pause_overlay()
	)
	top.add_child(pause_btn)
	vbox.add_child(top)

	# Stats Pill Bar (Hearts, Moves, Score, Timer)
	var stat_panel := _make_panel(ThemeManager.get_color("surface"), 18)
	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stat_panel.add_child(stats)

	_hud_hearts = Label.new()
	_hud_hearts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_hearts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_hearts.add_theme_font_size_override("font_size", 32)
	stats.add_child(_hud_hearts)

	_hud_moves = Label.new()
	_hud_moves.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_moves.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_moves.add_theme_font_size_override("font_size", 26)
	stats.add_child(_hud_moves)

	_hud_score = Label.new()
	_hud_score.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_score.add_theme_font_size_override("font_size", 26)
	stats.add_child(_hud_score)

	_hud_timer = Label.new()
	_hud_timer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_timer.add_theme_font_size_override("font_size", 26)
	stats.add_child(_hud_timer)

	vbox.add_child(stat_panel)

	# Centered Board
	_board_view = BoardView.new()
	_board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_view.move_succeeded.connect(_on_move_succeeded)
	_board_view.move_blocked.connect(_on_move_blocked)
	_board_view.arrow_slid.connect(_on_arrow_slid)
	_board_view.board_cleared.connect(_on_board_cleared)
	vbox.add_child(_board_view)

	# Bottom One-Handed Thumb Bar
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)

	var undo_btn := _make_button("UNDO", ThemeManager.get_color("surface"), ThemeManager.get_color("text"), 24, 92)
	undo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	undo_btn.pressed.connect(_on_undo_pressed)
	bottom.add_child(undo_btn)

	var hint_btn := _make_button("HINT", ThemeManager.get_color("flipper"), Color.WHITE, 24, 92)
	hint_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_btn.pressed.connect(_on_hint_pressed)
	bottom.add_child(hint_btn)

	var restart_btn := _make_button("RETRY", ThemeManager.get_color("surface"), ThemeManager.get_color("text"), 24, 92)
	restart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart_btn.pressed.connect(func():
		AudioManager.play_click()
		_start_level(_current_level_idx)
	)
	bottom.add_child(restart_btn)

	var theme_btn := _make_button("THEME", ThemeManager.get_color("accent"), Color.WHITE, 24, 92)
	theme_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	theme_btn.pressed.connect(func():
		AudioManager.play_click()
		ThemeManager.toggle_theme()
		_show_toast("Theme: %s" % str(ThemeManager.get_theme().get("name", "")))
	)
	bottom.add_child(theme_btn)

	vbox.add_child(bottom)
	_refresh_hud_colors()


func _refresh_hud_colors() -> void:
	if _hud_hearts == null:
		return
	_hud_hearts.add_theme_color_override("font_color", ThemeManager.get_color("danger"))
	_hud_moves.add_theme_color_override("font_color", ThemeManager.get_color("text"))
	_hud_score.add_theme_color_override("font_color", ThemeManager.get_color("accent"))
	_hud_timer.add_theme_color_override("font_color", ThemeManager.get_color("flipper"))


func _update_hud_labels() -> void:
	if _hud_hearts == null:
		return
	_hud_hearts.text = "❤".repeat(_hearts) + "♡".repeat(max(0, 3 - _hearts))
	_hud_moves.text = "Moves %d/%d" % [_moves, _model.par]
	_hud_score.text = "Score %d" % _score
	if _model.time_limit > 0.0:
		_hud_timer.visible = true
		_hud_timer.text = "%ds" % int(ceil(_level_time_left))
	else:
		_hud_timer.visible = false


func _on_arrow_slid(_arrow_id: String, _delta: int) -> void:
	_moves += 1
	_combo = 0
	_update_hud_labels()


func _on_move_succeeded(report: Dictionary) -> void:
	_undo_stack.append(_model.clone())
	_moves += 1
	_combo += 1
	var bounces: int = int(report.get("bounces", 0))
	_max_bounces = max(_max_bounces, bounces)
	var gained: int = 100 + bounces * 50 + (100 if _combo >= 2 else 0)
	_score += gained
	_update_hud_labels()


func _on_move_blocked(_reason: String) -> void:
	_combo = 0
	_hearts = max(0, _hearts - 1)
	_update_hud_labels()
	if _hearts <= 0:
		_trigger_failure("Out of Hearts!")


func _on_undo_pressed() -> void:
	AudioManager.play_click()
	if _undo_stack.size() <= 1:
		_show_toast("Nothing to undo yet!")
		return
	_undo_stack.pop_back()
	_model = _undo_stack.back().clone()
	_moves = max(0, _moves - 1)
	_board_view.set_model(_model)
	_update_hud_labels()
	_show_toast("Undid last move")


func _on_hint_pressed() -> void:
	if _model == null or not _game_active:
		return
	var hint := PuzzleSolver.get_hint(_model)
	if hint.is_empty():
		_show_toast("No move found — try RETRY!")
		return
	AudioManager.play_hint()
	_board_view.hint_arrow_id = str(hint.get("id", ""))
	if str(hint.get("type", "")) == "slide":
		_show_toast("Hint: Slide the glowing arrow!")
	else:
		_show_toast("Hint: Tap the glowing arrow!")


func _on_board_cleared() -> void:
	_game_active = false
	_board_view.interactable = false
	AudioManager.play_victory()

	var stars: int = 1
	if _moves <= _model.par + 2:
		stars = 2
	if _moves <= _model.par and _hearts == 3:
		stars = 3

	var coins_earned: int = 20 + stars * 15
	SaveManager.add_coins(coins_earned)
	SaveManager.record_level_win(_model.id, stars, _moves, _score, _max_bounces, _elapsed, _levels.size())

	_last_win_stats = {
		"stars": stars,
		"moves": _moves,
		"par": _model.par,
		"hearts": _hearts,
		"max_bounces": _max_bounces,
		"score": _score,
		"coins": coins_earned,
	}
	await get_tree().create_timer(0.42).timeout
	_open_victory_overlay()


func _trigger_failure(reason: String) -> void:
	_game_active = false
	_board_view.interactable = false
	AudioManager.play_fail()
	_open_failure_overlay(reason)


# ── OVERLAYS ───────────────────────────────────────────────────────────────────

func _show_modal_bg() -> VBoxContainer:
	_close_overlay()
	_overlay_root.visible = true
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.08, 0.14, 0.62)
	_overlay_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_root.add_child(center)

	var panel := _make_panel(ThemeManager.get_color("surface"), 44)
	panel.custom_minimum_size = Vector2(880, 0)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	panel.add_child(v)
	return v


func _open_victory_overlay() -> void:
	var v := _show_modal_bg()
	var stars: int = int(_last_win_stats["stars"])

	var title := Label.new()
	title.text = "LEVEL CLEARED!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", ThemeManager.get_color("text"))
	v.add_child(title)

	var star_lbl := Label.new()
	star_lbl.text = "★ ".repeat(stars) + "☆ ".repeat(3 - stars)
	star_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	star_lbl.add_theme_font_size_override("font_size", 68)
	star_lbl.add_theme_color_override("font_color", Color("#FFB703"))
	v.add_child(star_lbl)

	var info := Label.new()
	info.text = "Score: %d  •  Moves: %d / %d\nHearts: %d/3  •  Max Bounce: %d×\n+%d Coins Earned!" % [
		int(_last_win_stats["score"]),
		int(_last_win_stats["moves"]),
		int(_last_win_stats["par"]),
		int(_last_win_stats["hearts"]),
		int(_last_win_stats["max_bounces"]),
		int(_last_win_stats["coins"]),
	]
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 28)
	info.add_theme_color_override("font_color", ThemeManager.get_color("text_muted"))
	v.add_child(info)

	var share_btn := _make_button("SHARE 9:16 STORY CARD", ThemeManager.get_color("flipper"), Color.WHITE, 28, 92)
	share_btn.pressed.connect(func():
		AudioManager.play_click()
		var caption := VictoryCardGenerator.build_share_caption(
			_model.id, _model.title, stars,
			int(_last_win_stats["moves"]), int(_last_win_stats["par"]),
			int(_last_win_stats["hearts"]), int(_last_win_stats["max_bounces"]),
			int(_last_win_stats["score"])
		)
		DisplayServer.clipboard_set(caption)
		var out_path := await VictoryCardGenerator.generate_png_async(self, _initial_model, _last_win_stats)
		_show_toast("Saved 9:16 card & copied caption!\n%s" % out_path)
	)
	v.add_child(share_btn)

	if _current_level_idx + 1 < _levels.size():
		var next_btn := _make_button("NEXT LEVEL", ThemeManager.get_color("accent"), Color.WHITE, 32, 98)
		next_btn.pressed.connect(func():
			AudioManager.play_click()
			_start_level(_current_level_idx + 1)
		)
		v.add_child(next_btn)

	var replay_btn := _make_button("REPLAY LEVEL", ThemeManager.get_color("surface_alt"), ThemeManager.get_color("text"), 28, 84)
	replay_btn.pressed.connect(func():
		AudioManager.play_click()
		_start_level(_current_level_idx)
	)
	v.add_child(replay_btn)


func _open_failure_overlay(reason: String) -> void:
	var v := _show_modal_bg()
	var title := Label.new()
	title.text = reason.to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", ThemeManager.get_color("danger"))
	v.add_child(title)

	var sub := Label.new()
	sub.text = "Coins available: %d" % SaveManager.get_coins()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 28)
	sub.add_theme_color_override("font_color", ThemeManager.get_color("text_muted"))
	v.add_child(sub)

	var cont_btn := _make_button("+1 HEART CONTINUE (%d coins)" % CONTINUE_COST, ThemeManager.get_color("flipper"), Color.WHITE, 28, 96)
	cont_btn.disabled = SaveManager.get_coins() < CONTINUE_COST
	cont_btn.pressed.connect(func():
		if SaveManager.spend_coins(CONTINUE_COST):
			AudioManager.play_unlock()
			_hearts = 1
			if _model.time_limit > 0.0 and _level_time_left <= 0.0:
				_level_time_left = 15.0
			_game_active = true
			_board_view.interactable = true
			_close_overlay()
			_update_hud_labels()
	)
	v.add_child(cont_btn)

	var retry_btn := _make_button("FREE INSTANT RETRY", ThemeManager.get_color("accent"), Color.WHITE, 30, 96)
	retry_btn.pressed.connect(func():
		AudioManager.play_click()
		_start_level(_current_level_idx)
	)
	v.add_child(retry_btn)

	var lvls_btn := _make_button("LEVELS", ThemeManager.get_color("surface_alt"), ThemeManager.get_color("text"), 28, 82)
	lvls_btn.pressed.connect(func():
		AudioManager.play_click()
		_show_levels()
	)
	v.add_child(lvls_btn)


func _open_pause_overlay() -> void:
	_game_active = false
	var v := _show_modal_bg()
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", ThemeManager.get_color("text"))
	v.add_child(title)

	var resume_btn := _make_button("RESUME", ThemeManager.get_color("accent"), Color.WHITE, 32, 96)
	resume_btn.pressed.connect(func():
		AudioManager.play_click()
		_close_overlay()
		_game_active = true
	)
	v.add_child(resume_btn)

	var settings_btn := _make_button("SETTINGS", ThemeManager.get_color("surface_alt"), ThemeManager.get_color("text"), 28, 88)
	settings_btn.pressed.connect(func():
		AudioManager.play_click()
		_open_settings_overlay()
	)
	v.add_child(settings_btn)

	var menu_btn := _make_button("MAIN MENU", ThemeManager.get_color("surface_alt"), ThemeManager.get_color("text"), 28, 88)
	menu_btn.pressed.connect(func():
		AudioManager.play_click()
		_show_menu()
	)
	v.add_child(menu_btn)


func _open_settings_overlay() -> void:
	var v := _show_modal_bg()
	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", ThemeManager.get_color("text"))
	v.add_child(title)

	var snd_btn := _make_button("Sound Effects: %s" % ("ON" if bool(SaveManager.get_setting("sound", true)) else "OFF"), ThemeManager.get_color("surface_alt"), ThemeManager.get_color("text"), 26, 78)
	snd_btn.pressed.connect(func():
		SaveManager.set_setting("sound", not bool(SaveManager.get_setting("sound", true)))
		AudioManager.play_click()
		_open_settings_overlay()
	)
	v.add_child(snd_btn)

	var hap_btn := _make_button("Haptics: %s" % ("ON" if bool(SaveManager.get_setting("haptics", true)) else "OFF"), ThemeManager.get_color("surface_alt"), ThemeManager.get_color("text"), 26, 78)
	hap_btn.pressed.connect(func():
		SaveManager.set_setting("haptics", not bool(SaveManager.get_setting("haptics", true)))
		AudioManager.play_click()
		_open_settings_overlay()
	)
	v.add_child(hap_btn)

	var cb_btn := _make_button("Color-Blind Icons: %s" % ("ON" if ThemeManager.colorblind_mode else "OFF"), ThemeManager.get_color("surface_alt"), ThemeManager.get_color("text"), 26, 78)
	cb_btn.pressed.connect(func():
		ThemeManager.set_colorblind_mode(not ThemeManager.colorblind_mode)
		AudioManager.play_click()
		_open_settings_overlay()
	)
	v.add_child(cb_btn)

	var rm_btn := _make_button("Reduced Motion: %s" % ("ON" if bool(SaveManager.get_setting("reduced_motion", false)) else "OFF"), ThemeManager.get_color("surface_alt"), ThemeManager.get_color("text"), 26, 78)
	rm_btn.pressed.connect(func():
		SaveManager.set_setting("reduced_motion", not bool(SaveManager.get_setting("reduced_motion", false)))
		AudioManager.play_click()
		_open_settings_overlay()
	)
	v.add_child(rm_btn)

	var reset_btn := _make_button("Reset Progress", ThemeManager.get_color("danger"), Color.WHITE, 26, 76)
	reset_btn.pressed.connect(func():
		SaveManager.reset_progress()
		AudioManager.play_click()
		_show_toast("Progress reset")
		_open_settings_overlay()
	)
	v.add_child(reset_btn)

	var close_btn := _make_button("DONE", ThemeManager.get_color("accent"), Color.WHITE, 30, 88)
	close_btn.pressed.connect(func():
		AudioManager.play_click()
		_close_overlay()
		if _screen == Screen.GAME and _hearts > 0:
			_game_active = true
	)
	v.add_child(close_btn)
