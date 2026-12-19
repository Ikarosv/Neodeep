class_name ItemRegistry
extends RefCounted

## Data-driven item template registry & load-time normalizer (O(1) runtime cost).
## Lets authors/mods define new weapons, tools, consumables, relics, armor or blocks
## with just a few JSON fields (e.g. id, name, template, tier, damage) while
## guaranteeing consistent use animations, VFX, SFX, cooldowns and projectile dispatch.

const TEMPLATES: Dictionary = {
	# --- Weapons ---
	"sword": {
		"kind": "weapon",
		"archetype_hint": "guerreiro",
		"weapon_anim_style": "sword",
		"use_style": "swing",
		"vfx": "slash",
		"sfx": "swing",
		"attack_cooldown": 0.34,
		"use_duration": 0.26,
		"max_stack": 1,
		"scaling": {"FOR": "C"},
		"requirements": {"FOR": 10},
		"description": "Espada corpo-a-corpo equilibrada."
	},
	"greatsword": {
		"kind": "weapon",
		"archetype_hint": "guerreiro",
		"weapon_anim_style": "sword",
		"use_style": "heavy_swing",
		"vfx": "heavy_slash",
		"sfx": "heavy_swing",
		"attack_cooldown": 0.62,
		"use_duration": 0.42,
		"max_stack": 1,
		"scaling": {"FOR": "B"},
		"requirements": {"FOR": 12},
		"description": "Espadão pesado de alto impacto em postura."
	},
	"dagger": {
		"kind": "weapon",
		"archetype_hint": "ladino",
		"weapon_anim_style": "dagger",
		"use_style": "thrust",
		"vfx": "dagger_slash",
		"sfx": "dagger",
		"attack_cooldown": 0.24,
		"use_duration": 0.18,
		"max_stack": 1,
		"scaling": {"DES": "B"},
		"requirements": {"DES": 10},
		"description": "Adaga veloz para golpes rápidos e furtivos."
	},
	"bow": {
		"kind": "weapon",
		"archetype_hint": "atirador",
		"weapon_anim_style": "bow",
		"projectile_kind": "arrow",
		"use_style": "bow_draw",
		"vfx": "bow_release",
		"sfx": "bow",
		"attack_cooldown": 0.64,
		"use_duration": 0.28,
		"max_stack": 1,
		"scaling": {"DES": "B"},
		"requirements": {"DES": 10},
		"description": "Arco de longo alcance com disparo preciso."
	},
	"staff": {
		"kind": "weapon",
		"archetype_hint": "mago",
		"weapon_anim_style": "cast",
		"projectile_kind": "spark_bolt",
		"use_style": "cast_raise",
		"vfx": "magic_cast",
		"sfx": "magic",
		"energy_cost": 6,
		"attack_cooldown": 0.42,
		"use_duration": 0.30,
		"max_stack": 1,
		"scaling": {"INT": "B"},
		"requirements": {"INT": 10},
		"description": "Cajado arcano que dispara projéteis de energia."
	},
	"healer": {
		"kind": "weapon",
		"archetype_hint": "curandeiro",
		"weapon_anim_style": "cast",
		"use_style": "cast_raise",
		"vfx": "heal_cast",
		"sfx": "heal",
		"energy_cost": 14,
		"attack_cooldown": 0.85,
		"use_duration": 0.38,
		"max_stack": 1,
		"scaling": {"ESP": "B"},
		"requirements": {"ESP": 10},
		"description": "Instrumento restaurador que cria um santuário de cura."
	},
	"summoner": {
		"kind": "weapon",
		"archetype_hint": "summoner",
		"weapon_anim_style": "cast",
		"use_style": "cast_raise",
		"vfx": "magic_cast",
		"sfx": "magic",
		"energy_cost": 18,
		"attack_cooldown": 0.80,
		"use_duration": 0.38,
		"max_stack": 1,
		"scaling": {"ESP": "B"},
		"requirements": {"ESP": 10},
		"description": "Relíquia de invocação que convoca um espírito aliado."
	},
	"bard": {
		"kind": "weapon",
		"archetype_hint": "bardo",
		"weapon_anim_style": "lyre",
		"use_style": "cast_raise",
		"vfx": "sonic_cast",
		"sfx": "magic",
		"energy_cost": 16,
		"attack_cooldown": 0.90,
		"use_duration": 0.40,
		"max_stack": 1,
		"scaling": {"ESP": "B"},
		"requirements": {"ESP": 10},
		"description": "Instrumento ressonante que fortalece aliados e repele inimigos."
	},
	"engineer": {
		"kind": "weapon",
		"archetype_hint": "engenheiro",
		"weapon_anim_style": "throw",
		"use_style": "throw_arc",
		"vfx": "throw",
		"sfx": "place",
		"energy_cost": 18,
		"attack_cooldown": 0.90,
		"use_duration": 0.32,
		"max_stack": 1,
		"scaling": {"INT": "B"},
		"requirements": {"INT": 10},
		"description": "Dispositivo tático que implanta uma torre defensiva."
	},
	"alchemist": {
		"kind": "weapon",
		"archetype_hint": "alquimista",
		"weapon_anim_style": "throw",
		"projectile_kind": "acid_flask",
		"use_style": "throw_arc",
		"vfx": "throw",
		"sfx": "dagger",
		"attack_cooldown": 0.52,
		"use_duration": 0.28,
		"max_stack": 1,
		"scaling": {"INT": "C", "DES": "C"},
		"requirements": {"INT": 10},
		"description": "Frasco alquímico arremessável que corrói o alvo e o solo."
	},

	# --- Tools ---
	"pickaxe": {
		"kind": "tool",
		"use_style": "tool_swing",
		"vfx": "impact",
		"sfx": "mine",
		"attack_cooldown": 0.26,
		"use_duration": 0.22,
		"max_stack": 1,
		"scaling": {"FOR": "D"},
		"requirements": {"FOR": 10},
		"description": "Picareta para mineração de rochas e minérios."
	},
	"axe": {
		"kind": "tool",
		"use_style": "tool_swing",
		"vfx": "impact",
		"sfx": "mine",
		"attack_cooldown": 0.28,
		"use_duration": 0.22,
		"max_stack": 1,
		"scaling": {"FOR": "D"},
		"requirements": {"FOR": 10},
		"description": "Machado para corte rápido de árvores."
	},
	"hammer": {
		"kind": "tool",
		"use_style": "tool_swing",
		"vfx": "impact",
		"sfx": "mine",
		"attack_cooldown": 0.26,
		"use_duration": 0.22,
		"max_stack": 1,
		"scaling": {"FOR": "D"},
		"requirements": {"FOR": 10},
		"description": "Martelo dedicado para remover paredes de fundo."
	},

	# --- Usables ---
	"potion_hp": {
		"kind": "consumable",
		"use_style": "drink",
		"vfx": "consume_heal",
		"sfx": "potion",
		"attack_cooldown": 0.40,
		"use_duration": 0.36,
		"max_stack": 20,
		"heal": 45,
		"description": "Frasco restaurador que recupera Vida imediatamente."
	},
	"potion_energy": {
		"kind": "consumable",
		"use_style": "drink",
		"vfx": "consume_energy",
		"sfx": "potion",
		"attack_cooldown": 0.40,
		"use_duration": 0.36,
		"max_stack": 20,
		"restore_energy": 45,
		"description": "Elixir que restaura Energia imediatamente."
	},
	"boss_seal": {
		"kind": "summon",
		"use_style": "raise_channel",
		"vfx": "relic_burst",
		"sfx": "relic",
		"attack_cooldown": 0.50,
		"use_duration": 0.40,
		"max_stack": 10,
		"description": "Selo ancestral usado para invocar um chefe."
	},
	"core": {
		"kind": "core",
		"use_style": "raise_channel",
		"vfx": "relic_burst",
		"sfx": "relic",
		"attack_cooldown": 0.50,
		"use_duration": 0.40,
		"max_stack": 10,
		"core_points": 2,
		"description": "Núcleo concentrado que concede Pontos de Núcleo permanentes."
	},
	"respec": {
		"kind": "respec",
		"use_style": "raise_channel",
		"vfx": "relic_burst",
		"sfx": "relic",
		"attack_cooldown": 0.50,
		"use_duration": 0.40,
		"max_stack": 5,
		"description": "Relíquia que redefine todos os atributos investidos."
	},

	# --- Equipment & Resources ---
	"armor_head": {
		"kind": "armor",
		"equip_slot": "head",
		"use_style": "raise_channel",
		"vfx": "",
		"sfx": "place",
		"use_duration": 0.20,
		"max_stack": 1,
		"description": "Proteção de cabeça equipável."
	},
	"armor_body": {
		"kind": "armor",
		"equip_slot": "body",
		"use_style": "raise_channel",
		"vfx": "",
		"sfx": "place",
		"use_duration": 0.20,
		"max_stack": 1,
		"description": "Armadura de torso equipável."
	},
	"armor_legs": {
		"kind": "armor",
		"equip_slot": "legs",
		"use_style": "raise_channel",
		"vfx": "",
		"sfx": "place",
		"use_duration": 0.20,
		"max_stack": 1,
		"description": "Grevas de pernas equipáveis."
	},
	"accessory": {
		"kind": "accessory",
		"equip_slot": "accessory",
		"use_style": "raise_channel",
		"vfx": "",
		"sfx": "place",
		"use_duration": 0.20,
		"max_stack": 1,
		"description": "Acessório especial que concede efeitos passivos."
	},
	"material": {
		"kind": "material",
		"use_style": "place_tap",
		"vfx": "",
		"sfx": "place",
		"use_duration": 0.16,
		"max_stack": 99,
		"description": "Material usado em receitas de fabricação."
	},
	"block": {
		"kind": "block",
		"use_style": "place_tap",
		"vfx": "",
		"sfx": "place",
		"use_duration": 0.16,
		"max_stack": 99,
		"description": "Bloco ou estação posicionável no mundo."
	}
}


