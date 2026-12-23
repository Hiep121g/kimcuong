extends Node
## Autoload "GameState": lựa chọn ở màn chọn nhân vật, truyền sang trận đấu.

enum Difficulty { EASY, NORMAL, HARD }
const DIFFICULTY_NAMES := ["Dễ", "Thường", "Khó"]
const CHARACTER_PATHS := [
	"res://data/characters/lang_phong.tres",
	"res://data/characters/kim_thach.tres",
	"res://data/characters/thuy_nguyet.tres",
]

var player_char: CharacterData
var enemy_char: CharacterData
var difficulty: int = Difficulty.NORMAL


func characters() -> Array:
	var out: Array = []
	for p in CHARACTER_PATHS:
		out.append(load(p))
	return out


func ensure_defaults() -> void:
	var all := characters()
	if player_char == null:
		player_char = all[0]
	if enemy_char == null:
		enemy_char = all[2]


## Độ khó: hệ số chỉ số của AI và độ nhiễu khi AI chọn nước.
func enemy_stat_mult() -> float:
	return [0.9, 1.0, 1.15][difficulty]


func ai_noise() -> float:
	return [4.0, 0.5, 0.0][difficulty]
