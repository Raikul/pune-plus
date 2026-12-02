class_name AchievementsScreen extends CanvasLayer

signal closed

var root_ctrl: Control
var left_vbox: VBoxContainer
var right_vbox: VBoxContainer
var menu_font: Font = null
var menu_theme: Theme = null

func setup_style(font: Font, theme_res: Theme) -> void:
	menu_font = font
	menu_theme = theme_res
	if root_ctrl != null and menu_theme != null:
		root_ctrl.theme = menu_theme

func _ready() -> void:
	layer = 120
	visible = false
	_build_ui()

func _build_ui() -> void:
	root_ctrl = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	if menu_theme != null:
		root_ctrl.theme = menu_theme
	add_child(root_ctrl)

	var bg = ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.06, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.add_child(bg)

	var main_margin = MarginContainer.new()
	main_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_margin.add_theme_constant_override("margin_left", 40)
	main_margin.add_theme_constant_override("margin_right", 40)
	main_margin.add_theme_constant_override("margin_top", 25)
	main_margin.add_theme_constant_override("margin_bottom", 25)
	root_ctrl.add_child(main_margin)

	var main_vbox = VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 18)
	main_margin.add_child(main_vbox)

	# Título superior
	var title = Label.new()
	title.text = "ACHIEVEMENTS & STATS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if menu_font: title.add_theme_font_override("font", menu_font)
	title.add_theme_font_size_override("font_size", 34)
	main_vbox.add_child(title)

	# Contenedor dividido en 2 columnas
	var split = HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 25)
	main_vbox.add_child(split)

	# COLUMNA IZQUIERDA: LOGROS (60% del ancho)
	var left_panel = PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.4
	split.add_child(left_panel)

	var left_scroll = ScrollContainer.new()
	left_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	left_panel.add_child(left_scroll)

	var left_margin = MarginContainer.new()
	left_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_margin.add_theme_constant_override("margin_left", 14)
	left_margin.add_theme_constant_override("margin_right", 14)
	left_margin.add_theme_constant_override("margin_top", 12)
	left_margin.add_theme_constant_override("margin_bottom", 12)
	left_scroll.add_child(left_margin)

	left_vbox = VBoxContainer.new()
	left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vbox.add_theme_constant_override("separation", 10)
	left_margin.add_child(left_vbox)

	# COLUMNA DERECHA: ESTADÍSTICAS (40% del ancho)
	var right_panel = PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.0
	split.add_child(right_panel)

	var right_margin = MarginContainer.new()
	right_margin.add_theme_constant_override("margin_left", 18)
	right_margin.add_theme_constant_override("margin_right", 18)
	right_margin.add_theme_constant_override("margin_top", 14)
	right_margin.add_theme_constant_override("margin_bottom", 14)
	right_panel.add_child(right_margin)

	right_vbox = VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 10)
	right_margin.add_child(right_vbox)

	# Botón BACK abajo
	var btn_back = Button.new()
	btn_back.text = "BACK"
	btn_back.custom_minimum_size = Vector2(180, 44)
	btn_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if menu_font: btn_back.add_theme_font_override("font", menu_font)
	btn_back.add_theme_font_size_override("font_size", 24)
	btn_back.pressed.connect(close_screen)
	main_vbox.add_child(btn_back)

func open_screen() -> void:
	_refresh_content()
	show()

func close_screen() -> void:
	hide()
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_screen()
		get_viewport().set_input_as_handled()

