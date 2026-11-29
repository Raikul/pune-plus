class_name VoidPower extends Power

# Void (EXPERIMENTAL, element 5). Punchi opens a wiggly void around the head for a few
# seconds (void.duration, radius void.radius). While it's open the void absorbs powers:
#  - a rival's fireball it touches: Fire (the fireball is swallowed); a rival's circle of
#    fire (Hearth, Pyre) too (the circle stays)
#  - a rival's rock (Earth's stone path): Earth
#  - a rival water twin's head: Water
#  - being electrocuted (Static Shock, Storm Fence), or Air's jump bolt or Storm Fence
#    lightning crossing the void: Air (a shock does nothing)
#  - a snake that crashes into Void's trail: that snake's power, for the whole round
# Absorbing resets the Punchi cooldown (10 s: Global.VOID_COOLDOWN). An absorbed power
# stays until the next Punchi press (void.absorb_uses presses), which casts it together with
# every other one held (and the void opens again). Powers kept for the round are cast on every press. What it holds
# shows as bands of color on its newest trail (VoidField). With Water held,
# its twins copy the other powers too (fireballs, stone armor and path, jumps).
# Upgrades: longer, wider, longer-held absorbs, absorbs with their owner's upgrades (Epic,
# void.keep_upgrades) and absorbs kept for the whole round (Legendary, void.round_absorbs).

const ORDER = [4, 2, 1, 3] # Water first (its twins copy the rest), the jump last
const TWIN_JUMP = 160.0
## Seconds before the same snake's power can be absorbed again (one rock path or twin
## would otherwise be eaten over and over: absorbing recharges Punchi)
const ABSORB_LOCKOUT = 4.0

var field_left = 0.0
var held = {} # element -> {"uses": presses left (INF = the whole round), "source": player id}
var instances = {} # element -> its Power, created the first time it's absorbed
var lockouts = {} # "element:source" -> seconds before it can be absorbed again
var field: VoidField

func setup(p: Node2D) -> void:
	super.setup(p)
	field = VoidField.new()
	field.power = self
	player.add_child.call_deferred(field)

func activate() -> void:
	# Online, another machine's Void: a twin this press makes arrives later (twin_state),
	# so what it copies (fireball, stone armor) waits for it (remote_twin_arrived)
	twin_copies = []
	var makes_twins = held.has(4) and player.net_remote
	for element in ORDER:
		if held.has(element):
			_cast(element)
			if makes_twins and element in [1, 2]:
				twin_copies.append(element)
			if held.has(element) and held[element].uses != INF:
				held[element].uses -= 1
				if held[element].uses <= 0:
					held.erase(element)
	twin_copies_until = Time.get_ticks_msec() + TWIN_COPY_WAIT_MS
	field_left = stat("void.duration")
	activated.emit()

func field_active() -> bool:
	return field_left > 0.0

func radius() -> float:
	return stat("void.radius")

func holds(element) -> bool:
	return held.has(element)

func _process(delta):
	for key in lockouts.keys():
		lockouts[key] -= delta
		if lockouts[key] <= 0.0:
			lockouts.erase(key)
	if field_left > 0.0:
		field_left = max(field_left - delta, 0.0)
		if not player.net_remote and player.is_in_group("alivePlayers"):
			_scan()

# --- Absorbing ---

# What the open void touches: rivals' fireballs, circles of fire, rocks and twin heads
func _scan():
	var circle = CircleShape2D.new()
	circle.radius = radius()
	var query = PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0, player.global_position)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = 0xFFFFFFFF
	for hit in player.get_world_2d().direct_space_state.intersect_shape(query, 64):
		var area = hit.collider
		if not is_instance_valid(area) or area.is_queued_for_deletion():
			continue
		if area.is_in_group("fireballs"):
			var shooter = area.get_parent()
			if shooter != player and not area.expiring and "playerId" in shooter:
				absorb(1, shooter.playerId)
				area.expire(true)
		elif area is FireRing:
			if area.owner_id != player.playerId and area.owner_id != 0:
				absorb(1, area.owner_id)
		elif area.is_in_group("Fissures"):
			var earth = Fissure.owner_of(area)
			if earth != null and earth != player:
				absorb(2, earth.playerId)
		elif area.is_in_group("storm_arcs"):
			if area.owner_id != player.playerId and area.owner_id != 0:
				absorb(3, area.owner_id)
		elif area.is_in_group("twinHeads"):
			var water = area.get_parent()
			if water != player and "playerId" in water:
				absorb(4, water.playerId)

# Takes `element`'s power from snake `source_id`. whole_round: kept (and cast on every
# press) until the round ends; otherwise until it's cast (void.absorb_uses presses).
# Online it goes through NetSession, so every machine's copy of Void gets it.
func absorb(element, source_id, whole_round = false):
	if element < 1 or element > 4:
		return
	if lockouts.has("%d:%d" % [element, source_id]) and not whole_round:
		return
	var session = player.get_parent().get_node_or_null("NetSession") if player.get_parent() else null
	if session != null and SteamNet.is_online():
		session.send_void_absorb(player.playerId, element, source_id, whole_round, player.global_position)
	else:
		apply_absorb(element, source_id, whole_round)

