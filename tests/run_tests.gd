extends SceneTree
## Kiểm thử logic bàn (không cần giao diện).
## Chạy: godot --headless --path . -s tests/run_tests.gd

const K := Gem.Kind
const R := 0
const Y := 1
const G := 2
const B := 3
const P := 4

var _fails := 0
var _count := 0


func _init() -> void:
	_test_generate()
	_test_line4_horizontal()
	_test_line4_stripe()
	_test_line5_rainbow()
	_test_lt_bomb()
	_test_line5_plus_branch()
	_test_square_not_special()
	_test_invalid_swap_restores()
	_test_stripe_activation()
	_test_rainbow_swap()
	_test_special_combo_stripes()
	_test_gravity_fills()
	_test_shuffle_keeps_gems()
	_test_damage_multiplier()
	_test_fighter_shield()
	_test_ai_picks_move()
	_test_characters()
	_test_fighter_skills()
	_test_board_skills()
	_test_random_playthrough()
	print("\n%d/%d kiểm thử đạt" % [_count - _fails, _count])
	quit(1 if _fails > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_count += 1
	if cond:
		print("  ok   ", msg)
	else:
		_fails += 1
		push_error("FAIL " + msg)
		print("  FAIL ", msg)


# Bàn nền dạng bàn cờ 4 màu không có tổ hợp, rồi đặt các ô cần thử.
func board_from(rows: Array) -> BoardLogic:
	var b := BoardLogic.new(1)
	for y in 8:
		var row: String = rows[y]
		for x in 8:
			var ch := row[x]
			var g: Gem
			match ch:
				"r": g = Gem.new(R)
				"y": g = Gem.new(Y)
				"g": g = Gem.new(G)
				"b": g = Gem.new(B)
				"p": g = Gem.new(P)
				"*": g = Gem.new(-1, K.RAINBOW)
				"H": g = Gem.new(R, K.STRIPE_H)
				"V": g = Gem.new(R, K.STRIPE_V)
				"O": g = Gem.new(R, K.BOMB)
			b.grid[y][x] = g
	return b


const BASE := [
	"ygbpygbp",
	"gbpygbpy",
	"bpygbpyg",
	"pygbpygb",
	"ygbpygbp",
	"gbpygbpy",
	"bpygbpyg",
	"pygbpygb",
]


func with_cells(cells: Dictionary) -> BoardLogic:
	var rows: Array = BASE.duplicate()
	for p in cells:
		var s: String = rows[p.y]
		rows[p.y] = s.substr(0, p.x) + cells[p] + s.substr(p.x + 1)
	return board_from(rows)


func _test_generate() -> void:
	for i in 20:
		var b := BoardLogic.new(i)
		b.generate()
		check(b.find_groups().is_empty() and b.has_valid_move(), "tạo bàn #%d: không tự ăn, có nước đi" % i)


func _test_line4_horizontal() -> void:
	var b := with_cells({Vector2i(0, 7): "r", Vector2i(1, 7): "r", Vector2i(3, 7): "r", Vector2i(2, 6): "r"})
	# r r _ r ở hàng 7; đổi (2,6)<->(2,7) đưa đỏ xuống
	var r := b.play_move(Vector2i(2, 6), Vector2i(2, 7), true)
	check(r.valid, "chuỗi 4: nước đi hợp lệ")
	var clear: Dictionary = r.steps[1]
	check(clear.cleared.size() == 4 and clear.created.size() == 1, "chuỗi 4 ngang xóa 4 viên, tạo 1 viên")
	check(clear.created[0].gem.kind == K.STRIPE_V, "chuỗi 4 ngang tạo sọc dọc")
	check(clear.created[0].pos == Vector2i(2, 7), "viên đặc biệt ở vị trí viên vừa di chuyển đến")


func _test_line4_stripe() -> void:
	var b := with_cells({Vector2i(7, 0): "r", Vector2i(7, 1): "r", Vector2i(6, 2): "r", Vector2i(7, 3): "r"})
	var r := b.play_move(Vector2i(6, 2), Vector2i(7, 2), true)
	check(r.valid and r.steps[1].created[0].gem.kind == K.STRIPE_H, "chuỗi 4 dọc tạo sọc ngang")


func _test_line5_rainbow() -> void:
	var b := with_cells({Vector2i(0, 7): "r", Vector2i(1, 7): "r", Vector2i(2, 6): "r", Vector2i(3, 7): "r", Vector2i(4, 7): "r"})
	var r := b.play_move(Vector2i(2, 6), Vector2i(2, 7), true)
	check(r.valid and r.steps[1].created[0].gem.kind == K.RAINBOW, "chuỗi 5 tạo viên xóa màu")


func _test_lt_bomb() -> void:
	# L: (0,7)(1,7)(2,7) + (2,5)(2,6). Đặt (2,7) bằng cách đổi từ (3,7)
	var b := with_cells({Vector2i(0, 7): "r", Vector2i(1, 7): "r", Vector2i(3, 7): "r", Vector2i(2, 5): "r", Vector2i(2, 6): "r", Vector2i(2, 7): "y"})
	var r := b.play_move(Vector2i(3, 7), Vector2i(2, 7), true)
	check(r.valid, "chữ L hợp lệ")
	var c: Dictionary = r.steps[1]
	check(c.created.size() == 1 and c.created[0].gem.kind == K.BOMB, "chữ L tạo viên nổ 3x3")
	check(c.created[0].pos == Vector2i(2, 7), "viên nổ ở giao điểm / ô vừa đến")


func _test_line5_plus_branch() -> void:
	# Hàng 5 ở hàng 7 (x0..x4) + nhánh dọc 3 tại x=2 (y5,y6,y7)
	var b := with_cells({
		Vector2i(0, 7): "r", Vector2i(1, 7): "r", Vector2i(2, 7): "r", Vector2i(3, 7): "r", Vector2i(4, 7): "r",
		Vector2i(2, 5): "r", Vector2i(2, 6): "r",
	})
	var groups := b.find_groups()
	check(groups.size() == 1 and groups[0].kind == K.RAINBOW and groups[0].cells.size() == 7, "hàng 5 + nhánh 3 = viên cầu vồng (7 ô)")
	check(groups[0].intersection == Vector2i(2, 7), "hàng 5 + nhánh: viên cầu vồng ở giao điểm")


func _test_square_not_special() -> void:
	var b := with_cells({Vector2i(0, 0): "r", Vector2i(1, 0): "r", Vector2i(0, 1): "r", Vector2i(1, 1): "r"})
	check(b.find_groups().is_empty(), "hình vuông 2x2 không phải tổ hợp")


func _test_invalid_swap_restores() -> void:
	var b := board_from(BASE)
	var before := b.get_gem(Vector2i(0, 0))
	var r := b.play_move(Vector2i(0, 0), Vector2i(1, 0))
	check(not r.valid and b.get_gem(Vector2i(0, 0)) == before, "nước không hợp lệ: hoàn tác")
	check(not b.play_move(Vector2i(0, 0), Vector2i(1, 1)).valid, "không đổi chéo")


func _test_stripe_activation() -> void:
	# Sọc ngang đỏ ở (2,7) nằm trong chuỗi 3 đỏ -> phá cả hàng 7
	var b := with_cells({Vector2i(0, 7): "r", Vector2i(1, 7): "r", Vector2i(2, 6): "H"})
	var r := b.play_move(Vector2i(2, 6), Vector2i(2, 7), true)
	check(r.valid, "sọc trong tổ hợp hợp lệ")
	var c: Dictionary = r.steps[1]
	check(c.activations.size() == 1 and c.cleared.size() == 8, "sọc ngang kích hoạt phá cả hàng (8 viên)")


func _test_rainbow_swap() -> void:
	var b := with_cells({Vector2i(3, 3): "*"})
	var color: int = b.get_gem(Vector2i(4, 3)).color
	var n := 0
	for y in 8:
		for x in 8:
			var g := b.get_gem(Vector2i(x, y))
			if g.kind == K.NORMAL and g.color == color:
				n += 1
	var r := b.play_move(Vector2i(3, 3), Vector2i(4, 3), true)
	check(r.valid and r.steps[1].cleared.size() == n + 1, "xóa màu + viên thường: xóa toàn bộ màu đó")


func _test_special_combo_stripes() -> void:
	var b := with_cells({Vector2i(3, 3): "H", Vector2i(4, 3): "V"})
	var r := b.play_move(Vector2i(3, 3), Vector2i(4, 3), true)
	check(r.valid and r.steps[1].cleared.size() == 15, "sọc + sọc: phá 1 hàng + 1 cột (15 viên)")
	b = with_cells({Vector2i(3, 3): "O", Vector2i(4, 3): "O"})
	r = b.play_move(Vector2i(3, 3), Vector2i(4, 3), true)
	check(r.valid and r.steps[1].cleared.size() == 25, "nổ + nổ: vùng 5x5")
	b = with_cells({Vector2i(3, 3): "*", Vector2i(4, 3): "*"})
	r = b.play_move(Vector2i(3, 3), Vector2i(4, 3), true)
	check(r.valid and r.steps[1].cleared.size() == 64, "xóa màu + xóa màu: xóa toàn bàn")


func _test_gravity_fills() -> void:
	var b := BoardLogic.new(7)
	b.generate()
	b.set_gem(Vector2i(0, 7), null)
	b.set_gem(Vector2i(0, 3), null)
	var top := b.get_gem(Vector2i(0, 0))
	var f := b.apply_gravity()
	var full := true
	for y in 8:
		for x in 8:
			if b.get_gem(Vector2i(x, y)) == null:
				full = false
	check(full and f.spawns.size() == 2 and b.get_gem(Vector2i(0, 2)) == top, "rơi + sinh mới lấp đầy bàn")


func _test_shuffle_keeps_gems() -> void:
	var b := BoardLogic.new(3)
	b.generate()
	b.set_gem(Vector2i(2, 2), Gem.new(B, K.BOMB))
	var ids := {}
	for y in 8:
		for x in 8:
			var g := b.get_gem(Vector2i(x, y))
			ids[g.id] = [g.color, g.kind]
	var s := b.shuffle_keep()
	var same := true
	for y in 8:
		for x in 8:
			var g := b.get_gem(Vector2i(x, y))
			if not ids.has(g.id) or ids[g.id] != [g.color, g.kind]:
				same = false
			ids.erase(g.id)
	check(same and ids.is_empty() and s.ok, "xáo bàn giữ nguyên 64 viên")
	check(b.find_groups().is_empty() and b.has_valid_move(), "sau xáo: không tự ăn, có nước đi")


func _test_damage_multiplier() -> void:
	check(is_equal_approx(GameConfig.damage_multiplier(1), 1.0) and is_equal_approx(GameConfig.damage_multiplier(10), 1.0), "lượt 1-10: x1.0")
	check(is_equal_approx(GameConfig.recovery_multiplier(30), 1.0) and is_equal_approx(GameConfig.recovery_multiplier(31), 0.9) and is_equal_approx(GameConfig.recovery_multiplier(41), 0.8), "hồi phục: lượt 30 = 100%, 31 = 90%, 41 = 80%")
	check(is_equal_approx(GameConfig.recovery_multiplier(500), GameConfig.RECOVERY_MIN), "hồi phục không thấp hơn mức tối thiểu")
	check(is_equal_approx(GameConfig.damage_multiplier(11), 1.1) and is_equal_approx(GameConfig.damage_multiplier(21), 1.2), "lượt 11: x1.1, lượt 21: x1.2")


func _test_fighter_shield() -> void:
	var f := Fighter.new("t", true, 100, 10, 10, 50)
	f.add_shield(30)
	var r := f.take_damage(50)
	check(r.absorbed == 30 and f.hp == 80 and f.shield == 0, "khiên hấp thụ trước HP")
	f.add_shield(5)
	f.start_action()
	check(f.shield == 0, "khiên dư bị xóa khi tới lượt chủ sở hữu")


func _chars() -> Array:
	var out: Array = []
	for p in ["res://data/characters/lang_phong.tres", "res://data/characters/kim_thach.tres", "res://data/characters/thuy_nguyet.tres"]:
		out.append(load(p))
	return out


func _test_ai_picks_move() -> void:
	var b := BoardLogic.new(11)
	b.generate()
	var cs := _chars()
	var me := Fighter.from_data(cs[0], false)
	var foe := Fighter.from_data(cs[1], true)
	var c := EnemyAI.choose(b, me, foe, 1.0, false)
	check(c.type == "move" and b.is_valid_move(c.a, c.b), "AI chọn nước đi hợp lệ")
	me.rage = 100
	foe.hp = 10
	check(EnemyAI.choose(b, me, foe, 1.0, false).type in ["ult", "skill", "move"], "AI có hành động khi đủ Nộ")
	me.rage = 0
	me.mana = 100
	foe.hp = 150
	var k := EnemyAI.choose(b, me, foe, 1.0, false)
	check(k.type == "skill", "AI dùng kỹ năng để kết liễu")
	me.mana = 0
	me.rage = 100
	foe.hp = 1000
	foe.shield = 0
	check(EnemyAI.choose(b, me, foe, 1.0, false).type == "ult", "AI dùng Ultimate khi Nộ đầy")
	check(EnemyAI.choose(b, me, foe, 1.0, true).type == "move", "lượt thưởng: AI chỉ đổi viên")


func _test_characters() -> void:
	var cs := _chars()
	check(cs.size() == 3, "có 3 nhân vật")
	var board_skills := 0
	for c in cs:
		var cd: CharacterData = c
		check(cd.passive != null and cd.active1 != null and cd.active2 != null and cd.ultimate != null, "%s đủ 4 ô skill" % cd.display_name)
		check(cd.passive.slot == SkillData.Slot.PASSIVE and cd.ultimate.slot == SkillData.Slot.ULTIMATE, "%s: đúng loại ô" % cd.display_name)
		for s in [cd.active1, cd.active2, cd.ultimate]:
			if s.touches_board():
				board_skills += 1
				check(cd.id == "thuy_nguyet", "chỉ Thủy Nguyệt có skill tác động bàn")
	check(board_skills >= 1, "có skill tác động bàn")


func _test_fighter_skills() -> void:
	var cs := _chars()
	var kt := Fighter.from_data(cs[1], true)
	check(kt.main_color == Y and kt.max_hp == 1800, "Kim Thạch: màu chủ vàng, HP 1800")
	kt.mana = 50
	check(kt.can_use_active(0) and not kt.can_use_active(1), "đủ Mana cho kỹ năng 1, chưa đủ kỹ năng 2")
	kt.spend_active(0)
	check(kt.mana == 0 and kt.cooldowns[0] == 4 and not kt.can_use_active(0), "dùng kỹ năng: trừ Mana, vào cooldown")
	kt.start_action()
	kt.start_action()
	kt.mana = 100
	check(not kt.can_use_active(0), "cooldown còn sau 2 lần hành động")
	kt.start_action()
	kt.start_action()
	check(kt.can_use_active(0), "hết cooldown sau 4 lần hành động")
	kt.mana = 0
	kt.add_shield(40)
	var info := kt.start_action()
	check(info.shield_mana == 12 and kt.mana == 12 and kt.shield == 0, "Hấp Thụ: 30% khiên dư thành Mana")
	kt.add_shield(30)
	kt.shield_keep = true
	kt.start_action()
	check(kt.shield == 30, "Thánh Thuẫn: khiên giữ qua lượt kế")
	kt.start_action()
	check(kt.shield == 0, "lượt sau nữa khiên bị xóa")
	var tn := Fighter.from_data(cs[2], true)
	check(tn.start_action().turn_mana == 8, "Tĩnh Tâm: +8 Mana đầu lượt")
	tn.seal(B)
	check(tn.sealed_color == B, "bị phong ấn màu xanh dương")
	tn.end_action()
	check(tn.sealed_color == -1, "phong ấn hết sau 1 hành động")
	var lp := Fighter.from_data(cs[0], true)
	check(is_equal_approx(lp.passive_amount(SkillEffect.Type.LIFESTEAL), 0.15), "Hút Huyết 15%")
	var r := lp.take_damage(100, true)
	check(r.absorbed == 0 and r.hp_loss == 100, "sát thương bỏ qua khiên")
	var ehp := Fighter.from_data(cs[0], false, 1.15)
	check(ehp.max_hp == 1725 and ehp.atk == 71, "độ khó Khó: chỉ số AI x1.15")


func _test_board_skills() -> void:
	for seed in 10:
		var b := BoardLogic.new(100 + seed)
		b.generate()
		var reds := b._cells_of_color(R).size()
		var t := b.convert_random(6, R)
		check(t.changes.size() == 6 and b._cells_of_color(R).size() == reds + 6, "Lôi Ấn #%d: đổi đúng 6 viên sang đỏ" % seed)
		b.resolve_cascade()
		var full := true
		for y in 8:
			for x in 8:
				if b.get_gem(Vector2i(x, y)) == null:
					full = false
		check(full and b.find_groups().is_empty(), "Lôi Ấn #%d: cascade xong bàn đầy và ổn định" % seed)
	var b2 := BoardLogic.new(5)
	b2.generate()
	var t2 := b2.create_special_random(1, K.RAINBOW)
	var g: Gem = t2.changes[0].gem
	check(g.kind == K.RAINBOW and g.color == -1, "Nguyệt Thực: tạo 1 viên cầu vồng")


func _test_random_playthrough() -> void:
	# Chơi ngẫu nhiên 300 nước: bàn luôn đầy, ổn định, không lỗi.
	var b := BoardLogic.new(42)
	b.generate()
	var ok := true
	var max_combo := 0
	for i in 300:
		if not b.has_valid_move():
			b.shuffle_keep()
		var moves := b.list_moves()
		var mv: Array = moves[b.rng.randi_range(0, moves.size() - 1)]
		var r := b.play_move(mv[0], mv[1])
		if not r.valid:
			ok = false
			break
		max_combo = maxi(max_combo, r.combo)
		for y in 8:
			for x in 8:
				if b.get_gem(Vector2i(x, y)) == null:
					ok = false
		if not b.find_groups().is_empty():
			ok = false
	check(ok, "300 nước ngẫu nhiên: bàn luôn đầy và ổn định (combo lớn nhất %d)" % max_combo)
