extends Node3D

const Ride = preload("res://scripts/ride.gd")
const Hud = preload("res://scripts/hud.gd")
const SPECS = {
	"muscle": {"name": "Muscle", "top": 33.8, "acc": 16.8, "grip": 5.5, "bike": false, "price": 0},
	"sportbike": {"name": "Moto sport", "top": 36.8, "acc": 18.4, "grip": 10.0, "bike": true, "price": 0},
	"dirtbike": {"name": "Moto cross", "top": 33.0, "acc": 19.2, "grip": 9.0, "bike": true, "price": 1500},
	"drift": {"name": "Drift", "top": 35.2, "acc": 17.6, "grip": 6.0, "bike": false, "price": 2000},
	"supercar": {"name": "Supercar", "top": 40.5, "acc": 19.2, "grip": 7.5, "bike": false, "price": 5000},
	"rival": {"name": "Rival", "top": 35.2, "acc": 16.8, "grip": 7.0, "bike": false, "price": 0},
}
const GARAGE = ["muscle", "sportbike", "dirtbike", "drift", "supercar"]
const LAPS = 3
const CELL = 70.0
const N = 5
const HALF = N * CELL / 2
const CORNERS = [Vector2i(0, 0), Vector2i(0, 3), Vector2i(2, 3), Vector2i(2, 5), Vector2i(5, 5), Vector2i(5, 2), Vector2i(3, 2), Vector2i(3, 0)]
const FULL_CHARGE = 1.1     # seconds of holding for the highest hop

var scenes := {}
var track: Array = []
var racers: Array = []
var player
var hud
var menu: Control
var cam: Camera3D
var engine: AudioStreamPlayer
var boomer: AudioStreamPlayer
var state := "menu"       # menu, count, race, pause, end
var racing := false
var count := 0.0
var race_time := 0.0
var msg := ""
var msg_time := 0.0
var charge := -1.0
var money := 0
var owned := ["muscle", "sportbike"]
var levels := {"moteur": 0, "pneus": 0, "nitro": 0}
var choice := 0
var notice := ""     # shown once on the next menu
var preview: Node3D
var spin := 0.0

func road(i: float) -> float:
	return -HALF + i * CELL

func make(n: String) -> Node3D:
	return scenes[n].instantiate()

func _ready() -> void:
	for f in ["muscle", "sportbike", "dirtbike", "drift", "supercar", "rival", "rider", "build_a", "build_b", "build_c", "arch", "ramp", "barrier", "lamp"]:
		scenes[f] = load("res://models/%s.glb" % f)
	for c in CORNERS: track.append(Vector3(road(c.x), 0, road(c.y)))
	load_save()
	_world()
	cam = Camera3D.new(); cam.far = 700; add_child(cam); cam.make_current()
	var layer = CanvasLayer.new(); add_child(layer)
	hud = Hud.new(); hud.game = self; layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	engine = AudioStreamPlayer.new(); engine.stream = tone(55.0, 1.0, true); engine.volume_db = -16; add_child(engine)
	boomer = AudioStreamPlayer.new(); add_child(boomer)
	main_menu()

# ---------- sound: generated, no audio files ----------
func tone(freq: float, dur: float, loop: bool) -> AudioStreamWAV:
	var w = AudioStreamWAV.new()
	w.mix_rate = 11025; w.format = AudioStreamWAV.FORMAT_8_BITS
	var n = int(dur * 11025)
	var d = PackedByteArray(); d.resize(n)
	for i in n:
		var t = float(i) / 11025.0
		var v = fmod(t * freq, 1.0) * 0.6 + fmod(t * freq * 0.5, 1.0) * 0.4 - 0.5
		var fade = 1.0 if loop else 1.0 - float(i) / n
		d[i] = int(v * 70.0 * fade) & 0xff
	w.data = d
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = n
	return w

func beep(freq: float, dur := 0.25) -> void:
	boomer.stream = tone(freq, dur, false); boomer.play()

