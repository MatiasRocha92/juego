extends TestSuite

## JUG-351: física del soldado nuevo.
## - SF-01: catorce cuerpos, 85 kg, ninguno en dedos, mochila ni accesorios; de pie no existe ninguno.
## - SF-02: herida leve: el torso se sacude menos de 0,2 s y vuelve, sin caerse.
## - SF-03: los que caen quedan tendidos, quietos y sin cuerpos físicos, y la pose no salta al congelarse.
## - SF-04: rodillas y codos no quedan doblados al revés; en el golpe contra el piso ceden un instante, con tope.
## - SF-05: nadie atraviesa el piso ni el escalón, y el arma queda apoyada.
## - SF-06: la explosión empuja hacia afuera, más al que está más cerca, y no toca al que está lejos.
## - SF-07: un cuerpo ya quieto se despierta con otra explosión.
## - SF-08: se levanta desde donde cayó, y vuelve a chocar la cápsula de quien lo lleva.
## - SF-09: muchas caídas a la vez se reparten entre pasos.

const HINGES: Array[String] = ["shin_L", "shin_R", "forearm_L", "forearm_R"]


func run() -> void:
	seed(351)
	await tree.process_frame
	var world := Node3D.new()
	tree.root.add_child(world)
	_solid(world, BoxShape3D.new(), Vector3(120, 1, 120), Vector3(0, -0.5, 0))
	_solid(world, BoxShape3D.new(), Vector3(2, 0.4, 2), Vector3(12, 0.2, -1.0))        # escalón detrás del último
	var body := CharacterBody3D.new()
	world.add_child(body)
	body.position = Vector3(0, 0, 12)
	var carried := _soldier(body, "red_regular_rifleman", Vector3.ZERO)
	var layers := body.collision_layer

	var plain := carried.physics
	check(carried.skeleton.get_node_or_null("PhysicalBoneSimulator3D") == null and is_equal_approx(PhysicalSkeleton.total_mass(), 85.0) and PhysicalSkeleton.BODIES.size() == 14, "SF-01 85 kg en 14 cuerpos, que de pie no existen")

	carried.play(&"idle_aiming", 0.0)
	await _steps(5)
	var straight := _chest_up(carried)
	plain.take_hit("chest", Vector3.BACK, 100.0, false)
	var bent := 0.0
	var start := Time.get_ticks_msec()
	var length := 0.0
	while Time.get_ticks_msec() - start < 400:
		await tree.process_frame
		if plain._reaction.amount() > 0.0:
			bent = maxf(bent, plain._reaction.amount() * rad_to_deg(plain._reaction._angle))
			length = float(Time.get_ticks_msec() - start) / 1000.0
	check(bent > 5.0 and length < 0.25 and not plain.is_down() and rad_to_deg(_chest_up(carried).angle_to(straight)) < 6.0, "SF-02 se sacude %.0f° y vuelve, de pie" % bent)

	var squad: Array[SoldierV2] = []
	var clips: Array[StringName] = [&"idle_aiming", &"run_forward", &"idle_crouching_aiming", &"idle"]
	var ids: Array = SoldierCatalog.roles().keys()
	for i: int in 16:
		var soldier := _soldier(world, ids[i], Vector3(float(i % 5) * 3.0, 0, float(i / 5) * -5.0))
		soldier.play(clips[i % 4], 0.0)
		squad.append(soldier)
	await _steps(5)
	for i: int in 16:
		squad[i].physics.take_hit(["chest", "head", "hand_L", "thigh_R"][i % 4], Vector3(sin(i * 2.4), 0, cos(i * 2.4)) if i != 4 else Vector3.FORWARD, 60.0, true)
	await tree.physics_frame
	await tree.physics_frame
	var started := 0
	for soldier: SoldierV2 in squad:
		started += int(not soldier.physics._bodies.is_empty())
	check(started <= SoldierPhysics.STARTS_PER_STEP * 2 and started > 0 and squad[15].physics.is_down(), "SF-09 empiezan de a pocos (%d en dos pasos)" % started)
	var backwards := 0.0
	var impact := 0.0
	var deepest := 0.0
	var jump := 0.0
	var before: Dictionary = {}
	for step: int in 600:
		await tree.physics_frame
		for soldier: SoldierV2 in squad:
			var physics := soldier.physics
			if physics.state == SoldierPhysics.State.FALLING and not physics._bodies.is_empty():
				before[soldier] = [physics.bone_position("head"), physics.bone_position("shin_L")]
				for bone: String in physics._bodies:
					deepest = minf(deepest, physics.bone_position(bone).y)
				if physics._time > 1.0:
					for hinge: String in HINGES:
						var bend := PhysicalSkeleton.hinge_bend(physics._bodies[hinge])
						impact = minf(impact, bend)
						if physics._still > 0.5:
							backwards = minf(backwards, bend)
			elif physics.state == SoldierPhysics.State.RESTING and before.has(soldier):
				var skeleton := soldier.skeleton
				var ball: Vector3 = PhysicalSkeleton.BODIES[3]["center"]
				jump = maxf(jump, (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("head")) * ball).distance_to(before[soldier][0]))
				before.erase(soldier)
	var lying := true
	var gun := 0.0
	for soldier: SoldierV2 in squad:
		var step_height := 0.4 if soldier == squad[4] else 0.0
		lying = lying and soldier.physics.state == SoldierPhysics.State.RESTING and soldier.skeleton.get_node_or_null("PhysicalBoneSimulator3D") == null and soldier.physics.bone_position("chest").y < 0.45 + step_height
		gun = maxf(gun, soldier.physics.bone_position("prop_weapon").y - step_height)
	check(lying and jump < 0.02, "SF-03 los 16 tendidos y congelados sin saltar (%.0f mm)" % (jump * 1000.0))
	check(backwards > -4.0 and impact > -20.0, "SF-04 ningún codo ni rodilla queda al revés (quieto %.1f°, en el golpe %.1f°)" % [backwards, impact])
	check(deepest > -0.05 and gun < 0.4, "SF-05 nada atraviesa el piso (%.0f mm) y el arma queda apoyada (%.0f cm)" % [deepest * 1000.0, gun * 100.0])
	for soldier: SoldierV2 in squad:
		soldier.queue_free()

	var origin := Vector3(-30, 0.1, 0)
	var near := _soldier(world, "blue_regular_rifleman", origin + Vector3(1.5, -0.1, 0))
	var middle := _soldier(world, "red_regular_rifleman", origin + Vector3(0, -0.1, 3.5))
	var far := _soldier(world, "red_regular_medic", origin + Vector3(-9, -0.1, 0))
	for soldier: SoldierV2 in [near, middle, far]:
		soldier.play(&"idle", 0.0)
	await _steps(3)
	var reached := [near.physics.apply_explosion(origin, 620.0, 6.0), middle.physics.apply_explosion(origin, 620.0, 6.0), far.physics.apply_explosion(origin, 620.0, 6.0)]
	await _steps(4)
	var pushed := [(near.physics._bodies["pelvis"] as PhysicalBone3D).linear_velocity.x, (middle.physics._bodies["pelvis"] as PhysicalBone3D).linear_velocity.z]
	check(reached == [true, true, false] and not far.physics.is_down() and pushed[0] > pushed[1] * 1.3 and pushed[1] > 0.5, "SF-06 el cercano sale a %.1f m/s y el otro a %.1f" % pushed)
	await _steps(236)

	near.physics.freeze_ragdoll_after_settle(true)
	var rested := near.physics.bone_position("pelvis")
	near.physics.apply_explosion(rested + Vector3(-1.0, 0, 0), 700.0, 6.0)
	await _steps(120)
	check(near.physics.bone_position("pelvis").x > rested.x + 0.5, "SF-07 el cuerpo quieto vuelve a volar")

	plain.velocity = Vector3(0, 0, 4)
	plain.take_hit("chest", Vector3.BACK, 40.0, true)
	var loose := body.collision_layer == 0
	await _steps(180)
	var fallen := plain.bone_position("pelvis")
	carried.get_up()
	var moved := (carried.skeleton.global_transform * carried.skeleton.get_bone_global_pose(carried.skeleton.find_bone("pelvis")).origin - fallen) * Vector3(1, 0, 1)
	await _steps(5)
	check(loose and body.collision_layer == layers and fallen.z > 12.8 and moved.length() < 0.06 and not plain.is_down() and carried.player.is_playing(), "SF-08 se levanta donde cayó (%.0f mm), a %.1f m por la carrera" % [moved.length() * 1000.0, fallen.z - 12.0])
	world.queue_free()
	await tree.process_frame


func _soldier(parent: Node, id: String, at: Vector3) -> SoldierV2:
	var soldier := SoldierV2.new()
	parent.add_child(soldier)
	soldier.setup(id)
	soldier.position = at
	return soldier


func _solid(parent: Node, shape: BoxShape3D, size: Vector3, at: Vector3) -> void:
	var solid := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	shape.size = size
	collider.shape = shape
	solid.add_child(collider)
	parent.add_child(solid)
	solid.position = at


func _steps(count: int) -> void:
	for i: int in count:
		await tree.physics_frame


func _chest_up(soldier: SoldierV2) -> Vector3:
	return soldier.skeleton.get_bone_global_pose(soldier.skeleton.find_bone("chest")).basis.y.normalized()

