extends Node3D

const Ride = preload("res://scripts/ride.gd")
const Person = preload("res://scripts/person.gd")
const Hud = preload("res://scripts/hud.gd")
const BLOCK = 46.0
const CELL = 62.0
const N = 7
const HALF = N * CELL / 2
const LIMIT = 330.0
const SPECIAL = {"3,3": "home", "5,1": "bank", "1,5": "guns", "3,5": "diner", "1,1": "gang", "5,5": "park", "3,1": "plaza"}
const GUNS = [
	{"name": "Pistol", "file": "pistol", "dmg": 25.0, "rate": 0.35, "pellets": 1, "spread": 0.01, "price": 0, "pack": 60},
	{"name": "SMG", "file": "smg", "dmg": 14.0, "rate": 0.09, "pellets": 1, "spread": 0.05, "price": 900, "pack": 150},
	{"name": "Shotgun", "file": "shotgun", "dmg": 18.0, "rate": 0.8, "pellets": 7, "spread": 0.09, "price": 1500, "pack": 24},
]

var scenes := {}
var hud
var cam: Camera3D
var state := "loading"    # loading, menu, intro, play
var paused := false
var places := {}
var solids: Array = []    # Rect2 footprints for the camera
var rails: Array = []
var rides: Array = []
var people: Array = []
var fx: Array = []
var hero: CharacterBody3D
var hero_model: Node3D
var hero_limbs := {}
var held_gun: Node3D
var ride = null
var board_out = null
var health := 100.0
var money := 500
var ammo := [90, 0, 0]
var owned := [true, false, false]
var gun := 0
var cool := 0.0
var aim_time := 0.0
var step_t := 0.0
var tumble := 0.0
var cam_yaw := 0.0
var cam_pitch := 0.3
var look_idle := 9.0
var stars := 0
var heat := 0.0
var cop_timer := 6.0
var msg := ""
var msg_time := 0.0
var objective := ""
var prompt := ""
var progress := -1.0
var grind_points := 0.0
var has_mask := false
var alarm := false
var mission := ""
var stage := 0
var timer := 0.0
var stunt_score := 0
var rings: Array = []
var chute: Node3D
var chuting := false
var marker_nodes := {}
var t_total := 0.0
var intro_t := 0.0
var sound: AudioStreamPlayer
var sound_on := true
var respawn_timer := 180.0
var getaway = null
var traffic_amount := 14

func road(i: int) -> float:
	return -HALF + i * CELL

func make(n: String) -> Node3D:
	return scenes[n].instantiate()

# ---------------------------------------------------------------- startup
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var layer = CanvasLayer.new(); add_child(layer)
	hud = Hud.new(); layer.add_child(hud); hud.setup(self)
	var cover = ColorRect.new(); cover.color = Color.BLACK; cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layer.add_child(cover)
	var title = Label.new(); title.text = "VILLE CHAUDE\nloading..."
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(1, 0.75, 0.2)); cover.add_child(title)
	await get_tree().process_frame
	await get_tree().process_frame
	for f in ["sedan","sport","police","moto","bmx","skate","plane","hero","cop","thug","civil","pistol","smg","shotgun",
			"build_a","build_b","build_c","build_d","tree","lamp","quarter","kicker","funbox","rail","bank_in","guns_in","home_in","diner_in"]:
		scenes[f] = load("res://models/%s.glb" % f)
	_sky()
	_city()
	_hero()
	_population()
	cam = Camera3D.new(); cam.far = 900; cam.fov = 65; add_child(cam); cam.make_current()
	sound = AudioStreamPlayer.new(); add_child(sound)
	var tw = create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(cover, "modulate:a", 0.0, 0.8)
	tw.tween_callback(cover.queue_free)
	main_menu()

func _sky() -> void:
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.93, 0.62, 0.43)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.68, 0.7)
	env.ambient_light_energy = 0.8
	env.fog_enabled = true
	env.fog_light_color = Color(0.93, 0.62, 0.43)
	env.fog_density = 0.0028
	var we = WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_color = Color(1, 0.82, 0.62)
	add_child(sun)

func _slab(w: float, d: float, col: Color, pos: Vector3) -> void:
	var m = MeshInstance3D.new()
	var bm = PlaneMesh.new(); bm.size = Vector2(w, d); m.mesh = bm
	var mat = StandardMaterial3D.new(); mat.albedo_color = col; mat.roughness = 1.0
	m.material_override = mat
	m.position = pos
	add_child(m)

func _solid(size: Vector3, pos: Vector3) -> void:
	var b = StaticBody3D.new()
	var c = CollisionShape3D.new()
	var s = BoxShape3D.new(); s.size = size; c.shape = s
	b.add_child(c); b.position = pos; add_child(b)

func _prop(n: String, pos: Vector3, ry: float, collide := true) -> Node3D:
	var m = make(n); add_child(m); m.position = pos; m.rotation.y = ry
	if collide:
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			mi.create_trimesh_collision()
			for body in mi.get_children():
				for cs in body.get_children():
					if cs is CollisionShape3D: cs.shape.backface_collision = true
	return m

