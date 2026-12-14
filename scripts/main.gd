extends Node
## Điều khiển trận: dựng giao diện, vòng lượt người/AI, áp dụng hiệu quả màu,
## kỹ năng, Ultimate, Combo 6, tăng sát thương theo lượt, thắng/thua.

signal _player_choice(action: Dictionary)

const C := GameConfig.GemColor

var board: BoardLogic
var view: BoardView
var player: Fighter
var enemy: Fighter
var order: Array = []
var turn := 1
var game_over := false

var _awaiting_player := false
var _bonus_mode := false
var _ui: Control
var _turn_label: Label
var _mult_label: Label
var _banner: Label
var _skill_btn: Button
var _ult_btn: Button
var _panels := {}        # Fighter -> Dictionary các control
var _overlay: Control
var _autoplay := OS.get_environment("KC_AUTOPLAY") == "1"


func _ready() -> void:
	player = Fighter.new("Kiếm Sĩ", true, 1500, 60, 50, 100)
	player.skill_name = "Trảm Phong"
	player.ult_name = "Thiên Kiếm"
	enemy = Fighter.new("Pháp Sư Bóng Đêm", false, 1500, 55, 50, 100)
	enemy.skill_name = "Cầu Hắc Ám"
	enemy.ult_name = "Nhật Thực"
	board = BoardLogic.new()
	board.generate()
	_build_ui()
	view.board = board
	view.sync_full()
	# Bên ATK cao hơn đi trước; bằng nhau -> người chơi. Cố định cả trận.
	order = [player, enemy] if player.atk >= enemy.atk else [enemy, player]
	_refresh_top()
	_run()
	var shot := OS.get_environment("KC_SHOT")
	if shot != "":
		# Kiểm thử: chụp màn hình sau vài giây rồi thoát
		var delay := OS.get_environment("KC_SHOT_DELAY")
		await get_tree().create_timer(float(delay) if delay != "" else 4.0).timeout
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()


# ================================================================ vòng lượt

func _mult() -> float:
	return GameConfig.damage_multiplier(turn)


func _run() -> void:
	await get_tree().create_timer(0.4).timeout
	await _show_banner("%s đi trước" % ("Bạn" if order[0] == player else enemy.display_name))
	while not game_over:
		for f in order:
			await _do_action(f)
			if game_over:
				return
		# Một lượt = người + máy đều hành động xong
		var old_mult := _mult()
		turn += 1
		_refresh_top()
		if _mult() > old_mult:
			await _show_banner("Sát thương tăng: x%.1f" % _mult())


func _do_action(f: Fighter) -> void:
	f.start_action()
	_set_active(f)
	var is_bonus := false
	while true:
		await _ensure_moves()
		var action: Dictionary
		if f.is_player:
			action = await _wait_player(is_bonus)
		else:
			action = await _ai_decide(is_bonus)
		var combo := await _execute(f, action)
		if _check_end():
			return
		# Combo 6: thêm 1 lần di chuyển, tối đa 1 lần mỗi lượt gốc
		if action.type == "move" and combo >= GameConfig.COMBO_BONUS_AT and not is_bonus:
			is_bonus = true
			await _show_banner("Combo %d! Thêm 1 lần di chuyển" % combo)
			continue
		break


func _ensure_moves() -> void:
	if board.has_valid_move():
		return
	await _show_banner("Hết nước đi - xáo bàn")
	var s := board.shuffle_keep()
	await view.animate_shuffle(s)


func _wait_player(is_bonus: bool) -> Dictionary:
	if _autoplay:
		# Chế độ tự chơi (kiểm thử): người chơi cũng do AI điều khiển
		await get_tree().create_timer(0.05).timeout
		var c := EnemyAI.choose(board, player, enemy, _mult(), is_bonus)
		if c.type == "move":
			return {"type": "move", "result": board.play_move(c.a, c.b)}
		return c
	_bonus_mode = is_bonus
	_awaiting_player = true
	view.input_enabled = true
	_refresh_skill_buttons()
	var action: Dictionary = await _player_choice
	_awaiting_player = false
	view.input_enabled = false
	view.clear_selection()
	_refresh_skill_buttons()
	return action


