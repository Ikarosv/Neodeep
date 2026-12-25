class_name DropManager
extends RefCounted

## Manages physical item drops, grid collision, nearby merging, and magnetic pickup.

const TILE_SIZE: float = 16.0
const GRAVITY: float = 520.0
const MAX_FALL_SPEED: float = 280.0
const GROUND_FRICTION: float = 8.0
const MAGNET_RADIUS: float = 72.0
const PICKUP_RADIUS: float = 22.0
const MAGNET_ACCEL: float = 720.0
const MAX_MAGNET_SPEED: float = 240.0
const MERGE_RADIUS: float = 20.0
const MAX_DROPS: int = 256

var drops: Dictionary = {} # drop_id -> ItemDrop
var _next_id: int = 1


func clear() -> void:
	drops.clear()
	_next_id = 1


func spawn_drop(item_id: String, count: int, world_pos: Vector2, initial_vel: Vector2 = Vector2.ZERO, pickup_delay: float = 0.08) -> ItemDrop:
	if item_id.is_empty() or count <= 0:
		return null
	if drops.size() >= MAX_DROPS:
		var oldest_id: int = -1
		var max_age: float = -1.0
		for k in drops.keys():
			var d_old: ItemDrop = drops[k] as ItemDrop
			if d_old.age > max_age:
				max_age = d_old.age
				oldest_id = int(k)
		if oldest_id != -1:
			drops.erase(oldest_id)

	var drop: ItemDrop = ItemDrop.new()
	drop.id = _next_id
	_next_id += 1
	drop.item_id = item_id
	drop.count = count
	drop.pos = world_pos
	drop.vel = initial_vel
	drop.pickup_delay = pickup_delay
	drops[drop.id] = drop
	return drop


func step(dt: float, chunk_mgr: ChunkManager, players: Dictionary, data_loader: DataLoader, is_host: bool) -> Array[Dictionary]:
	var pickups: Array[Dictionary] = []
	if chunk_mgr == null:
		return pickups

	var to_remove: Array[int] = []
	var topo: WorldTopology = chunk_mgr.get_active_topology()

	for k in drops.keys():
		var drop: ItemDrop = drops[k] as ItemDrop
		drop.age += dt

		# Find closest eligible player for magnetic pull
		var magnet_target: PlayerEntity = null
		var best_dist: float = MAGNET_RADIUS
		if drop.age >= drop.pickup_delay:
			for p_val in players.values():
				var pl: PlayerEntity = p_val as PlayerEntity
				var dist: float = topo.periodic_distance(drop.pos, pl.pos) if topo != null else drop.pos.distance_to(pl.pos)
				if dist <= best_dist and pl.inventory.can_add_item(drop.item_id, 1, data_loader):
					best_dist = dist
					magnet_target = pl

		if magnet_target != null:
			var dx_m: float = topo.shortest_dx(drop.pos.x, magnet_target.pos.x) if topo != null else (magnet_target.pos.x - drop.pos.x)
			var dy_m: float = magnet_target.pos.y - drop.pos.y
			var dir: Vector2 = Vector2(dx_m, dy_m).normalized()
			drop.vel += dir * MAGNET_ACCEL * dt
			if drop.vel.length() > MAX_MAGNET_SPEED:
				drop.vel = drop.vel.normalized() * MAX_MAGNET_SPEED
			drop.pos += drop.vel * dt
			if topo != null and topo.wrap_x:
				drop.pos.x = topo.wrap_world_x(drop.pos.x)
			drop.on_ground = false
		else:
			var grav_g: float = chunk_mgr.get_gravity_scale_at(drop.pos)
			drop.vel.y = minf(MAX_FALL_SPEED * maxf(0.32, sqrt(grav_g)), drop.vel.y + GRAVITY * grav_g * dt)
			if drop.on_ground:
				drop.vel.x = move_toward(drop.vel.x, 0.0, GROUND_FRICTION * 60.0 * dt)
			_move_drop_with_collisions(drop, chunk_mgr, dt)
			if topo != null and topo.wrap_x:
				drop.pos.x = topo.wrap_world_x(drop.pos.x)

		var pickup_dist: float = topo.periodic_distance(drop.pos, magnet_target.pos) if (topo != null and magnet_target != null) else (drop.pos.distance_to(magnet_target.pos) if magnet_target != null else INF)
		if is_host and magnet_target != null and pickup_dist <= PICKUP_RADIUS:
			var leftover: int = magnet_target.inventory.add_item(drop.item_id, drop.count, data_loader)
			var picked: int = drop.count - leftover
			if picked > 0:
				pickups.append({"peer_id": magnet_target.peer_id, "item_id": drop.item_id, "count": picked})
			if leftover <= 0:
				to_remove.append(drop.id)
			else:
				drop.count = leftover

	for rid in to_remove:
		drops.erase(rid)

	if is_host and drops.size() > 1:
		_merge_nearby_drops(data_loader)

	return pickups


