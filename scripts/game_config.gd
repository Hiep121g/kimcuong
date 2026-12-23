class_name GameConfig
extends RefCounted
## Hằng số gameplay và bố cục. Các thông số cân bằng (mục 16 tài liệu) tập trung ở đây.

# --- Bàn ---
const BOARD_SIZE := 8
const CELL := 120                     # px mỗi ô, bàn 960x960
const COLOR_COUNT := 5

enum GemColor { RED, YELLOW, GREEN, BLUE, PURPLE }
const COLOR_NAMES := ["red", "yellow", "green", "blue", "purple"]
const COLOR_TINTS := [
	Color(1.0, 0.3, 0.3), Color(1.0, 0.8, 0.25), Color(0.3, 0.95, 0.5),
	Color(0.35, 0.65, 1.0), Color(0.75, 0.4, 1.0),
]

# --- Hiệu quả màu ---
const RED_ATK_RATIO := 0.4            # sát thương mỗi viên đỏ = ATK x 0.4
const SHIELD_DEF_RATIO := 0.2         # khiên mỗi viên vàng = DEF x 20%
const MANA_PER_GEM := 5               # xanh dương
const HEAL_PCT_PER_GEM := 0.02        # xanh lá: 2% Max HP
const RAGE_PER_GEM := 2.0             # tím: 2% Nộ
const MAIN_COLOR_BONUS := 0.2         # màu chủ của nhân vật: +20% hiệu quả
const COLOR_LABELS := ["Đỏ", "Vàng", "Xanh lá", "Xanh dương", "Tím"]

# --- Lượt ---
const COMBO_BONUS_AT := 6             # Combo 6 -> thêm 1 lần di chuyển
const DMG_STEP_TURNS := 10            # mỗi 10 lượt
const DMG_STEP_PCT := 0.1             # +10% sát thương

# --- Chống kéo dài trận: giảm hồi HP và khiên ---
const RECOVERY_DECAY_AFTER := 30      # sau lượt 30
const RECOVERY_DECAY_STEP_TURNS := 10 # mỗi 10 lượt
const RECOVERY_DECAY_PCT := 0.1       # -10% hồi HP / khiên
const RECOVERY_MIN := 0.2             # không thấp hơn 20%

# --- Bố cục 1080x1920 (mục 2.1) ---
const LAYOUT_STATUS_H := 100
const LAYOUT_ENEMY_H := 360
const LAYOUT_BOARD_TOP := 460
const LAYOUT_BOARD_LEFT := 60
const LAYOUT_PLAYER_TOP := 1420
const LAYOUT_PLAYER_H := 340
const LAYOUT_SKILL_TOP := 1760
const LAYOUT_SKILL_H := 160


static func recovery_multiplier(turn: int) -> float:
	## Lượt 1-30 = 1.0, 31-40 = 0.9, 41-50 = 0.8 ... tối thiểu RECOVERY_MIN.
	## Áp dụng cho hồi HP và khiên (cả viên lẫn skill), không áp dụng Mana/Nộ.
	if turn <= RECOVERY_DECAY_AFTER:
		return 1.0
	var steps := floorf(float(turn - RECOVERY_DECAY_AFTER - 1) / RECOVERY_DECAY_STEP_TURNS) + 1.0
	return maxf(RECOVERY_MIN, 1.0 - RECOVERY_DECAY_PCT * steps)


static func damage_multiplier(turn: int) -> float:
	## Lượt 1-10 = 1.0, 11-20 = 1.1, 21-30 = 1.2 ...
	return 1.0 + DMG_STEP_PCT * floorf(float(turn - 1) / DMG_STEP_TURNS)
