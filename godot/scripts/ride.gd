# Every rideable thing: cars, motorcycle, BMX, skateboard, plane.
extends CharacterBody3D

const SPECS = {
	"sedan":  {"top": 34.0, "acc": 13.0, "turn": 1.9, "grip": 7.0, "mass": 1.4, "r": 1.0, "len": 1.3, "hp": 120.0},
	"sport":  {"top": 50.0, "acc": 22.0, "turn": 2.2, "grip": 6.0, "mass": 1.2, "r": 1.0, "len": 1.2, "hp": 110.0},
	"police": {"top": 38.0, "acc": 15.0, "turn": 2.0, "grip": 7.0, "mass": 1.6, "r": 1.0, "len": 1.3, "hp": 150.0},
	"moto":   {"top": 52.0, "acc": 25.0, "turn": 2.6, "grip": 9.0, "mass": 0.45, "r": 0.45, "len": 0.65, "hp": 80.0},
	"bmx":    {"top": 17.0, "acc": 9.0, "turn": 2.8, "grip": 9.0, "mass": 0.2, "r": 0.4, "len": 0.45, "hp": 60.0},
	"skate":  {"top": 15.0, "acc": 8.0, "turn": 2.7, "grip": 8.0, "mass": 0.15, "r": 0.3, "len": 0.3, "hp": 999.0},
	"plane":  {"top": 60.0, "acc": 11.0, "turn": 1.1, "grip": 5.0, "mass": 2.0, "r": 1.3, "len": 2.0, "hp": 130.0},
}
const G = 24.0

var game
var type := "sedan"
var spec := {}
var model: Node3D
var hp := 100.0
var yaw := 0.0
var steer := 0.0
var throttle := 0.0
var brake := false
var boost := false
var ai := ""          # "", "traffic", "police"
var heading := 0.0
var turned := ""
var stuck := 0.0
var backing := 0.0
var dead := false
var up := Vector3.UP
var lean := 0.0
var airtime := 0.0
var spin := 0.0       # tricks done since take-off
var flip := 0.0
var board_roll := 0.0
var board_yaw := 0.0
var roll_goal := 0.0
var yaw_goal := 0.0
var trick_names: Array = []
var grind = null      # [a, b, direction]
var balance := 0.0
var air_x := 0.0
var air_y := 0.0
var pitch := 0.0      # plane only
var cool := 0.0
var hop_time := 0.0  # ground physics is ignored right after a jump

func setup(g, t: String, pos: Vector3, y: float) -> void:
	game = g; type = t; spec = SPECS[t]; hp = spec.hp; yaw = y
	collision_layer = 2
	collision_mask = 3
	floor_max_angle = deg_to_rad(68)
	floor_snap_length = 0.45
	floor_stop_on_slope = false
	floor_block_on_wall = false
	for s in [-1.0, 1.0]:
		var c = CollisionShape3D.new()
		var sh = SphereShape3D.new(); sh.radius = spec.r
		c.shape = sh
		c.position = Vector3(0, spec.r, s * spec.len)
		add_child(c)
	model = game.make(t)
	add_child(model)
	model.top_level = true
	position = pos
	rotation.y = yaw
	_pose(0.0)

func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

func is_board() -> bool:
	return type == "skate"

func two_wheels() -> bool:
	return type == "moto" or type == "bmx"

func jump() -> void:
	if (is_on_floor() or grind != null) and type in ["skate", "bmx", "moto"]:
		grind = null
		velocity.y = maxf(velocity.y, 0.0) + (8.0 if type == "moto" else 8.6)
		hop_time = 0.15
		airtime = 0; spin = 0; flip = 0
		floor_snap_length = 0.0
		position.y += 0.08

func flick(kind: String) -> void:
	if not is_board():
		return
	if is_on_floor() or grind != null:
		jump()
	if kind == "ollie":
		return
	if kind == "kickflip": roll_goal += TAU; trick_names.append("Kickflip")
	if kind == "heelflip": roll_goal -= TAU; trick_names.append("Heelflip")
	if kind == "shove": yaw_goal += TAU; trick_names.append("360 Shove-it")

