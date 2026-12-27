# Touch controls (movable), HUD, minimap and menus.
extends Control

const CFG = "user://controls.cfg"
# id: [label, x, y, radius]  x/y are fractions of the screen
const DEFAULTS = {
	"stick": ["", 0.12, 0.74, 90.0], "a": ["", 0.90, 0.68, 62.0], "b": ["", 0.78, 0.84, 52.0], "c": ["", 0.92, 0.40, 46.0],
}
var game
var layout := {}
var scale_all := 1.0
var editing := false
var held := {}         # finger -> id
var acts := {}         # finger -> action of the button it pressed
var drag_from := {}
var stick := Vector2.ZERO
var flick_vec := Vector2.ZERO
var menu: Control
var font: Font

func setup(g) -> void:
	game = g
	font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	load_layout()

func load_layout() -> void:
	var c = ConfigFile.new()
	c.load(CFG)
	scale_all = c.get_value("ui", "scale", 1.0)
	for id in DEFAULTS:
		layout[id] = c.get_value("pos", id, Vector2(DEFAULTS[id][1], DEFAULTS[id][2]))

func save_layout() -> void:
	var c = ConfigFile.new()
	c.set_value("ui", "scale", scale_all)
	for id in layout:
		c.set_value("pos", id, layout[id])
	c.save(CFG)

func center(id: String) -> Vector2:
	return layout[id] * size

func radius(id: String) -> float:
	return DEFAULTS[id][3] * scale_all

func visible_ids() -> Array:
	if editing:
		return DEFAULTS.keys()
	return ["stick"] + game.buttons().keys()

func _input(e: InputEvent) -> void:
	if menu != null or game.state != "play":
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			var best = ""
			for id in visible_ids():
				if e.position.distance_to(center(id)) < radius(id) * 1.15:
					best = id
			if best == "" and not editing:
				if e.position.distance_to(Vector2(92, 92)) < 95:
					game.pause_menu.call_deferred()
					return
				if e.position.x > size.x - 170 and e.position.y > 92 and e.position.y < 140:
					game.press("gun")
					return
				best = "look"
			held[e.index] = best
			drag_from[e.index] = e.position
			if editing:
				return
			if best == "stick": _stick(e.position)
			elif best in ["a", "b", "c"]:
				var act: String = game.buttons()[best][1]
				acts[e.index] = act
				if act in ["use", "board", "jump"]: game.press(act)
		else:
			var id = held.get(e.index, "")
			var act = acts.get(e.index, "")
			held.erase(e.index)
			acts.erase(e.index)
			if id == "stick": stick = Vector2.ZERO
			if act == "flick" and not editing:
				var v = e.position - drag_from[e.index]
				flick_vec = Vector2.ZERO
				if v.length() > 25: _trick(v)
				else: game.press("flick_ollie")
	elif e is InputEventScreenDrag:
		var id = held.get(e.index, "")
		if editing and id != "":
			layout[id] = (e.position / size).clamp(Vector2(0.03, 0.06), Vector2(0.97, 0.94))
		elif id == "stick": _stick(e.position)
		elif id == "look": game.look(e.relative)
		elif acts.get(e.index, "") == "flick": flick_vec = (e.position - drag_from[e.index]).limit_length(50)

func _trick(v: Vector2) -> void:
	if absf(v.x) > absf(v.y) * 0.6:
		game.press("flick_kickflip" if v.x < 0 else "flick_heelflip")
	else:
		game.press("flick_ollie" if v.y < 0 else "flick_shove")

func _stick(p: Vector2) -> void:
	var v = (p - center("stick")) / radius("stick")
	v = v.limit_length(1.0)
	stick = Vector2(v.x, -v.y)

func down(id: String) -> bool:
	return id in acts.values()

func release_all() -> void:
	held.clear(); acts.clear(); stick = Vector2.ZERO

func _process(_dt: float) -> void:
	queue_redraw()

