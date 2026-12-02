extends Node

signal achievement_unlocked(ach_data: Dictionary)
signal stats_updated

const SAVE_PATH = "user://career_stats.json"

# Definición de todos los logros
const DEFINITIONS: Array[Dictionary] = [
	# --- 4 DE GANAR CON CADA ELEMENTO ---
	{"id": "win_fire", "name": "Llama Suprema", "desc": "Gana una partida completa con Fuego.", "color": Color(1.0, 0.3, 0.1)},
	{"id": "win_earth", "name": "Titán de Roca", "desc": "Gana una partida completa con Tierra.", "color": Color(0.95, 0.75, 0.2)},
	{"id": "win_air", "name": "Señor del Viento", "desc": "Gana una partida completa con Aire.", "color": Color(0.1, 0.7, 1.0)},
	{"id": "win_water", "name": "Marea Imparable", "desc": "Gana una partida completa con Agua.", "color": Color(0.0, 0.9, 0.6)},

	# --- 4 DE SALVADAS Y BAJAS ELEMENTALES ---
	{"id": "save_earth", "name": "Piel de Acero", "desc": "Sobrevive a un choque mortal gracias a la armadura de Tierra.", "color": Color(0.95, 0.75, 0.2)},
	{"id": "save_air", "name": "Reflejos de Rayo", "desc": "Sálvate teletransportándote con Aire justo antes de chocar.", "color": Color(0.1, 0.7, 1.0)},
	{"id": "save_water", "name": "Segunda Oportunidad", "desc": "Revive dentro de uno de tus clones al morir con Agua.", "color": Color(0.0, 0.9, 0.6)},
	{"id": "kill_fire", "name": "Piromancia Letal", "desc": "Elimina a una serpiente rival con tu Bola de Fuego o Incendio.", "color": Color(1.0, 0.3, 0.1)},

	# --- SINERGIA Y KILLER ---
	{"id": "use_synergy", "name": "Alquimia Elemental", "desc": "Activa un poder de sinergia o combinación elemental.", "color": Color(0.85, 0.4, 1.0)},
	{"id": "match_killer", "name": "El Killer", "desc": "Sé el mayor asesino de una partida con al menos 3 bajas.", "color": Color(1.0, 0.2, 0.4)},

	# --- EXTRAS ---
	{"id": "all_elements", "name": "Avatar Elemental", "desc": "Consigue al menos 1 victoria con cada uno de los 4 elementos.", "color": Color(1.0, 0.85, 0.2)},
	{"id": "win_streak_3", "name": "Racha Imparable", "desc": "Gana 3 partidas seguidas.", "color": Color(1.0, 0.6, 0.1)},
	{"id": "survivor_60", "name": "Superviviente", "desc": "Sobrevive 60 segundos seguidos en una sola ronda.", "color": Color(0.4, 1.0, 0.5)},
	{"id": "shroom_lover", "name": "Recolector", "desc": "Come 25 hongos en total.", "color": Color(0.8, 0.5, 1.0)},
]

# Estadísticas persistentes
var data: Dictionary = {
	"unlocked": {}, # id -> true
	"wins_by_element": {"1": 0, "2": 0, "3": 0, "4": 0, "5": 0},
	"total_time_played": 0.0,
	"best_survival_time": 0.0,
	"best_kills_in_match": 0,
	"total_kills": 0,
	"total_deaths": 0,
	"current_win_streak": 0,
	"best_win_streak": 0,
	"matches_played": 0,
	"earth_saves": 0,
	"air_saves": 0,
	"water_saves": 0,
	"fire_kills": 0,
	"synergies_used": 0,
	"shrooms_eaten": 0,
}

# Variables de la ronda/partida actual
var tracking_round: bool = false
var current_round_time: float = 0.0
var match_kills: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
var _earth_save_cooldown: float = 0.0

# Capa de notificación emergente
var toast_layer: CanvasLayer = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_data()
	_crear_toast_layer()

func _process(delta: float) -> void:
	if _earth_save_cooldown > 0.0:
		_earth_save_cooldown -= delta

	if tracking_round and not get_tree().paused:
		data.total_time_played += delta
		current_round_time += delta
		if current_round_time > data.best_survival_time:
			data.best_survival_time = current_round_time
		if current_round_time >= 60.0:
			unlock("survivor_60")

# --- CONTROL DE RONDAS Y PARTIDAS ---

func start_round() -> void:
	current_round_time = 0.0
	tracking_round = true

func stop_round() -> void:
	tracking_round = false
	save_data()

func start_new_match() -> void:
	match_kills = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}

