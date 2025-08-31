extends Node2D

# === BOARD / GAME CONFIG ===
const BASE_ROWS: int = 3
const BASE_COLS: int = 5
const MAX_ROWS: int = 9
const MAX_COLS: int = 9
const BG_COLOR: Color = Color(0.231, 0.152, 0.074)  # normalized RGB for #3B2713

const HOLE_RADIUS: float = 36.0
const HOLE_MIN_SPACING: float = HOLE_RADIUS * 2.25
const PLAY_AREA_POS: Vector2 = Vector2(100, 110)
const PLAY_AREA_SIZE: Vector2 = Vector2(600, 420)

# === ROUND CONFIG ===
const ROUND_TIME_SEC: int = 30
const BASE_TARGET_SCORE: int = 10
const TARGET_SCORE_GROWTH: int = 5
const INITIAL_HEARTS: int = 3
const INITIAL_COINS: int = 0
const MOLES_DEAL_DAMAGE: bool = false   # flip when you want escapes to hurt

# === PRELOADS ===
const ClickFX := preload("res://scripts/ClickFX.gd")
const Mallet := preload("res://scripts/Mallet.gd")

# === UI NODES ===
@onready var ui_layer: CanvasLayer = CanvasLayer.new()
@onready var ui: Control = Control.new()
@onready var label_top: Label = Label.new()
@onready var label_bottom: Label = Label.new()
@onready var replay_btn: Button = Button.new()
@onready var continue_btn: Button = Button.new()

# === STATE ===
var holes: Array[Hole] = []
var hearts: int = INITIAL_HEARTS
var coins: int = INITIAL_COINS

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var spawn_timer: Timer = Timer.new()
var round_timer: Timer = Timer.new()

var round_number: int = 1
var round_time_left: int = ROUND_TIME_SEC
var round_score: int = 0
var round_target: int = BASE_TARGET_SCORE

var mallet: Mallet
var game_over_label: Label = null

func _ready() -> void:
	randomize()
	rng.randomize()

	# --- UI root ---
	add_child(ui_layer)
	ui_layer.add_child(ui)
	ui.size = Vector2(800, 600)
	ui.anchor_right = 1
	ui.anchor_bottom = 1
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# --- HUD ---
	label_top.position = Vector2(16, 8)
	label_top.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(label_top)

	label_bottom.position = Vector2(16, 560)
	label_bottom.add_theme_color_override("font_color", Color(1, 0.9, 0.7))
	label_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(label_bottom)
	
	# --- Play ---
	var play_btn := Button.new()
	play_btn.text = "Play"
	play_btn.position = Vector2(360, 280)
	ui.add_child(play_btn)

	play_btn.pressed.connect(func():
		_start_game()
		play_btn.queue_free()   # remove play button once game starts
	)

	# --- Replay ---
	replay_btn.text = "Replay"
	replay_btn.visible = false
	replay_btn.position = Vector2(320, 300)
	ui.add_child(replay_btn)
	replay_btn.pressed.connect(_on_replay_pressed)

	# --- Continue ---
	continue_btn.text = "Continue"
	continue_btn.visible = false
	continue_btn.position = Vector2(420, 300)
	ui.add_child(continue_btn)
	continue_btn.pressed.connect(func() -> void:
		continue_btn.visible = false
		if game_over_label:
			game_over_label.queue_free()
			game_over_label = null
		_advance_round()
	)

	# --- Timers ---
	add_child(spawn_timer)
	spawn_timer.wait_time = 0.9
	spawn_timer.autostart = false
	round_timer.autostart = false
	spawn_timer.timeout.connect(_spawn_wave)

	add_child(round_timer)
	round_timer.wait_time = 1.0
	round_timer.one_shot = false
	round_timer.autostart = true
	round_timer.timeout.connect(_on_round_tick)

	# --- Build board ---
	_rebuild_board_for_round()

	# --- Mallet (mouse origin never hits; only head hitbox overlaps count) ---
	mallet = Mallet.new()
	mallet.texture = load("res://assets/mallet.png")  # set your art path
	add_child(mallet)
	mallet.z_index = 100

	_refresh_ui()
	queue_redraw()   # make sure _draw runs once at start

# ---------- Board building ----------

func _rows_for_round(n: int) -> int:
	return min(BASE_ROWS + int(floor(float(n - 1) / 2.0)), MAX_ROWS)

func _cols_for_round(n: int) -> int:
	return min(BASE_COLS + int(floor(float(n - 1) / 2.0)), MAX_COLS)

func _clear_holes() -> void:
	for h in holes:
		h.queue_free()
	holes.clear()

func _rebuild_board_for_round() -> void:
	_clear_holes()

	var rows: int = _rows_for_round(round_number)
	var cols: int = _cols_for_round(round_number)
	var target_count: int = rows * cols

	var placed: Array[Vector2] = []
	var tries: int = 0
	var max_tries: int = target_count * 50

	while placed.size() < target_count and tries < max_tries:
		tries += 1
		var p: Vector2 = PLAY_AREA_POS + Vector2(
			rng.randf_range(HOLE_RADIUS, PLAY_AREA_SIZE.x - HOLE_RADIUS),
			rng.randf_range(HOLE_RADIUS, PLAY_AREA_SIZE.y - HOLE_RADIUS)
		)
		var ok: bool = true
		for q in placed:
			if p.distance_to(q) < HOLE_MIN_SPACING:
				ok = false
				break
		if ok:
			placed.append(p)

	for pos in placed:
		var h: Hole = Hole.new()
		h.position = pos
		h.radius = HOLE_RADIUS
		# Do NOT connect click signals; mouse origin must not cause hits
		add_child(h)
		holes.append(h)

