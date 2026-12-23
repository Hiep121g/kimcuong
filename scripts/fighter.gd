class_name Fighter
extends RefCounted
## Trạng thái một bên trong trận: chỉ số, HP, khiên, Mana, Nộ, cooldown, phong ấn.
## Tạo từ CharacterData bằng Fighter.from_data().

signal changed

var data: CharacterData
var display_name: String
var is_player: bool
var max_hp: int
var hp: int
var atk: int
var def: int
var max_mana: int
var main_color := -1
var mana := 0
var rage := 0.0          # 0..100 (%)
var shield := 0
var shield_keep := false # khiên không bị xóa ở lần bắt đầu hành động kế tiếp
var cooldowns := [0, 0]  # 2 ô kỹ năng chủ động
var sealed_color := -1   # màu bị phong ấn trong hành động kế tiếp
var seal_turns := 0


func _init(p_name: String, p_is_player: bool, p_hp: int, p_atk: int, p_def: int, p_mana: int) -> void:
	display_name = p_name
	is_player = p_is_player
	max_hp = p_hp
	hp = p_hp
	atk = p_atk
	def = p_def
	max_mana = p_mana


static func from_data(d: CharacterData, p_is_player: bool, stat_mult := 1.0) -> Fighter:
	var f := Fighter.new(d.display_name, p_is_player, roundi(d.max_hp * stat_mult),
		roundi(d.atk * stat_mult), roundi(d.def * stat_mult), d.max_mana)
	f.data = d
	f.main_color = d.main_color
	return f


# ---------------------------------------------------------------- skill

func active(i: int) -> SkillData:
	if data == null:
		return null
	return data.active1 if i == 0 else data.active2


func ultimate() -> SkillData:
	return data.ultimate if data else null


func passive_amount(t: SkillEffect.Type) -> float:
	if data == null or data.passive == null:
		return 0.0
	return data.passive.total(t)


func can_use_active(i: int) -> bool:
	var s := active(i)
	return s != null and mana >= s.mana_cost and cooldowns[i] == 0


func can_use_ult() -> bool:
	return ultimate() != null and rage >= 100.0


func spend_active(i: int) -> void:
	var s := active(i)
	mana -= s.mana_cost
	cooldowns[i] = s.cooldown
	changed.emit()


func spend_ult() -> void:
	rage = 0.0
	changed.emit()


# ---------------------------------------------------------------- lượt

func start_action() -> Dictionary:
	## Khi lượt quay lại chủ sở hữu: xóa khiên còn dư (trừ khi được giữ), giảm cooldown,
	## áp dụng nội tại đầu lượt. Trả về các thay đổi để hiện chữ bay.
	var info := {"shield_mana": 0, "turn_mana": 0}
	if shield_keep:
		shield_keep = false
	else:
		var conv := passive_amount(SkillEffect.Type.SHIELD_TO_MANA)
		if conv > 0.0 and shield > 0:
			info.shield_mana = _gain_mana(roundi(shield * conv))
		shield = 0
	var per_turn := roundi(passive_amount(SkillEffect.Type.MANA_PER_TURN))
	if per_turn > 0:
		info.turn_mana = _gain_mana(per_turn)
	for i in cooldowns.size():
		if cooldowns[i] > 0:
			cooldowns[i] -= 1
	changed.emit()
	return info


func end_action() -> void:
	if seal_turns > 0:
		seal_turns -= 1
		if seal_turns == 0:
			sealed_color = -1
		changed.emit()


func seal(color: int) -> void:
	sealed_color = color
	seal_turns = 1
	changed.emit()


# ---------------------------------------------------------------- tài nguyên

func is_dead() -> bool:
	return hp <= 0


func take_damage(amount: int, ignore_shield := false) -> Dictionary:
	var absorbed := 0 if ignore_shield else mini(shield, amount)
	shield -= absorbed
	var rest := amount - absorbed
	hp = maxi(0, hp - rest)
	changed.emit()
	return {"absorbed": absorbed, "hp_loss": rest}


func heal(amount: int) -> int:
	var before := hp
	hp = mini(max_hp, hp + amount)
	changed.emit()
	return hp - before


func _gain_mana(amount: int) -> int:
	var before := mana
	mana = mini(max_mana, mana + amount)
	return mana - before


func add_mana(amount: int) -> int:
	var g := _gain_mana(amount)
	changed.emit()
	return g


func add_rage(amount: float) -> void:
	rage = clampf(rage + amount, 0.0, 100.0)
	changed.emit()


func add_shield(amount: int) -> void:
	shield += amount
	changed.emit()
