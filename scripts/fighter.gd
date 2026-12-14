class_name Fighter
extends RefCounted
## Chỉ số và tài nguyên của một bên: HP, khiên, Mana, Nộ, kỹ năng.

signal changed

var display_name: String
var is_player: bool
var max_hp: int
var hp: int
var atk: int
var def: int
var max_mana: int
var mana := 0
var rage := 0.0          # 0..100 (%)
var shield := 0

var skill_name := "Kỹ năng"
var skill_cost := 60
var skill_cooldown := 3  # số lần hành động phải chờ (tính cả lần dùng)
var skill_cd := 0
var skill_atk_mult := 3.0
var ult_name := "Tuyệt kỹ"
var ult_atk_mult := 6.0


func _init(p_name: String, p_is_player: bool, p_hp: int, p_atk: int, p_def: int, p_mana: int) -> void:
	display_name = p_name
	is_player = p_is_player
	max_hp = p_hp
	hp = p_hp
	atk = p_atk
	def = p_def
	max_mana = p_mana


func is_dead() -> bool:
	return hp <= 0


func start_action() -> void:
	## Khi lượt quay lại chủ sở hữu: xóa khiên còn dư, giảm cooldown.
	shield = 0
	if skill_cd > 0:
		skill_cd -= 1
	changed.emit()


func take_damage(amount: int) -> Dictionary:
	var absorbed := mini(shield, amount)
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


func add_mana(amount: int) -> void:
	mana = mini(max_mana, mana + amount)
	changed.emit()


func add_rage(amount: float) -> void:
	rage = minf(100.0, rage + amount)
	changed.emit()


func add_shield(amount: int) -> void:
	shield += amount
	changed.emit()


func can_use_skill() -> bool:
	return mana >= skill_cost and skill_cd == 0


func can_use_ult() -> bool:
	return rage >= 100.0


func spend_skill() -> void:
	mana -= skill_cost
	skill_cd = skill_cooldown
	changed.emit()


func spend_ult() -> void:
	rage = 0.0
	changed.emit()


func skill_damage(mult: float) -> int:
	return roundi(atk * skill_atk_mult * mult)


func ult_damage(mult: float) -> int:
	return roundi(atk * ult_atk_mult * mult)
