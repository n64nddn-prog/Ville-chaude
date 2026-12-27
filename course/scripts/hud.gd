# Touch controls (stick + 3 buttons) and race display.
extends Control

var game
var held := {}
var stick := Vector2.ZERO

func center(id: String) -> Vector2:
	return {"stick": Vector2(0.13, 0.73), "a": Vector2(0.90, 0.70), "b": Vector2(0.77, 0.83), "c": Vector2(0.93, 0.40)}[id] * size

func radius(id: String) -> float:
	return {"stick": 95.0, "a": 66.0, "b": 60.0, "c": 40.0}[id]

func down(id: String) -> bool:
	return id in held.values()

func release_all() -> void:
	held.clear(); stick = Vector2.ZERO

func _input(e: InputEvent) -> void:
	if not game.racing and game.state != "count": return
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.distance_to(Vector2(size.x / 2, 30)) < 45:
				game.pause_race.call_deferred(); return
			for id in ["stick", "a", "b", "c"]:
				if e.position.distance_to(center(id)) < radius(id) * 1.25:
					held[e.index] = id
					game.pressed(id)
					if id == "stick": move(e.position)
					break
		elif held.has(e.index):
			var id = held[e.index]
			held.erase(e.index)
			if id == "stick": stick = Vector2.ZERO
			game.released(id)
	elif e is InputEventScreenDrag and held.get(e.index, "") == "stick":
		move(e.position)

func move(p: Vector2) -> void:
	var v = ((p - center("stick")) / radius("stick")).limit_length(1.0)
	stick = Vector2(v.x, -v.y)

func _process(_dt: float) -> void:
	queue_redraw()

func text(p: Vector2, s: String, px: int, col := Color.WHITE, align := 0.5) -> void:
	var font = ThemeDB.fallback_font
	var w = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at = p - Vector2(w * align, 0)
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 7, Color(0, 0, 0, 0.85))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

func bar(y: float, v: float, col: Color) -> void:
	draw_rect(Rect2(size.x / 2 - 140, y, 280, 14), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(size.x / 2 - 140, y, 280 * v, 14), col)

func _draw() -> void:
	if not game.racing and game.state != "count": return
	var me = game.player
	for id in ["stick", "a", "b", "c"]:
		var c = center(id)
		draw_circle(c, radius(id), Color(0, 0, 0, 0.55 if down(id) else 0.3))
		draw_arc(c, radius(id), 0, TAU, 40, Color(0.3, 0.95, 1, 0.8), 2)
	draw_circle(center("stick") + Vector2(stick.x, -stick.y) * 55, 34, Color(1, 1, 1, 0.7))
	text(center("a") + Vector2(0, 7), "NITRO", 20)
	text(center("b") + Vector2(0, 7), "HOP" if me.bike else "DRIFT", 22)
	text(center("c") + Vector2(0, 5), "REPLACER", 13)
	text(Vector2(size.x / 2, 38), "II", 30)
	text(Vector2(size.x - 25, 50), "%d / %d" % [game.place(), game.racers.size()], 40, Color(1, 0.3, 0.55), 1.0)
	text(Vector2(size.x - 25, 82), "TOUR %d / %d" % [mini(me.lap + 1, game.LAPS), game.LAPS], 20, Color.WHITE, 1.0)
	text(Vector2(size.x - 25, 108), "%.1f s" % game.race_time, 18, Color.WHITE, 1.0)
	text(Vector2(size.x - 25, 140), "%d km/h" % int(me.velocity.length() * 3.6), 24, Color(0.3, 0.95, 1), 1.0)
	bar(size.y - 30, me.nitro, Color(0.3, 0.9, 1))
	if game.charge >= 0:
		bar(size.y - 52, minf(1.0, game.charge / game.FULL_CHARGE), Color(1, 0.75, 0.1))
		text(Vector2(size.x / 2, size.y - 60), "LÂCHE POUR SAUTER", 15)
	if game.msg_time > 0:
		text(Vector2(size.x / 2, size.y * 0.3), game.msg, 46, Color(1, 0.85, 0.25))
	# minimap
	var o = Vector2(95, 95)
	draw_circle(o, 82, Color(0, 0, 0, 0.6))
	var map = func(p: Vector3) -> Vector2: return o + Vector2(-p.x, -p.z) * 0.32
	for i in game.track.size():
		draw_line(map.call(game.track[i]), map.call(game.track[(i + 1) % game.track.size()]), Color(0.6, 0.6, 0.7), 5)
	draw_circle(map.call(game.track[me.cp]), 7, Color(1, 0.85, 0.2))
	for r in game.racers:
		draw_circle(map.call(r.position), 5, Color.WHITE if r == me else Color(1, 0.25, 0.3))
