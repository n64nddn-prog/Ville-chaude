extends Node3D

var game
var kind := "civil"
var hp := 30.0
var limbs := {}
var down := 0.0
var vel := Vector3.ZERO
var yaw := 0.0
var shot := 1.5
var panic := 0.0
var step_t := 0.0
var still := false      # tellers and guards stay at their post
var scared := false     # hands up

func setup(g, k: String, pos: Vector3) -> void:
	game = g; kind = k
	hp = 30.0 if k == "civil" else 60.0
	var m = game.make("civil" if k == "teller" else ("cop" if k == "guard" else k))
	add_child(m)
	for n in ["leg_l", "leg_r", "arm_l", "arm_r"]:
		limbs[n] = m.find_child(n, true, false)
	position = pos
	yaw = randf() * TAU

func walk(speed: float, dt: float) -> void:
	step_t += speed * dt * 1.7
	var s = sin(step_t) * minf(1.0, speed / 3.0) * 0.8
	if limbs.leg_l:
		limbs.leg_l.rotation.x = s; limbs.leg_r.rotation.x = -s
		limbs.arm_l.rotation.x = -3.0 if scared else -s
		limbs.arm_r.rotation.x = -3.0 if scared else s

func knock(v: Vector3, lift: float, dmg: float) -> void:
	hp -= dmg
	vel = v; vel.y = lift
	down = 8.0 if hp <= 0 else 2.5
	panic = 6.0

func tick(dt: float) -> void:
	if down > 0:
		down -= dt
		vel.y -= 24 * dt
		position += vel * dt
		if position.y <= 0:
			position.y = 0
			vel = vel * exp(-6 * dt); vel.y = 0
		rotation.x = lerpf(rotation.x, -1.55, minf(1.0, 9 * dt))
		if down <= 0:
			if hp <= 0:
				game.remove_person(self)
			else:
				rotation.x = 0
		return
	var to = game.player_pos() - position
	var d = Vector2(to.x, to.z).length()
	var speed = 0.0 if still else 1.5
	var hostile = (kind == "cop" and game.stars > 0) or (kind == "thug" and d < 40) or (kind == "guard" and game.alarm)
	if hostile and not scared:
		yaw = atan2(to.x, to.z)
		var see = d < 28 and game.clear_line(position + Vector3.UP * 1.4, game.player_pos() + Vector3.UP * 1.2)
		speed = 0.0 if (see and d < 14) or still else 4.0
		shot -= dt
		if see and shot <= 0:
			shot = randf_range(1.1, 2.2)
			game.tracer(position + Vector3.UP * 1.4, game.player_pos() + Vector3.UP * 1.2)
			game.sfx(300, 0.1)
			if randf() < 0.5 * (1.0 - d / 40.0):
				game.hurt(6)
	elif scared:
		speed = 0.0
		yaw = atan2(to.x, to.z)
	elif panic > 0 and not still:
		panic -= dt
		yaw = atan2(-to.x, -to.z)
		speed = 5.0
	elif randf() < dt * 0.25:
		yaw += [-1.57, 1.57].pick_random()
	if kind == "thug" and not hostile:
		speed = 0.0
	if speed > 0:
		var dir = Vector3(sin(yaw), 0, cos(yaw))
		if game.clear_line(position + Vector3.UP, position + Vector3.UP + dir * 0.9):
			position += dir * speed * dt
		else:
			yaw += 1.6
	rotation = Vector3(0, yaw, 0)
	walk(speed, dt)