func thud(hit: float) -> void:
	beep(60.0 + hit, 0.18)

# ---------- city circuit ----------
func _body(size: Vector3, pos: Vector3, ry := 0.0) -> void:
	var b = StaticBody3D.new(); var c = CollisionShape3D.new(); var s = BoxShape3D.new()
	s.size = size; c.shape = s; b.add_child(c); b.position = pos; b.rotation.y = ry; add_child(b)

func _put(n: String, pos: Vector3, ry := 0.0) -> Node3D:
	var m = make(n); add_child(m); m.position = pos; m.rotation.y = ry
	return m

func _plane(w: float, d: float, col: Color, pos: Vector3) -> void:
	var m = MeshInstance3D.new(); var p = PlaneMesh.new(); p.size = Vector2(w, d); m.mesh = p
	var mat = StandardMaterial3D.new(); mat.albedo_color = col; mat.roughness = 0.7
	m.material_override = mat; m.position = pos; add_child(m)

func _world() -> void:
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.07, 0.04, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.5, 0.8); env.ambient_light_energy = 0.9
	env.fog_enabled = true; env.fog_light_color = Color(0.16, 0.07, 0.25); env.fog_density = 0.004
	var we = WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, 30, 0); sun.light_color = Color(0.7, 0.75, 1); add_child(sun)
	_plane(900, 900, Color(0.08, 0.08, 0.11), Vector3(0, -0.02, 0))
	_body(Vector3(900, 2, 900), Vector3(0, -1, 0))
	var rng = RandomNumberGenerator.new(); rng.seed = 3
	for i in N:
		for j in N:
			var c = Vector3(road(i + 0.5), 0, road(j + 0.5))
			_plane(50, 50, Color(0.16, 0.15, 0.2), c + Vector3(0, 0.01, 0))
			for dx in [-11, 11]:
				for dz in [-11, 11]:
					_put(["build_a", "build_b", "build_c"][rng.randi() % 3], c + Vector3(dx, 0, dz))
			_body(Vector3(40.6, 50, 40.6), c + Vector3(0, 25, 0))
	for s in [-1.0, 1.0]:
		_body(Vector3(4, 20, HALF * 2 + 40), Vector3(s * (HALF + 14), 10, 0))
		_body(Vector3(HALF * 2 + 40, 20, 4), Vector3(0, 10, s * (HALF + 14)))
	# visible barriers along the outer walls
	var bx = -HALF - 12.0
	while bx <= HALF + 12.0:
		for s in [-1.0, 1.0]:
			_put("barrier", Vector3(s * (HALF + 12), 0, bx), 0.0)
			_put("barrier", Vector3(bx, 0, s * (HALF + 12)), PI / 2)
		bx += 4.0
	# which road segments belong to the circuit
	var used := {}
	var nodes := {}
	for i in CORNERS.size():
		var a: Vector2i = CORNERS[i]
		var b: Vector2i = CORNERS[(i + 1) % CORNERS.size()]
		var d = (b - a).sign()
		while a != b:
			used[[a, a + d]] = true; used[[a + d, a]] = true
			var mid = Vector3(road(a.x + d.x * 0.5), 0, road(a.y + d.y * 0.5))
			for k in [-18, -6, 6, 18]:
				_plane(0.4 if d.x == 0 else 5.0, 5.0 if d.x == 0 else 0.4, Color(0.9, 0.75, 0.2), mid + Vector3(d.x * k, 0.02, d.y * k))
			for k in [-22, 22]:
				_put("lamp", mid + Vector3(d.x * k + d.y * 11, 0, d.y * k - d.x * 11), atan2(float(d.x), float(d.y)) + PI)
			nodes[a] = true
			a += d
		nodes[b] = true
	# barriers close every side street
	for a in nodes:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if used.has([a, a + d]): continue
			var at = Vector3(road(a.x) + d.x * 12, 0, road(a.y) + d.y * 12)
			var ry = 0.0 if d.x != 0 else PI / 2
			for k in [-8, -4, 0, 4, 8]:
				_put("barrier", at + Vector3(0 if d.x != 0 else k, 0, k if d.x != 0 else 0), ry)
			_body(Vector3(0.7, 1.6, 20), at + Vector3(0, 0.8, 0), ry)
	for i in track.size():
		var a: Vector3 = track[i]
		var prev: Vector3 = track[i - 1]
		var d = (a - prev).normalized()
		_put("arch", a - d * 12, atan2(d.x, d.z))
	for r in [[0, 0.5, 4.5], [3, 0.55, -4.5], [4, 0.6, 4.5], [7, 0.5, -4.5]]:
		var a: Vector3 = track[r[0]]
		var b: Vector3 = track[(r[0] + 1) % track.size()]
		var d = (b - a).normalized()
		var m = _put("ramp", a.lerp(b, r[1]) + Vector3(d.z, 0, -d.x) * r[2], atan2(-d.x, -d.z))
		for mi in m.find_children("*", "MeshInstance3D", true, false): mi.create_trimesh_collision()

