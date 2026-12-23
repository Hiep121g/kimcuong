class_name EnemyAI
extends RefCounted
## AI chấm điểm heuristic (mục 12). So sánh nước đổi viên với 2 kỹ năng và Ultimate.
## Chỉ mô phỏng đợt ăn đầu tiên trên bản sao bàn nên không biết trước viên mới sinh.
## Điểm tính theo "đơn vị viên": 1 viên có giá trị trung bình ~ 1 điểm.

const C := GameConfig.GemColor
const T := SkillEffect.Type
const KILL := 1000.0


static func choose(board: BoardLogic, me: Fighter, foe: Fighter, mult: float, bonus_move: bool, noise := 0.5) -> Dictionary:
	## Trả về {"type":"move","a","b"} | {"type":"skill","slot"} | {"type":"ult"} | {"type":"none"}
	var best: Array = []
	var best_score := -INF
	for mv in board.list_moves():
		var sim := board.clone()
		var r := sim.play_move(mv[0], mv[1], true)
		if not r.valid:
			continue
		var s := score_move(r, me, foe, mult) + randf() * noise
		if s > best_score:
			best_score = s
			best = mv

	if not bonus_move:
		var options: Array = []   # [score, action]
		if me.can_use_ult():
			# Nộ đầy thì gần như luôn đáng dùng, trừ khi có nước kết liễu bằng viên
			options.append([maxf(skill_score(me.ultimate(), me, foe, mult), 50.0), {"type": "ult"}])
		for i in 2:
			if me.can_use_active(i):
				options.append([skill_score(me.active(i), me, foe, mult) + randf() * noise, {"type": "skill", "slot": i}])
		var best_opt: Array = []
		for o in options:
			if best_opt.is_empty() or o[0] > best_opt[0]:
				best_opt = o
		if not best_opt.is_empty() and best_opt[0] >= best_score:
			return best_opt[1]
	if best.is_empty():
		return {"type": "none"}
	return {"type": "move", "a": best[0], "b": best[1]}


static func _weights(me: Fighter, foe: Fighter) -> Array:
	var hp_ratio := float(me.hp) / me.max_hp
	var foe_threat := foe.rage >= 80.0
	for i in 2:
		var s := foe.active(i)
		if s != null and foe.mana >= s.mana_cost - 10:
			foe_threat = true
	var w := [
		1.2,                                                      # đỏ
		2.0 if foe_threat else 0.7,                               # vàng
		2.5 if hp_ratio < 0.4 else (0.6 if hp_ratio < 0.9 else 0.1),  # xanh lá
		1.5 if me.mana < 60 else 0.3,                             # xanh dương
		1.6 if me.rage >= 70.0 else 0.8,                          # tím
	]
	if me.main_color >= 0:
		w[me.main_color] *= 1.0 + GameConfig.MAIN_COLOR_BONUS
	if me.sealed_color >= 0:
		w[me.sealed_color] = 0.0
	return w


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
	var w := _weights(me, foe)
	var red_bonus := 1.0 + (GameConfig.MAIN_COLOR_BONUS if me.main_color == C.RED else 0.0)
	var red_dmg: float = me.atk * GameConfig.RED_ATK_RATIO * counts[C.RED] * mult * red_bonus
	var s := 0.0
	if me.sealed_color != C.RED and counts[C.RED] > 0 and red_dmg >= foe.hp + foe.shield:
		s += KILL
	for c in 5:
		s += counts[c] * w[c]
	s += specials * 4.0 + activations * 2.0
	return s


static func skill_score(skill: SkillData, me: Fighter, foe: Fighter, mult: float) -> float:
	if skill == null:
		return -INF
	var w := _weights(me, foe)
	var s := 0.0
	for e in skill.effects:
		match e.type:
			T.DAMAGE:
				var dmg := me.atk * e.amount * mult
				var ehp := foe.hp + (0 if e.ignore_shield else foe.shield)
				if dmg >= ehp:
					s += KILL
				s += e.amount / GameConfig.RED_ATK_RATIO * 1.2
				if e.ignore_shield and foe.shield > 0:
					s += minf(foe.shield, dmg) / (me.atk * GameConfig.RED_ATK_RATIO) * 0.8
			T.HEAL:
				var missing := me.max_hp - me.hp
				s += minf(missing, me.max_hp * e.amount) / (me.max_hp * GameConfig.HEAL_PCT_PER_GEM) * w[C.GREEN]
			T.SHIELD:
				s += e.amount / GameConfig.SHIELD_DEF_RATIO * w[C.YELLOW] * (1.3 if e.keep_next_turn else 1.0)
			T.MANA:
				s += e.amount / GameConfig.MANA_PER_GEM * w[C.BLUE]
			T.RAGE:
				s += e.amount / GameConfig.RAGE_PER_GEM * w[C.PURPLE]
			T.DRAIN_RAGE:
				s += minf(e.amount, foe.rage) / GameConfig.RAGE_PER_GEM * (1.0 if foe.rage >= 60.0 else 0.3)
			T.SEAL_COLOR:
				s += 4.0
			T.CONVERT_GEMS:
				s += e.count * 1.3
			T.CREATE_SPECIAL:
				s += e.count * (8.0 if e.gem_kind == Gem.Kind.RAINBOW else 4.0)
	return s