func text(p: Vector2, s: String, px: int, col := Color.WHITE, align := 1) -> void:
	var y = p.y
	for line in s.split("\n"):
		var w = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var x = p.x - w * align * 0.5
		draw_string_outline(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.85))
		draw_string(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		y += px * 1.15

func _draw() -> void:
	if game.state != "play" or (menu != null and not editing):
		return
	var buttons = game.buttons()
	for id in visible_ids():
		var c = center(id)
		var r = radius(id)
		draw_circle(c, r, Color(0, 0, 0, 0.55 if id in held.values() else 0.32))
		draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.7), 2)
		if id == "stick":
			draw_circle(c + Vector2(stick.x, -stick.y) * r * 0.6, r * 0.38, Color(1, 1, 1, 0.75))
			continue
		var label: String = buttons[id][0] if buttons.has(id) else id.to_upper()
		var px = int(18 * scale_all)
		var flick: bool = buttons.has(id) and buttons[id][1] == "flick"
		text(c + Vector2(0, -r * 0.5 if flick else px * 0.4), label, px)
		if flick:
			draw_circle(c + flick_vec, r * 0.3, Color(1, 0.6, 0.1, 0.85))
	if editing:
		text(Vector2(size.x / 2, size.y * 0.56), "DRAG ANY BUTTON TO MOVE IT", 24, Color.YELLOW)
		return
	_minimap()
	text(Vector2(92, 190), "TAP MAP = PHONE", 13)
	var x = size.x - 24
	text(Vector2(x, 34), "$%d" % game.money, 26, Color(0.5, 1, 0.5), 2)
	text(Vector2(x, 62), "HP %d" % maxi(0, int(game.health)), 18, Color.WHITE, 2)
	text(Vector2(x, 90), "★".repeat(game.stars) + "☆".repeat(5 - game.stars), 24, Color(1, 0.82, 0.25), 2)
	text(Vector2(x, 116), game.weapon_text(), 16, Color.WHITE, 2)
	if game.ride != null:
		text(Vector2(x, 140), "%d km/h" % int(game.ride.velocity.length() * 3.6), 16, Color.WHITE, 2)
	text(Vector2(size.x / 2, 30), game.objective, 17)
	if game.msg_time > 0:
		text(Vector2(size.x / 2, size.y * 0.30), game.msg, 34, Color(1, 0.82, 0.25))
	if game.progress >= 0:
		draw_rect(Rect2(size.x / 2 - 150, size.y * 0.37, 300, 16), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(size.x / 2 - 150, size.y * 0.37, 300 * game.progress, 16), Color(1, 0.7, 0.1))
	if game.ride != null and game.ride.grind != null:
		draw_rect(Rect2(size.x / 2 - 100, size.y * 0.44, 200, 8), Color(0, 0, 0, 0.6))
		draw_circle(Vector2(size.x / 2 + game.ride.balance * 100, size.y * 0.44 + 4), 9, Color.ORANGE)

func _minimap() -> void:
	var c = Vector2(92, 92)
	var R = 78.0
	draw_circle(c, R, Color(0.08, 0.09, 0.1, 0.8))
	var me = game.player_pos()
	var a = game.cam_yaw
	var to_map = func(p: Vector3) -> Vector2:
		var dx = p.x - me.x
		var dz = p.z - me.z
		var v = Vector2(-dx * cos(a) + dz * sin(a), -(dx * sin(a) + dz * cos(a))) * 0.55
		return c + v.limit_length(R - 4)
	for i in range(game.N + 1):
		var k = -game.HALF
		while k <= game.HALF:
			for p in [Vector3(game.road(i), 0, k), Vector3(k, 0, game.road(i))]:
				if p.distance_to(Vector3(me.x, 0, me.z)) < 135:
					draw_circle(to_map.call(p), 3.5, Color(0.55, 0.55, 0.6))
			k += 9
	for m in game.markers():
		draw_circle(to_map.call(m[0]), 6, m[1])
	for u in game.police_positions():
		draw_circle(to_map.call(u), 4, Color(0.2, 0.5, 1))
	draw_circle(c, 4.5, Color.WHITE)
	draw_arc(c, R, 0, TAU, 48, Color(1, 1, 1, 0.6), 2)

# ---------- menus ----------
func close_menu() -> void:
	if menu != null:
		menu.queue_free()
		menu = null

func open_menu(title: String, items: Array, side := false) -> void:
	close_menu()
	release_all()
	menu = Control.new()
	menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	menu.process_mode = PROCESS_MODE_ALWAYS
	add_child(menu)
	var shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.0 if editing else 0.62)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	if side: shade.anchor_right = 0.42
	menu.add_child(shade)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var w = 340.0
	box.custom_minimum_size.x = w
	var head = Label.new()
	head.text = title
	head.add_theme_font_size_override("font_size", 36)
	head.add_theme_color_override("font_color", Color(1, 0.82, 0.25))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	for it in items:
		var b = Button.new()
		b.text = it[0]
		b.custom_minimum_size = Vector2(w, 46)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(it[1])
		box.add_child(b)
	var sc = ScrollContainer.new()
	sc.position = Vector2(size.x * (0.05 if side else 0.5) - (0.0 if side else w / 2), 14)
	sc.size = Vector2(w, size.y - 28)
	if title.begins_with("PHONE"):
		var body = Panel.new()
		var st = StyleBoxFlat.new()
		st.bg_color = Color(0.06, 0.07, 0.12, 0.97)
		st.border_color = Color(0.55, 0.57, 0.62)
		st.set_border_width_all(5)
		st.set_corner_radius_all(34)
		body.add_theme_stylebox_override("panel", st)
		body.position = sc.position - Vector2(18, 8)
		body.size = sc.size + Vector2(36, 16)
		menu.add_child(body)
		sc.position.y += 14
		sc.size.y -= 28
	sc.add_child(box)
	menu.add_child(sc)
