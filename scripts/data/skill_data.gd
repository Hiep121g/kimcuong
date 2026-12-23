class_name SkillData
extends Resource
## Định nghĩa một skill. Tạo/sửa trong Inspector của Godot (file .tres trong data/skills).

enum Slot { PASSIVE, ACTIVE, ULTIMATE }

@export var id := ""
@export var display_name := ""
@export_multiline var description := ""
@export var slot: Slot = Slot.ACTIVE
@export var mana_cost := 0
@export var cooldown := 0            ## Số lần hành động phải chờ (tính cả lần dùng)
@export var effects: Array[SkillEffect] = []


func touches_board() -> bool:
	for e in effects:
		if e.type == SkillEffect.Type.CONVERT_GEMS or e.type == SkillEffect.Type.CREATE_SPECIAL:
			return true
	return false


func total(effect_type: SkillEffect.Type) -> float:
	var s := 0.0
	for e in effects:
		if e.type == effect_type:
			s += e.amount
	return s
