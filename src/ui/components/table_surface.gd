@tool
extends TextureRect

## Fine woven felt and a quiet stitched edge. No per-frame work or moving backdrop.
func _ready() -> void:
	resized.connect(queue_redraw)

func _draw() -> void:
	for y in range(0, int(size.y), 8):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.018))
	for x in range(0, int(size.x), 8):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0, 0, 0, 0.025))
	for x in [16.0, size.x - 16.0]:
		for y in range(24, int(size.y - 24), 18):
			draw_line(Vector2(x, y), Vector2(x, y + 6), Color(1, 0.83, 0.54, 0.14), 1.0, true)