func _city() -> void:
	_slab(1000, 1000, Color(0.24, 0.29, 0.2), Vector3(0, -0.05, 0))
	_slab(CELL * N + 16, CELL * N + 16, Color(0.17, 0.17, 0.19), Vector3.ZERO)
	_solid(Vector3(1000, 2, 1000), Vector3(0, -1, 0))
	var lots := {"build_a": [], "build_b": [], "build_c": [], "build_d": [], "tree": [], "lamp": []}
	var rng = RandomNumberGenerator.new(); rng.seed = 7
	for i in N:
		for j in N:
			var c = Vector3(road(i) + CELL / 2, 0, road(j) + CELL / 2)
			var kind: String = SPECIAL.get("%d,%d" % [i, j], "")
			var col = Color(0.6, 0.58, 0.55)
			if kind == "gang": col = Color(0.3, 0.4, 0.22)
			if kind in ["park", "plaza"]: col = Color(0.5, 0.5, 0.53)
			_slab(BLOCK, BLOCK, col, c + Vector3(0, 0.02, 0))
			for s in [-1, 1]:
				lots.lamp.append(c + Vector3(s * 21, 0, 22))
				if kind != "park": lots.tree.append(c + Vector3(22, 0, s * 10))
			if kind != "": places[kind] = c
			if kind == "park":
				_prop("quarter", c + Vector3(0, 0, -14), 0)
				_prop("quarter", c + Vector3(0, 0, 14), PI)
				_prop("funbox", c + Vector3(-12, 0, 0), 0)
				_rail(c + Vector3(9, 0, 0))
				_prop("kicker", c + Vector3(17, 0, 8), 0)
				continue
			if kind == "plaza":
				_prop("funbox", c, 0)
				_rail(c + Vector3(-8, 0, 0)); _rail(c + Vector3(8, 0, 0))
				_prop("quarter", c + Vector3(17, 0, 0), -PI / 2)
				continue
			if kind == "gang":
				continue
			if kind != "":
				var file = {"bank": "bank_in", "guns": "guns_in", "home": "home_in", "diner": "diner_in"}[kind]
				var at = c + Vector3(0, 0, -8)
				_prop(file, at, 0)
				solids.append(Rect2(at.x - 11, at.z - 9, 22, 18))
				var sign = Label3D.new()
				sign.text = {"bank": "BANK", "guns": "GUNS", "home": "HIDEOUT", "diner": "DINER"}[kind]
				sign.font_size = 220; sign.outline_size = 40; sign.modulate = Color(1, 0.82, 0.25)
				sign.position = at + Vector3(0, 5.6, 9.3); add_child(sign)
				places[kind] = at
				continue
			for dx in [-11, 11]:
				for dz in [-11, 11]:
					lots[["build_a", "build_b", "build_c", "build_d"][rng.randi() % 4]].append(c + Vector3(dx, 0, dz))
			_solid(Vector3(40, 60, 40), c + Vector3(0, 30, 0))
			solids.append(Rect2(c.x - 20, c.z - 20, 40, 40))
	for n in lots:
		var proto = make(n)
		for mi in proto.find_children("*", "MeshInstance3D", true, false):
			var mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mi.mesh
			mm.instance_count = lots[n].size()
			for k in lots[n].size():
				mm.set_instance_transform(k, Transform3D(Basis(), lots[n][k]) * mi.transform)
			var inst = MultiMeshInstance3D.new(); inst.multimesh = mm; add_child(inst)
		proto.free()
	for i in range(N + 1):
		var k = -HALF
		while k < HALF:
			_slab(0.3, 3, Color(0.85, 0.76, 0.35), Vector3(road(i), 0.03, k))
			_slab(3, 0.3, Color(0.85, 0.76, 0.35), Vector3(k, 0.03, road(i)))
			k += 9
	# street stunt ramps (launch toward +z)
	for p in [Vector3(road(3) + 4, 0, road(4) + 30), Vector3(road(1) - 4, 0, road(2) + 26), Vector3(road(6) + 4, 0, road(5) + 26)]:
		_prop("kicker", p, PI)
	# airfield south of the city
	places.airfield = Vector3(-150, 0, HALF + 45)
	_slab(520, 26, Color(0.12, 0.12, 0.13), Vector3(0, 0.02, HALF + 45))
	for k in range(-24, 25):
		_slab(5, 0.6, Color.WHITE, Vector3(k * 10, 0.04, HALF + 45))
	_prop("kicker", Vector3(120, 0, HALF + 36), -PI / 2)

func _rail(c: Vector3) -> void:
	_prop("rail", c, 0, false)
	rails.append([c + Vector3(0, 0.88, -5), c + Vector3(0, 0.88, 5)])

func _hero() -> void:
	hero = CharacterBody3D.new()
	hero.collision_layer = 4
	hero.collision_mask = 3
	var c = CollisionShape3D.new()
	var s = CapsuleShape3D.new(); s.radius = 0.4; s.height = 1.8; c.shape = s; c.position.y = 0.9
	hero.add_child(c)
	add_child(hero)
	hero.position = places.home + Vector3(0, 0.1, 13)
	hero_model = make("hero"); add_child(hero_model)
	for n in ["leg_l", "leg_r", "arm_l", "arm_r"]:
		hero_limbs[n] = hero_model.find_child(n, true, false)
	_hold_gun()

func _hold_gun() -> void:
	if held_gun: held_gun.queue_free()
	held_gun = make(GUNS[gun].file)
	hero_limbs.arm_r.add_child(held_gun)
	held_gun.position = Vector3(0, -0.55, 0.12)
	held_gun.rotation.x = PI / 2

func add_ride(t: String, pos: Vector3, yaw: float, ai := ""):
	var r = Ride.new()
	add_child(r)
	r.setup(self, t, pos, yaw)
	r.ai = ai
	rides.append(r)
	return r

func remove_ride(r) -> void:
	rides.erase(r)
	r.queue_free()

func add_person(kind: String, pos: Vector3):
	var p = Person.new()
	add_child(p)
	p.setup(self, kind, pos)
	people.append(p)
	return p

func remove_person(p) -> void:
	people.erase(p)
	p.queue_free()

func sidewalk() -> Vector3:
	return Vector3(road(randi() % N) + [10.0, CELL - 10].pick_random(), 0, randf_range(-HALF, HALF))

func spawn_traffic() -> void:
	var i = randi() % (N + 1)
	var d = randi() % 4
	var t = randf_range(-HALF, HALF)
	var along_z = d % 2 == 0
	var s = 1.0 if d < 2 else -1.0
	var pos = Vector3(road(i) - 4 * s, 0.1, t) if along_z else Vector3(t, 0.1, road(i) + 4 * s)
	if pos.distance_to(player_pos()) < 40: return
	var yaw = (0.0 if s > 0 else PI) if along_z else s * PI / 2
	var r = add_ride(["sedan", "sedan", "sedan", "sport", "moto"].pick_random(), pos, yaw, "traffic")
	r.heading = yaw

func _population() -> void:
	var h = places.home
	spawn_parked()
	for i in traffic_amount: spawn_traffic()
	for i in 20: add_person("civil", sidewalk())
	spawn_staff()
	for m in [["heist", places.bank + Vector3(0, 0, 12)], ["gang", places.gang], ["sky", places.airfield + Vector3(14, 0, -8)], ["stunt", places.park + Vector3(0, 0, 24)]]:
		var ring = MeshInstance3D.new()
		var cy = CylinderMesh.new(); cy.top_radius = 2.0; cy.bottom_radius = 2.0; cy.height = 1.4; cy.cap_top = false; cy.cap_bottom = false
		ring.mesh = cy
		var mat = StandardMaterial3D.new(); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = mission_color(m[0]); mat.albedo_color.a = 0.4
		ring.material_override = mat
		ring.position = m[1] + Vector3(0, 0.8, 0)
		add_child(ring)
		marker_nodes[m[0]] = ring

# ---------------------------------------------------------------- respawning
func parked_spots() -> Array:
	var h = places.home
	return [["moto", h + Vector3(2.5, 0.1, 15), 0.0], ["sport", h + Vector3(-7, 0.1, 17), 0.0], ["bmx", h + Vector3(7, 0.1, 15), 0.0],
		["bmx", places.park + Vector3(-6, 0.1, -4), 0.0], ["moto", places.park + Vector3(20, 0.1, -12), 0.0],
		["plane", places.airfield + Vector3(0, 0.1, 0), PI / 2]]

func spawn_parked() -> void:
	for s in parked_spots():
		var free = true
		for r in rides:
			if r.position.distance_to(s[1]) < 4: free = false
		if free: add_ride(s[0], s[1], s[2])