static func infer_template(raw: Dictionary) -> String:
	if raw.has("template"):
		var explicit_tpl: String = str(raw["template"])
		if TEMPLATES.has(explicit_tpl):
			return explicit_tpl

	var kind: String = str(raw.get("kind", ""))
	if kind == "weapon":
		var arch: String = str(raw.get("archetype_hint", ""))
		var vfx: String = str(raw.get("vfx", ""))
		if arch == "atirador" or vfx == "bow_release":
			return "bow"
		if arch == "mago" or vfx == "magic_cast":
			return "staff"
		if arch == "curandeiro" or raw.has("heal"):
			return "healer"
		if arch == "summoner":
			return "summoner"
		if arch == "bardo":
			return "bard"
		if arch == "engenheiro":
			return "engineer"
		if arch == "alquimista":
			return "alchemist"
		if arch == "ladino" or vfx == "dagger_slash":
			return "dagger"
		if vfx == "heavy_slash":
			return "greatsword"
		return "sword"

	if kind == "tool":
		if raw.has("wall_power"):
			return "hammer"
		if raw.has("axe_power"):
			return "axe"
		return "pickaxe"

	if kind == "consumable":
		if raw.has("restore_energy") and not raw.has("heal"):
			return "potion_energy"
		return "potion_hp"

	if kind == "summon":
		return "boss_seal"
	if kind == "core":
		return "core"
	if kind == "respec":
		return "respec"

	if kind == "armor":
		var es: String = str(raw.get("equip_slot", "body"))
		if es == "head":
			return "armor_head"
		if es == "legs":
			return "armor_legs"
		return "armor_body"

	if kind == "accessory":
		return "accessory"

	if kind == "block" or (raw.has("place_block") and raw["place_block"] != null):
		return "block"

	return "material"


