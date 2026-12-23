class_name BoardView
extends Control
## Hiển thị bàn 8x8, nhận thao tác chạm/kéo và diễn hoạt các step từ BoardLogic.

signal move_requested(a: Vector2i, b: Vector2i)

const CELL := GameConfig.CELL
const SIZE := GameConfig.BOARD_SIZE
const K := Gem.Kind
const NONE := Vector2i(-1, -1)
const GEM_SCALE := 1.0
const SWAP_TIME := 0.16
const CLEAR_TIME := 0.22
const FALL_SPEED := 1500.0   # px/giây

var board: BoardLogic
var input_enabled := false
var nodes := {}              # gem.id -> Sprite2D

var _textures := {}
var _selected := NONE
var _press_cell := NONE
var _press_pos := Vector2.ZERO
var _dragging := false
var _corners: SelectionCorners
var _fx_layer: Node2D
var _cell_style := StyleBoxFlat.new()


class SelectionCorners extends Node2D:
	## Hiệu ứng chọn: 4 góc sáng.
	func _draw() -> void:
		var h := 56.0
		var l := 24.0
		var w := 7.0
		var c := Color(1.0, 0.93, 0.55)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var p := Vector2(sx * h, sy * h)
				draw_line(p, p + Vector2(-sx * l, 0), c, w, true)
				draw_line(p, p + Vector2(0, -sy * l), c, w, true)


func _ready() -> void:
	clip_contents = true
	size = Vector2(CELL * SIZE, CELL * SIZE)
	custom_minimum_size = size
	mouse_filter = Control.MOUSE_FILTER_STOP
	_cell_style.bg_color = Color(1, 1, 1, 0.06)
	_cell_style.set_corner_radius_all(16)
	_corners = SelectionCorners.new()
	_corners.z_index = 5
	_corners.visible = false
	add_child(_corners)
	var pulse := _corners.create_tween().set_loops()
	pulse.tween_property(_corners, "scale", Vector2.ONE * 1.06, 0.45)
	pulse.tween_property(_corners, "scale", Vector2.ONE, 0.45)
	_fx_layer = Node2D.new()
	_fx_layer.z_index = 10
	add_child(_fx_layer)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.12, 0.55))
	for y in SIZE:
		for x in SIZE:
			if (x + y) % 2 == 0:
				draw_style_box(_cell_style, Rect2(x * CELL + 3, y * CELL + 3, CELL - 6, CELL - 6))


# ---------------------------------------------------------------- dựng node

static func cell_center(p: Vector2i) -> Vector2:
	return Vector2(p.x * CELL + CELL * 0.5, p.y * CELL + CELL * 0.5)


func texture_for(g: Gem) -> Texture2D:
	var key: String
	if g.kind == K.RAINBOW:
		key = "rainbow"
	else:
		var suffix := "normal"
		match g.kind:
			K.STRIPE_H: suffix = "stripe_h"
			K.STRIPE_V: suffix = "stripe_v"
			K.BOMB: suffix = "bomb"
		key = "%s_%s" % [GameConfig.COLOR_NAMES[g.color], suffix]
	if not _textures.has(key):
		_textures[key] = load("res://assets/gems/%s.png" % key)
	return _textures[key]


func _make_node(g: Gem, cell: Vector2i) -> Sprite2D:
	var s := Sprite2D.new()
	s.position = cell_center(cell)
	add_child(s)
	nodes[g.id] = s
	_apply_look(s, g)
	return s


func _apply_look(s: Sprite2D, g: Gem) -> void:
	s.texture = texture_for(g)
	s.scale = Vector2.ONE * GEM_SCALE
	s.set_meta("base_scale", GEM_SCALE)


func sync_full() -> void:
	for id in nodes:
		nodes[id].queue_free()
	nodes.clear()
	_set_selected(NONE)
	for y in SIZE:
		for x in SIZE:
			var g: Gem = board.get_gem(Vector2i(x, y))
			if g != null:
				_make_node(g, Vector2i(x, y))
	queue_redraw()