func _on_move_requested(a: Vector2i, b: Vector2i) -> void:
	if not _awaiting_player:
		return
	var r := board.play_move(a, b)
	if not r.valid:
		# Không tạo tổ hợp: hai viên quay lại, không mất lượt
		view.input_enabled = false
		await view.animate_invalid_swap(a, b)
		if _awaiting_player:
			view.input_enabled = true
		return
	_player_choice.emit({"type": "move", "result": r})


func _on_skill_pressed() -> void:
	if _awaiting_player and not _bonus_mode and player.can_use_skill():
		_player_choice.emit({"type": "skill"})


func _on_ult_pressed() -> void:
	if _awaiting_player and not _bonus_mode and player.can_use_ult():
		_player_choice.emit({"type": "ult"})


func _ai_decide(is_bonus: bool) -> Dictionary:
	await get_tree().create_timer(0.05 if _autoplay else 0.55).timeout
	var choice := EnemyAI.choose(board, enemy, player, _mult(), is_bonus)
	if choice.type == "move":
		await view.hint_move(choice.a, choice.b)
		var r := board.play_move(choice.a, choice.b)
		return {"type": "move", "result": r}
	return choice


func _execute(f: Fighter, action: Dictionary) -> int:
	var foe := _foe(f)
	match action.type:
		"move":
			var r: Dictionary = action.result
			for step in r.steps:
				match step.type:
					"swap":
						await view.animate_swap(step)
					"clear":
						if step.combo > 1:
							_show_combo(step.combo)
						_apply_clear(f, foe, step)
						await view.animate_clear(step)
					"fall":
						await view.animate_fall(step)
			return r.combo
		"skill":
			f.spend_skill()
			await _show_banner("%s: %s!" % [f.display_name, f.skill_name], 0.5)
			_deal(foe, f.skill_damage(_mult()))
			await get_tree().create_timer(0.35).timeout
		"ult":
			f.spend_ult()
			await _show_banner("%s: %s!" % [f.display_name, f.ult_name], 0.7)
			_deal(foe, f.ult_damage(_mult()))
			await get_tree().create_timer(0.45).timeout
	return 0


func _foe(f: Fighter) -> Fighter:
	return enemy if f == player else player


func _apply_clear(f: Fighter, foe: Fighter, step: Dictionary) -> void:
	## 5 hiệu quả màu; mọi viên bị phá (kể cả do đặc biệt / cascade) đều tính 100%.
	var counts := [0, 0, 0, 0, 0]
	for e in step.cleared:
		var g: Gem = e.gem
		if g.color >= 0:
			counts[g.color] += 1
	if counts[C.RED] > 0:
		_deal(foe, roundi(f.atk * GameConfig.RED_ATK_RATIO * counts[C.RED] * _mult()))
	if counts[C.YELLOW] > 0:
		var sh := roundi(f.def * GameConfig.SHIELD_DEF_RATIO * counts[C.YELLOW])
		f.add_shield(sh)
		_float_text(f, "+%d khiên" % sh, GameConfig.COLOR_TINTS[C.YELLOW])
	if counts[C.GREEN] > 0:
		var healed := f.heal(roundi(f.max_hp * GameConfig.HEAL_PCT_PER_GEM * counts[C.GREEN]))
		if healed > 0:
			_float_text(f, "+%d HP" % healed, GameConfig.COLOR_TINTS[C.GREEN])
	if counts[C.BLUE] > 0:
		f.add_mana(GameConfig.MANA_PER_GEM * counts[C.BLUE])
		_float_text(f, "+%d Mana" % (GameConfig.MANA_PER_GEM * counts[C.BLUE]), GameConfig.COLOR_TINTS[C.BLUE])
	if counts[C.PURPLE] > 0:
		f.add_rage(GameConfig.RAGE_PER_GEM * counts[C.PURPLE])
		_float_text(f, "+%d%% Nộ" % roundi(GameConfig.RAGE_PER_GEM * counts[C.PURPLE]), GameConfig.COLOR_TINTS[C.PURPLE])


