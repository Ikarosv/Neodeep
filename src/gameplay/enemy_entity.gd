class_name EnemyEntity
extends RefCounted

## Runtime enemy & boss state (HP, Poise/Stagger, Phase 2, telegraph states, net sync).

const RAGE_DMG_STEP: float = 0.15
const MAX_RAGE_STACKS: int = 10

var id: int = 0
var kind: String = "slime_voltaic"
var name: String = "Slime Voltaico"
var is_boss: bool = false
var is_nocturnal: bool = false

var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var facing: int = 1
var width: float = 26.0
var height: float = 22.0
var on_ground: bool = false

var hp: float = 65.0
var max_hp: float = 65.0
var poise: float = 0.0
var max_poise: float = 40.0
var stagger_timer: float = 0.0
var bleed: float = 0.0
var max_bleed: float = 100.0
var corroded_timer: float = 0.0
var phase: int = 1
var phase2_triggered: bool = false

var state: String = "idle"
var state_timer: float = 0.0
var attack_type: String = ""
var attack_did_hit: bool = false
var telegraph_color: String = "none" # none | white | amber | crimson
var hurt_flash: float = 0.0
var ai_cooldown: float = 0.8
var cycle_idx: int = 0
var anim_time: float = 0.0
var rage_stacks: int = 0


func get_rage_damage_mult() -> float:
	if not is_boss:
		return 1.0
	return 1.0 + float(rage_stacks) * RAGE_DMG_STEP


func add_rage_stack(amount: int = 1) -> void:
	if not is_boss:
		return
	rage_stacks = mini(MAX_RAGE_STACKS, rage_stacks + amount)


func reset_rage() -> void:
	rage_stacks = 0


func half_w() -> float:
	return width * 0.5


func half_h() -> float:
	return height * 0.5


func is_staggered() -> bool:
	return stagger_timer > 0.0


func apply_hit(damage: float, poise_dmg: float, knockback: Vector2) -> Dictionary:
	var final_damage: float = damage * (1.25 if corroded_timer > 0.0 else 1.0)
	hp = maxf(0.0, hp - final_damage)
	hurt_flash = 0.16
	if not is_boss:
		vel += knockback

	var staggered_now: bool = false
	if not is_staggered() and max_poise > 0.0:
		poise += poise_dmg
		if poise >= max_poise:
			poise = 0.0
			stagger_timer = 2.5 if is_boss else 1.1
			state = "stagger"
			state_timer = stagger_timer
			telegraph_color = "none"
			vel.x = 0.0
			staggered_now = true

	var phase2_now: bool = false
	if is_boss and not phase2_triggered and hp > 0.0 and hp <= max_hp * 0.5:
		phase2_triggered = true
		phase = 2
		phase2_now = true
		if not is_staggered():
			state = "phase2_roar"
			state_timer = 0.90
			telegraph_color = "none"
			vel.x = 0.0

	return {
		"staggered": staggered_now,
		"killed": hp <= 0.0,
		"phase2": phase2_now
	}


func apply_bleed(amount: float) -> Dictionary:
	if amount <= 0.0 or hp <= 0.0:
		return {"procced": false, "damage": 0.0, "killed": false}
	bleed += amount
	if bleed >= max_bleed:
		bleed = 0.0
		var burst: float = minf(260.0, max_hp * 0.12) + 25.0
		hp = maxf(0.0, hp - burst)
		hurt_flash = 0.24
		return {"procced": true, "damage": burst, "killed": hp <= 0.0}
	return {"procced": false, "damage": 0.0, "killed": false}


func to_net_dict() -> Dictionary:
	return {
		"id": id,
		"kind": kind,
		"name": name,
		"boss": is_boss,
		"x": pos.x,
		"y": pos.y,
		"vx": vel.x,
		"vy": vel.y,
		"facing": facing,
		"w": width,
		"h": height,
		"hp": hp,
		"max_hp": max_hp,
		"poise": poise,
		"max_poise": max_poise,
		"stagger": stagger_timer,
		"bleed": bleed,
		"corroded": corroded_timer,
		"phase": phase,
		"state": state,
		"telegraph": telegraph_color,
		"flash": hurt_flash,
		"rage": rage_stacks
	}


static func from_net_dict(d: Dictionary) -> EnemyEntity:
	var e: EnemyEntity = EnemyEntity.new()
	e.id = int(d.get("id", 0))
	e.kind = str(d.get("kind", "slime_voltaic"))
	e.name = str(d.get("name", "Inimigo"))
	e.is_boss = bool(d.get("boss", false))
	e.pos = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
	e.vel = Vector2(float(d.get("vx", 0.0)), float(d.get("vy", 0.0)))
	e.facing = int(d.get("facing", 1))
	e.width = float(d.get("w", 26.0))
	e.height = float(d.get("h", 22.0))
	e.hp = float(d.get("hp", 65.0))
	e.max_hp = float(d.get("max_hp", 65.0))
	e.poise = float(d.get("poise", 0.0))
	e.max_poise = float(d.get("max_poise", 40.0))
	e.stagger_timer = float(d.get("stagger", 0.0))
	e.bleed = float(d.get("bleed", 0.0))
	e.corroded_timer = float(d.get("corroded", 0.0))
	e.phase = int(d.get("phase", 1))
	e.state = str(d.get("state", "idle"))
	e.telegraph_color = str(d.get("telegraph", "none"))
	e.hurt_flash = float(d.get("flash", 0.0))
	e.rage_stacks = int(d.get("rage", 0))
	return e