func ride(dt: float) -> void:
	cool -= dt
	if type == "plane":
		_fly(dt)
		return
	if grind != null:
		_grind(dt)
		return
	var f = forward()
	hop_time -= dt
	var floor_now = is_on_floor() and hop_time <= 0
	var before = velocity
	if floor_now:
		var n = get_floor_normal()
		up = up.slerp(n, minf(1.0, 14 * dt)).normalized()
		f = (f - n * f.dot(n)).normalized()
		var r = n.cross(f).normalized()
		var vf = velocity.dot(f)
		var vr = velocity.dot(r)
		var top = spec.top * (1.25 if boost else 1.0)
		if not dead:
			if throttle > 0:
				vf += spec.acc * (1.5 if boost else 1.0) * throttle * maxf(0.0, 1.0 - vf / top) * dt
			elif throttle < 0:
				vf += throttle * (28.0 if vf > 0.5 else spec.acc * 0.6) * dt
		vf = maxf(vf, -10.0)
		var drag = 0.1 if throttle != 0 else (0.15 if is_board() or type == "bmx" else 0.55)
		vf -= vf * (drag + (1.0 if brake else 0.0)) * dt
		vf += Vector3.DOWN.dot(f) * G * dt      # gravity along slopes: pump the quarter pipe
		var grip = 1.3 if brake and not two_wheels() and not is_board() else (spec.grip * 0.45 if absf(vr) > 9 else spec.grip)
		vr *= exp(-grip * dt)
		var rate = steer * spec.turn * clampf(vf / (3.0 if is_board() else 7.0), -1, 1) / (1.0 + absf(vf) / 42.0) * (1.45 if brake else 1.0)
		if is_board() and absf(vf) < 3.0:
			rate = steer * spec.turn
		yaw += rate * dt
		var want_lean = -atan(vf * rate / 22.0) if two_wheels() else clampf(vf * rate * 0.0035, -0.11, 0.11)
		lean = lerpf(lean, want_lean, minf(1.0, 7 * dt))
		velocity = f * vf + r * vr
		if velocity.y <= 0.01:
			velocity -= n * 1.5
		floor_snap_length = 0.45
	else:
		velocity.y -= G * dt
		up = up.slerp(Vector3.UP, minf(1.0, 2.5 * dt)).normalized()
		airtime += dt
		var dy = air_x * (7.0 if is_board() else 3.6) * dt if absf(air_x) > 0.75 else 0.0
		yaw += dy; spin += dy
		if type != "skate":
			var df = air_y * 4.2 * dt
			flip += df
	rotation.y = yaw
	move_and_slide()
	var now_floor = is_on_floor()
	if now_floor and not floor_now:
		_land(before)
	if floor_now and not now_floor:
		airtime = 0; spin = 0; flip = 0
	_walls(before)
	if absf(position.x) > game.LIMIT or absf(position.z) > game.LIMIT:
		position.x = clampf(position.x, -game.LIMIT, game.LIMIT)
		position.z = clampf(position.z, -game.LIMIT, game.LIMIT)
		velocity *= -0.3
	board_roll = move_toward(board_roll, roll_goal, 17 * dt)
	board_yaw = move_toward(board_yaw, yaw_goal, 15 * dt)
	_pose(dt)

func _land(before: Vector3) -> void:
	var mine = game.ride == self
	var flip_off = absf(wrapf(flip, -PI, PI))
	var vh = Vector2(velocity.x, velocity.z)
	var side = 0.0
	if vh.length() > 4 and airtime > 0.35:
		var a = absf(wrapf(atan2(vh.x, vh.y) - yaw, -PI, PI))
		side = minf(a, PI - a)
	var bad = flip_off > 0.9 or (airtime > 0.8 and side > 1.0) or absf(board_roll - roll_goal) > 1.0 or absf(board_yaw - yaw_goal) > 1.2
	if mine and airtime > 0.6:
		if bad:
			game.say("BAILED!")
			if two_wheels() or is_board():
				game.eject(10.0)
			else:
				damage(35)
		else:
			var parts = trick_names.duplicate()
			if absf(spin) > 2.6: parts.append("%d spin" % (roundi(absf(spin) / PI) * 180))
			if absf(flip) > 5.0: parts.append("Flip")
			var pts = int(airtime * 100 + absf(spin) * 60 + absf(flip) * 120 + trick_names.size() * 250)
			if pts > 90:
				game.score_trick(" + ".join(parts) if parts else "Big air", pts)
	elif -before.y > 17:
		damage((-before.y - 17) * 4)
	airtime = 0; spin = 0; flip = 0; trick_names.clear()
	board_roll = 0; roll_goal = 0; board_yaw = 0; yaw_goal = 0

func _walls(before: Vector3) -> void:
	for i in get_slide_collision_count():
		var c = get_slide_collision(i)
		var n = c.get_normal()
		if absf(n.y) > 0.4:
			continue
		var other = c.get_collider()
		var hit = -(before - (other.velocity if other is CharacterBody3D else Vector3.ZERO)).dot(n)
		if hit < 4 or cool > 0:
			continue
		cool = 0.4
		if other != null and other.get("spec") != null:
			other.velocity -= n * hit * spec.mass / (spec.mass + other.spec.mass)
			other.damage(hit * spec.mass * 0.6)
			if game.ride == self and other.ai == "police":
				game.crime(1)
		velocity += n * hit * 0.35
		if hit > 10:
			damage((hit - 10) * 1.6)
			game.sfx(110, 0.2)
		if game.ride == self and ((type == "moto" and hit > 17) or (type in ["bmx", "skate"] and hit > 8)):
			game.eject(hit)
		return