func spawn_staff() -> void:
	for x in [-6, 6]:
		var t = add_person("teller", places.bank + Vector3(x, 0, -0.2)); t.still = true
	var g = add_person("guard", places.bank + Vector3(8, 0, 5)); g.still = true

func respawn_plane() -> void:
	for r in rides.duplicate():
		if r.type == "plane" and r != ride: remove_ride(r)
	if ride == null or ride.type != "plane":
		add_ride("plane", places.airfield + Vector3(0, 0.1, 0), PI / 2)

# every 3 minutes: vehicles go back to their spots, people come back
func respawn_world() -> void:
	respawn_timer = 180.0
	for r in rides.duplicate():
		if r != ride and r != board_out and r != getaway and r.ai != "police": remove_ride(r)
	spawn_parked()
	if mission != "heist":
		for q in people.duplicate():
			if q.kind in ["civil", "teller", "guard"]: remove_person(q)
		spawn_staff()

# ---------------------------------------------------------------- menus
func main_menu() -> void:
	state = "menu"
	get_tree().paused = false; paused = false
	hud.editing = false
	hud.open_menu("VILLE CHAUDE", [
		["PLAY", start_intro],
		["SAVES", saves_menu.bind(true)],
		["MOVE MOBILE CONTROLS", edit_controls.bind(true)],
		["SETTINGS", settings_menu.bind(true)],
		["HOW TO PLAY", help_menu.bind(true)],
	], true)

func start_intro() -> void:
	hud.close_menu()
	state = "intro"; intro_t = 0.0

func pause_menu() -> void:
	paused = true
	get_tree().paused = true
	hud.editing = false
	var items = [["MISSIONS", mission_menu]]
	if mission != "": items.append(["CANCEL MISSION", func(): end_mission(false); resume()])
	items += [["SAVES", saves_menu.bind(false)], ["SKATEBOARD", func(): resume(); toggle_board()], ["SWITCH WEAPON", func(): press("gun"); pause_menu()],
		["MOVE BUTTONS", edit_controls.bind(false)], ["SETTINGS", settings_menu.bind(false)],
		["HOW TO PLAY", help_menu.bind(false)], ["MAIN MENU", main_menu], ["CLOSE PHONE", resume]]
	hud.open_menu("PHONE", items)

func resume() -> void:
	hud.close_menu(); hud.editing = false
	get_tree().paused = false; paused = false

func mission_menu() -> void:
	var items = []
	for c in [["heist", "Vinny: The Big Score  $8000"], ["sky", "Ace: Sky Drop  $5000"], ["gang", "Rosa: Turf War  $1500"], ["stunt", "Kit: Stunt Show  $2000"]]:
		items.append([c[1], func(): resume(); warp(c[0]); start_mission(c[0])])
	items.append(["BACK", pause_menu])
	hud.open_menu("PHONE - JOBS", items)

func warp(id: String) -> void:
	if mission != "": end_mission(false)
	if ride != null: leave_ride()
	stars = 0; clear_police()
	hero.position = marker_nodes[id].position + Vector3(3.5, 0, 0)
	hero.velocity = Vector3.ZERO

func edit_controls(from_main: bool) -> void:
	var was = state
	state = "play"; hud.editing = true
	var done = func():
		hud.save_layout(); hud.editing = false
		if from_main: main_menu()
		else: pause_menu()
	var redo = func(): edit_controls(from_main)
	hud.open_menu("", [
		["DONE (save)", done],
		["BIGGER", func(): hud.scale_all = minf(1.5, hud.scale_all + 0.1)],
		["SMALLER", func(): hud.scale_all = maxf(0.7, hud.scale_all - 0.1)],
		["RESET", func(): hud.scale_all = 1.0; for id in hud.DEFAULTS: hud.layout[id] = Vector2(hud.DEFAULTS[id][1], hud.DEFAULTS[id][2])],
	])
	# keep the menu small so the buttons underneath can be dragged
	var sc = hud.menu.get_child(1)
	sc.size = Vector2(340, 280)

func settings_menu(from_main: bool) -> void:
	var back = main_menu if from_main else pause_menu
	hud.open_menu("SETTINGS", [
		["SOUND: " + ("ON" if sound_on else "OFF"), func(): sound_on = not sound_on; settings_menu(from_main)],
		["TRAFFIC: " + ("HIGH" if traffic_amount > 10 else "LOW (faster)"), func(): traffic_amount = 7 if traffic_amount > 10 else 14; settings_menu(from_main)],
		["BACK", back],
	], from_main)

func help_menu(from_main: bool) -> void:
	hud.open_menu("HOW TO PLAY", [
		["Tap the map to open your phone", func(): pass],
		["3 buttons change with what you do", func(): pass],
		["FLICK up=ollie  left/right=flips", func(): pass],
		["In the air: stick spins and flips", func(): pass],
		["Tap your gun name to switch", func(): pass],
		["Plane: GAS, then stick up to climb", func(): pass],
		["BACK", main_menu if from_main else pause_menu],
	], from_main)

# The three context buttons: slot -> [label, action]
func buttons() -> Dictionary:
	if chuting or tumble > 0: return {}
	if ride == null:
		var second = ["JUMP", "jump"]
		if prompt != "": second = [prompt, "use"]
		elif hero.position.distance_to(places.park) < 24 or hero.position.distance_to(places.plaza) < 24: second = ["SKATE", "board"]
		return {"a": ["FIRE", "fire"], "b": second, "c": ["RUN", "run"]}
	if ride.is_board():
		return {"a": ["FLICK", "flick"], "b": ["PUSH", "run"], "c": ["OFF", "use"]}
	if ride.type == "plane":
		var air: bool = not ride.is_on_floor() and ride.position.y > 12
		return {"a": ["GAS", "run"], "b": ["BRAKE", "jump"], "c": ["BAIL OUT" if air else "EXIT", "use"]}
	var first = ["FIRE", "fire"] if stars > 0 and ride.type != "bmx" else ["BOOST", "run"]
	var two: bool = ride.two_wheels()
	return {"a": first, "b": ["HOP" if two else "DRIFT", "jump"], "c": ["EXIT", "use"]}

# ---------------------------------------------------------------- saves
func save_path(slot: String) -> String:
	return "user://save_%s.cfg" % slot

func save_game(slot: String) -> void:
	var c = ConfigFile.new()
	var p = player_pos()
	if p.y > 3 or chuting: p = places.home + Vector3(0, 0.1, 13)
	for k in ["money", "health", "ammo", "owned", "gun"]:
		c.set_value("game", k, get(k))
	c.set_value("game", "pos", p)
	c.set_value("game", "when", Time.get_datetime_string_from_system(false, true).left(16))
	c.save(save_path(slot))

func load_game(slot: String) -> bool:
	var c = ConfigFile.new()
	if c.load(save_path(slot)) != OK: return false
	if mission != "": end_mission(false)
	if ride != null: leave_ride()
	if board_out != null: remove_ride(board_out); board_out = null
	if chute: chute.queue_free(); chute = null
	chuting = false; tumble = 0; stars = 0; clear_police()
	for k in ["money", "health", "ammo", "owned", "gun"]:
		set(k, c.get_value("game", k, get(k)))
	hero.position = c.get_value("game", "pos", hero.position)
	hero.velocity = Vector3.ZERO
	_hold_gun()
	return true