static func normalize_item(raw: Dictionary) -> Dictionary:
	var tpl_name: String = infer_template(raw)
	var base_tpl: Dictionary = TEMPLATES.get(tpl_name, TEMPLATES["material"]) as Dictionary
	var out: Dictionary = base_tpl.duplicate(true)

	# Explicit fields in raw ALWAYS override template defaults
	for k in raw.keys():
		var val: Variant = raw[k]
		if typeof(val) == TYPE_DICTIONARY:
			out[k] = (val as Dictionary).duplicate(true)
		elif typeof(val) == TYPE_ARRAY:
			out[k] = (val as Array).duplicate(true)
		else:
			out[k] = val

	out["template"] = tpl_name
	if not out.has("description") or str(out["description"]).strip_edges().is_empty():
		out["description"] = str(base_tpl.get("description", "Item de Neodeep."))
	if not out.has("use_style"):
		out["use_style"] = str(base_tpl.get("use_style", "place_tap"))
	if (not out.has("weapon_anim_style") or str(out["weapon_anim_style"]).is_empty()) and base_tpl.has("weapon_anim_style"):
		out["weapon_anim_style"] = str(base_tpl["weapon_anim_style"])
	if not out.has("sfx"):
		out["sfx"] = str(base_tpl.get("sfx", "place"))
	if not out.has("use_duration"):
		out["use_duration"] = float(base_tpl.get("use_duration", 0.22))
	if not out.has("place_block"):
		out["place_block"] = null
	return out
