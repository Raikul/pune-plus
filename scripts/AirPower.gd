class_name AirPower extends Power

@onready var dash_sound: AudioStreamPlayer = $Dash

# Second jump (Second Wind upgrade): seconds to jump again for free after a teleport, 0 = off
var recast_active: bool = false

func setup(p: Node2D) -> void:
	super.setup(p)
	var reticle = player.get_node_or_null("DynamicTeleportNode")
	if reticle:
		reticle.visible = not player.net_remote

func is_recast_ready() -> bool:
	return recast_active

func recast_window() -> float:
	return stat("air.recast_window") if _stats() != null else 0.0

func execute_recast() -> void:
	recast_active = false
	realizar_salto()

# --- Breath Control / Blizzard: a short jump that stretches while Punchi is held ---
## Seconds of holding to stretch the jump to its longest (and, with Blizzard, to blow instead)
const BREATH_TIME = 1.0
var hold_fx: HoldFx

func hold_mode() -> bool:
	return _stats() != null and stat("air.breath") >= 1.0

func has_blizzard() -> bool:
	return _stats() != null and stat("air.blizzard") >= 1.0

func hold_begin() -> void:
	player.breath_hold = 0.0
	hold_fx = HoldFx.spawn(player, "breath", Color(Global.playerColors[player.playerId]))

func hold_update(seconds: float, _delta: float) -> void:
	player.breath_hold = seconds
	if is_instance_valid(hold_fx):
		hold_fx.progress = minf(seconds / BREATH_TIME, 1.0)
		hold_fx.full = has_blizzard() and seconds >= BREATH_TIME

func hold_cancel() -> void:
	player.breath_hold = 0.0
	if is_instance_valid(hold_fx):
		hold_fx.queue_free()

func activate_held(seconds: float) -> void:
	hold_cancel()
	# Held to the limit with Blizzard: no jump, a gust instead
	if has_blizzard() and seconds >= BREATH_TIME:
		AirBlizzard.spawn(player)
		if dash_sound:
			dash_sound.play()
		activated.emit()
		finished.emit()
		return
	player.breath_hold = seconds
	activate()
	player.breath_hold = 0.0

func ai_hold_time() -> float:
	return 0.35

func activate() -> void:
	realizar_salto()

	var window = recast_window()
	if window > 0:
		recast_active = true
		get_tree().create_timer(window).timeout.connect(func():
			if recast_active:
				recast_active = false
		)

func realizar_salto() -> void:
	if player.has_method("actualizarPuntoDeTransporte"):
		player.actualizarPuntoDeTransporte()

	# Chequea si había peligro justo enfrente antes de teletransportarse (Logro de Aire)
	var raycaster = player.get_node_or_null("Raycaster")
	if raycaster and raycaster.collision_distance("Up") < 95.0 and not player.ai_enabled and not player.net_remote:
		Achievements.record_air_save()

	player.gap = true
	player.gap_delta_sum = 0.0
	player.teleport_grace = player.TELEPORT_GRACE
	# The hole the jump leaves in the trail isn't one of its gaps (Storm Fence)
	player.skip_next_gap = true

	var start = player.global_position
	var reticle = player.get_node_or_null("DynamicTeleportNode")
	if reticle:
		player.global_position = reticle.global_position
	var parts = _jump_parts(start, player.global_position)
	if player.teleport_wrapped and not player.net_remote:
		Global.add_stat(player.playerId, "air_warps")
	PowerFx.lightning(player.get_parent(), parts, Color(Global.playerColors[player.playerId]))
	_shock_heads(parts)
	_storm_gaps()

	if dash_sound:
		dash_sound.play()

	get_tree().create_timer(0.12).timeout.connect(func():
		player.gap = false
		finished.emit()
	)
	
	activated.emit()

# The straight parts of a jump, for the bolt (scripts/fx/power_fx.gd) and Static Shock
func _jump_parts(start: Vector2, landing: Vector2) -> Array:
	if player.teleport_wrapped:
		# Through the wall: one bolt out of the arena, one coming in on the other side
		var jump = player.teleport_target_unwrapped - start
		return [[start, player.teleport_target_unwrapped], [landing - jump, landing]]
	return [[start, landing]]

# Static Shock (and Scrambler): snakes whose heads the jump went through lose their
# power for a while (and get left/right swapped). Runs on every machine's copy of the
# jump, so each machine shocks its own snakes.
const SHOCK_TIME = 5.0
const SCRAMBLE_TIME = 3.0 # Scrambler: swapped left/right, shorter than the power lock
const SHOCK_REACH = 24.0

func _shock_heads(parts: Array) -> void:
	_feed_voids(parts)
	if _stats() == null or stat("air.shock") < 1.0:
		return
	var scramble = SCRAMBLE_TIME if stat("air.scramble") >= 1.0 else 0.0
	for other in get_tree().get_nodes_in_group("alivePlayers"):
		if other == player or not other.has_method("shock"):
			continue
		for part in parts:
			var closest = Geometry2D.get_closest_point_to_segment(other.global_position, part[0], part[1])
			if closest.distance_to(other.global_position) <= SHOCK_REACH:
				PowerFx.lightning(player.get_parent(), [[closest, other.global_position]], _bolt_color())
				# Only the snake's own machine decides (remote copies just show it)
				if not other.net_remote:
					other.shock(SHOCK_TIME, scramble, player.playerId)
					Global.add_stat(player.playerId, "air_shocks")
				else:
					other.shock_visual(SHOCK_TIME)
				break

