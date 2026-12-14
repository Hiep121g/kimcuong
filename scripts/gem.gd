class_name Gem
extends RefCounted
## Một viên kim cương trên bàn.

enum Kind { NORMAL, STRIPE_H, STRIPE_V, BOMB, BOMB5, RAINBOW }

static var _next_id := 0

var id: int
var color: int   # GameConfig.GemColor, -1 với viên cầu vồng (xóa màu)
var kind: int


func _init(p_color: int = 0, p_kind: int = Kind.NORMAL) -> void:
	color = p_color
	kind = p_kind
	id = _next_id
	_next_id += 1


func is_special() -> bool:
	return kind != Kind.NORMAL


func is_stripe() -> bool:
	return kind == Kind.STRIPE_H or kind == Kind.STRIPE_V


func clone() -> Gem:
	var g := Gem.new(color, kind)
	g.id = id
	return g


func _to_string() -> String:
	return "Gem(%d,%s)" % [color, Kind.keys()[kind]]