func save_label(slot: String) -> String:
	var c = ConfigFile.new()
	if c.load(save_path(slot)) != OK: return "empty"
	return "$%d  %s" % [c.get_value("game", "money", 0), c.get_value("game", "when", "")]

func saves_menu(from_main: bool) -> void:
	var items = []
	for slot in ["1", "2", "3", "auto"]:
		var title_text = "AUTOSAVE" if slot == "auto" else "SLOT " + slot
		if not from_main and slot != "auto":
			items.append(["SAVE to %s" % title_text, func(): save_game(slot); saves_menu(from_main)])
		if FileAccess.file_exists(save_path(slot)):
			items.append(["LOAD %s: %s" % [title_text, save_label(slot)], func():
				load_game(slot)
				if from_main: start_intro()
				else: resume(); say("Game loaded")])
	if items.is_empty(): items.append(["No saves yet", func(): pass])
	items.append(["BACK", main_menu if from_main else pause_menu])
	hud.open_menu("PHONE - SAVES", items, from_main)

# ---------------------------------------------------------------- actions
func press(id: String) -> void:
	match id:
		"use": use()
		"gun":
			gun = (gun + 1) % 3
			while not owned[gun]: gun = (gun + 1) % 3
			_hold_gun()
		"board": toggle_board()
		"jump":
			if ride != null: ride.jump()
			elif hero.is_on_floor() and tumble <= 0: hero.velocity.y = 8.0
		_:
			if id.begins_with("flick_") and ride != null: ride.flick(id.substr(6))

func look(rel: Vector2) -> void:
	cam_yaw -= rel.x * 0.006
	cam_pitch = clampf(cam_pitch + rel.y * 0.004, -0.1, 1.1)
	look_idle = 0

func player_pos() -> Vector3:
	return ride.position if ride != null else hero.position

func enter_ride(r) -> void:
	if r.ai != "":
		crime(2 if r.ai == "police" else 1)
		var p = add_person("cop" if r.ai == "police" else "civil", r.position + Vector3(2.5, 0, 0))
		p.panic = 8
		r.ai = ""
	ride = r
	hero.collision_mask = 0

func leave_ride() -> void:
	var r = ride
	if r == null: return
	ride = null
	hero.collision_mask = 3
	var side = Vector3(cos(r.yaw), 0, -sin(r.yaw)) * 2.0
	hero.position = r.position + side + Vector3(0, 0.2, 0)
	hero.velocity = Vector3(r.velocity.x, 0, r.velocity.z) * 0.3
	r.throttle = 0; r.boost = false; r.steer = 0; r.brake = false

func toggle_board() -> void:
	if tumble > 0 or chuting: return
	if ride != null and ride.is_board():
		ride = null; hero.collision_mask = 3
		hero.position = board_out.position + Vector3(0, 0.1, 0)
		remove_ride(board_out); board_out = null
	elif ride == null:
		if board_out != null: remove_ride(board_out)
		board_out = add_ride("skate", hero.position + Vector3(0, 0.05, 0), cam_yaw)
		board_out.velocity = Vector3(sin(cam_yaw), 0, cos(cam_yaw)) * 3.0
		enter_ride(board_out)

func use() -> void:
	if tumble > 0: return
	if chuting: return
	if ride != null:
		if ride.type == "plane" and not ride.is_on_floor() and ride.position.y > 12:
			bail_out()
		elif ride.is_board(): toggle_board()
		else: leave_ride()
		return
	var p = hero.position
	if p.distance_to(places.guns + Vector3(0, 0, 3)) < 6:
		buy()
		return
	if mission == "heist" and heist_use(): return
	if p.distance_to(places.diner + Vector3(0, 0, 3)) < 6 and money >= 20 and health < 100:
		money -= 20; health = 100; say("Meal: health restored"); return
	var best = null
	var bd = 4.5
	for r in rides:
		var d = r.position.distance_to(p)
		if d < bd and not r.dead and not r.is_board():
			best = r; bd = d
	if best != null: enter_ride(best)

func buy() -> void:
	if mission == "heist" and not has_mask:
		if money >= 100:
			money -= 100; has_mask = true; say("Got a ski mask and a drill"); _mask()
		else: say("You need $100")
		return
	for i in 3:
		if not owned[i]:
			if money >= GUNS[i].price:
				money -= GUNS[i].price; owned[i] = true; ammo[i] = GUNS[i].pack; gun = i; _hold_gun(); say("Bought " + GUNS[i].name)
				return
			break
	if money >= 100:
		money -= 100
		for i in 3:
			if owned[i]: ammo[i] += GUNS[i].pack
		health = 100
		say("Ammo + armor -$100")
	else: say("Not enough cash")

func _mask() -> void:
	var m = MeshInstance3D.new()
	var s = SphereMesh.new(); s.radius = 0.215; s.height = 0.43; m.mesh = s
	var mat = StandardMaterial3D.new(); mat.albedo_color = Color(0.04, 0.04, 0.04); m.material_override = mat
	m.position = Vector3(0, 1.73, 0); m.name = "mask"
	hero_model.add_child(m)

func weapon_text() -> String:
	return "%s  %d" % [GUNS[gun].name, ammo[gun]]

func say(t: String, s := 3.0) -> void:
	msg = t; msg_time = s

func sfx(freq: float, dur: float) -> void:
	if not sound_on: return
	var w = AudioStreamWAV.new()
	w.mix_rate = 11025
	w.format = AudioStreamWAV.FORMAT_8_BITS
	var n = int(dur * 11025)
	var data = PackedByteArray(); data.resize(n)
	var ph = 0.0
	for i in n:
		var k = 1.0 - float(i) / n
		ph += freq * k / 11025.0
		data[i] = int((28.0 if fmod(ph, 1.0) < 0.5 else -28.0) * k) & 0xff
	w.data = data
	sound.stream = w; sound.play()

func clear_line(a: Vector3, b: Vector3) -> bool:
	var q = PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func crime(n: int) -> void:
	# police only escalate on serious or repeated crimes
	if n >= 3: stars = maxi(stars, 2)
	elif stars == 0: stars = 1 if n >= 2 or randf() < 0.3 else 0
	elif randf() < 0.15 * n: stars += 1
	stars = mini(stars, 5)
	if stars > 0: heat = 12.0

func hurt(d: float) -> void:
	if health <= 0 or state != "play": return
	health -= d
	if health <= 0: respawn("WASTED")

func respawn(text: String) -> void:
	if mission != "": end_mission(false)
	if ride != null: leave_ride()
	say(text, 4)
	health = 100; stars = 0; money = maxi(0, money - 150); tumble = 0; chuting = false
	if chute: chute.queue_free(); chute = null
	hero.position = places.home + Vector3(0, 0.1, 13); hero.velocity = Vector3.ZERO
	clear_police()

