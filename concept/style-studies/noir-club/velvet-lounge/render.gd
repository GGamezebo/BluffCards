extends SceneTree

# Offline portrait study. Render six transparent UI states for the interactive preview.
const DIR := "res://concept/style-studies/noir-club/velvet-lounge/"
const GOLD := Color("f2ce89")
const IVORY := Color("f7efdb")
const INK := Color("241508")
const X := [184, 470, 756]
const Y := [802, 928]

var surface: Node2D
var bg: Sprite2D
var selected := 2
var rewards: Array
var sans: Font = load("res://assets/fonts/Nunito-Bold.ttf")
var serif: Font = load("res://src/ui/theme/noir_theme.tres").get_font("font", "NoirWindowTitle")
var wreath: Texture2D = load("res://assets/art/noir/halls/laurel.svg")
var coin: Texture2D = load("res://assets/art/icons/chip.svg")
var crown: Texture2D = load("res://assets/art/icons/crown.svg")

func _initialize() -> void:
	render.call_deferred()

func render() -> void:
	rewards = JSON.parse_string(FileAccess.get_file_as_string(DIR + "prizes.json"))
	var vp := SubViewport.new()
	vp.size = Vector2i(941, 1672)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	bg = Sprite2D.new()
	bg.centered = false
	bg.texture = ImageTexture.create_from_image(Image.load_from_file(DIR + "club.png"))
	vp.add_child(bg)
	surface = Node2D.new()
	vp.add_child(surface)
	surface.draw.connect(paint)
	for i in 6:
		selected = i
		bg.hide()
		surface.queue_redraw()
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_webp(DIR + "fee%d.webp" % i, true)
		if i in [2, 5]:
			bg.show()
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("res://build/lounge-%d.png" % i)
	vp.queue_free()
	quit()

func lettering(x: float, y: float, value: String, size: int, color: Color, font: Font = sans) -> void:
	var span := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var at := Vector2(x - span.x * 0.5, y + (font.get_ascent(size) - font.get_descent(size)) * 0.5).round()
	if color != INK:
		surface.draw_string(font, at + Vector2(1, 3), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0,0,0,0.8))
	surface.draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func plate(pos: Vector2, width: float, height: float, lit: bool) -> void:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(24)
	box.corner_detail = 14
	box.set_border_width_all(2)
	box.bg_color = Color("f2cd89") if lit else Color("021524a8")
	box.border_color = Color("ffe4a7") if lit else Color("c6b28c70")
	box.shadow_size = 15 if lit else 5
	box.shadow_color = Color("edb25422") if lit else Color("00000030")
	box.shadow_offset = Vector2(0,3)
	var bounds := Rect2(pos - Vector2(width,height)*0.5,Vector2(width,height))
	surface.draw_style_box(box,bounds)
	if lit:
		var path := PackedVector2Array()
		var colors := PackedColorArray()
		var radius := 22.0
		for corner in 4:
			var angle := corner * PI / 2
			var axis := Vector2.from_angle(angle + PI / 4).sign()
			var center := pos + axis * (bounds.size / 2 - Vector2.ONE * 24)
			for i in 17:
				var point := center + Vector2.from_angle(angle + PI * i / 32.0) * radius
				path.append(point)
				var fraction := (point.y - bounds.position.y) / height
				colors.append(Color("ffe6ac").lerp(Color("e3ad5e"), fraction))
		surface.draw_polygon(path,colors)

func stripe(y: float, alpha: float) -> void:
	var color := Color(GOLD,alpha)
	surface.draw_line(Vector2(74,y),Vector2(866,y),color,1.6,true)

func paint() -> void:
	lettering(470, 81, "Синий бархат", 60, IVORY, serif)
	lettering(470, 155, "ОТБОР   6     →     ФИНАЛ   4", 28, GOLD)
	for x in [80,861]:
		surface.draw_circle(Vector2(x, 95), 43, Color("e1c28d9f"), false, 2, true)
	lettering(80, 89, "‹", 64, GOLD, serif)
	lettering(861, 93, "i", 40, GOLD, serif)
	for i in 6:
		var pos := Vector2(X[i%3], Y[i/3])
		var chosen := i == selected
		plate(pos,268,108,chosen)
		var label := Cards.chips(int(rewards[i].fee)) if i else "Бесплатно"
		var tint := INK if chosen else IVORY
		if i:
			var offset := sans.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,43).x * 0.5
			var center := pos - Vector2(offset+8,1)
			var rim := Color("78481f") if chosen else GOLD
			surface.draw_circle(center,17,rim,false,2.5,true)
			surface.draw_circle(center,10,rim,false,1.5,true)
			for k in 8:
				var v := Vector2.from_angle(k*PI/4)
				surface.draw_line(center+12*v,center+16*v,rim,5,true)
		lettering(pos.x + (26 if i else 0), pos.y - 2, label, 43 if i else 37, tint)
	lettering(185, 1051, "Место", 34, GOLD)
	surface.draw_texture_rect(coin, Rect2(384,1032,38,38), false)
	lettering(498, 1051, "Фишки", 34, GOLD)
	surface.draw_texture_rect(crown, Rect2(659,1032,38,38), false, GOLD)
	lettering(783, 1051, "Престиж", 34, GOLD)
	stripe(1093,0.64)
	for i in 4:
		var y := 1139 + i * 88
		var row: Dictionary = rewards[selected].places[i]
		var net := int(row.net)
		var points := int(row.prestige)
		var color := GOLD if i == 0 else IVORY
		if i < 3:
			var metal: Color = [GOLD,Color("c6d9ec"),Color("e7995d")][i]
			surface.draw_texture_rect(wreath,Rect2(130,y-30,110,58),false,metal)
			stripe(y+44,0.24)
		lettering(185,y,str(i+1) if i<3 else "4–6",43,color)
		lettering(470,y,("+" if net>0 else "−" if net<0 else "") + Cards.chips(absi(net)),53 if not i else 46,Color("ff9986") if net<0 else color)
		lettering(756,y,"+%d" % points if points else "—",47,color)
	var fee := int(rewards[selected].fee)
	plate(Vector2(470,1543),840,132,true)
	lettering(470,1541,"Играть за " + Cards.chips(fee) if fee else "Играть бесплатно",52,INK,serif)
