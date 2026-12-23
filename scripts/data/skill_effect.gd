class_name SkillEffect
extends Resource
## Một hiệu ứng của skill. Một skill gồm nhiều hiệu ứng chạy lần lượt.

enum Type {
	DAMAGE,          ## Sát thương = ATK x amount x hệ số lượt
	HEAL,            ## Hồi amount x Max HP (0.15 = 15%)
	SHIELD,          ## Khiên = DEF x amount
	MANA,            ## +amount Mana
	RAGE,            ## +amount % Nộ
	CONVERT_GEMS,    ## Đổi `count` viên thường ngẫu nhiên sang màu `color` (tác động bàn)
	CREATE_SPECIAL,  ## Biến `count` viên thường ngẫu nhiên thành viên đặc biệt `gem_kind` (tác động bàn)
	SEAL_COLOR,      ## Phong ấn màu `color` của đối thủ trong lượt kế của họ (-1 = màu chủ của đối thủ)
	DRAIN_RAGE,      ## Đối thủ mất amount % Nộ
	# --- chỉ dùng cho nội tại ---
	LIFESTEAL,       ## Hồi amount x sát thương viên đỏ gây ra
	SHIELD_TO_MANA,  ## Khiên dư khi bị xóa đầu lượt -> amount x khiên thành Mana
	MANA_PER_TURN,   ## Đầu mỗi lượt của mình +amount Mana
}

@export var type: Type = Type.DAMAGE
@export var amount := 0.0
@export var count := 0
@export_range(-1, 4) var color := -1
@export var gem_kind := 0
@export var ignore_shield := false     ## DAMAGE: bỏ qua khiên
@export var keep_next_turn := false    ## SHIELD: khiên không bị xóa ở lượt kế của mình


static func make(p_type: Type, p_amount := 0.0) -> SkillEffect:
	var e := SkillEffect.new()
	e.type = p_type
	e.amount = p_amount
	return e
