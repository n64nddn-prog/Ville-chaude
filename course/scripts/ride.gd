# Arcade car and motorcycle physics with weight transfer, drift, charged hop and air control.
extends CharacterBody3D

const G = 24.0
var game
var type := ""
var bike := false
var top := 50.0
var acc := 20.0
var grip := 7.0
var mass := 1.3
var turn := 2.1
var model: Node3D
var yaw := 0.0
var steer := 0.0
var brake := 0.0
var drift := false
var nitro := 1.0
var nitro_on := false
var nitro_time := 3.0
var up := Vector3.UP
var lean := 0.0
var pitch := 0.0
var flip := 0.0
var crouch := 0.0
var hop_time := 0.0
var airtime := 0.0
var down := 0.0        # seconds left lying on the road
var air_y := 0.0
var cp := 1            # next checkpoint
var lap := 0
var finished := 0.0
var ai := false
var lane := 0.0
var skill := 0.9
var stuck := 0.0
var hit_cool := 0.0

func setup(g, t: String, pos: Vector3, y: float) -> void:
	game = g; type = t; yaw = y
	var s = game.SPECS[t]
	top = s.top; acc = s.acc; grip = s.grip; bike = s.bike
	mass = 0.45 if bike else 1.3
	turn = 2.6 if bike else 2.1
	collision_layer = 2; collision_mask = 3
	floor_max_angle = deg_to_rad(55); floor_snap_length = 0.45
	floor_stop_on_slope = false; floor_block_on_wall = false
	for k in [-1.0, 1.0]:
		var c = CollisionShape3D.new(); var sh = SphereShape3D.new()
		sh.radius = 0.45 if bike else 1.0
		c.shape = sh; c.position = Vector3(0, sh.radius, k * (0.65 if bike else 1.25))
		add_child(c)
	model = game.make(t); add_child(model); model.top_level = true
	if bike:
		var r = game.make("rider"); model.add_child(r); r.position = Vector3(0, 1.08, -0.1)
	position = pos; rotation.y = yaw
	pose(0.0)

func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

func jump(power: float) -> void:
	if not is_on_floor() or down > 0: return
	velocity.y = maxf(velocity.y, 0.0) + power
	hop_time = 0.15; position.y += 0.08; floor_snap_length = 0.0
	airtime = 0; flip = 0

func ride(dt: float) -> void:
	hop_time -= dt; hit_cool -= dt
	var f = forward()
	var floor_now = is_on_floor() and hop_time <= 0
	var before = velocity
	if down > 0:
		down -= dt
		velocity.x *= exp(-2.5 * dt); velocity.z *= exp(-2.5 * dt)
		velocity.y -= G * dt
		move_and_slide()
		lean = lerpf(lean, 1.45, minf(1.0, 8 * dt))
		if down <= 0: game.replace_ride(self)
		pose(dt)
		return
	var using = nitro_on and nitro > 0
	if using: nitro = maxf(0.0, nitro - dt / nitro_time)
	else: nitro = minf(1.0, nitro + dt * 0.04)
	if floor_now:
		var n = get_floor_normal()
		up = up.normalized().slerp(n.normalized(), minf(1.0, 14 * dt)).normalized()
		f = (f - n * f.dot(n)).normalized()
		var r = n.cross(f).normalized()
		var vf = velocity.dot(f)
		var vr = velocity.dot(r)
		if game.racing:
			var limit = top * (1.3 if using else 1.0) * (skill if ai else 1.0)
			if brake > 0:
				vf -= brake * (30.0 if vf > 0.5 else acc * 0.5) * dt
			else:
				vf += acc * (1.8 if using else 1.0) * maxf(-0.3, 1.0 - vf / limit) * dt
		vf = maxf(vf, -9.0)
		vf -= vf * (0.06 + (0.35 if drift else 0.0)) * dt
		vf += Vector3.DOWN.dot(f) * G * dt
		var g = 1.5 if drift and not bike else (grip * 0.5 if absf(vr) > 10 else grip)
		vr *= exp(-g * dt)
		if absf(vr) > 5 and drift: nitro = minf(1.0, nitro + dt * 0.25)
		var rate = steer * turn * clampf(vf / 7.0, -1, 1) / (1.0 + absf(vf) / 45.0) * (1.55 if drift else 1.0)
		yaw += rate * dt
		var want = -atan(vf * rate / 22.0) if bike else clampf(vf * rate * 0.0035, -0.12, 0.12)
		lean = lerpf(lean, want, minf(1.0, 7 * dt))
		# weight transfer: squat on throttle, dive on the brakes, wheelie on nitro
		var squat = 0.09 if brake > 0 and vf > 3 else (-0.42 if bike and using else -0.035)
		pitch = lerpf(pitch, squat, minf(1.0, 5 * dt))
		velocity = f * vf + r * vr
		if velocity.y <= 0.01: velocity -= n * 1.5
		floor_snap_length = 0.45
	else:
		velocity.y -= G * dt
		up = up.normalized().slerp(Vector3.UP, minf(1.0, 2.5 * dt)).normalized()
		airtime += dt
		yaw += steer * 0.9 * dt
		flip += air_y * 3.2 * dt
		pitch = lerpf(pitch, -clampf(velocity.y * 0.045, -0.2, 0.45), minf(1.0, 8 * dt))
	rotation.y = yaw
	move_and_slide()
	if is_on_floor() and not floor_now and hop_time <= 0:
		if bike and absf(wrapf(flip, -PI, PI)) > 1.3:
			crash()
		elif airtime > 0.9:
			nitro = minf(1.0, nitro + airtime * 0.25)
			if not ai: game.say("BEAU SAUT  %.1f s" % airtime, 1.5)
		airtime = 0; flip = 0
	walls(before)
	pose(dt)

func walls(before: Vector3) -> void:
	for i in get_slide_collision_count():
		var c = get_slide_collision(i)
		var n = c.get_normal()
		if absf(n.y) > 0.5: continue
		var other = c.get_collider()
		var is_ride = other is CharacterBody3D
		var hit = -(before - (other.velocity if is_ride else Vector3.ZERO)).dot(n)
		if hit < 4 or hit_cool > 0: continue
		hit_cool = 0.3
		if is_ride:      # momentum is shared according to weight
			other.velocity -= n * hit * mass / (mass + other.mass)
			velocity += n * hit * other.mass / (mass + other.mass)
		else:
			velocity += n * hit * 0.4
		velocity *= 0.9
		if not ai: game.thud(hit)
		if bike and hit > 32.0: crash()   # only a full-speed head-on
		return

func crash() -> void:
	down = 0.8
	if not ai: game.say("CHUTE !", 1.5)

func pose(_dt: float) -> void:
	var f = forward()
	f = (f - up * f.dot(up)).normalized()
	var b = Basis(up.cross(f).normalized(), up, f)
	b = b * Basis(Vector3.BACK, lean) * Basis(Vector3.RIGHT, pitch - flip + crouch * 0.12)
	model.global_transform = Transform3D(b.orthonormalized(), global_position - Vector3(0, crouch * 0.16, 0))
	var roll = velocity.dot(f) * get_physics_process_delta_time() / 0.4
	for c in model.get_children():
		if str(c.name).begins_with("wheel"):
			c.rotation_order = EULER_ORDER_YXZ
			c.rotation.x += roll
			if str(c.name).begins_with("wheel_f"): c.rotation.y = steer * 0.4
