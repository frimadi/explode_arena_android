extends Node2D
# Tes awal: kotak yang bergerak.
# Di HP: sentuh/geser layar, kotak mengikuti jari.
# Di laptop: tombol panah atau klik mouse.

const SPEED := 400.0
const SIZE := 64.0

var pos := Vector2(640, 360)
var target = null  # Vector2 atau null


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		target = event.position
	elif event is InputEventScreenDrag:
		target = event.position
	elif event is InputEventScreenTouch and not event.pressed:
		target = null


func _process(delta: float) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if dir != Vector2.ZERO:
		target = null
		pos += dir * SPEED * delta
	elif target != null:
		var to_target: Vector2 = target - pos
		if to_target.length() > 6.0:
			pos += to_target.normalized() * SPEED * delta
	pos = pos.clamp(Vector2(SIZE / 2, SIZE / 2), Vector2(1280 - SIZE / 2, 720 - SIZE / 2))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("1e2a38"))
	draw_rect(Rect2(pos - Vector2(SIZE, SIZE) / 2, Vector2(SIZE, SIZE)), Color("ffb703"))