# ---------- save ----------
func load_save() -> void:
	var c = ConfigFile.new()
	if c.load("user://nuit.cfg") != OK: return
	money = c.get_value("s", "money", 0); owned = c.get_value("s", "owned", owned); levels = c.get_value("s", "levels", levels)

func save() -> void:
	var c = ConfigFile.new()
	c.set_value("s", "money", money); c.set_value("s", "owned", owned); c.set_value("s", "levels", levels)
	c.save("user://nuit.cfg")

# ---------- menus ----------
func open_menu(title: String, sub: String, items: Array) -> void:
	if menu: menu.queue_free()
	hud.release_all()
	menu = VBoxContainer.new()
	menu.add_theme_constant_override("separation", 8)
	menu.position = Vector2(60, 24)
	for line in [[title, 52, Color(1, 0.3, 0.55)], [sub, 20, Color(0.4, 0.95, 1)]]:
		var l = Label.new(); l.text = line[0]
		l.add_theme_font_size_override("font_size", line[1]); l.add_theme_color_override("font_color", line[2])
		menu.add_child(l)
	if notice != "":
		var w = Label.new(); w.text = notice; notice = ""
		w.add_theme_font_size_override("font_size", 22); w.add_theme_color_override("font_color", Color(1, 0.8, 0.2))
		menu.add_child(w)
	for it in items:
		var b = Button.new(); b.text = it[0]; b.custom_minimum_size = Vector2(390, 50)
		b.add_theme_font_size_override("font_size", 22); b.pressed.connect(it[1]); menu.add_child(b)
	hud.get_parent().add_child(menu)

func close_menu() -> void:
	if menu: menu.queue_free()
	menu = null

func clear_race() -> void:
	for r in racers: r.queue_free()
	racers.clear(); player = null; racing = false; charge = -1.0; msg_time = 0
	engine.stop()

func main_menu() -> void:
	clear_race(); state = "menu"
	show_preview()
	var id = GARAGE[choice]
	var s = SPECS[id]
	var items = []
	if id in owned: items.append(["FAIRE LA COURSE", start_race])
	else: items.append(["ACHETER  $%d" % s.price, func():
		if money >= s.price:
			money -= s.price; owned.append(id); save()
		else: notice = "Pas assez d'argent : il manque $%d. Gagne des courses !" % (s.price - money); beep(120)
		main_menu()])
	items += [["VÉHICULE SUIVANT  >", func(): choice = (choice + 1) % GARAGE.size(); main_menu()], ["AMÉLIORATIONS", upgrades]]
	open_menu("NUIT CHAUDE", "%s   |   $%d%s" % [s.name, money, "" if id in owned else "   (verrouillé)"], items)

