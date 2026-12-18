class_name CombatSystem
extends RefCounted

## 6-attribute weapon scaling, Stagger (+80% crit damage), Parry, and Dodge i-frames resolution.

const GRADE_MULT: Dictionary = {
	"S": 1.25,
	"A": 1.00,
	"B": 0.75,
	"C": 0.50,
	"D": 0.30
}


static func calc_weapon_hit(
	item_def: Dictionary,
	player: PlayerEntity,
	target_staggered: bool = false,
	roll_crit: bool = true
) -> Dictionary:
	var base_dmg: float = float(item_def.get("damage", 8.0))
	var base_stagger: float = float(item_def.get("stagger", 6.0))
	var base_heal: float = float(item_def.get("heal", 0.0))

	var bonus_ratio: float = 0.0
	var scaling: Dictionary = item_def.get("scaling", {})
	for attr_val in scaling.keys():
		var attr: String = str(attr_val)
		var grade: String = str(scaling[attr_val])
		var g_mult: float = float(GRADE_MULT.get(grade, 0.30))
		var stat_pts: int = maxi(0, int(player.attributes.get(attr, 10)) - 10)
		bonus_ratio += float(stat_pts) * 0.045 * g_mult

	var total_dmg: float = base_dmg * (1.0 + bonus_ratio)
	var for_pts: int = maxi(0, int(player.attributes.get("FOR", 10)) - 10)
	var total_stagger: float = base_stagger * (1.0 + float(for_pts) * 0.04)

	var esp_pts: int = maxi(0, int(player.attributes.get("ESP", 10)) - 10)
	var total_heal: float = base_heal * (1.0 + float(esp_pts) * 0.05)

	if player.bard_buff_timer > 0.0:
		total_dmg *= 1.25

	var stealth_strike: bool = false
	if player.stealth_timer > 0.0:
		total_dmg *= 1.60
		stealth_strike = true

	var is_crit: bool = stealth_strike
	if target_staggered:
		total_dmg *= 1.80
		is_crit = true
	elif not stealth_strike and roll_crit:
		var des_pts: int = maxi(0, int(player.attributes.get("DES", 10)) - 10)
		var crit_chance: float = clampf(0.06 + float(des_pts) * 0.012, 0.0, 0.55)
		if randf() < crit_chance:
			total_dmg *= 1.45
			is_crit = true

	return {
		"damage": roundf(total_dmg * 10.0) / 10.0,
		"stagger": roundf(total_stagger * 10.0) / 10.0,
		"is_crit": is_crit,
		"stealth_strike": stealth_strike,
		"heal": roundf(total_heal * 10.0) / 10.0
	}


static func resolve_damage_to_player(player: PlayerEntity, raw_damage: float, can_parry: bool) -> Dictionary:
	if player == null:
		return {"result": "ignored", "damage": 0.0, "parry_poise": 0.0}

	if can_parry and player.is_parrying():
		player.stamina = minf(player.max_stamina, player.stamina + 15.0)
		player.parry_window = 0.0
		player.iframe_timer = maxf(player.iframe_timer, 0.25)
		return {"result": "parry", "damage": 0.0, "parry_poise": 45.0}

	if player.dodge_timer > 0.0 and player.iframe_timer > 0.0:
		player.stamina = minf(player.max_stamina, player.stamina + 20.0)
		player.stealth_timer = 4.0
		return {"result": "perfect_dodge", "damage": 0.0, "parry_poise": 0.0}

	if player.is_invulnerable():
		return {"result": "dodged", "damage": 0.0, "parry_poise": 0.0}

	var vit_pts: int = maxi(0, int(player.attributes.get("VIT", 10)) - 10)
	var armor_red: float = clampf(float(vit_pts) * 0.015, 0.0, 0.35)
	var mitigated: float = raw_damage * (1.0 - armor_red) - player.total_defense * 0.65
	var final_dmg: float = maxf(1.0, mitigated)

	player.hp = maxf(0.0, player.hp - final_dmg)
	player.hurt_timer = PlayerEntity.HURT_IFRAMES
	return {
		"result": "dead" if player.hp <= 0.0 else "hit",
		"damage": final_dmg,
		"parry_poise": 0.0
	}
