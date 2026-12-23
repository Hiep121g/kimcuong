extends SceneTree
## Sinh lại các file .tres của skill và nhân vật trong data/.
## Chạy: godot --headless --path . -s tools/build_characters.gd
## Sau đó có thể chỉnh trực tiếp các file .tres trong Inspector của Godot.

const T := SkillEffect.Type
const S := SkillData.Slot


func _init() -> void:
	# ---- Lăng Phong: kiếm sĩ, màu chủ Đỏ, dồn sát thương
	var lp := _char("lang_phong", "Lăng Phong", "Kiếm Sĩ", 0, 1500, 62, 45, 100, Color(0.85, 0.3, 0.3))
	lp.passive = _skill("hut_huyet", "Hút Huyết", S.PASSIVE, 0, 0,
		"Hồi HP bằng 15% sát thương viên đỏ gây ra.",
		[_e(T.LIFESTEAL, 0.15)])
	lp.active1 = _skill("tram_phong", "Trảm Phong", S.ACTIVE, 50, 3,
		"Gây sát thương bằng 3 lần ATK.",
		[_e(T.DAMAGE, 3.0)])
	var pha_giap := _e(T.DAMAGE, 2.2)
	pha_giap.ignore_shield = true
	lp.active2 = _skill("pha_giap", "Phá Giáp", S.ACTIVE, 70, 4,
		"Gây sát thương 2,2 lần ATK, bỏ qua khiên, và đốt 20% Nộ của đối thủ.",
		[pha_giap, _e(T.DRAIN_RAGE, 20.0)])
	lp.ultimate = _skill("thien_kiem", "Thiên Kiếm", S.ULTIMATE, 0, 0,
		"Gây sát thương bằng 6 lần ATK.",
		[_e(T.DAMAGE, 6.0)])
	_save_char(lp)

	# ---- Kim Thạch: thủ vệ, màu chủ Vàng, khiên và hồi phục
	var kt := _char("kim_thach", "Kim Thạch", "Thủ Vệ", 1, 1800, 54, 60, 100, Color(0.85, 0.65, 0.2))
	kt.passive = _skill("hap_thu", "Hấp Thụ", S.PASSIVE, 0, 0,
		"Khiên còn dư khi bị xóa đầu lượt chuyển 30% thành Mana.",
		[_e(T.SHIELD_TO_MANA, 0.3)])
	var thuan := _e(T.SHIELD, 2.5)
	thuan.keep_next_turn = true
	kt.active1 = _skill("thanh_thuan", "Thánh Thuẫn", S.ACTIVE, 50, 4,
		"Tạo khiên bằng 2,5 lần DEF. Khiên này không bị xóa ở lượt kế của bạn.",
		[thuan])
	kt.active2 = _skill("sinh_luc", "Sinh Lực Đá", S.ACTIVE, 60, 4,
		"Hồi 10% Max HP và gây sát thương 1,8 lần ATK.",
		[_e(T.HEAL, 0.10), _e(T.DAMAGE, 1.8)])
	kt.ultimate = _skill("thanh_tri", "Thành Trì", S.ULTIMATE, 0, 0,
		"Gây sát thương 4 lần ATK và tạo khiên 4 lần DEF.",
		[_e(T.DAMAGE, 4.0), _e(T.SHIELD, 4.0)])
	_save_char(kt)

	# ---- Thủy Nguyệt: pháp sư, màu chủ Xanh dương, tác động bàn
	var tn := _char("thuy_nguyet", "Thủy Nguyệt", "Pháp Sư", 3, 1350, 56, 40, 120, Color(0.3, 0.5, 0.9))
	tn.passive = _skill("tinh_tam", "Tĩnh Tâm", S.PASSIVE, 0, 0,
		"Đầu mỗi lượt của bạn nhận thêm 8 Mana.",
		[_e(T.MANA_PER_TURN, 8.0)])
	var loi := _e(T.CONVERT_GEMS)
	loi.count = 6
	loi.color = 0
	tn.active1 = _skill("loi_an", "Lôi Ấn", S.ACTIVE, 40, 3,
		"Đổi 6 viên ngẫu nhiên trên bàn thành màu đỏ. Tổ hợp tạo ra tính cho bạn.",
		[loi])
	var seal := _e(T.SEAL_COLOR)
	seal.color = -1
	tn.active2 = _skill("phong_an", "Phong Ấn", S.ACTIVE, 60, 4,
		"Phong ấn màu chủ của đối thủ trong lượt kế của họ (ăn màu đó không có hiệu quả) và đốt 20% Nộ.",
		[seal, _e(T.DRAIN_RAGE, 20.0)])
	var rb := _e(T.CREATE_SPECIAL)
	rb.count = 1
	rb.gem_kind = Gem.Kind.RAINBOW
	tn.ultimate = _skill("nguyet_thuc", "Nguyệt Thực", S.ULTIMATE, 0, 0,
		"Gây sát thương 4 lần ATK và biến 1 viên trên bàn thành viên cầu vồng.",
		[_e(T.DAMAGE, 4.0), rb])
	_save_char(tn)
	print("Đã sinh data/characters và data/skills")
	quit()


func _e(t: SkillEffect.Type, amount := 0.0) -> SkillEffect:
	return SkillEffect.make(t, amount)


func _skill(id: String, name: String, slot: int, cost: int, cd: int, desc: String, effects: Array) -> SkillData:
	var s := SkillData.new()
	s.id = id
	s.display_name = name
	s.slot = slot
	s.mana_cost = cost
	s.cooldown = cd
	s.description = desc
	var typed: Array[SkillEffect] = []
	typed.assign(effects)
	s.effects = typed
	var path := "res://data/skills/%s.tres" % id
	var err := ResourceSaver.save(s, path)
	assert(err == OK)
	return load(path)


func _char(id: String, name: String, title: String, color: int, hp: int, atk: int, def: int, mana: int, accent: Color) -> CharacterData:
	var c := CharacterData.new()
	c.id = id
	c.display_name = name
	c.title = title
	c.main_color = color
	c.max_hp = hp
	c.atk = atk
	c.def = def
	c.max_mana = mana
	c.accent = accent
	return c


func _save_char(c: CharacterData) -> void:
	var err := ResourceSaver.save(c, "res://data/characters/%s.tres" % c.id)
	assert(err == OK)
