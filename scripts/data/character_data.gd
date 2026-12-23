class_name CharacterData
extends Resource
## Một nhân vật: chỉ số, màu chủ và 4 ô skill (nội tại, 2 chủ động, Ultimate).

@export var id := ""
@export var display_name := ""
@export var title := ""
@export_enum("Đỏ", "Vàng", "Xanh lá", "Xanh dương", "Tím") var main_color := 0
@export var max_hp := 1500
@export var atk := 55
@export var def := 50
@export var max_mana := 100
@export var accent := Color(0.4, 0.4, 0.8)
@export var passive: SkillData
@export var active1: SkillData
@export var active2: SkillData
@export var ultimate: SkillData