func _move_drop_with_collisions(drop: ItemDrop, chunk_mgr: ChunkManager, dt: float) -> void:
	var nx: float = drop.pos.x + drop.vel.x * dt
	if not _collides_aabb(Vector2(nx, drop.pos.y), chunk_mgr):
		drop.pos.x = nx
	else:
		drop.vel.x = 0.0

	var ny: float = drop.pos.y + drop.vel.y * dt
	if not _collides_aabb(Vector2(drop.pos.x, ny), chunk_mgr):
		drop.pos.y = ny
		drop.on_ground = false
	else:
		if drop.vel.y > 0.0:
			var hit_ty: int = floori((ny + ItemDrop.HALF_SIZE - 0.05) / TILE_SIZE)
			drop.pos.y = float(hit_ty) * TILE_SIZE - ItemDrop.HALF_SIZE
			drop.on_ground = true
		else:
			var hit_ty: int = floori((ny - ItemDrop.HALF_SIZE + 0.05) / TILE_SIZE)
			drop.pos.y = float(hit_ty + 1) * TILE_SIZE + ItemDrop.HALF_SIZE
		drop.vel.y = 0.0


func _collides_aabb(center_pos: Vector2, chunk_mgr: ChunkManager) -> bool:
	var left: float = center_pos.x - ItemDrop.HALF_SIZE + 0.05
	var right: float = center_pos.x + ItemDrop.HALF_SIZE - 0.05
	var top: float = center_pos.y - ItemDrop.HALF_SIZE + 0.05
	var bottom: float = center_pos.y + ItemDrop.HALF_SIZE - 0.05
	var min_tx: int = floori(left / TILE_SIZE)
	var max_tx: int = floori(right / TILE_SIZE)
	var min_ty: int = floori(top / TILE_SIZE)
	var max_ty: int = floori(bottom / TILE_SIZE)
	for ty in range(min_ty, max_ty + 1):
		for tx in range(min_tx, max_tx + 1):
			if chunk_mgr.is_solid_at(tx, ty):
				return true
	return false


func _merge_nearby_drops(data_loader: DataLoader) -> void:
	var keys: Array = drops.keys()
	var merged_out: Array[int] = []
	for i in range(keys.size()):
		var id_a: int = int(keys[i])
		if not drops.has(id_a) or id_a in merged_out:
			continue
		var da: ItemDrop = drops[id_a] as ItemDrop
		var max_stack: int = data_loader.get_item_max_stack(da.item_id) if data_loader != null else 99
		if da.count >= max_stack:
			continue
		for j in range(i + 1, keys.size()):
			var id_b: int = int(keys[j])
			if not drops.has(id_b) or id_b in merged_out:
				continue
			var db: ItemDrop = drops[id_b] as ItemDrop
			if db.item_id != da.item_id or db.count >= max_stack:
				continue
			if da.pos.distance_to(db.pos) <= MERGE_RADIUS:
				var move: int = mini(db.count, max_stack - da.count)
				da.count += move
				db.count -= move
				if db.count <= 0:
					merged_out.append(id_b)
				if da.count >= max_stack:
					break
	for rid in merged_out:
		drops.erase(rid)


func to_net_array() -> Array:
	var out: Array = []
	for k in drops.keys():
		out.append((drops[k] as ItemDrop).to_net_dict())
	return out


func apply_net_snapshot(arr: Array) -> void:
	var next_drops: Dictionary = {}
	for entry in arr:
		if typeof(entry) == TYPE_DICTIONARY:
			var d: ItemDrop = ItemDrop.from_net_dict(entry)
			next_drops[d.id] = d
	drops = next_drops