func upgrades() -> void:
	var items = []
	for k in levels:
		var lv: int = levels[k]
		var cost = 800 * (lv + 1)
		var label = "%s  niveau %d/3" % [k.to_upper(), lv] + ("" if lv >= 3 else "   $%d" % cost)
		items.append([label, func():
			if lv < 3 and money >= cost:
				money -= cost; levels[k] = lv + 1; save(); beep(660)
			elif lv >= 3: notice = "Déjà au maximum"
			else: notice = "Pas assez d'argent : il manque $%d. Gagne des courses !" % (cost - money); beep(120)
			upgrades()])
	items.append(["RETOUR", main_menu])
	open_menu("GARAGE", "$%d" % money, items)

func show_preview() -> void:
	if preview: preview.queue_free()
	preview = make(GARAGE[choice]); add_child(preview)
	preview.position = Vector3(road(0), 0, road(1))
	if SPECS[GARAGE[choice]].bike:
		var r = make("rider"); preview.add_child(r); r.position = Vector3(0, 1.08, -0.1)

# ---------- race ----------
func start_race() -> void:
	close_menu(); clear_race()
	if preview: preview.queue_free(); preview = null
	var rivals = ["rival", "sportbike", "supercar"]
	var d = (track[1] - track[0]).normalized()
	var yaw = atan2(d.x, d.z)
	var side = Vector3(d.z, 0, -d.x)
	for i in 4:
		var mine = i == 3
		var type: String = GARAGE[choice] if mine else rivals[i]
		var r = Ride.new(); add_child(r)
		var lane = 4.0 if i % 2 == 0 else -4.0
		r.setup(self, type, track[0] + d * (26.0 - 6.0 * i) + side * lane + Vector3(0, 0.1, 0), yaw)
		r.ai = not mine; r.lane = lane; r.skill = 0.86 + i * 0.045
		if mine:
			player = r
			r.top *= 1.0 + 0.06 * levels.moteur; r.acc *= 1.0 + 0.08 * levels.moteur
			r.grip *= 1.0 + 0.1 * levels.pneus; r.nitro_time = 3.0 + levels.nitro
		racers.append(r)
	state = "count"; count = 3.6; race_time = 0; racing = false
	cam.position = player.position - d * 8 + Vector3(0, 4, 0)
	engine.play()

func pause_race() -> void:
	if state != "race": return
	state = "pause"; engine.stop()
	open_menu("PAUSE", "", [["REPRENDRE", func(): close_menu(); state = "race"; engine.play()], ["RECOMMENCER", start_race], ["MENU", main_menu]])

func finish() -> void:
	var p = place()
	var prize = [2000, 1000, 500, 200][p - 1]
	money += prize; save()
	state = "end"; racing = false; engine.stop(); beep(880, 0.6)
	open_menu("%s PLACE" % ["1re", "2e", "3e", "4e"][p - 1], "+$%d   |   temps %.1f s" % [prize, race_time],
		[["REJOUER", start_race], ["MENU", main_menu]])

func progress(r) -> float:
	if r.finished > 0: return 100000.0 - r.finished
	var passed = r.lap * track.size() + r.cp
	return passed * 1000.0 - r.position.distance_to(track[r.cp])

func place() -> int:
	var p = 1
	for r in racers:
		if r != player and progress(r) > progress(player): p += 1
	return p

func say(t: String, s := 2.0) -> void:
	msg = t; msg_time = s

func replace_ride(r) -> void:
	var prev: Vector3 = track[(r.cp - 1 + track.size()) % track.size()]
	var next: Vector3 = track[r.cp]
	var d = (next - prev).normalized()
	var along = clampf((r.position - prev).dot(d), 0.0, maxf(0.0, prev.distance_to(next) - 6.0))
	r.position = prev + d * along + Vector3(0, 0.2, 0)
	r.yaw = atan2(d.x, d.z); r.velocity = d * 8.0
	r.down = 0; r.lean = 0; r.flip = 0; r.pitch = 0; r.up = Vector3.UP; r.stuck = 0

# ---------- input ----------
func pressed(id: String) -> void:
	if state != "race": return
	if id == "b" and player.bike: charge = 0.0
	if id == "c": replace_ride(player)

