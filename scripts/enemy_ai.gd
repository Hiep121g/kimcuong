class_name EnemyAI
extends RefCounted
## AI chấm điểm heuristic (mục 12). Chỉ mô phỏng đợt ăn đầu tiên trên bản sao bàn,
## nên không biết trước viên mới sinh sau cascade.

const C := GameConfig.GemColor


static func choose(board: BoardLogic, me: Fighter, foe: Fighter, mult: float, bonus_move: bool) -> Dictionary:
	var foe_ehp := foe.hp + foe.shield
	if not bonus_move:
		# Có thể kết liễu bằng kỹ năng / Ultimate
		if me.can_use_ult() and me.ult_damage(mult) >= foe_ehp:
			return {"type": "ult"}
		if me.can_use_skill() and me.skill_damage(mult) >= foe_ehp:
			return {"type": "skill"}

	var best: Array = []
	var best_score := -INF
	for mv in board.list_moves():
		var sim := board.clone()
		var r := sim.play_move(mv[0], mv[1], true)
		if not r.valid:
			continue
		var s := score_move(r, me, foe, mult) + randf() * 0.5
		if s > best_score:
			best_score = s
			best = mv

	if not bonus_move:
		if me.can_use_ult() and best_score < 1000.0:
			return {"type": "ult"}
		if me.can_use_skill():
			var skill_value := me.skill_atk_mult / GameConfig.RED_ATK_RATIO * 1.2
			if skill_value >= best_score:
				return {"type": "skill"}
	if best.is_empty():
		return {"type": "none"}
	return {"type": "move", "a": best[0], "b": best[1]}


static func score_move(result: Dictionary, me: Fighter, foe: Fighter, mult: float) -> float:
	var counts := [0, 0, 0, 0, 0]
	var specials := 0
	var activations := 0
	for step in result.steps:
		if step.type != "clear":
			continue
		for e in step.cleared:
			var g: Gem = e.gem
			if g.color >= 0:
				counts[g.color] += 1
		specials += step.created.size()
		activations += step.activations.size()

	var hp_ratio := float(me.hp) / me.max_hp
	var foe_threat := foe.rage >= 80.0 or foe.mana >= foe.skill_cost - 10
	var w_red := 1.2
	var w_green := 2.5 if hp_ratio < 0.4 else (0.6 if hp_ratio < 0.9 else 0.1)
	var w_yellow := 2.0 if foe_threat else 0.7
	var w_blue := 1.5 if me.mana < me.skill_cost else 0.3
	var w_purple := 1.6 if me.rage >= 70.0 else 0.8

	var red_dmg: float = me.atk * GameConfig.RED_ATK_RATIO * counts[C.RED] * mult
	var s := 0.0
	if counts[C.RED] > 0 and red_dmg >= foe.hp + foe.shield:
		s += 1000.0
	s += counts[C.RED] * w_red + counts[C.GREEN] * w_green + counts[C.YELLOW] * w_yellow
	s += counts[C.BLUE] * w_blue + counts[C.PURPLE] * w_purple
	s += specials * 4.0 + activations * 2.0
	return s