func apply_absorb(element, source_id, whole_round = false):
	var lock_key = "%d:%d" % [element, source_id]
	if lockouts.has(lock_key) and not whole_round:
		return
	lockouts[lock_key] = ABSORB_LOCKOUT
	var keep = whole_round or stat("void.round_absorbs") >= 1.0 or (held.has(element) and held[element].uses == INF)
	var fresh = not held.has(element) or (keep and held[element].uses != INF)
	held[element] = {"uses": INF if keep else stat("void.absorb_uses"), "source": source_id}
	var power = _instance(element)
	power.stats_source = Global.player_stats.get(source_id) if stat("void.keep_upgrades") >= 1.0 else null
	player.reset_cooldown()
	if fresh:
		var color = Color(Global.playerColors[element])
		PowerFx.pulse(player.get_parent(), player, color)
		PowerFx.explosion(player.get_parent(), player.global_position, color, radius() * 0.6)
		if not player.net_remote:
			Global.add_stat(player.playerId, "void_absorbs")
			if keep:
				Global.add_stat(player.playerId, "void_round_absorbs")
			Global.note_highlight(player.playerId, "absorb", 2.5 if keep else 2.0)

func _instance(element) -> Power:
	if not instances.has(element):
		var power = Powers.create(element)
		add_child(power)
		power.setup(player)
		instances[element] = power
	return instances[element]

# --- Casting what it holds ---

func _cast(element):
	var power = _instance(element)
	if element == 4:
		# Online, another machine's Void: its twins arrive through NetSession (twin_state)
		if power.can_activate() and not player.net_remote:
			power.activate()
		return
	power.activate()
	# The water twins copy it
	for twin in _twins():
		match element:
			1:
				power.shoot_from(twin)
			2:
				power.armor_twin(twin)
			3:
				_twin_jump(twin)

## How long after the press a remote twin still counts as made by it
const TWIN_COPY_WAIT_MS = 1500
var twin_copies = []
var twin_copies_until = 0

# Online: a twin of this (remote) Void just showed up; if the press that made it also cast
# Fire or Earth, it copies them like the owner's twin did
func remote_twin_arrived(twin):
	if twin_copies.is_empty() or Time.get_ticks_msec() > twin_copies_until:
		return
	for element in twin_copies:
		match element:
			1:
				_instance(1).shoot_from(twin)
			2:
				_instance(2).armor_twin(twin)

# Its living twins (here, or the copies of another machine's twins online)
func _twins() -> Array:
	return player.get_children().filter(func(twin): return twin.is_in_group("twinHeads") and twin.alive)

# A twin's jump: straight ahead, kept inside the arena
func _twin_jump(twin):
	var start = twin.global_position
	var landing = start + Vector2.UP.rotated(twin.rotation) * TWIN_JUMP
	if player.left_limit_x != null:
		var margin = player.TELEPORT_WALL_MARGIN
		landing.x = clamp(landing.x, player.left_limit_x + margin, player.right_limit_x - margin)
		landing.y = clamp(landing.y, player.top_limit_y + margin, player.bottom_limit_y - margin)
	twin.global_position = landing
	twin.armor_time = max(twin.armor_time, 0.15)
	PowerFx.lightning(player.get_parent(), [[start, landing]], Color(Global.playerColors[player.playerId]))

# --- What the held powers do on their own ---

func should_ignore_collision(area: Area2D) -> bool:
	return instances.has(4) and instances[4].should_ignore_collision(area)

# Held twins save it like they save Water; a held Phoenix (with its owner's upgrades) too
func try_prevent_death() -> bool:
	for element in [4, 1]:
		if instances.has(element) and instances[element].try_prevent_death():
			return true
	return false

# Air's free second jump (Second Wind, with the Epic upgrade)
func is_recast_ready() -> bool:
	return instances.has(3) and instances[3].is_recast_ready()

func execute_recast() -> void:
	if instances.has(3):
		instances[3].execute_recast()

# --- AI ---
# Casts what it holds when that power's own AI would; opens the void when something it
# can eat is close (a rival's fireball, rock or twin)
const AI_REACH = 2.0

func ai_should_activate(direction: int) -> bool:
	for element in held:
		var power = _instance(element)
		if element != 4 and power.ai_should_activate(direction):
			return true
	if held.has(4) and instances[4].can_activate():
		return true
	var reach = radius() * AI_REACH
	for fireball in player.get_tree().get_nodes_in_group("fireballs"):
		if fireball.get_parent() != player and not fireball.expiring and fireball.global_position.distance_to(player.global_position) < reach:
			return true
	for twin in player.get_tree().get_nodes_in_group("twinHeads"):
		if twin.get_parent() != player and twin.global_position.distance_to(player.global_position) < reach:
			return true
	for rock in player.get_tree().get_nodes_in_group("Fissures"):
		if rock is Area2D and Fissure.owner_of(rock) != player and rock.global_position.distance_to(player.global_position) < radius():
			return true
	return false