func record_match_win(winner_element: int, is_human: bool) -> void:
	stop_round()
	data.matches_played += 1

	if is_human:
		var key = str(winner_element)
		data.wins_by_element[key] = int(data.wins_by_element.get(key, 0)) + 1
		data.current_win_streak = int(data.current_win_streak) + 1
		if data.current_win_streak > data.best_win_streak:
			data.best_win_streak = data.current_win_streak

		match winner_element:
			1: unlock("win_fire")
			2: unlock("win_earth")
			3: unlock("win_air")
			4: unlock("win_water")

		# Chequear Avatar Elemental (ganar con los 4)
		var w = data.wins_by_element
		if int(w.get("1", 0)) > 0 and int(w.get("2", 0)) > 0 and int(w.get("3", 0)) > 0 and int(w.get("4", 0)) > 0:
			unlock("all_elements")

		if data.current_win_streak >= 3:
			unlock("win_streak_3")
	else:
		# Si ganó un bot o un jugador remoto, se corta tu racha de victorias
		data.current_win_streak = 0

	# Chequear Killer de la partida
	var top_id = -1
	var top_kills = 0
	for id in match_kills.keys():
		if match_kills[id] > top_kills:
			top_kills = match_kills[id]
			top_id = id

	if top_kills > data.best_kills_in_match:
		data.best_kills_in_match = top_kills
	if top_id == winner_element and top_kills >= 3 and is_human:
		unlock("match_killer")

	save_data()
	stats_updated.emit()
func record_match_loss() -> void:
	data.current_win_streak = 0
	save_data()

# --- EVENTOS ELEMENTALES ---

func record_kill(killer_id: int, is_fire_power: bool = false) -> void:
	if killer_id > 0:
		match_kills[killer_id] = match_kills.get(killer_id, 0) + 1
		if match_kills[killer_id] > data.best_kills_in_match:
			data.best_kills_in_match = match_kills[killer_id]
		if match_kills[killer_id] >= 3:
			unlock("match_killer")
	data.total_kills += 1
	if is_fire_power:
		data.fire_kills += 1
		unlock("kill_fire")
	save_data()

func record_death() -> void:
	data.total_deaths += 1

func record_earth_save() -> void:
	if _earth_save_cooldown > 0.0:
		return
	_earth_save_cooldown = 0.8 # Evita contar múltiples veces en un mismo roce
	data.earth_saves += 1
	unlock("save_earth")
	save_data()

func record_air_save() -> void:
	data.air_saves += 1
	unlock("save_air")
	save_data()

func record_water_save() -> void:
	data.water_saves += 1
	unlock("save_water")
	save_data()

func record_synergy_used() -> void:
	data.synergies_used += 1
	unlock("use_synergy")
	save_data()

func record_shroom_eaten() -> void:
	data.shrooms_eaten += 1
	if data.shrooms_eaten >= 25:
		unlock("shroom_lover")

# --- DESBLOQUEO Y NOTIFICACIÓN FLOTANTE ---

func is_unlocked(id: String) -> bool:
	return data.unlocked.get(id, false)

func unlock(id: String) -> void:
	if is_unlocked(id):
		return
	data.unlocked[id] = true
	save_data()
	for def in DEFINITIONS:
		if def.id == id:
			achievement_unlocked.emit(def)
			_mostrar_toast(def)
			break

func _crear_toast_layer() -> void:
	toast_layer = CanvasLayer.new()
	toast_layer.layer = 130
	add_child(toast_layer)

func _mostrar_toast(def: Dictionary) -> void:
	var screen = get_viewport().get_visible_rect().size
	var panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(320, 74)
	panel.position = Vector2(screen.x + 20, 20)
	toast_layer.add_child(panel)

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var vbox = VBoxContainer.new()
	margin.add_child(vbox)

	var lbl_top = Label.new()
	lbl_top.text = "LOGRO DESBLOQUEADO"
	lbl_top.modulate = def.color
	lbl_top.add_theme_font_size_override("font_size", 14)
	vbox.add_child(lbl_top)

	var lbl_name = Label.new()
	lbl_name.text = def.name
	lbl_name.add_theme_font_size_override("font_size", 18)
	vbox.add_child(lbl_name)

	var target_x = screen.x - 340
	var tw = create_tween()
	tw.tween_property(panel, "position:x", target_x, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.0)
	tw.tween_property(panel, "position:x", screen.x + 20, 0.4)
	tw.tween_callback(panel.queue_free)

# --- GUARDADO EN DISCO ---

func save_data() -> void:
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))

func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			for k in parsed.keys():
				if data.has(k):
					data[k] = parsed[k]

func format_time(seconds: float) -> String:
	var total = int(seconds)
	var hrs = total / 3600
	var mins = (total % 3600) / 60
	var secs = total % 60
	if hrs > 0:
		return "%02d:%02d:%02d" % [hrs, mins, secs]
	return "%02d:%02d" % [mins, secs]