func clear_police() -> void:
	for r in rides.duplicate():
		if r.ai == "police": remove_ride(r)
	for p in people.duplicate():
		if p.kind == "cop": remove_person(p)

func eject(impact: float) -> void:
	var r = ride
	if r == null: return
	var v = r.velocity
	var board = r.is_board()
	leave_ride()
	hero.position = r.position + Vector3(0, 1.0, 0)
	hero.velocity = v * 0.6 + r.forward() * impact * 0.3 + Vector3(0, 6, 0)
	tumble = 1.6
	if board:
		remove_ride(r); board_out = null
		hurt(impact * 0.5)
	else:
		hurt(impact * 0.8)

func explode(r) -> void:
	r.dead = true; r.ai = ""
	boom(r.position, 30); sfx(80, 0.6)
	var burnt = StandardMaterial3D.new(); burnt.albedo_color = Color(0.07, 0.07, 0.07)
	for mi in r.model.find_children("*", "MeshInstance3D", true, false): mi.material_override = burnt
	r.velocity.y = 9
	if ride == r:
		eject(18); hurt(40)
	elif r.position.distance_to(player_pos()) < 7: hurt(30)
	get_tree().create_timer(8.0, false).timeout.connect(func():
		if is_instance_valid(r):
			var was = r.type
			var home = r.position
			remove_ride(r)
			if was == "plane": add_ride("plane", places.airfield + Vector3(0, 0.1, 0), PI / 2)
			else: spawn_traffic())

func tracer(a: Vector3, b: Vector3) -> void:
	var im = ImmediateMesh.new()
	var mat = StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color = Color(1, 0.9, 0.5)
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat); im.surface_add_vertex(a); im.surface_add_vertex(b); im.surface_end()
	var m = MeshInstance3D.new(); m.mesh = im; add_child(m)
	fx.append([m, 0.06, Vector3.ZERO])

func boom(pos: Vector3, n: int) -> void:
	var bm = BoxMesh.new(); bm.size = Vector3.ONE * 0.3
	var mat = StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color = Color(1, 0.55, 0.1)
	bm.material = mat
	for i in n:
		var m = MeshInstance3D.new(); m.mesh = bm; add_child(m); m.position = pos + Vector3(0, 0.8, 0)
		var s = 11.0 if n > 10 else 3.0
		fx.append([m, randf_range(0.3, 0.9), Vector3(randf_range(-s, s), randf_range(2, s), randf_range(-s, s))])

func shoot() -> void:
	var g = GUNS[gun]
	if cool > 0 or ammo[gun] <= 0 or tumble > 0 or chuting: return
	if ride != null and ride.type in ["plane", "skate"]: return
	cool = g.rate; ammo[gun] -= 1; sfx(160.0 if gun == 2 else 420.0, 0.1)
	var look_dir = Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var from = player_pos() + Vector3(0, 1.35, 0)
	var best = null
	var score = 0.9
	for t in people + rides:
		if t == ride or (t.get("spec") == null and (t.hp <= 0 or t.kind in ["teller"])) or (t.get("spec") != null and t.ai != "police"):
			continue
		var d = t.position - player_pos(); d.y = 0
		if d.length() > 45: continue
		var s = d.normalized().dot(look_dir) - d.length() * 0.001 - (0.06 if t.get("kind") == "civil" else 0.0)
		if s > score and clear_line(from, t.position + Vector3(0, 1.2, 0)):
			score = s; best = t
	var aim = look_dir
	if best != null:
		aim = best.position - player_pos(); aim.y = 0; aim = aim.normalized()
	if ride == null:
		hero_model.rotation.y = atan2(aim.x, aim.z); aim_time = 0.5
	for k in g.pellets:
		var d = aim.rotated(Vector3.UP, randf_range(-g.spread, g.spread))
		var dist = 45.0
		var hit = null
		for t in people + rides:
			if t == ride or (t.get("spec") == null and t.hp <= 0) or (t.get("spec") != null and t.dead): continue
			var rel = t.position - player_pos(); rel.y = 0
			var along = rel.dot(d)
			if along < 0 or along > dist: continue
			if (rel - d * along).length() < (1.3 if t.get("spec") != null else 0.6) and clear_line(from, t.position + Vector3(0, 1.2, 0)):
				hit = t; dist = along
		if hit != null:
			boom(from + d * dist - Vector3(0, 0.8, 0), 2)
			if hit.get("spec") != null:
				hit.damage(g.dmg * 0.6)
				if hit.ai == "police": crime(2)
			else:
				hit.knock(d * (4.0 if gun == 2 else 1.5), 2.0, g.dmg)
				if hit.kind != "thug": crime(3 if hit.kind == "cop" else 2)
		tracer(from, from + d * dist)
	for p in people:
		if p.kind == "civil" and p.position.distance_to(player_pos()) < 30: p.panic = 5

# ---------------------------------------------------------------- missions
func mission_color(id: String) -> Color:
	return {"heist": Color(0.3, 1, 0.4), "gang": Color(1, 0.3, 0.25), "sky": Color(0.3, 0.8, 1), "stunt": Color(1, 0.8, 0.2)}[id]

func target() -> Vector3:
	match mission:
		"heist":
			if not has_mask: return places.guns + Vector3(0, 0, 3)
			if stage < 3: return places.bank + Vector3(0, 0, -5 if stage == 2 else 4)
			return places.home + Vector3(0, 0, 12)
		"sky":
			if stage == 1 and rings.size() > 0: return rings[0].position
			if stage == 2: return places.plaza
			return places.airfield
		"gang": return places.gang
		"stunt": return places.park
	return Vector3.ZERO

func markers() -> Array:
	var out = [[places.guns, Color(0.7, 1, 0.7)], [places.park, Color(1, 0.6, 0.9)], [places.home, Color.GRAY]]
	if mission == "":
		for id in marker_nodes: out.append([marker_nodes[id].position, mission_color(id)])
	else:
		out.append([target(), Color(1, 0.9, 0.2)])
	return out

func police_positions() -> Array:
	var out = []
	for r in rides:
		if r.ai == "police": out.append(r.position)
	return out

func start_mission(id: String) -> void:
	mission = id; stage = 0; timer = 0; progress = -1; stunt_score = 0
	for k in marker_nodes: marker_nodes[k].visible = false
	match id:
		"heist":
			has_mask = false
			var m = hero_model.get_node_or_null("mask")
			if m: m.queue_free()
			say("THE BIG SCORE\nFirst: buy gear at the gun shop", 4)
		"sky":
			respawn_plane()
			say("SKY DROP\nSteal the plane on the runway", 4)
		"gang":
			say("TURF WAR", 3)
			for k in 7: add_person("thug", places.gang + Vector3(randf_range(-18, 18), 0, randf_range(-18, 18)))
		"stunt":
			timer = 90; say("STUNT SHOW\n3000 trick points in 90 seconds", 4)

