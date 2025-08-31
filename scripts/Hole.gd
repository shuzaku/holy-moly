class_name Hole
extends Area2D

@export var radius: float = 36.0
@export var z_below_moles: int = 10
@export var texture: Texture2D = preload("res://assets/hole.png")  # <-- update path if needed

var mole: Mole = null
@onready var sprite: Sprite2D = Sprite2D.new()

func _ready() -> void:
	input_pickable = false
	collision_layer = 1
	collision_mask = 0
	z_index = z_below_moles

	# Visual sprite
	add_child(sprite)
	if texture:
		sprite.texture = texture
		sprite.centered = true

		# --- typed scaling to fit ~diameter = 2*radius ---
		var tex_w: float = float(texture.get_width())
		var tex_h: float = float(texture.get_height())
		var base_size: float = (tex_w if tex_w > tex_h else tex_h)  # max but typed
		var scale_factor: float = (radius * 2.0) / base_size
		sprite.scale = Vector2(scale_factor, scale_factor)

	# Collision shape for overlaps
	var cs: CollisionShape2D = CollisionShape2D.new()
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = radius
	cs.shape = circle
	add_child(cs)

func has_mole() -> bool:
	return mole != null

func accept_mole(m: Mole) -> void:
	mole = m
	mole.global_position = global_position + Vector2(0, -radius * 0.5)
	m.attach_to(self)

func detach_mole() -> void:
	mole = null