func _refresh_content() -> void:
	for c in left_vbox.get_children(): c.queue_free()
	for c in right_vbox.get_children(): c.queue_free()

	# 1. LLENAR LOGROS
	var unlocked_count = 0
	for def in Achievements.DEFINITIONS:
		if Achievements.is_unlocked(def.id):
			unlocked_count += 1

	var header_ach = Label.new()
	header_ach.text = "ACHIEVEMENTS (%d / %d)" % [unlocked_count, Achievements.DEFINITIONS.size()]
	if menu_font: header_ach.add_theme_font_override("font", menu_font)
	header_ach.add_theme_font_size_override("font_size", 22)
	left_vbox.add_child(header_ach)

	for def in Achievements.DEFINITIONS:
		var unlocked = Achievements.is_unlocked(def.id)
		var card = PanelContainer.new()
		card.modulate = Color.WHITE if unlocked else Color(0.45, 0.45, 0.45, 0.75)
		left_vbox.add_child(card)

		var cm = MarginContainer.new()
		cm.add_theme_constant_override("margin_left", 10)
		cm.add_theme_constant_override("margin_right", 10)
		cm.add_theme_constant_override("margin_top", 8)
		cm.add_theme_constant_override("margin_bottom", 8)
		card.add_child(cm)

		var cv = VBoxContainer.new()
		cm.add_child(cv)

		var h = HBoxContainer.new()
		cv.add_child(h)

		var lbl_name = Label.new()
		lbl_name.text = def.name
		lbl_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if menu_font: lbl_name.add_theme_font_override("font", menu_font)
		lbl_name.add_theme_font_size_override("font_size", 18)
		lbl_name.modulate = def.color if unlocked else Color(0.7, 0.7, 0.7)
		h.add_child(lbl_name)

		var lbl_status = Label.new()
		lbl_status.text = "[UNLOCKED]" if unlocked else "[LOCKED]"
		lbl_status.modulate = Color(0.3, 1.0, 0.4) if unlocked else Color(0.6, 0.6, 0.6)
		lbl_status.add_theme_font_size_override("font_size", 14)
		h.add_child(lbl_status)

		var lbl_desc = Label.new()
		lbl_desc.text = def.desc
		lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		lbl_desc.add_theme_font_size_override("font_size", 14)
		lbl_desc.modulate = Color(0.85, 0.85, 0.85)
		cv.add_child(lbl_desc)

	# 2. LLENAR ESTADÍSTICAS
	var header_stats = Label.new()
	header_stats.text = "PLAYER STATS"
	if menu_font: header_stats.add_theme_font_override("font", menu_font)
	header_stats.add_theme_font_size_override("font_size", 22)
	right_vbox.add_child(header_stats)

	var d = Achievements.data
	var w = d.wins_by_element

	_add_stat_row("Wins (Fire)", str(w.get("1", 0)), Color(1.0, 0.3, 0.1))
	_add_stat_row("Wins (Earth)", str(w.get("2", 0)), Color(0.95, 0.75, 0.2))
	_add_stat_row("Wins (Air)", str(w.get("3", 0)), Color(0.1, 0.7, 1.0))
	_add_stat_row("Wins (Water)", str(w.get("4", 0)), Color(0.0, 0.9, 0.6))
	right_vbox.add_child(HSeparator.new())
	_add_stat_row("Total Time Played", Achievements.format_time(d.total_time_played))
	_add_stat_row("Best Survival Time", Achievements.format_time(d.best_survival_time))
	_add_stat_row("Matches Played", str(d.matches_played))
	_add_stat_row("Best Win Streak", str(d.best_win_streak) + " (Now: " + str(d.current_win_streak) + ")")
	right_vbox.add_child(HSeparator.new())
	_add_stat_row("Record Kills / Match", str(d.best_kills_in_match))
	_add_stat_row("Total Kills", str(d.total_kills))
	_add_stat_row("Earth Armor Saves", str(d.earth_saves))
	_add_stat_row("Air Dash Saves", str(d.air_saves))
	_add_stat_row("Water Clone Saves", str(d.water_saves))
	_add_stat_row("Fire Power Kills", str(d.fire_kills))
	_add_stat_row("Synergies Activated", str(d.synergies_used))
	_add_stat_row("Shrooms Eaten", str(d.shrooms_eaten))

func _add_stat_row(label_text: String, val_text: String, col: Color = Color.WHITE) -> void:
	var h = HBoxContainer.new()
	right_vbox.add_child(h)

	var lbl = Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.modulate = col
	if menu_font: lbl.add_theme_font_override("font", menu_font)
	lbl.add_theme_font_size_override("font_size", 16)
	h.add_child(lbl)

	var val = Label.new()
	val.text = val_text
	val.modulate = col
	if menu_font: val.add_theme_font_override("font", menu_font)
	val.add_theme_font_size_override("font_size", 16)
	h.add_child(val)