func end_mission(win: bool, pay := 0) -> void:
	if mission == "": return
	if win:
		money += pay; say("MISSION PASSED  +$%d" % pay, 4); sfx(900, 0.4); save_game("auto")
	else: say("MISSION FAILED")
	for p in people.duplicate():
		if p.kind == "thug": remove_person(p)
	for p in people:
		p.scared = false
	for r in rings: r.queue_free()
	rings.clear()
	alarm = false; progress = -1; mission = ""; has_mask = false; getaway = null
	var m = hero_model.get_node_or_null("mask")
	if m: m.queue_free()
	timer = -6.0

func score_trick(n: String, pts: int) -> void:
	say("%s  +%d" % [n, pts], 2)
	money += pts / 50
	if mission == "stunt": stunt_score += pts

func heist_use() -> bool:
	var p = hero.position
	var vault = places.bank + Vector3(0, 0, -6)
	if stage == 2 and p.distance_to(vault) < 4:
		if progress < 0:
			progress = 0.0; say("Drilling... tap DRILL if it jams")
		elif timer > 0:
			timer = 0; say("Drill running again", 1.5)
		return true
	return false

func update_mission(dt: float) -> void:
	var p = player_pos()
	if mission == "":
		timer = minf(0.0, timer + dt)
		objective = "Walk into a coloured marker to start a mission"
		for id in marker_nodes:
			marker_nodes[id].visible = true
			if timer >= 0 and ride == null and p.distance_to(marker_nodes[id].position) < 2.6:
				start_mission(id)
				break
		return
	match mission:
		"heist": _heist(dt, p)
		"sky": _sky_drop(dt, p)
		"gang":
			var left = 0
			for q in people:
				if q.kind == "thug" and q.hp > 0: left += 1
			objective = "Red Caps left: %d" % left
			if left == 0: end_mission(true, 1500)
		"stunt":
			timer -= dt
			objective = "Stunt points %d / 3000   %ds" % [stunt_score, int(timer)]
			if stunt_score >= 3000: end_mission(true, 2000)
			elif timer <= 0: end_mission(false)

func _heist(dt: float, p: Vector3) -> void:
	var inside = absf(p.x - places.bank.x) < 11 and absf(p.z - places.bank.z) < 9 and ride == null
	if stage == 0:
		objective = "Buy a ski mask and drill at the gun shop ($100)"
		if has_mask:
			stage = 1
			getaway = add_ride("sedan", places.bank + Vector3(14, 0.1, 17), PI / 2)
			say("Your getaway car is parked at the bank")
	elif stage == 1:
		objective = "Go into the bank with your gun out"
		if inside:
			stage = 2; timer = 0
			for q in people:
				if q.position.distance_to(places.bank) < 14 and q.kind != "guard": q.scared = true
			say("\"HANDS UP!\"  Watch the guard", 3)
			get_tree().create_timer(8.0, false).timeout.connect(func():
				if mission == "heist" and stage == 2:
					alarm = true; say("SILENT ALARM! Police are coming", 3); stars = maxi(stars, 2); heat = 30)
	elif stage == 2:
		objective = "Drill the vault at the back"
		if progress >= 0:
			var near = p.distance_to(places.bank + Vector3(0, 0, -6)) < 4.5 and ride == null
			if timer <= 0 and near:
				var before = progress
				progress = minf(1.0, progress + dt / 18.0)
				heat = maxf(heat, 20.0 if alarm else heat)
				for jam in [0.35, 0.7]:
					if before < jam and progress >= jam:
						timer = 1.0; say("DRILL JAMMED! Tap DRILL", 4)
			if progress >= 1.0:
				stage = 3; progress = -1; alarm = true; stars = maxi(stars, 3); heat = 30
				say("GOT THE CASH! Escape and lose the cops", 4)
	elif stage == 3:
		objective = "Lose your wanted stars" if stars > 0 else "Bring the money to the hideout"
		if stars == 0 and p.distance_to(places.home) < 17:
			end_mission(true, 8000)

func _make_ring(pos: Vector3) -> void:
	var m = MeshInstance3D.new()
	var t = TorusMesh.new(); t.inner_radius = 7.0; t.outer_radius = 8.0; m.mesh = t
	var mat = StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color = Color(1, 0.8, 0.1)
	m.material_override = mat
	m.position = pos; m.rotation = Vector3(PI / 2, PI / 2, 0)
	add_child(m); rings.append(m)

func _sky_drop(dt: float, p: Vector3) -> void:
	if stage == 0:
		objective = "Get in the plane on the runway"
		if ride != null and ride.type == "plane":
			stage = 1
			for q in [Vector3(30, 25, HALF + 45), Vector3(150, 45, 120), Vector3(120, 55, -80), Vector3(-90, 55, -110)]:
				_make_ring(q)
			say("Hold GAS, push the stick up to take off", 4)
	elif stage == 1:
		objective = "Fly through the rings: %d left" % rings.size()
		if rings.size() > 0 and p.distance_to(rings[0].position) < 11:
			rings.pop_front().queue_free(); sfx(700, 0.2)
			for i in rings.size():
				rings[i].visible = true
		for i in rings.size():
			rings[i].look_at(Vector3(p.x, rings[i].position.y, p.z) + Vector3(0.01, 0, 0.01), Vector3.UP)
			rings[i].rotate_object_local(Vector3.RIGHT, PI / 2)
		if rings.size() == 0:
			stage = 2; say("Fly over the skate plaza, then BAIL OUT!", 4)
		elif ride == null and not chuting:
			end_mission(false)
	elif stage == 2:
		objective = "Bail out and land on the yellow marker"
		if not chuting and ride == null and hero.is_on_floor():
			if p.distance_to(places.plaza) < 16: end_mission(true, 5000)
			else: end_mission(false)

func bail_out() -> void:
	var r = ride
	leave_ride()
	hero.position = r.position + Vector3(0, -2.5, 0)
	hero.velocity = r.velocity * 0.4
	chuting = true
	chute = Node3D.new()
	var m = MeshInstance3D.new()
	var s = SphereMesh.new(); s.radius = 3.0; s.height = 3.0; s.is_hemisphere = true; m.mesh = s
	var mat = StandardMaterial3D.new(); mat.albedo_color = Color(0.9, 0.2, 0.1); mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	chute.add_child(m); add_child(chute)
	say("Parachute open: steer with the stick")

