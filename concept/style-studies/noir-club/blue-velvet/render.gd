extends SceneTree

# Offline portrait study. Render six transparent UI states for the interactive preview.
const DIR := "res://concept/style-studies/noir-club/blue-velvet/"
const GOLD := Color("ffda8a")
const IVORY := Color("fff2d5")
const INK := Color("241508")
const X := [171, 470, 770]
const Y := [796, 930]

var surface: Node2D
var bg: Sprite2D
var selected := 2
var rewards: Array
var sans: Font = load("res://assets/fonts/Nunito-Bold.ttf")
var serif: Font = load("res://src/ui/theme/noir_theme.tres").get_font("font", "NoirWindowTitle")
var wreath: Texture2D = load("res://assets/art/noir/halls/laurel.svg")
var fan: Texture2D = load("res://assets/art/noir/club_card/fan.svg")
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
			vp.get_texture().get_image().save_png("res://build/velvet-%d.png" % i)
	vp.queue_free()
	quit()

func lettering(x: float, y: float, value: String, size: int, color: Color, font: Font = sans) -> void:
	var span := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var at := Vector2(x - span.x * 0.5, y + (font.get_ascent(size) - font.get_descent(size)) * 0.5).round()
	if color != INK:
		surface.draw_string(font, at + Vector2(1, 3), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0,0,0,0.8))
	surface.draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func capsule(pos: Vector2, radius: float, color: Color) -> void:
	var path := PackedVector2Array()
	var colors := PackedColorArray()
	for side in [1,-1]:
		for j in 41:
			var angle := PI * (j/40.0 - 0.5)
			var pt := Vector2(side * (81 + radius * cos(angle)), side * radius * sin(angle))
			path.append(pos + pt)
			var c := color
			if color.a == 1.0:
				c = color.lerp(Color("fff3b0"), clampf(0.4 - pt.y / radius * 0.45 + 0.2 * cos(pt.x/12), 0, 1))
			colors.append(c)
	surface.draw_polygon(path,colors)

func paint() -> void:
	lettering(470, 58, "Синий бархат", 59, IVORY, serif)
	lettering(470, 114, "ОТБОР   6    →    ФИНАЛ   4", 26, GOLD)
	for x in [80,861]:
		surface.draw_circle(Vector2(x, 82), 45, Color("031020e0"))
		surface.draw_circle(Vector2(x, 82), 45, GOLD, false, 2, true)
	lettering(80, 77, "‹", 64, GOLD, serif)
	lettering(861, 80, "i", 42, GOLD, serif)
	for i in 6:
		var pos := Vector2(X[i%3], Y[i/3])
		var chosen := i == selected
		if chosen:
			for k in range(12, 0, -1):
				capsule(pos, 57 + k, Color(1.0,0.68,0.19,0.04))
			capsule(pos, 47, Color("fff1ac"))
			capsule(pos, 43, Color("b46b15"))
			capsule(pos - Vector2(0,4), 39, Color("e6a541"))
		var label := Cards.chips(int(rewards[i].fee)) if i else "Бесплатно"
		lettering(pos.x, pos.y - 3, label, 46 if i else 38, INK if chosen else IVORY)
	lettering(210, 1030, "Место", 34, GOLD)
	surface.draw_texture_rect(coin, Rect2(387,1011,38,38), false)
	lettering(498, 1030, "Фишки", 34, GOLD)
	surface.draw_texture_rect(crown, Rect2(634,1011,38,38), false, GOLD)
	lettering(758, 1030, "Престиж", 34, GOLD)
	for i in 4:
		var y := 1102 + i * 77
		var row: Dictionary = rewards[selected].places[i]
		var net := int(row.net)
		var points := int(row.prestige)
		var color := GOLD if i == 0 else IVORY
		if i < 3:
			var metal: Color = [GOLD,Color("c6d9ec"),Color("e7995d")][i]
			surface.draw_texture_rect(wreath,Rect2(154,y-30,112,60),false,metal)
		lettering(210,y,str(i+1) if i<3 else "4–6",45,color)
		lettering(470,y,("+" if net>0 else "−" if net<0 else "") + Cards.chips(absi(net)),54 if not i else 47,Color("ff9584") if net<0 else color)
		lettering(730,y,"+%d" % points if points else "—",48,color)
	var fee := int(rewards[selected].fee)

	surface.draw_texture_rect(fan, Rect2(446,1394,48,40),false)
	for side in [-1,1]:
		surface.draw_line(Vector2(470+side*38,1414), Vector2(470+side*135,1414),Color("b38a49"),1.6,true)
	lettering(470,1543,"Играть за " + Cards.chips(fee) if fee else "Играть бесплатно",54,INK,serif)

