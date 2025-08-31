class_name Mole
extends Node2D

signal hit
signal escaped

# --- Visual ---
@export var texture: Texture2D = preload("res://assets/mole.png") # update to your path
@export var sprite_scale: float = 0.5
@export var sprite_offset: Vector2 = Vector2(-10, 12)   # move sprite down a bit
@export var z_above_holes: int = 50

# --- Lifetime / state ---
@export var pop_up_time: float = 1.0   # default lifetime if none passed to pop_up()
var _hole: Hole = null
var _up: bool = false
var _timer: Timer = Timer.new()

@onready var sprite: Sprite2D = Sprite2D.new()

func _ready() -> void:
	# Visual
	add_child(sprite)
	sprite.centered = true
	if texture:
		sprite.texture = texture
	sprite.scale = Vector2(sprite_scale, sprite_scale)
	sprite.position = sprite_offset    # shift downward
	sprite.z_index = z_above_holes
	z_index = z_above_holes
	visible = false

	# Lifetime timer
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_on_timeout)

func attach_to(hole: Hole) -> void:
	_hole = hole
	z_index = z_above_holes
	sprite.z_index = z_above_holes

func pop_up(lifetime: float = -1.0) -> void:
	var lt := lifetime if lifetime > 0.0 else pop_up_time
	lt = max(0.05, lt)

	_up = true
	visible = true

	# tiny "rise" effect
	var base_pos := position
	position = base_pos + Vector2(0, 6)
	var t := get_tree().create_tween()
	t.tween_property(self, "position", base_pos, 0.10)

	_timer.start(lt)

func receive_hit() -> void:
	if not _up:
		return
	_up = false
	emit_signal("hit")
	if _hole:
		_hole.detach_mole()
	queue_free()

func _on_timeout() -> void:
	if _up:
		_up = false
		emit_signal("escaped")
		if _hole:
			_hole.detach_mole()
		queue_free()

func is_up() -> bool:
	return _up