# ---------------------------------------------------------------- police and traffic
func update_wanted(dt: float) -> void:
	if stars == 0:
		heat = 0; return
	var p = player_pos()
	var seen = false
	var cops = 0
	var cars = 0
	for q in people:
		if q.kind == "cop":
			cops += 1
			if q.hp > 0 and q.position.distance_to(p) < 30: seen = true
	for r in rides:
		if r.ai == "police":
			cars += 1
			if r.position.distance_to(p) < 35: seen = true
			if r.position.distance_to(p) < 12 and r.velocity.length() < 3 and r.turned == "" and cops < ceili(stars / 2.0):
				r.turned = "out"; add_person("cop", r.position + Vector3(2.5, 0, 0)); cops += 1
	if not seen: heat -= dt
	if heat <= 0:
		stars -= 1; heat = 5.0
		if stars == 0:
			say("You lost the cops"); clear_police()
	cop_timer -= dt
	# at most 1 car for 1-2 stars, 2 for 3-4, 3 for 5
	if cop_timer <= 0 and cars < ceili(stars / 2.0):
		cop_timer = 9.0 - stars
		var i = clampi(roundi((p.x + HALF) / CELL), 0, N)
		var z = clampf(p.z + [-80.0, 80.0].pick_random(), -HALF, HALF)
		add_ride("police", Vector3(road(i), 0.1, z), PI if z > p.z else 0.0, "police")

func think(r, dt: float) -> void:
	var f = r.forward()
	if r.ai == "police":
		var p = player_pos()
		var d = r.position.distance_to(p)
		var t = p
		if d > 20 and not clear_line(r.position + Vector3.UP, p + Vector3.UP):
			var near = func(v: float) -> float: return road(clampi(roundi((v + HALF) / CELL), 0, N))
			var nx: float = near.call(r.position.x)
			var nz: float = near.call(r.position.z)
			if absf(r.position.x - nx) < 8 and absf(p.z - r.position.z) > 12: t = Vector3(nx, 0, r.position.z + signf(p.z - r.position.z) * 14)
			elif absf(r.position.z - nz) < 8: t = Vector3(r.position.x + signf(p.x - r.position.x) * 14, 0, nz)
			else: t = Vector3(nx, 0, nz)
		var diff = wrapf(atan2(t.x - r.position.x, t.z - r.position.z) - r.yaw, -PI, PI)
		r.steer = clampf(diff * 2, -1, 1)
		r.throttle = 0.4 if absf(diff) > 1 else 1.0
		if ride == null and d < 10: r.throttle = -1.0 if r.velocity.dot(f) > 1 else 0.0
		r.stuck = r.stuck + dt if r.velocity.length() < 2 and d > 12 else 0.0
		if r.stuck > 1.5: r.backing = 1.0; r.stuck = 0
		if r.backing > 0:
			r.backing -= dt; r.throttle = -1.0; r.steer = -r.steer
		return
	var hx = roundf(sin(r.heading))
	var hz = roundf(cos(r.heading))
	var along = r.position.x if hx != 0 else r.position.z
	var k = roundi((along + HALF) / CELL)
	var key = "%d,%d,%d" % [k, int(hx), int(hz)]
	if absf(along - road(k)) < 3 and r.turned != key:
		var opts = []
		for turn in [0.0, 0.0, PI / 2, -PI / 2]:
			var h = r.heading + turn
			if absf(r.position.x + sin(h) * 30) < HALF and absf(r.position.z + cos(h) * 30) < HALF: opts.append(h)
		r.heading = opts.pick_random() if opts.size() else r.heading + PI
		r.turned = "%d,%d,%d" % [k, int(roundf(sin(r.heading))), int(roundf(cos(r.heading)))]
	var x = roundf(sin(r.heading))
	var z = roundf(cos(r.heading))
	var lane = func(v: float) -> float: return road(clampi(roundi((v + HALF) / CELL), 0, N))
	var tx: float = r.position.x + x * 10 if x != 0 else lane.call(r.position.x) - z * 4
	var tz: float = r.position.z + z * 10 if z != 0 else lane.call(r.position.z) + x * 4
	r.steer = clampf(wrapf(atan2(tx - r.position.x, tz - r.position.z) - r.yaw, -PI, PI) * 2, -1, 1)
	var ahead = r.position + f * 7
	var wait = ahead.distance_to(player_pos()) < 4
	for o in rides:
		if o != r and o.position.distance_to(ahead) < 4: wait = true
	var v = r.velocity.dot(f)
	r.throttle = (-1.0 if v > 1 else 0.0) if wait else (0.7 if v < 11 else 0.0)

# ---------------------------------------------------------------- frame
func axis() -> Vector2:
	var k = Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	return (hud.stick + k).limit_length(1.0)

func _unhandled_key_input(e: InputEvent) -> void:
	if state != "play" or not e.pressed or e.echo: return
	var map = {KEY_E: "use", KEY_Q: "gun", KEY_B: "board", KEY_SPACE: "jump", KEY_1: "flick_ollie", KEY_2: "flick_kickflip", KEY_3: "flick_heelflip", KEY_4: "flick_shove"}
	if map.has(e.physical_keycode): press(map[e.physical_keycode])
	if e.physical_keycode == KEY_ESCAPE:
		if paused: resume()
		else: pause_menu()