func _deal(target: Fighter, dmg: int) -> void:
	var r := target.take_damage(dmg)
	var txt := "-%d" % r.hp_loss
	if r.absorbed > 0:
		txt += " (khiên %d)" % r.absorbed
	_float_text(target, txt, Color(1, 0.35, 0.3))
	var panel: Control = _panels[target].root
	var t := panel.create_tween()
	t.tween_property(panel, "modulate", Color(1.6, 0.6, 0.6), 0.08)
	t.tween_property(panel, "modulate", Color.WHITE, 0.2)


func _check_end() -> bool:
	if enemy.is_dead() or player.is_dead():
		game_over = true
		_show_game_over(enemy.is_dead())
		print("KET_THUC thang=%s luot=%d hp_nguoi=%d hp_ai=%d" % [enemy.is_dead(), turn, player.hp, enemy.hp])
		if _autoplay:
			get_tree().quit()
		return true
	return false


# ================================================================ giao diện

func _build_ui() -> void:
	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.16, 0.08, 0.28))
	grad.set_color(1, Color(0.04, 0.03, 0.1))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 256
	bg.texture = gt
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.size = Vector2(1080, 1920)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_ui = Control.new()
	_ui.size = Vector2(1080, 1920)
	var theme := Theme.new()
	theme.default_font_size = 34
	_ui.theme = theme
	add_child(_ui)
	_ui.add_child(bg)

	var top_pad := _safe_top()
	# --- Thanh trạng thái
	var top := HBoxContainer.new()
	top.position = Vector2(30, top_pad + 14)
	top.size = Vector2(1020, 72)
	top.add_theme_constant_override("separation", 30)
	_ui.add_child(top)
	_turn_label = _label("Lượt 1", 40)
	top.add_child(_turn_label)
	_mult_label = _label("Sát thương x1.0", 34)
	_mult_label.add_theme_color_override("font_color", Color(1, 0.75, 0.4))
	_mult_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_mult_label)
	var restart := Button.new()
	restart.text = "Chơi lại"
	restart.pressed.connect(func(): get_tree().reload_current_scene())
	top.add_child(restart)

	# --- Khu AI / người chơi
	_make_fighter_panel(enemy, Rect2(30, GameConfig.LAYOUT_STATUS_H + top_pad * 0.5, 1020, GameConfig.LAYOUT_ENEMY_H - 20), Color(0.55, 0.2, 0.6))
	_make_fighter_panel(player, Rect2(30, GameConfig.LAYOUT_PLAYER_TOP + 10, 1020, GameConfig.LAYOUT_PLAYER_H - 20), Color(0.2, 0.45, 0.8))

	# --- Bàn
	view = BoardView.new()
	view.position = Vector2(GameConfig.LAYOUT_BOARD_LEFT, GameConfig.LAYOUT_BOARD_TOP)
	_ui.add_child(view)
	view.move_requested.connect(_on_move_requested)

	# --- Thanh kỹ năng
	var bar := HBoxContainer.new()
	bar.position = Vector2(30, GameConfig.LAYOUT_SKILL_TOP + 10)
	bar.size = Vector2(1020, GameConfig.LAYOUT_SKILL_H - 30)
	bar.add_theme_constant_override("separation", 24)
	_ui.add_child(bar)
	_skill_btn = _skill_button(Color(0.2, 0.45, 0.85))
	_skill_btn.pressed.connect(_on_skill_pressed)
	bar.add_child(_skill_btn)
	_ult_btn = _skill_button(Color(0.6, 0.25, 0.8))
	_ult_btn.pressed.connect(_on_ult_pressed)
	bar.add_child(_ult_btn)

	# --- Banner giữa bàn
	_banner = _label("", 54)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.position = Vector2(0, GameConfig.LAYOUT_BOARD_TOP + 380)
	_banner.size = Vector2(1080, 200)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_banner.add_theme_constant_override("outline_size", 14)
	_banner.modulate.a = 0.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.z_index = 20
	_ui.add_child(_banner)

	player.changed.connect(_refresh_fighter.bind(player))
	enemy.changed.connect(_refresh_fighter.bind(enemy))
	_refresh_fighter(player)
	_refresh_fighter(enemy)
	_refresh_skill_buttons()


