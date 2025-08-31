class_name Mallet
extends Node2D

@export var texture: Texture2D
@export var head_offset: Vector2 = Vector2(-120, -80)   # from mouse origin (bottom-right) to head center
@export var head_radius: float = 40.0                   # size of head hit area
@export var smash_shift: float = 12.0                   # pixels to nudge left on smash

# Debug crosshair at the mouse origin
@export var show_mouse_marker: bool = true
@export var mouse_marker_radius: float = 6.0
@export var mouse_marker_color: Color = Color(0.15, 0.85, 0.95, 0.9)

const SPRITE_SCALE: float = 0.3

@onready var sprite: Sprite2D = Sprite2D.new()
@onready var hit_area: Area2D = Area2D.new()
@onready var hit_shape: CollisionShape2D = CollisionShape2D.new()

var smashing: bool = false   # prevents a new smash until the current one finishes

func _ready() -> void:
	z_index = 1000
	z_as_relative = false          # use global z (ignore parent sorting / YSort)

	sprite.z_index = 1000
	sprite.z_as_relative = false
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)

	# --- Sprite setup: anchor bottom-right of the mallet at the node origin (mouse) ---
	add_child(sprite)
	symbolic_set_sprite_anchor_bottom_right()

	# --- Head hitbox (relative to mouse origin / bottom-right) ---
	add_child(hit_area)
	hit_area.monitoring = true
	hit_area.monitorable = false
	hit_area.collision_layer = 0
	hit_area.collision_mask = 1  # detect Holes on layer 1 only

	var circle := CircleShape2D.new()
	circle.radius = head_radius
	hit_shape.shape = circle
	hit_shape.position = head_offset
	hit_area.add_child(hit_shape)

func symbolic_set_sprite_anchor_bottom_right() -> void:
	sprite.centered = false
	if texture:
		sprite.texture = texture
		# Use top-left pivot inside the sprite, then place top-left so bottom-right lands at (0,0)
		sprite.offset = Vector2(0, 0)
		var tex_size := Vector2(texture.get_width(), texture.get_height())
		var scaled_size := tex_size * SPRITE_SCALE
		sprite.position = -scaled_size
	else:
		sprite.position = Vector2.ZERO
	sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	sprite.rotation_degrees = 0.0

func _process(_dt: float) -> void:
	global_position = get_global_mouse_position()
	if show_mouse_marker:
		queue_redraw()

func _draw() -> void:
	if show_mouse_marker:
		var r := mouse_marker_radius
		var c := mouse_marker_color
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, c, 2.0)
		draw_line(Vector2(-r, 0), Vector2(r, 0), c, 2.0)
		draw_line(Vector2(0, -r), Vector2(0, r), c, 2.0)

func head_global_pos() -> Vector2:
	return to_global(head_offset)

func overlapping_holes() -> Array[Hole]:
	var out: Array[Hole] = []
	for a in hit_area.get_overlapping_areas():
		if a is Hole:
			out.append(a)
	return out

func smash() -> void:
	if smashing:
		return
	smashing = true

	# Move the sprite graphic AND the head hitbox together
	var base_pos: Vector2 = sprite.position
	var base_hit_offset: Vector2 = head_offset

	var hit_pos: Vector2 = base_pos + Vector2(-smash_shift, 0)
	var hit_offset: Vector2 = base_hit_offset + Vector2(-smash_shift, 0)

	var overshoot_pos: Vector2 = base_pos + Vector2(smash_shift * 0.3, 0)
	var overshoot_offset: Vector2 = base_hit_offset + Vector2(smash_shift * 0.3, 0)

	var tw: Tween = get_tree().create_tween()
	# Phase 1: jab left
	tw.tween_property(sprite, "position", hit_pos, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(hit_shape, "position", hit_offset, 0.06)
	# Phase 2: overshoot right
	tw.tween_property(sprite, "position", overshoot_pos, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(hit_shape, "position", overshoot_offset, 0.08)
	# Phase 3: settle
	tw.tween_property(sprite, "position", base_pos, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(hit_shape, "position", base_hit_offset, 0.10)

	tw.finished.connect(func():
		smashing = false)

func _exit_tree() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
