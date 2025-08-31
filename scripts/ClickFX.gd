class_name ClickFX
extends Node2D

var color: Color = Color(0.7, 1.0, 0.6)   # default greenish
var life: float = 0.18                    # seconds
var t: float = 0.0

func _process(delta: float) -> void:
	t += delta
	if t >= life:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var k: float = clamp(t / life, 0.0, 1.0)
	var radius: float = lerp(6.0, 34.0, k)
	var alpha: float = lerp(0.9, 0.0, k)
	var ring_color: Color = Color(color.r, color.g, color.b, alpha)
	# outer ring
	draw_circle(Vector2.ZERO, radius, ring_color)
	# thin outline
	draw_arc(Vector2.ZERO, radius + 2.0, 0.0, TAU, 24, ring_color.darkened(0.25), 2.0)