func _safe_top() -> float:
	## Phần bị tai thỏ / camera che ở mép trên, quy đổi về tọa độ 1080x1920.
	var safe := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	if screen.y <= 0 or safe.size.y <= 0:
		return 0.0
	return clampf(float(safe.position.y) / screen.y * 1920.0, 0.0, 120.0)


func _label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	return l


func _style(color: Color, radius := 18) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	return s


func _skill_button(color: Color) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 120)
	b.add_theme_font_size_override("font_size", 34)
	b.add_theme_stylebox_override("normal", _style(color))
	b.add_theme_stylebox_override("hover", _style(color.lightened(0.15)))
	b.add_theme_stylebox_override("pressed", _style(color.darkened(0.2)))
	b.add_theme_stylebox_override("disabled", _style(Color(0.25, 0.25, 0.3)))
	b.focus_mode = Control.FOCUS_NONE
	return b


func _make_bar(fill: Color, height: int) -> Dictionary:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, height)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.add_theme_stylebox_override("background", _style(Color(0, 0, 0, 0.5), 10))
	pb.add_theme_stylebox_override("fill", _style(fill, 10))
	var l := _label("", 26)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	pb.add_child(l)
	return {"bar": pb, "label": l}


func _make_fighter_panel(f: Fighter, rect: Rect2, accent: Color) -> void:
	var root := PanelContainer.new()
	var ps := _style(Color(0.08, 0.06, 0.16, 0.85), 24)
	ps.border_color = accent
	ps.set_border_width_all(4)
	ps.set_content_margin_all(18)
	root.add_theme_stylebox_override("panel", ps)
	root.position = rect.position
	root.size = rect.size
	_ui.add_child(root)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 22)
	root.add_child(hb)

	# Chỗ đặt sprite nhân vật (placeholder cho tới khi có art)
	var portrait := PanelContainer.new()
	portrait.custom_minimum_size = Vector2(200, 0)
	portrait.add_theme_stylebox_override("panel", _style(accent.darkened(0.35), 20))
	var pl := _label("BẠN" if f.is_player else "AI", 52)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait.add_child(pl)
	hb.add_child(portrait)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	hb.add_child(vb)
	var name_l := _label("", 36)
	vb.add_child(name_l)
	var stats_l := _label("", 26)
	stats_l.add_theme_color_override("font_color", Color(0.8, 0.8, 0.9))
	vb.add_child(stats_l)
	var hp := _make_bar(Color(0.85, 0.2, 0.25), 46)
	vb.add_child(hp.bar)
	var mana := _make_bar(GameConfig.COLOR_TINTS[C.BLUE].darkened(0.2), 34)
	vb.add_child(mana.bar)
	var rage := _make_bar(GameConfig.COLOR_TINTS[C.PURPLE].darkened(0.2), 34)
	vb.add_child(rage.bar)
	_panels[f] = {
		"root": root, "style": ps, "accent": accent, "name": name_l, "stats": stats_l,
		"hp": hp, "mana": mana, "rage": rage, "float_n": 0,
	}


