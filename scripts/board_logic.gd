class_name BoardLogic
extends RefCounted
## Logic thuần của bàn 8x8: tạo bàn, nhận diện tổ hợp, viên đặc biệt,
## dây chuyền, rơi/sinh mới, cascade và xáo bàn.
## Không phụ thuộc giao diện: play_move() trả về danh sách "step" để view diễn hoạt.

const SIZE := GameConfig.BOARD_SIZE
const K := Gem.Kind

var grid: Array = []   # grid[y][x] -> Gem hoặc null (y = 0 là hàng trên cùng)
var rng := RandomNumberGenerator.new()


func _init(seed_value: int = -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	_clear_grid()


func _clear_grid() -> void:
	grid = []
	for y in SIZE:
		var row: Array = []
		row.resize(SIZE)
		grid.append(row)


func clone() -> BoardLogic:
	## Bản sao để AI mô phỏng. RNG riêng: AI không biết trước viên sẽ sinh.
	var b := BoardLogic.new()
	for y in SIZE:
		for x in SIZE:
			var g: Gem = grid[y][x]
			b.grid[y][x] = g.clone() if g != null else null
	return b


# ---------------------------------------------------------------- truy cập

func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < SIZE and p.y < SIZE


func get_gem(p: Vector2i) -> Gem:
	return grid[p.y][p.x]


func set_gem(p: Vector2i, g: Gem) -> void:
	grid[p.y][p.x] = g


func _color_at(x: int, y: int) -> int:
	var g: Gem = grid[y][x]
	if g == null or g.kind == K.RAINBOW:
		return -1
	return g.color


func _swap(a: Vector2i, b: Vector2i) -> void:
	var t: Gem = get_gem(a)
	set_gem(a, get_gem(b))
	set_gem(b, t)


func random_color() -> int:
	return rng.randi_range(0, GameConfig.COLOR_COUNT - 1)   # 20% mỗi màu


static func is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1


# ---------------------------------------------------------------- tạo bàn

func generate() -> void:
	## Đặt từng viên với trọng số đều, loại màu sẽ tạo chuỗi 3; bảo đảm có nước đi.
	for _attempt in 200:
		_clear_grid()
		for y in SIZE:
			for x in SIZE:
				var options: Array = range(GameConfig.COLOR_COUNT)
				if x >= 2 and _color_at(x - 1, y) == _color_at(x - 2, y):
					options.erase(_color_at(x - 1, y))
				if y >= 2 and _color_at(x, y - 1) == _color_at(x, y - 2):
					options.erase(_color_at(x, y - 1))
				grid[y][x] = Gem.new(options[rng.randi_range(0, options.size() - 1)])
		if has_valid_move():
			return


# ---------------------------------------------------------------- nhận diện tổ hợp

func find_groups() -> Array:
	## Trả về các nhóm tổ hợp. Mỗi nhóm: {color, cells, kind (viên đặc biệt sẽ tạo),
	## intersection (giao điểm L/T hoặc null), longest (ô của chuỗi dài nhất)}
	var runs: Array = []
	for y in SIZE:
		var x := 0
		while x < SIZE:
			var c := _color_at(x, y)
			var e := x
			if c >= 0:
				while e + 1 < SIZE and _color_at(e + 1, y) == c:
					e += 1
				if e - x + 1 >= 3:
					var cells: Array = []
					for i in range(x, e + 1):
						cells.append(Vector2i(i, y))
					runs.append({"cells": cells, "color": c, "horiz": true})
			x = e + 1
	for x in SIZE:
		var y := 0
		while y < SIZE:
			var c := _color_at(x, y)
			var e := y
			if c >= 0:
				while e + 1 < SIZE and _color_at(x, e + 1) == c:
					e += 1
				if e - y + 1 >= 3:
					var cells: Array = []
					for i in range(y, e + 1):
						cells.append(Vector2i(x, i))
					runs.append({"cells": cells, "color": c, "horiz": false})
			y = e + 1

	# Gộp các chuỗi có chung ô (union-find)
	var parent: Array = range(runs.size())
	var owner_of := {}
	for i in runs.size():
		for cell in runs[i].cells:
			if owner_of.has(cell):
				parent[_find(parent, owner_of[cell])] = _find(parent, i)
			else:
				owner_of[cell] = i
	var by_root := {}
	for i in runs.size():
		var r := _find(parent, i)
		if not by_root.has(r):
			by_root[r] = []
		by_root[r].append(runs[i])
	var groups: Array = []
	for r in by_root:
		groups.append(_make_group(by_root[r]))
	return groups


func _find(parent: Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


func _make_group(runs: Array) -> Dictionary:
	var cells := {}
	var h_cells := {}
	var max_h := 0
	var max_v := 0
	var longest: Dictionary = runs[0]
	for r in runs:
		var n: int = r.cells.size()
		for c in r.cells:
			cells[c] = true
			if r.horiz:
				h_cells[c] = true
		if r.horiz:
			max_h = maxi(max_h, n)
		else:
			max_v = maxi(max_v, n)
		if n > longest.cells.size():
			longest = r
	var cross := max_h >= 3 and max_v >= 3
	var longest_n := maxi(max_h, max_v)
	var kind: int = K.NORMAL
	if longest_n >= 5:
		kind = K.RAINBOW        # có chuỗi 5 (kể cả kèm nhánh) -> viên cầu vồng xóa màu
	elif cross:
		kind = K.BOMB           # L / T -> nổ 3x3
	elif longest_n == 4:
		# Xếp ngang tạo sọc dọc (phá cột); xếp dọc tạo sọc ngang (phá hàng)
		kind = K.STRIPE_V if max_h == 4 else K.STRIPE_H
	var inter: Variant = null
	if cross:
		for r in runs:
			if r.horiz:
				continue
			for c in r.cells:
				if h_cells.has(c) and (inter == null or longest.cells.has(c)):
					inter = c
	return {
		"color": runs[0].color,
		"cells": cells.keys(),
		"kind": kind,
		"intersection": inter,
		"longest": longest.cells,
	}


func _spawn_pos(group: Dictionary, prefer: Array) -> Vector2i:
	for p in prefer:
		if group.cells.has(p):
			return p
	if group.intersection != null:
		return group.intersection
	var l: Array = group.longest
	return l[l.size() >> 1]


# ---------------------------------------------------------------- xóa + dây chuyền

func resolve(groups: Array, prefer: Array) -> Dictionary:
	var to_clear: Array = []
	var created: Array = []
	for g in groups:
		to_clear.append_array(g.cells)
		if g.kind != K.NORMAL:
			var color: int = -1 if g.kind == K.RAINBOW else g.color
			created.append({"pos": _spawn_pos(g, prefer), "gem": Gem.new(color, g.kind)})
	return _clear_with_chain(to_clear, created, {})


func _clear_with_chain(initial: Array, created: Array, spent: Dictionary) -> Dictionary:
	## Xóa các ô; viên đặc biệt bị trúng (trừ ô trong `spent`) kích hoạt dây chuyền.
	var cleared := {}
	var order: Array = []
	var activations: Array = []
	var queue: Array = initial.duplicate()
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		if cleared.has(p) or not in_bounds(p):
			continue
		var g: Gem = get_gem(p)
		if g == null:
			continue
		cleared[p] = g
		order.append({"pos": p, "gem": g})
		if g.is_special() and not spent.has(p):
			var area := _area_of(g, p, cleared)
			activations.append({"pos": p, "kind": g.kind, "color": g.color, "cells": area})
			queue.append_array(area)
	for p in cleared:
		set_gem(p, null)
	for c in created:
		set_gem(c.pos, c.gem)
	return {"cleared": order, "created": created, "activations": activations, "transformed": []}


func _area_of(g: Gem, p: Vector2i, cleared: Dictionary) -> Array:
	if g.kind == K.STRIPE_H:
		return _row(p.y)
	if g.kind == K.STRIPE_V:
		return _col(p.x)
	if g.kind == K.BOMB:
		return _square(p, 1)
	if g.kind == K.RAINBOW:
		return _cells_of_color(_most_common_color(cleared))
	return []


func _row(y: int) -> Array:
	var out: Array = []
	for x in SIZE:
		out.append(Vector2i(x, y))
	return out


func _col(x: int) -> Array:
	var out: Array = []
	for y in SIZE:
		out.append(Vector2i(x, y))
	return out


func _square(c: Vector2i, r: int) -> Array:
	var out: Array = []
	for y in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var p := Vector2i(x, y)
			if in_bounds(p):
				out.append(p)
	return out


func _all_cells() -> Array:
	return _square(Vector2i(3, 3), SIZE)


func _cells_of_color(color: int) -> Array:
	var out: Array = []
	for y in SIZE:
		for x in SIZE:
			if _color_at(x, y) == color and color >= 0:
				out.append(Vector2i(x, y))
	return out


func _most_common_color(exclude: Dictionary = {}) -> int:
	var counts: Array = []
	counts.resize(GameConfig.COLOR_COUNT)
	counts.fill(0)
	for y in SIZE:
		for x in SIZE:
			var c := _color_at(x, y)
			if c >= 0 and not exclude.has(Vector2i(x, y)):
				counts[c] += 1
	var best := 0
	for i in counts.size():
		if counts[i] > counts[best]:
			best = i
	return best


func _special_combo(center: Vector2i, other: Vector2i) -> Dictionary:
	## Hai viên đặc biệt đổi trực tiếp (mục 8). `center` là ô viên được kéo đến.
	var g1: Gem = get_gem(center)
	var g2: Gem = get_gem(other)
	var k1 := g1.kind
	var k2 := g2.kind
	var spent := {center: true, other: true}
	var cells: Array = [center, other]
	var transformed: Array = []
	if k1 == K.RAINBOW and k2 == K.RAINBOW:
		cells = _all_cells()                                  # xóa toàn bàn
	elif k1 == K.RAINBOW or k2 == K.RAINBOW:
		var sp: Gem = g2 if k1 == K.RAINBOW else g1
		var sp_pos := other if k1 == K.RAINBOW else center
		var rb_pos := center if k1 == K.RAINBOW else other
		spent = {rb_pos: true}
		for p in _cells_of_color(sp.color):
			if p == sp_pos:
				continue
			var g: Gem = get_gem(p)
			if g.kind == K.NORMAL:
				if sp.is_stripe():
					g.kind = K.STRIPE_H if rng.randi() % 2 == 0 else K.STRIPE_V
				else:
					g.kind = sp.kind
				transformed.append({"pos": p, "gem": g})
			cells.append(p)
	else:
		var stripe := g1.is_stripe() or g2.is_stripe()
		if g1.is_stripe() and g2.is_stripe():
			cells += _row(center.y) + _col(center.x)          # 1 hàng + 1 cột
		elif stripe:
			for d in [-1, 0, 1]:                              # 3 hàng + 3 cột
				if center.y + d >= 0 and center.y + d < SIZE:
					cells += _row(center.y + d)
				if center.x + d >= 0 and center.x + d < SIZE:
					cells += _col(center.x + d)
		else:
			cells += _square(center, 2)                       # nổ + nổ = 5x5
	var res := _clear_with_chain(cells, [], spent)
	res["transformed"] = transformed
	res["combo_kinds"] = [k1, k2]
	res["center"] = center
	return res


# ---------------------------------------------------------------- nước đi

func play_move(a: Vector2i, b: Vector2i, first_wave_only := false) -> Dictionary:
	## Thực hiện một nước đổi a -> b. Không hợp lệ thì bàn giữ nguyên.
	## Kết quả: {valid, steps:[swap, clear, fall, clear, ...], combo}
	if not (in_bounds(a) and in_bounds(b)) or not is_adjacent(a, b):
		return {"valid": false}
	var ga: Gem = get_gem(a)
	var gb: Gem = get_gem(b)
	if ga == null or gb == null:
		return {"valid": false}
	var steps: Array = []
	var first: Dictionary
	var swap_step := {"type": "swap", "a": a, "b": b, "ga": ga, "gb": gb}
	if ga.is_special() and gb.is_special():
		_swap(a, b)
		steps.append(swap_step)
		first = _special_combo(b, a)
	elif ga.kind == K.RAINBOW or gb.kind == K.RAINBOW:
		_swap(a, b)
		steps.append(swap_step)
		var rb_pos := b if ga.kind == K.RAINBOW else a
		var other_pos := a if rb_pos == b else b
		var cells := _cells_of_color(get_gem(other_pos).color)
		cells.append(rb_pos)
		first = _clear_with_chain(cells, [], {rb_pos: true})
	else:
		_swap(a, b)
		var groups := find_groups()
		if groups.is_empty():
			_swap(a, b)
			return {"valid": false}
		steps.append(swap_step)
		first = resolve(groups, [b, a])
	first["type"] = "clear"
	first["combo"] = 1
	steps.append(first)
	var combo := 1
	if not first_wave_only:
		while true:
			steps.append(apply_gravity())
			var groups := find_groups()
			if groups.is_empty():
				break
			combo += 1          # mỗi tổ hợp mới sau khi rơi +1 cascade
			var res := resolve(groups, [])
			res["type"] = "clear"
			res["combo"] = combo
			steps.append(res)
	return {"valid": true, "steps": steps, "combo": combo}


func apply_gravity(refill := true) -> Dictionary:
	var moves: Array = []
	var spawns: Array = []
	for x in SIZE:
		var write := SIZE - 1
		for y in range(SIZE - 1, -1, -1):
			var g: Gem = grid[y][x]
			if g != null:
				if y != write:
					grid[write][x] = g
					grid[y][x] = null
					moves.append({"gem": g, "from": Vector2i(x, y), "to": Vector2i(x, write)})
				write -= 1
		if refill:
			var missing := write + 1
			for y in range(write, -1, -1):
				var ng := Gem.new(random_color())
				grid[y][x] = ng
				spawns.append({"gem": ng, "from": Vector2i(x, y - missing), "to": Vector2i(x, y)})
	return {"type": "fall", "moves": moves, "spawns": spawns}


func is_valid_move(a: Vector2i, b: Vector2i) -> bool:
	if not (in_bounds(a) and in_bounds(b)) or not is_adjacent(a, b):
		return false
	var ga: Gem = get_gem(a)
	var gb: Gem = get_gem(b)
	if ga == null or gb == null:
		return false
	if ga.is_special() and gb.is_special():
		return true
	if ga.kind == K.RAINBOW or gb.kind == K.RAINBOW:
		return true
	_swap(a, b)
	var ok := _has_match_at(a) or _has_match_at(b)
	_swap(a, b)
	return ok


func _has_match_at(p: Vector2i) -> bool:
	var c := _color_at(p.x, p.y)
	if c < 0:
		return false
	var h := 1
	var x := p.x - 1
	while x >= 0 and _color_at(x, p.y) == c:
		h += 1
		x -= 1
	x = p.x + 1
	while x < SIZE and _color_at(x, p.y) == c:
		h += 1
		x += 1
	if h >= 3:
		return true
	var v := 1
	var y := p.y - 1
	while y >= 0 and _color_at(p.x, y) == c:
		v += 1
		y -= 1
	y = p.y + 1
	while y < SIZE and _color_at(p.x, y) == c:
		v += 1
		y += 1
	return v >= 3


func list_moves() -> Array:
	var out: Array = []
	for y in SIZE:
		for x in SIZE:
			var a := Vector2i(x, y)
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var b: Vector2i = a + d
				if in_bounds(b) and is_valid_move(a, b):
					out.append([a, b])
	return out


func has_valid_move() -> bool:
	for y in SIZE:
		for x in SIZE:
			var a := Vector2i(x, y)
			if is_valid_move(a, a + Vector2i(1, 0)) or is_valid_move(a, a + Vector2i(0, 1)):
				return true
	return false


# ---------------------------------------------------------------- xáo bàn

func shuffle_keep() -> Dictionary:
	## Giữ nguyên 64 viên (màu + loại), chỉ đổi vị trí. Không chuỗi tự ăn, có nước đi.
	var gems: Array = []
	for y in SIZE:
		for x in SIZE:
			gems.append(grid[y][x])
	var ok := false
	for _attempt in 300:
		_rng_shuffle(gems)
		_fill_from(gems)
		if find_groups().is_empty() and has_valid_move():
			ok = true
			break
	if not ok:
		for _attempt in 300:
			if _controlled_fill(gems) and has_valid_move():
				ok = true
				break
	var positions := {}
	for y in SIZE:
		for x in SIZE:
			positions[grid[y][x].id] = Vector2i(x, y)
	return {"type": "shuffle", "positions": positions, "ok": ok}


func _rng_shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


func _fill_from(gems: Array) -> void:
	for i in gems.size():
		grid[i / SIZE][i % SIZE] = gems[i]


func _controlled_fill(gems: Array) -> bool:
	## Đặt lần lượt, mỗi ô chọn viên không tạo chuỗi với 2 ô trái / 2 ô trên.
	var pool := gems.duplicate()
	_rng_shuffle(pool)
	_clear_grid()
	for y in SIZE:
		for x in SIZE:
			var placed := false
			for i in pool.size():
				var g: Gem = pool[i]
				var c := -1 if g.kind == K.RAINBOW else g.color
				if c >= 0:
					if x >= 2 and _color_at(x - 1, y) == c and _color_at(x - 2, y) == c:
						continue
					if y >= 2 and _color_at(x, y - 1) == c and _color_at(x, y - 2) == c:
						continue
				grid[y][x] = g
				pool.remove_at(i)
				placed = true
				break
			if not placed:
				_fill_from(gems)
				return false
	return true


# ---------------------------------------------------------------- skill tác động bàn

func _random_normal_cells(count: int, skip_color := -1) -> Array:
	var cells: Array = []
	for y in SIZE:
		for x in SIZE:
			var g: Gem = grid[y][x]
			if g != null and g.kind == K.NORMAL and g.color != skip_color:
				cells.append(Vector2i(x, y))
	_rng_shuffle(cells)
	return cells.slice(0, mini(count, cells.size()))


func convert_random(count: int, color: int) -> Dictionary:
	## Đổi `count` viên thường (khác màu `color`) sang màu `color`.
	var changes: Array = []
	for p in _random_normal_cells(count, color):
		var g: Gem = get_gem(p)
		g.color = color
		changes.append({"pos": p, "gem": g})
	return {"type": "transform", "changes": changes}


func create_special_random(count: int, kind: int) -> Dictionary:
	## Biến `count` viên thường thành viên đặc biệt `kind`.
	var changes: Array = []
	for p in _random_normal_cells(count):
		var g: Gem = get_gem(p)
		g.kind = kind
		if kind == K.RAINBOW:
			g.color = -1
		elif kind == K.STRIPE_H and rng.randi() % 2 == 0:
			g.kind = K.STRIPE_V
		changes.append({"pos": p, "gem": g})
	return {"type": "transform", "changes": changes}


func resolve_cascade() -> Dictionary:
	## Xử lý các tổ hợp tự có trên bàn (sau khi skill đổi viên) cho tới khi bàn ổn định.
	var steps: Array = []
	var combo := 0
	while true:
		var groups := find_groups()
		if groups.is_empty():
			break
		combo += 1
		var res := resolve(groups, [])
		res["type"] = "clear"
		res["combo"] = combo
		steps.append(res)
		steps.append(apply_gravity())
	return {"steps": steps, "combo": combo}