func update_player(dt: float) -> void:
	var a = axis()
	var run = hud.down("run") or Input.is_physical_key_pressed(KEY_SHIFT)
	var jump = hud.down("jump") or Input.is_physical_key_pressed(KEY_SPACE)
	cool -= dt; aim_time -= dt
	var firing = hud.down("fire") or Input.is_physical_key_pressed(KEY_F)
	if firing: shoot()
	if ride != null:
		var r = ride
		r.steer = lerpf(r.steer, -a.x, minf(1.0, 9 * dt))
		r.throttle = a.y
		r.boost = run
		r.brake = jump and not r.two_wheels() and not r.is_board()
		# in the air the stick spins (left/right) and flips (up/down)
		r.air_x = -a.x
		r.air_y = a.y if r.type == "plane" or absf(a.y) > 0.6 else 0.0
		hero.position = r.position
		var b = r.model.global_transform.basis
		var seat = Vector3(0, 0.2, 0)
		var pose = [0.0, 0.0]
		if r.type == "moto": seat = Vector3(0, 0.1, -0.05); pose = [-1.2, -1.1]
		if r.type == "bmx": seat = Vector3(0, 0.12, -0.1); pose = [-0.8 + sin(t_total * 9) * 0.3 * float(a.y > 0), -1.0]
		if r.is_board():
			b = Basis(Vector3.UP, r.yaw + 1.2) * Basis(Vector3.BACK, r.lean)
			pose = [-0.25, -0.5 if not r.is_on_floor() else 0.1]
		hero_model.visible = not r.type in ["sedan", "sport", "police", "plane"]
		hero_model.global_transform = Transform3D(b, r.position + b * seat)
		hero_limbs.leg_l.rotation.x = pose[0]; hero_limbs.leg_r.rotation.x = pose[0] if not r.type == "bmx" else -1.6 - pose[0]
		hero_limbs.arm_l.rotation.x = pose[1]; hero_limbs.arm_r.rotation.x = pose[1]
		return
	hero_model.visible = true
	var v = hero.velocity
	if chuting:
		var dir = Vector3(sin(cam_yaw), 0, cos(cam_yaw))
		var right = Vector3(-cos(cam_yaw), 0, sin(cam_yaw))
		var want = dir * (6.0 + a.y * 6.0) + right * a.x * 7.0
		v.x = lerpf(v.x, want.x, 2 * dt); v.z = lerpf(v.z, want.z, 2 * dt)
		v.y = lerpf(v.y, -6.5, 3 * dt)
	elif tumble > 0:
		tumble -= dt
		v.y -= 24 * dt
		if hero.is_on_floor(): v.x *= exp(-4 * dt); v.z *= exp(-4 * dt)
	else:
		var speed = minf(1.0, a.length()) * (9.0 if run else 5.0)
		var yaw = cam_yaw + atan2(-a.x, a.y)
		var flat = Vector3(sin(yaw), 0, cos(yaw)) * speed
		v.x = flat.x; v.z = flat.z
		v.y -= 24 * dt
		if a.length() > 0.1 and aim_time <= 0: hero_model.rotation.y = yaw
		step_t += speed * dt * 1.7
	hero.velocity = v
	hero.move_and_slide()
	if chuting and hero.is_on_floor():
		chuting = false; chute.queue_free(); chute = null
	hero.position.x = clampf(hero.position.x, -LIMIT, LIMIT)
	hero.position.z = clampf(hero.position.z, -LIMIT, LIMIT)
	var roll = -1.5 if tumble > 0 else 0.0
	hero_model.position = hero.position
	hero_model.rotation = Vector3(roll, hero_model.rotation.y, 0)
	if chute: chute.position = hero.position + Vector3(0, 4.5, 0)
	var s = sin(step_t) * minf(1.0, Vector2(v.x, v.z).length() / 3.0) * 0.8
	hero_limbs.leg_l.rotation.x = s; hero_limbs.leg_r.rotation.x = -s
	hero_limbs.arm_l.rotation.x = -s
	hero_limbs.arm_r.rotation.x = -1.5 if aim_time > 0 or firing or mission == "heist" and stage == 2 else s
	for r in rides:
		var sp = r.velocity.length()
		if sp > 8 and tumble <= 0 and r.position.distance_to(hero.position) < 2.2:
			hero.velocity = r.velocity * 0.7 + Vector3(0, 5, 0); tumble = 1.5; hurt(sp)

func step(dt: float) -> void:
	t_total += dt
	msg_time -= dt
	respawn_timer -= dt
	if respawn_timer <= 0: respawn_world()
	update_player(dt)
	for r in rides.duplicate():
		if not is_instance_valid(r) or not r in rides: continue
		if r.ai != "" and not r.dead: think(r, dt)
		elif r != ride: r.throttle = 0; r.steer = 0
		# parked things far away are not simulated
		if r == ride or r.position.distance_to(player_pos()) < 160:
			r.ride(dt)
			r.try_grind(rails)
		for q in people:
			var sp = r.velocity.length()
			if sp > 5 and q.down <= 0 and Vector2(r.position.x - q.position.x, r.position.z - q.position.z).length() < 1.7 and r.position.y < 2:
				q.knock(r.velocity * 0.8, 3 + sp * 0.18, sp * 3)
				sfx(100, 0.1)
				if r == ride: crime(3 if q.kind == "cop" else 1)
	for r in rides.duplicate():
		if r.ai == "police" and r.position.distance_to(player_pos()) > 150: remove_ride(r)
	for q in people.duplicate():
		q.tick(dt)
	var cars = 0
	for r in rides:
		if r.ai == "traffic": cars += 1
	if cars < traffic_amount: spawn_traffic()
	var civ = 0
	for q in people:
		if q.kind == "civil": civ += 1
	if civ < 20: add_person("civil", sidewalk())
	update_wanted(dt)
	update_mission(dt)
	_prompts()
	for i in range(fx.size() - 1, -1, -1):
		var e = fx[i]
		e[1] -= dt
		if e[2] != Vector3.ZERO:
			e[2].y -= 20 * dt
			e[0].position += e[2] * dt
		if e[1] <= 0:
			e[0].queue_free(); fx.remove_at(i)

func _prompts() -> void:
	prompt = ""
	if ride != null:
		return
	var p = hero.position
	if mission == "heist" and stage == 2 and p.distance_to(places.bank + Vector3(0, 0, -6)) < 4: prompt = "DRILL"
	elif p.distance_to(places.guns + Vector3(0, 0, 3)) < 6: prompt = "BUY"
	elif p.distance_to(places.diner + Vector3(0, 0, 3)) < 6 and health < 100: prompt = "EAT $20"
	else:
		for r in rides:
			if r.position.distance_to(p) < 4.5 and not r.dead: prompt = "GET IN" if r.type in ["sedan", "sport", "police", "plane"] else "RIDE"

func camera(dt: float) -> void:
	look_idle += dt
	var p = player_pos()
	if ride != null and look_idle > 1.2 and Vector2(ride.velocity.x, ride.velocity.z).length() > 2:
		cam_yaw = lerp_angle(cam_yaw, ride.yaw, minf(1.0, 3 * dt))
	var speed = ride.velocity.length() if ride != null else 0.0
	var dist = 5.0
	if ride != null:
		dist = {"plane": 14.0, "skate": 5.0, "bmx": 5.5, "moto": 6.5}.get(ride.type, 8.0) + speed * 0.06
	if chuting: dist = 10.0
	var at = p + Vector3(0, 1.8, 0)
	var off = Vector3(-sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), -cos(cam_yaw) * cos(cam_pitch))
	var q = PhysicsRayQueryParameters3D.create(at, at + off * dist, 1)
	q.hit_back_faces = true
	var hit = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty(): dist = maxf(0.8, at.distance_to(hit.position) - 0.4)
	cam.position = at + off * dist
	cam.look_at(at + Vector3(0, 0.2, 0))
	cam.fov = 65 + minf(14.0, speed * 0.3)

func _physics_process(dt: float) -> void:
	if state == "loading" or paused: return
	if state == "menu":
		t_total += dt
		var a = t_total * 0.07
		cam.position = Vector3(sin(a) * 210, 95, cos(a) * 210)
		cam.look_at(Vector3(0, 10, 0))
		return
	if state == "intro":
		# satellite view that drops onto the player in three steps
		intro_t += dt
		var p = player_pos()
		var heights = [330.0, 170.0, 65.0, 4.0]
		var i = mini(int(intro_t / 0.9), 2)
		var k = smoothstep(0.55, 1.0, intro_t / 0.9 - i)
		var h = lerpf(heights[i], heights[i + 1], k)
		cam.position = p + Vector3(0, h, -5.0 - h * 0.02)
		cam.look_at(p + Vector3(0, 1.5, 0))
		if intro_t > 2.7:
			state = "play"; cam_yaw = 0; cam_pitch = 0.3
			say("Welcome to Ville Chaude", 3)
		return
	if hud.editing: return
	step(dt)
	camera(dt)
