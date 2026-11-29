extends Node2D
class_name SnakeOverlay

# Drawn over a snake:
# - Punchi's ring around the head: it fills up while the power recharges and lights up,
#   breathing, once it's ready (none while electrocuted)
# - accessibility aids (Options > Accessibility, both off by default):
#   - nameplate: its player's name, small, under the head (over it while heading down)
#   - direction arrow: a small chevron a little ahead of the head, lit while Punchi is
#     ready and dim while it recharges
# Hidden while the snake is dead, an ember or hiding its head (Earth's rocky path).

const FONT = preload("res://assets/jorge-resources/Game Selection/Odin Rounded - Bold.otf")
const NAME_SIZE = 17
const NAME_OFFSET = 24.0
const ARROW_DISTANCE = 26.0
const RING_RADIUS = 17.0

var time = 0.0

var snake: Node2D
var label = ""
var color = Color.WHITE

func _ready():
	snake = get_parent()
	top_level = true
	z_index = 25
	label = Global.player_name(snake.playerId)
	color = Color(Global.playerColors[snake.playerId])

func _process(delta):
	time += delta
	global_position = snake.global_position
	visible = snake.is_in_group("alivePlayers") and snake.get_node("HeadSprite").visible
	queue_redraw()

# 0..1 how far the power has recharged (1 = ready)
func _charge() -> float:
	if snake.powerAvailable:
		return 1.0
	var timer = snake.get_node_or_null("CooldownTimer")
	if timer == null or timer.is_stopped() or timer.wait_time <= 0.0:
		return 0.0
	return clampf(1.0 - timer.time_left / timer.wait_time, 0.0, 1.0)

func _draw():
	var ready = snake.powerAvailable and snake.shocked_time <= 0
	var pulse = 0.5 + 0.5 * sin(time * 5.0)
	if snake.shocked_time <= 0:
		var charge = _charge()
		if ready:
			# Ready: a bright ring, breathing
			draw_arc(Vector2.ZERO, RING_RADIUS, 0, TAU, 40, Color(0, 0, 0, 0.45), 5.5, true)
			draw_arc(Vector2.ZERO, RING_RADIUS, 0, TAU, 40, Color(color.lightened(0.45), 0.75 + 0.25 * pulse), 3.0, true)
			draw_arc(Vector2.ZERO, RING_RADIUS + 3.5, 0, TAU, 40, Color(color, 0.18 + 0.2 * pulse), 3.0, true)
		else:
			# Recharging: a faint track that fills up clockwise from the front
			draw_arc(Vector2.ZERO, RING_RADIUS, 0, TAU, 40, Color(0, 0, 0, 0.25), 3.0, true)
			if charge > 0.0:
				var start = snake.global_rotation - PI / 2
				draw_arc(Vector2.ZERO, RING_RADIUS, start, start + TAU * charge, 40, Color(color, 0.45), 2.0, true)
	if Global.direction_arrow:
		var forward = Vector2.UP.rotated(snake.global_rotation)
		var side = forward.orthogonal()
		var tip = forward * (ARROW_DISTANCE + 7)
		var base = forward * ARROW_DISTANCE
		var arrow = PackedVector2Array([base + side * 6, tip, base - side * 6])
		draw_polyline(arrow, Color(0, 0, 0, 0.5), 5.0, true)
		if ready:
			# Lit while Punchi is ready
			draw_colored_polygon(PackedVector2Array([base + side * 6, tip, base - side * 6, base + forward * 2]), Color(color.lightened(0.45), 0.5 + 0.3 * pulse))
			draw_polyline(arrow, Color(color.lightened(0.6), 1.0), 3.0, true)
		else:
			draw_polyline(arrow, Color(color.lightened(0.3), 0.4), 2.5, true)
	if Global.nameplates:
		var width = FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
		# Under the head, or over it while heading down (out of the arrow's way)
		var below = Vector2.UP.rotated(snake.global_rotation).y < 0.3
		var at = Vector2(-width / 2, NAME_OFFSET + NAME_SIZE * 0.5 if below else -NAME_OFFSET)
		draw_string_outline(FONT, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, 5, Color(0, 0, 0, 0.75))
		draw_string(FONT, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, Color(color.lightened(0.45), 0.9))
