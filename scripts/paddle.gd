class_name Paddle
extends Node2D

var size := Vector2(150, 24)
var target_x := 360.0
var min_x := 0.0
var max_x := 720.0
var move_speed := 4000.0
var color := Color(0.3, 0.8, 1.0)

func _process(delta: float) -> void:
	var half := size.x / 2.0
	var tx: float = clamp(target_x, min_x + half, max_x - half)
	position.x = move_toward(position.x, tx, move_speed * delta)

func _draw() -> void:
	draw_rect(Rect2(-size / 2.0, size), color)

func set_width(w: float) -> void:
	size.x = w
	queue_redraw()