# Void with its void open eats the jump's bolt when it crosses the void: it absorbs Air.
# Only Void's own machine decides (it tells the others, VoidPower.absorb).
func _feed_voids(parts: Array) -> void:
	for other in get_tree().get_nodes_in_group("alivePlayers"):
		if other == player or other.net_remote or not (other.main_power is VoidPower) or not other.main_power.field_active():
			continue
		for part in parts:
			var closest = Geometry2D.get_closest_point_to_segment(other.global_position, part[0], part[1])
			if closest.distance_to(other.global_position) <= other.main_power.radius():
				other.main_power.absorb(3, player.playerId)
				break

# Storm Fence: lightning across every gap of the trail that is still whole for
# StormArc.LIFETIME. Other snakes caught in it are shocked like by Static Shock (no power
# for SHOCK_TIME, and with Scrambler left/right swapped for SCRAMBLE_TIME). Runs on every
# machine's copy of the jump; each machine shocks its own snakes.
func _storm_gaps() -> void:
	if not has_storm():
		return
	var arc_color = _bolt_color() if player.main_power is VoidPower else Color(Global.playerColors[player.playerId]).lerp(player.SHOCK_COLOR, 0.5)
	var scramble = SCRAMBLE_TIME if stat("air.scramble") >= 1.0 else 0.0
	for gap in player.intact_gaps():
		var arc = StormArc.spawn(player.get_parent(), gap[0].global_position, gap[1].global_position, player.playerId, arc_color)
		arc.shock_time = SHOCK_TIME
		arc.scramble_time = scramble

# Electric blue, or purple when Void casts it
func _bolt_color() -> Color:
	return Global.void_tint() if player.main_power is VoidPower else player.SHOCK_COLOR

func has_storm() -> bool:
	return _stats() != null and stat("air.storm") >= 1.0

# --- AI ---
# Teleport when something is about to be hit and the landing spot is free. Without
# Wall Warp it doesn't jump into a wall; with it, a wall ahead is a reason to jump.
const AI_DANGER_DISTANCE = 90.0
const AI_LANDING_RADIUS = 20.0

func ai_should_activate(_direction: int) -> bool:
	return _ai_wants_to_jump()

# Second Wind: jump again if the landing turned out to be dangerous too
func ai_should_recast(_direction: int) -> bool:
	return is_recast_ready() and _ai_wants_to_jump()

func _ai_wants_to_jump() -> bool:
	var raycaster = player.get_node_or_null("Raycaster")
	if raycaster == null:
		return false
	var danger = raycaster.collision_distance("Up") <= AI_DANGER_DISTANCE
	if not danger and not _ai_can_shock() and not _ai_can_storm():
		return false
	# 2v2: a jump through a teammate would shock it; only when it's that or crashing
	if not danger and _ai_jump_hits_ally():
		return false
	player.actualizarPuntoDeTransporte()
	if player.teleport_clamped:
		return false # Would land right in front of a wall
	return _landing_is_clear(player.get_node("DynamicTeleportNode").global_position)

# Static Shock: an enemy head lies on the jump's path
func _ai_can_shock() -> bool:
	if _stats() == null or stat("air.shock") < 1.0:
		return false
	player.actualizarPuntoDeTransporte()
	var parts = _jump_parts(player.global_position, player.get_node("DynamicTeleportNode").global_position)
	for other in get_tree().get_nodes_in_group("alivePlayers"):
		if other == player or other.shocked_time > 0 or player.is_ally(other):
			continue
		for part in parts:
			if Geometry2D.get_closest_point_to_segment(other.global_position, part[0], part[1]).distance_to(other.global_position) <= SHOCK_REACH:
				return true
	return false

# With Static Shock, the jump would go through a teammate's head
func _ai_jump_hits_ally() -> bool:
	if _stats() == null or stat("air.shock") < 1.0:
		return false
	var parts = _jump_parts(player.global_position, player.get_node("DynamicTeleportNode").global_position)
	for ally in player.allies():
		for part in parts:
			if Geometry2D.get_closest_point_to_segment(ally.global_position, part[0], part[1]).distance_to(ally.global_position) <= SHOCK_REACH:
				return true
	return false

# Storm Fence: an enemy head (not shocked yet) is about to go through one of the gaps
const AI_STORM_REACH = 30.0
func _ai_can_storm() -> bool:
	if not has_storm():
		return false
	var gaps = player.intact_gaps()
	if gaps.is_empty():
		return false
	for other in get_tree().get_nodes_in_group("alivePlayers"):
		if other == player or other.shocked_time > 0 or player.is_ally(other):
			continue
		for gap in gaps:
			var closest = Geometry2D.get_closest_point_to_segment(other.global_position, gap[0].global_position, gap[1].global_position)
			if closest.distance_to(other.global_position) <= AI_STORM_REACH:
				return true
	return false

func _landing_is_clear(at: Vector2) -> bool:
	var shape = CircleShape2D.new()
	shape.radius = AI_LANDING_RADIUS
	var query = PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, at)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]
	return player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()