# ---------------------------------------------------------------- thao tác

func _cell_at(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / CELL), floori(pos.y / CELL))


func _set_selected(c: Vector2i) -> void:
	_selected = c
	_corners.visible = c != NONE
	if c != NONE:
		_corners.position = cell_center(c)


func clear_selection() -> void:
	_set_selected(NONE)
	_dragging = false


func _gui_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			var c := _cell_at(event.position)
			if not board.in_bounds(c):
				return
			if _selected != NONE and BoardLogic.is_adjacent(_selected, c):
				var a := _selected
				_set_selected(NONE)
				move_requested.emit(a, c)
				return
			if c == _selected:
				_set_selected(NONE)
				return
			_set_selected(c)
			_press_cell = c
			_press_pos = event.position
			_dragging = true
		else:
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		accept_event()
		var d: Vector2 = event.position - _press_pos
		if d.length() > CELL * 0.35:
			_dragging = false
			var dir := Vector2i(signi(roundi(d.x)), 0) if absf(d.x) > absf(d.y) else Vector2i(0, signi(roundi(d.y)))
			var target := _press_cell + dir
			_set_selected(NONE)
			if board.in_bounds(target):
				move_requested.emit(_press_cell, target)


# ---------------------------------------------------------------- diễn hoạt

func _wait(t: Tween, used: bool) -> void:
	if used:
		await t.finished
	else:
		t.kill()
		await get_tree().process_frame


func animate_invalid_swap(a: Vector2i, b: Vector2i) -> void:
	var na: Sprite2D = nodes.get(board.get_gem(a).id)
	var nb: Sprite2D = nodes.get(board.get_gem(b).id)
	var t := create_tween().set_parallel(true)
	t.tween_property(na, "position", cell_center(b), SWAP_TIME)
	t.tween_property(nb, "position", cell_center(a), SWAP_TIME)
	t.chain().tween_property(na, "position", cell_center(a), SWAP_TIME)
	t.parallel().tween_property(nb, "position", cell_center(b), SWAP_TIME)
	await t.finished


func animate_swap(step: Dictionary) -> void:
	var t := create_tween().set_parallel(true)
	var used := false
	var na: Sprite2D = nodes.get(step.ga.id)
	var nb: Sprite2D = nodes.get(step.gb.id)
	if na:
		t.tween_property(na, "position", cell_center(step.b), SWAP_TIME)
		used = true
	if nb:
		t.tween_property(nb, "position", cell_center(step.a), SWAP_TIME)
		used = true
	await _wait(t, used)


