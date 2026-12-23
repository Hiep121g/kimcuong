extends Node
## Màn Đấu tự do: chọn nhân vật của bạn, đối thủ và độ khó AI.

const GEM_DIR := "res://assets/gems/%s_normal.png"

var _chars: Array = []
var _ui: Control
var _detail: RichTextLabel
var _player_idx := 0
var _enemy_idx := 2
var _player_btns: Array = []
var _enemy_btns: Array = []
var _diff_btns: Array = []


func _ready() -> void:
	if OS.get_environment("KC_AUTOPLAY") == "1":
		# Kiểm thử tự chơi: vào thẳng trận
		get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
		return
	_chars = GameState.characters()
	if GameState.player_char:
		_player_idx = maxi(0, _chars.find(GameState.player_char))
	if GameState.enemy_char:
		_enemy_idx = maxi(0, _chars.find(GameState.enemy_char))
	_build()
	_refresh()
	var shot := OS.get_environment("KC_SHOT")
	if shot != "":
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.05, 0.16)
	bg.size = Vector2(1080, 1920)
	add_child(bg)
	_ui = Control.new()
	_ui.size = Vector2(1080, 1920)
	var theme := Theme.new()
	theme.default_font_size = 34
	_ui.theme = theme
	add_child(_ui)

	var title := _label("ĐẤU TỰ DO", 76, Color(1, 0.85, 0.35))
	title.position = Vector2(0, 70)
	title.size = Vector2(1080, 100)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.add_child(title)

	_section("Nhân vật của bạn", 190)
	var row := _card_row(250, 250)
	for i in _chars.size():
		var b := _card(_chars[i], true)
		b.pressed.connect(_pick_player.bind(i))
		row.add_child(b)
		_player_btns.append(b)

	var panel := PanelContainer.new()
	var ps := _style(Color(0.12, 0.09, 0.22), 24)
	ps.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", ps)
	panel.position = Vector2(40, 525)
	panel.size = Vector2(1000, 710)
	_ui.add_child(panel)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.scroll_active = false
	_detail.add_theme_font_size_override("normal_font_size", 28)
	panel.add_child(_detail)

	_section("Đối thủ (AI)", 1255)
	var erow := _card_row(1310, 190)
	for i in _chars.size():
		var b := _card(_chars[i], false)
		b.pressed.connect(_pick_enemy.bind(i))
		erow.add_child(b)
		_enemy_btns.append(b)

	_section("Độ khó", 1520)
	var drow := _card_row(1578, 100)
	for i in GameState.DIFFICULTY_NAMES.size():
		var b := Button.new()
		b.text = GameState.DIFFICULTY_NAMES[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_pick_diff.bind(i))
		drow.add_child(b)
		_diff_btns.append(b)

	var start := Button.new()
	start.text = "BẮT ĐẦU"
	start.position = Vector2(140, 1730)
	start.size = Vector2(800, 130)
	start.focus_mode = Control.FOCUS_NONE
	start.add_theme_font_size_override("font_size", 48)
	start.add_theme_stylebox_override("normal", _style(Color(0.2, 0.6, 0.35), 24))
	start.add_theme_stylebox_override("hover", _style(Color(0.25, 0.7, 0.4), 24))
	start.add_theme_stylebox_override("pressed", _style(Color(0.15, 0.45, 0.28), 24))
	start.pressed.connect(_start)
	_ui.add_child(start)


func _section(text: String, y: float) -> void:
	var l := _label(text, 38, Color(0.85, 0.85, 1))
	l.position = Vector2(44, y)
	_ui.add_child(l)


func _card_row(y: float, h: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.position = Vector2(40, y)
	row.size = Vector2(1000, h)
	row.add_theme_constant_override("separation", 20)
	_ui.add_child(row)
	return row


func _card(c: CharacterData, big: bool) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.text = "%s\n%s" % [c.display_name, c.title] if big else c.display_name
	b.icon = load(GEM_DIR % GameConfig.COLOR_NAMES[c.main_color])
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 120 if big else 80)
	b.add_theme_font_size_override("font_size", 34 if big else 30)
	b.set_meta("accent", c.accent)
	return b


func _paint(b: Button, selected: bool) -> void:
	var accent: Color = b.get_meta("accent")
	var st := _style(accent.darkened(0.55) if not selected else accent.darkened(0.25), 22)
	st.set_border_width_all(6 if selected else 2)
	st.border_color = Color(1, 0.88, 0.4) if selected else accent
	for name in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(name, st)


func _refresh() -> void:
	for i in _player_btns.size():
		_paint(_player_btns[i], i == _player_idx)
		_paint(_enemy_btns[i], i == _enemy_idx)
	for i in _diff_btns.size():
		var b: Button = _diff_btns[i]
		b.set_meta("accent", Color(0.45, 0.4, 0.7))
		_paint(b, i == GameState.difficulty)
	_detail.text = describe(_chars[_player_idx])


static func describe(c: CharacterData) -> String:
	var col: Color = GameConfig.COLOR_TINTS[c.main_color]
	var t := "[font_size=40][color=#ffe28a]%s[/color][/font_size]  %s\n" % [c.display_name, c.title]
	t += "HP %d · ATK %d · DEF %d · Mana %d · Màu chủ [color=#%s]%s[/color] (+20%%)\n" % [
		c.max_hp, c.atk, c.def, c.max_mana, col.to_html(false), GameConfig.COLOR_LABELS[c.main_color]]
	var rows := [["Nội tại", c.passive], ["Kỹ năng 1", c.active1], ["Kỹ năng 2", c.active2], ["Ultimate", c.ultimate]]
	for r in rows:
		var s: SkillData = r[1]
		if s == null:
			continue
		var cost := ""
		if s.slot == SkillData.Slot.ACTIVE:
			cost = " (%d Mana, chờ %d)" % [s.mana_cost, s.cooldown]
		elif s.slot == SkillData.Slot.ULTIMATE:
			cost = " (100% Nộ)"
		t += "\n[color=#9fc3ff]%s – %s[/color]%s\n%s\n" % [r[0], s.display_name, cost, s.description]
	return t


func _pick_player(i: int) -> void:
	_player_idx = i
	_refresh()


func _pick_enemy(i: int) -> void:
	_enemy_idx = i
	_refresh()


func _pick_diff(i: int) -> void:
	GameState.difficulty = i
	_refresh()


func _start() -> void:
	GameState.player_char = _chars[_player_idx]
	GameState.enemy_char = _chars[_enemy_idx]
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _style(color: Color, radius := 18) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	return s