func released(id: String) -> void:
	if id == "b" and charge >= 0:
		# the longer the button was held, the higher the hop
		player.jump(lerpf(5.0, 13.0, clampf(charge / FULL_CHARGE, 0, 1)))
		charge = -1.0
		player.crouch = 0

# ---------- driving ----------
func drive_ai(r, dt: float) -> void:
	var t: Vector3 = track[r.cp]
	var prev: Vector3 = track[(r.cp - 1 + track.size()) % track.size()]
	var d = (t - prev).normalized()
	var dist = r.position.distance_to(t)
	var aim = t + Vector3(d.z, 0, -d.x) * r.lane * 0.5
	if dist > 30: aim = r.position + d * 16 + Vector3(d.z, 0, -d.x) * (r.lane - (r.position - prev).dot(Vector3(d.z, 0, -d.x)))
	r.steer = clampf(wrapf(atan2(aim.x - r.position.x, aim.z - r.position.z) - r.yaw, -PI, PI) * 2.2, -1, 1)
	var v = r.velocity.length()
	r.brake = 0.8 if dist < 14 + v * 0.55 and v > 19 else 0.0
	r.nitro_on = dist > 70 and r.nitro > 0.5 and progress(r) < progress(player)
	r.stuck = r.stuck + dt if v < 3 else 0.0
	if r.stuck > 2: replace_ride(r)

func _physics_process(dt: float) -> void:
	msg_time -= dt
	if state == "menu":
		spin += dt * 0.5
		if preview:
			preview.rotation.y = spin
			var p = preview.position
			cam.position = p + Vector3(1.5, 2.6, 7.5); cam.look_at(p + Vector3(-2.6, 0.8, 0)); cam.fov = 55
		return
	if state == "pause" or player == null: return
	if state == "count":
		var before = ceili(count)
		count -= dt
		if ceili(count) != before and count > 0 and count <= 3: beep(440); say(str(ceili(count)), 1.0)
		if count <= 0:
			state = "race"; racing = true; say("PARTEZ !", 1.2); beep(880, 0.5)
	if state == "race": race_time += dt
	var stick = hud.stick
	stick.x = clampf(stick.x + float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)), -1, 1)
	if not player.ai:
		player.steer = lerpf(player.steer, -stick.x, minf(1.0, 9 * dt))
		player.brake = 1.0 if stick.y < -0.55 else 0.0
		player.air_y = stick.y if absf(stick.y) > 0.5 else 0.0
		player.nitro_on = hud.down("a") or Input.is_physical_key_pressed(KEY_SHIFT)
		player.drift = hud.down("b") and not player.bike
	if charge >= 0:
		charge += dt
		player.crouch = minf(1.0, charge / FULL_CHARGE)
	for r in racers:
		if r.ai and racing: drive_ai(r, dt)
		r.ride(dt)
		if racing and r.finished == 0 and Vector2(r.position.x - track[r.cp].x, r.position.z - track[r.cp].z).length() < 15:
			r.cp = (r.cp + 1) % track.size()
			if r.cp == 1:
				r.lap += 1
				if r == player and r.lap < LAPS: say("TOUR %d" % (r.lap + 1)); beep(660)
				if r.lap >= LAPS:
					r.finished = race_time
					if r == player: finish()
	var v = player.velocity.length()
	engine.pitch_scale = 0.8 + fmod(v, 14.0) / 14.0 * 0.9 + v / 45.0
	# chase camera
	var f = player.forward()
	var want = player.position - f * (6.0 if player.bike else 8.0) + Vector3(0, 3.0 if player.bike else 3.6, 0)
	var q = PhysicsRayQueryParameters3D.create(player.position + Vector3(0, 2, 0), want, 1)
	var hit = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty(): want = hit.position.lerp(player.position + Vector3(0, 2, 0), 0.12)
	cam.position = cam.position.lerp(want, minf(1.0, 9 * dt))
	cam.look_at(player.position + Vector3(0, 1.4, 0) + f * 2)
	cam.fov = 66 + minf(20.0, v * 0.32)