func animate_clear(step: Dictionary) -> void:
	for e in step.transformed:
		var n: Sprite2D = nodes.get(e.gem.id)
		if n:
			_apply_look(n, e.gem)
	if not step.transformed.is_empty():
		await get_tree().create_timer(0.25).timeout
	for act in step.activations:
		_activation_fx(act)
	if step.has("center") and step.activations.is_empty():
		_flash_cells(_square_rect(step.center, 1), Color(1, 1, 1, 0.6))
	var t := create_tween().set_parallel(true)
	var used := false
	for e in step.cleared:
		var n: Sprite2D = nodes.get(e.gem.id)
		if n == null:
			continue
		nodes.erase(e.gem.id)
		t.tween_property(n, "scale", Vector2.ONE * 0.2, CLEAR_TIME).set_ease(Tween.EASE_IN)
		t.tween_property(n, "modulate:a", 0.0, CLEAR_TIME)
		t.tween_callback(n.queue_free).set_delay(CLEAR_TIME)
		used = true
	await _wait(t, used)
	if not step.created.is_empty():
		var t2 := create_tween().set_parallel(true)
		for c in step.created:
			var s := _make_node(c.gem, c.pos)
			var base: float = s.get_meta("base_scale")
			s.scale = Vector2.ONE * 0.1
			t2.tween_property(s, "scale", Vector2.ONE * base, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await t2.finished


func animate_fall(step: Dictionary) -> void:
	var t := create_tween().set_parallel(true)
	var used := false
	for m in step.moves:
		var n: Sprite2D = nodes.get(m.gem.id)
		if n == null:
			continue
		var dist := float(m.to.y - m.from.y) * CELL
		t.tween_property(n, "position", cell_center(m.to), dist / FALL_SPEED + 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		used = true
	for sp in step.spawns:
		var n := _make_node(sp.gem, sp.from)
		var dist := float(sp.to.y - sp.from.y) * CELL
		t.tween_property(n, "position", cell_center(sp.to), dist / FALL_SPEED + 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		used = true
	await _wait(t, used)


func animate_shuffle(step: Dictionary) -> void:
	## Các viên bay vào giữa, trộn rồi về vị trí mới (~0.8 giây).
	var mid := size * 0.5
	var t := create_tween().set_parallel(true)
	for id in nodes:
		var n: Sprite2D = nodes[id]
		t.tween_property(n, "position", mid + Vector2(randf_range(-30, 30), randf_range(-30, 30)), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.chain()
	for id in nodes:
		var n: Sprite2D = nodes[id]
		if step.positions.has(id):
			t.parallel().tween_property(n, "position", cell_center(step.positions[id]), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await t.finished


func animate_transform(step: Dictionary) -> void:
	## Skill đổi màu / tạo viên đặc biệt: viên nháy sáng rồi đổi hình.
	if step.changes.is_empty():
		return
	var items: Array = []
	for c in step.changes:
		var n: Sprite2D = nodes.get(c.gem.id)
		if n != null:
			items.append([n, c.gem])
			_flash_cells(_square_rect(c.pos, 0), Color(1, 1, 1, 0.7))
	if items.is_empty():
		return
	var t := create_tween().set_parallel(true)
	for it in items:
		t.tween_property(it[0], "scale", Vector2.ONE * 0.3, 0.15)
	await t.finished
	var t2 := create_tween().set_parallel(true)
	for it in items:
		_apply_look(it[0], it[1])
		it[0].scale = Vector2.ONE * 0.3
		t2.tween_property(it[0], "scale", Vector2.ONE * GEM_SCALE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await t2.finished


func hint_move(a: Vector2i, b: Vector2i) -> void:
	## AI: hiện 4 góc ở viên được chọn trước khi đổi.
	_set_selected(a)
	await get_tree().create_timer(0.35).timeout
	_set_selected(NONE)


# ---------------------------------------------------------------- hiệu ứng

func _square_rect(c: Vector2i, r: int) -> Rect2:
	var tl := Vector2(maxi(0, c.x - r), maxi(0, c.y - r)) * CELL
	var br := Vector2(mini(SIZE, c.x + r + 1), mini(SIZE, c.y + r + 1)) * CELL
	return Rect2(tl, br - tl)


func _activation_fx(act: Dictionary) -> void:
	var p: Vector2i = act.pos
	var col: Color = Color(1, 1, 1) if act.color < 0 else GameConfig.COLOR_TINTS[act.color]
	col.a = 0.75
	match act.kind:
		K.STRIPE_H:
			_flash_cells(Rect2(0, p.y * CELL + CELL * 0.3, SIZE * CELL, CELL * 0.4), col)
		K.STRIPE_V:
			_flash_cells(Rect2(p.x * CELL + CELL * 0.3, 0, CELL * 0.4, SIZE * CELL), col)
		K.BOMB:
			_flash_cells(_square_rect(p, 1), col)
		K.RAINBOW:
			for c in act.cells:
				_flash_cells(_square_rect(c, 0), Color(1, 1, 1, 0.6))


func _flash_cells(r: Rect2, col: Color) -> void:
	var rect := ColorRect.new()
	rect.color = col
	rect.position = r.position
	rect.size = r.size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.add_child(rect)
	var t := rect.create_tween()
	t.tween_property(rect, "modulate:a", 0.0, 0.35)
	t.tween_callback(rect.queue_free)