func _grind(dt: float) -> void:
	var a: Vector3 = grind[0]
	var b: Vector3 = grind[1]
	var d = (b - a).normalized() * grind[2]
	var v = maxf(5.0, velocity.length() - 1.5 * dt)
	velocity = d * v
	position += velocity * dt
	balance += (balance * 1.6 + randf_range(-1.2, 1.2) - steer * -3.0) * dt
	lean = balance * 0.5
	game.grind_points += dt * 120
	var t = (position - a).dot(b - a) / (b - a).length_squared()
	if absf(balance) > 1.0:
		grind = null; game.eject(6.0)
	elif t < 0 or t > 1:
		grind = null
		velocity.y = 3.0
		game.score_trick("Grind", int(game.grind_points))
		airtime = 0
	_pose(dt)

func try_grind(rails: Array) -> void:
	if not is_board() or grind != null or is_on_floor() or velocity.y > 0:
		return
	for rail in rails:
		var a: Vector3 = rail[0]
		var b: Vector3 = rail[1]
		var t = clampf((position - a).dot(b - a) / (b - a).length_squared(), 0, 1)
		var p = a.lerp(b, t)
		if Vector2(position.x - p.x, position.z - p.z).length() < 0.8 and absf(position.y - p.y) < 0.6 and t > 0.02 and t < 0.98:
			var dirn = 1.0 if velocity.dot(b - a) >= 0 else -1.0
			grind = [a, b, dirn]
			position = p
			yaw = atan2((b - a).x * dirn, (b - a).z * dirn)
			balance = randf_range(-0.15, 0.15)
			game.grind_points = 100.0
			trick_names.clear(); board_roll = 0; roll_goal = 0; board_yaw = 0; yaw_goal = 0
			return

func _fly(dt: float) -> void:
	var floor_now = is_on_floor()
	var v = velocity.length()
	var mine = game.ride == self
	var power = 1.0 if (mine and (boost or throttle > 0.5)) else 0.0
	v += (power * spec.acc - v * 0.14 - (8.0 if brake else 0.0) - sin(pitch) * 14.0) * dt
	v = clampf(v, 0, spec.top)
	var climb = air_y if mine else 0.0
	if floor_now:
		pitch = clampf(move_toward(pitch, 0.3 if climb > 0.3 and v > 24 else 0.0, dt), 0, 0.3)
		yaw += steer * 0.8 * dt * clampf(v / 8.0, 0, 1)
		lean = lerpf(lean, 0.0, 6 * dt)
	else:
		pitch = clampf(pitch + climb * 0.9 * dt, -0.8, 0.7)
		if absf(climb) < 0.1:
			pitch = move_toward(pitch, 0.0, 0.3 * dt)
		yaw += steer * spec.turn * dt
		lean = lerpf(lean, -steer * 0.7, 3 * dt)
	var dir = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var before = dir * v
	velocity = before
	if not floor_now and v < 22:
		velocity.y -= (22 - v) * 0.8      # stall
	elif floor_now and pitch <= 0.02:
		velocity.y = -1.0
	floor_snap_length = 0.0 if pitch > 0.05 else 0.4
	rotation.y = yaw
	move_and_slide()
	for i in get_slide_collision_count():
		var n = get_slide_collision(i).get_normal()
		if -before.dot(n) > 14 and not dead:
			damage(999)
			return
	position.y = minf(position.y, 120.0)
	if absf(position.x) > game.LIMIT or absf(position.z) > game.LIMIT:
		position.x = clampf(position.x, -game.LIMIT, game.LIMIT)
		position.z = clampf(position.z, -game.LIMIT, game.LIMIT)
		yaw += PI
	var prop = model.find_child("prop", true, false)
	if prop: prop.rotate_object_local(Vector3.BACK, v * dt * 2)
	up = Vector3.UP
	_pose(dt)

func _pose(dt: float) -> void:
	var f = forward()
	f = (f - up * f.dot(up)).normalized()
	var b = Basis(up.cross(f).normalized(), up, f)
	if type == "plane":
		b = b * Basis(Vector3.RIGHT, -pitch)
	b = b * Basis(Vector3.BACK, lean) * Basis(Vector3.RIGHT, -flip)
	if two_wheels() and boost and throttle > 0 and is_on_floor() and velocity.length() > 4 and type == "moto":
		b = b * Basis(Vector3.RIGHT, -0.38)      # wheelie
	if is_board():
		b = b * Basis(Vector3.UP, board_yaw) * Basis(Vector3.BACK, board_roll)
	if (is_board() or two_wheels()) and not is_on_floor() and grind == null:
		b = b * Basis(Vector3.RIGHT, -clampf(velocity.y * 0.075, -0.15, 0.6))
	model.global_transform = Transform3D(b, global_position)
	var spin_by = velocity.dot(f) * dt / 0.4
	for c in model.get_children():
		if str(c.name).begins_with("wheel"):
			c.rotation_order = EULER_ORDER_YXZ
			c.rotation.x += spin_by
			if str(c.name).begins_with("wheel_f"):
				c.rotation.y = steer * 0.4

func damage(d: float) -> void:
	if dead or is_board():
		return
	hp -= d
	if game.ride == self and d > 8:
		game.hurt(d * 0.12)
	if hp <= 0:
		game.explode(self)