# ---------- HUD ----------

func _refresh_ui() -> void:
	var hearts_str := ""
	for i in range(hearts):
		hearts_str += "♥"
	label_top.text = "Round: %d  |  Time: %02d  |  Score: %d/%d   |   HP: %s   Coins: %d" % [
		round_number, round_time_left, round_score, round_target, hearts_str, coins
	]
	label_bottom.text = "Hit with mallet head only (mouse origin doesn’t hit)"

# ---------- Spawning ----------

func _spawn_wave() -> void:
	if hearts <= 0:
		return
	if holes.is_empty():
		return

	var empty_holes: Array[Hole] = []
	for h in holes:
		if not h.has_mole():
			empty_holes.append(h)
	if empty_holes.is_empty():
		return

	var count: int = min(rng.randi_range(1, 2), empty_holes.size())

	for i in range(count):
		var idx: int = rng.randi_range(0, empty_holes.size() - 1)
		var target: Hole = empty_holes[idx]
		empty_holes.remove_at(idx)

		var mole: Mole = Mole.new()
		add_child(mole)
		target.accept_mole(mole)

		mole.pop_up(rng.randf_range(0.7, 1.2))

		mole.hit.connect(func() -> void:
			coins += 1
			round_score += 1
			_refresh_ui()
		)
		mole.escaped.connect(func() -> void:
			if MOLES_DEAL_DAMAGE:
				hearts -= 1
				if hearts <= 0:
					_game_over_with_reason("Out of health")
			_refresh_ui()
		)

# ---------- Round flow ----------

func _on_round_tick() -> void:
	if hearts <= 0:
		return
	round_time_left -= 1
	_refresh_ui()
	if round_time_left <= 0:
		_end_round()

func _end_round() -> void:
	spawn_timer.stop()
	if round_score >= round_target:
		_show_round_result(true)
	else:
		_game_over_with_reason("Not enough points")

func _advance_round() -> void:
	round_number += 1
	round_target = BASE_TARGET_SCORE + (round_number - 1) * TARGET_SCORE_GROWTH
	round_time_left = ROUND_TIME_SEC
	round_score = 0
	_rebuild_board_for_round()
	_refresh_ui()
	spawn_timer.start()

func _show_round_result(success: bool) -> void:
	if game_over_label == null:
		game_over_label = Label.new()
		game_over_label.position = Vector2(160, 220)
		game_over_label.scale = Vector2(1.2, 1.2)
		game_over_label.add_theme_color_override(
			"font_color",
			Color(0.6, 1.0, 0.6) if success else Color(1, 0.6, 0.6)
		)
		ui.add_child(game_over_label)

	if success:
		game_over_label.text = "Round %d cleared!\nScore: %d / %d\nClick Continue." % [
			round_number, round_score, round_target
		]
		continue_btn.visible = true
	else:
		_game_over()

# ---------- Input ----------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if mallet and not mallet.smashing:
			mallet.smash()

			# Only the mallet head hitbox can score hits
			var hit_any: bool = false
			var hits: Array[Hole] = mallet.overlapping_holes()
			for h in hits:
				if h.mole:
					h.mole.receive_hit()
					hit_any = true

			# Click FX at the mallet head
			var fx: ClickFX = ClickFX.new()
			fx.position = mallet.head_global_pos()
			fx.color = Color(0.6, 1.0, 0.6) if hit_any else Color(1.0, 0.55, 0.25)
			add_child(fx)

			if hit_any:
				_thump()

# ---------- FX / Game Over ----------

func _thump() -> void:
	var tw: Tween = get_tree().create_tween()
	tw.tween_property(self, "scale", Vector2(1.02, 1.02), 0.05)
	tw.tween_property(self, "scale", Vector2(1, 1), 0.06)

func _game_over_with_reason(reason: String) -> void:
	if game_over_label == null:
		game_over_label = Label.new()
		game_over_label.position = Vector2(160, 220)
		game_over_label.scale = Vector2(1.2, 1.2)
		game_over_label.add_theme_color_override("font_color", Color(1, 0.6, 0.6))
		ui.add_child(game_over_label)
	game_over_label.text = "Game Over! (%s)\nCoins: %d" % [reason, coins]
	_game_over()

func _game_over() -> void:
	spawn_timer.stop()
	replay_btn.visible = true

func _on_replay_pressed() -> void:
	_reset_game()

func _reset_game() -> void:
	hearts = INITIAL_HEARTS
	coins = INITIAL_COINS
	round_number = 1
	round_time_left = ROUND_TIME_SEC
	round_score = 0
	round_target = BASE_TARGET_SCORE

	if game_over_label:
		game_over_label.queue_free()
		game_over_label = null
	replay_btn.visible = false
	continue_btn.visible = false

	_clear_holes()
	_rebuild_board_for_round()

	_refresh_ui()
	if spawn_timer.is_stopped():
		spawn_timer.start()
	if round_timer.is_stopped():
		round_timer.start()

func _start_game() -> void:
	# Reset state
	hearts = INITIAL_HEARTS
	coins = INITIAL_COINS
	round_number = 1
	round_time_left = ROUND_TIME_SEC
	round_score = 0
	round_target = BASE_TARGET_SCORE

	_clear_holes()
	_rebuild_board_for_round()
	_refresh_ui()

	# Start timers fresh
	spawn_timer.start(spawn_timer.wait_time)
	round_timer.start(round_timer.wait_time)

	# Force first spawn right away so you see a mole immediately
	call_deferred("_spawn_wave")

func _draw() -> void:
	# Fill the entire viewport with the background color
	var viewport_size: Vector2 = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, viewport_size), BG_COLOR, true)
