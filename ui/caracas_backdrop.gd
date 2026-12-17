extends Control
## Franja del Ávila al atardecer. Se dibuja detrás del distrito, sin mover la cámara.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	for i in 80:
		var tone := Color("eb8b67").lerp(Color("ffda94"), i / 80.0)
		draw_rect(Rect2(0, h * i / 320.0, w, h / 320.0 + 1), tone)
	var sun := Vector2(w * 0.81, h * 0.155)
	draw_circle(sun, 88, Color("ffefa52a"))
	draw_circle(sun, 59, Color("fff2c1"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for layer in 3:
		var ridge := PackedVector2Array([Vector2(0, h)])
		for i in 121:
			var x := i / 120.0
			var y := 0.16 + layer * 0.048 + sin(x * 19 + layer) * 0.045
			y += sin(x * 48 - layer) * 0.012 + rng.randf_range(-0.009, 0.009)
			ridge.append(Vector2(w * x, h * y))
		ridge.append(Vector2(w, h))
		draw_colored_polygon(ridge, [Color("c47762"), Color("785964"), Color("394456")][layer])
	for i in range(0, int(w), 16):
		var roof := h * rng.randf_range(0.205, 0.32)
		draw_rect(Rect2(i, roof, 17, h - roof), Color("263847"))
		for j in 3:
			if rng.randf() > 0.5:
				draw_rect(Rect2(i + 4, roof + 5 + j * 6, 7, 2), Color("eeac6d"))
	for i in 100:
		var tone := Color("263847").lerp(Color("0b1924"), i / 100.0)
		draw_rect(Rect2(0, h * (0.32 + i * 0.0068), w, h * 0.0068 + 1), tone)