func _refresh_fighter(f: Fighter) -> void:
	var p: Dictionary = _panels[f]
	p.name.text = f.display_name
	p.stats.text = "ATK %d   DEF %d   Kỹ năng: %s" % [f.atk, f.def, f.skill_name]
	p.hp.bar.max_value = f.max_hp
	p.hp.bar.value = f.hp
	p.hp.label.text = "HP %d/%d" % [f.hp, f.max_hp] + ("   Khiên %d" % f.shield if f.shield > 0 else "")
	p.mana.bar.max_value = f.max_mana
	p.mana.bar.value = f.mana
	p.mana.label.text = "Mana %d/%d" % [f.mana, f.max_mana]
	p.rage.bar.max_value = 100
	p.rage.bar.value = f.rage
	p.rage.label.text = "Nộ %d%%" % roundi(f.rage)
	if f.is_player:
		_refresh_skill_buttons()


func _refresh_skill_buttons() -> void:
	if _skill_btn == null:
		return
	var can_act := _awaiting_player and not _bonus_mode
	var cd := "" if player.skill_cd == 0 else "  (chờ %d)" % player.skill_cd
	_skill_btn.text = "%s\n%d Mana%s" % [player.skill_name, player.skill_cost, cd]
	_skill_btn.disabled = not (can_act and player.can_use_skill())
	_ult_btn.text = "%s\nNộ %d%%" % [player.ult_name, roundi(player.rage)]
	_ult_btn.disabled = not (can_act and player.can_use_ult())


func _refresh_top() -> void:
	_turn_label.text = "Lượt %d" % turn
	_mult_label.text = "Sát thương x%.1f" % _mult()


func _set_active(f: Fighter) -> void:
	for k in _panels:
		var p: Dictionary = _panels[k]
		p.style.border_color = Color(1, 0.9, 0.4) if k == f else p.accent
		p.style.set_border_width_all(8 if k == f else 4)


func _show_banner(text: String, hold := 0.6) -> void:
	_banner.text = text
	var t := _banner.create_tween()
	t.tween_property(_banner, "modulate:a", 1.0, 0.15)
	t.tween_interval(hold)
	t.tween_property(_banner, "modulate:a", 0.0, 0.2)
	await t.finished


func _show_combo(n: int) -> void:
	var l := _label("Combo %d" % n, 64 + mini(n, 8) * 4)
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	l.add_theme_color_override("font_outline_color", Color(0.3, 0.05, 0.0))
	l.add_theme_constant_override("outline_size", 14)
	l.position = Vector2(340, GameConfig.LAYOUT_BOARD_TOP + 120)
	l.z_index = 20
	_ui.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y - 80, 0.6)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.25)
	t.tween_callback(l.queue_free)


func _float_text(f: Fighter, text: String, color: Color) -> void:
	var p: Dictionary = _panels[f]
	var root: Control = p.root
	p.float_n = (p.float_n + 1) % 4
	var l := _label(text, 40)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 10)
	l.position = root.position + Vector2(560 + (p.float_n % 2) * 120, 90 + p.float_n * 45)
	l.z_index = 30
	_ui.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y - 70, 0.9)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.35)
	t.tween_callback(l.queue_free)


func _show_game_over(win: bool) -> void:
	_overlay = ColorRect.new()
	(_overlay as ColorRect).color = Color(0, 0, 0, 0.7)
	_overlay.size = Vector2(1080, 1920)
	_overlay.z_index = 50
	_ui.add_child(_overlay)
	var vb := VBoxContainer.new()
	vb.position = Vector2(140, 760)
	vb.size = Vector2(800, 400)
	vb.add_theme_constant_override("separation", 40)
	_overlay.add_child(vb)
	var title := _label("CHIẾN THẮNG!" if win else "THẤT BẠI", 96)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.3) if win else Color(1, 0.4, 0.4))
	vb.add_child(title)
	var info := _label("Sau %d lượt" % turn, 40)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(info)
	var again := _skill_button(Color(0.25, 0.6, 0.35))
	again.text = "Chơi lại"
	again.pressed.connect(func(): get_tree().reload_current_scene())
	vb.add_child(again)
