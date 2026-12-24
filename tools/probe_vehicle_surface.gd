extends SceneTree
## JUG-235: mide cuánto se separan los efectos y marcas de un impacto de la chapa que se VE del Bradley.
## Dispara con el panel del laboratorio (Bradley invencible) en varias zonas y compara:
## - efecto de entrada (bola, chispas, destello) de los que rebotan o perforan (salen en el acto) contra «lo visible»:
##   el primer cruce del tiro (desde el tirador) con la malla visible. Profundidad con signo sobre el
##   tiro: + detrás de la chapa (tapado), − delante (en el aire);
## - todos los efectos (también las esquirlas del HEI y las salidas): a cuánto quedan de la malla sobre su normal y
##   si tienen chapa visible delante (tapados);
## - cada marca (Decal) contra la malla visible sobre su normal.
## Uso: Godot --headless --fixed-fps 60 --path . --script res://tools/probe_vehicle_surface.gd [-- tiros_por_zona]
##      [sin_ajuste] (sin_ajuste: como antes de JUG-235, para comparar).

const LAB := "res://content/maps/labs/lab_vehicle.tscn"
## Zonas: nombre, punto local de mira (centro), dispersión local, dirección local de donde viene el tiro.
const ZONES: Array = [
	["costado_izq", Vector3(-1.6, 1.2, 0.0), Vector3(0.0, 0.45, 2.6), Vector3(-1.0, 0.05, 0.0)],
	["costado_der", Vector3(1.6, 1.2, 0.0), Vector3(0.0, 0.45, 2.6), Vector3(1.0, 0.05, 0.0)],
	["oblicuo_45", Vector3(-1.6, 1.2, 0.0), Vector3(0.0, 0.4, 2.4), Vector3(-1.0, 0.1, -1.0)],
	["frente", Vector3(0.0, 1.0, -3.2), Vector3(1.2, 0.45, 0.0), Vector3(0.0, 0.1, -1.0)],
	["trasera_rampa", Vector3(0.0, 1.1, 3.2), Vector3(1.2, 0.5, 0.0), Vector3(0.0, 0.1, 1.0)],
	["techo", Vector3(0.0, 2.0, -0.5), Vector3(1.2, 0.0, 2.2), Vector3(-0.4, 1.0, 0.2)],
	["torreta", Vector3(0.0, 2.4, -0.4), Vector3(0.0, 0.25, 0.9), Vector3(-1.0, 0.15, 0.0)],
	["faldones", Vector3(-1.6, 0.7, 0.0), Vector3(0.0, 0.15, 2.8), Vector3(-1.0, 0.0, 0.0)],
	["orugas", Vector3(-1.5, 0.3, 0.0), Vector3(0.0, 0.12, 2.8), Vector3(-1.0, 0.15, 0.0)],
]
const TOLERANCE_M: float = 0.03


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var per_zone := int(args[0]) if args.size() > 0 and args[0].is_valid_int() else 40
	var snap := not args.has("sin_ajuste")
	var lab: VehicleLab = (load(LAB) as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	root.add_child(lab)
	for i in 30:
		await physics_frame
	lab.set_test_invulnerable(true)
	var fx := lab.damage_effects
	fx.snap_to_visible = snap
	fx.impact_log_on = true
	var v := lab.vehicle
	var surface := VehicleVisibleSurface.of(v)
	var rng := RandomNumberGenerator.new()
	rng.seed = 235
	var all := {"fx": 0, "fx_hidden": 0, "fx_air": 0, "marks": 0, "marks_bad": 0, "effects": 0, "effects_gap": 0,
		"effects_covered": 0}
	print("[SUPERFICIE] ajuste a la chapa visible: %s, %d tiros por zona" % [str(snap), per_zone])
	for zone: Array in ZONES:
		var xf := v.global_transform
		var errors := PackedFloat32Array()
		var hidden := 0
		var air := 0
		var missed := 0
		var no_fx := 0
		var shots := 0
		var usec := 0
		var all_fx := 0
		var all_gap := 0
		var all_covered := 0
		for k in per_zone:
			var spread: Vector3 = zone[2]
			var local: Vector3 = zone[1] + Vector3(rng.randf_range(-1.0, 1.0) * spread.x, rng.randf_range(-1.0, 1.0) * spread.y,
				rng.randf_range(-1.0, 1.0) * spread.z)
			var come := ((zone[3] as Vector3) + Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.05, 0.1),
				rng.randf_range(-0.15, 0.15))).normalized()
			var target := xf * local
			var from := target + xf.basis * come * 60.0
			var d := (target - from).normalized()
			fx.impact_log.clear()
			var t0 := Time.get_ticks_usec()
			var r := lab.test_shot(from, target, k % 5)
			usec += Time.get_ticks_usec() - t0
			await process_frame
			# Sin tocar la colisión del vehículo (p. ej. bajo el casco entre las orugas, que la colisión no tiene) no
			# cuenta.
			if not r.has("outcome"):
				missed += 1
				continue
			shots += 1
			for j in fx.impact_log.size() / 2:
				var ep := fx.impact_log[j * 2]
				var en := fx.impact_log[j * 2 + 1].normalized()
				var near := surface.snap(ep, -en, 0.5, 0.5)
				var gap := ep.distance_to(near["position"]) if not near.is_empty() else INF
				var covered := not surface.crossings(ep + en * 0.03, ep + en * 0.6).is_empty()
				all_fx += 1
				all_gap += 1 if gap > TOLERANCE_M else 0
				all_covered += 1 if covered else 0
				if args.has("detalle") and (covered or gap > TOLERANCE_M):
					var inv2 := v.global_transform.affine_inverse()
					var cov := surface.crossings(ep + en * 0.03, ep + en * 0.6)
					print("    efecto %d/%d de %s (%s, %s): %s normal %s · lejos %.2f · delante: %s" % [j, fx.impact_log.size() / 2, zone[0],
						r.get("outcome_name", "-"), r.get("weapon", ""), inv2 * ep, inv2.basis * en, gap,
						str(inv2 * (cov[0]["position"] as Vector3)) + " a %.2f m" % float(cov[0]["t"]) if not cov.is_empty() else "-"])
			var outcome := int(r["outcome"])
			if outcome != VehicleDamageModel.Outcome.RICOCHET and outcome != VehicleDamageModel.Outcome.PENETRATED:
				continue
			var anchor: Vector3 = r.get("point", target)
			# Lo que el ojo ve tocar: el primer cruce del tiro con la malla dibujada, desde el tirador.
			var crossings := surface.crossings(from, anchor + d * 1.5)
			if fx.impact_log.is_empty() or crossings.is_empty():
				no_fx += 1
				continue
			var ideal: Vector3 = crossings[0]["position"]
			var put: Vector3 = fx.impact_log[0]
			var depth := (put - ideal).dot(d)
			errors.append(put.distance_to(ideal))
			if args.has("detalle") and absf(depth) > TOLERANCE_M:
				var inv := v.global_transform.affine_inverse()
				print("    %s: %s externo '%s' región '%s' · efecto %s · visible %s · punto de la simulación %s · %d efectos · d %s" % [
					zone[0], r.get("outcome_name", "-"), r.get("external", ""), r.get("region", ""), inv * put, inv * ideal,
					inv * anchor, fx.impact_log.size(), inv.basis * d])
			hidden += 1 if depth > TOLERANCE_M else 0
			air += 1 if depth < -TOLERANCE_M else 0
		# Marcas: cada una contra la malla visible sobre su normal.
		var marks := 0
		var bad := 0
		var worst := 0.0
		for decal: Variant in fx._marks.get(v.get_instance_id(), []):
			if not is_instance_valid(decal):
				continue
			var dc := decal as Decal
			var n := dc.global_transform.basis.y.normalized()
			var near := surface.snap(dc.global_position, -n, 0.5, 0.5)
			var gap := dc.global_position.distance_to(near["position"]) if not near.is_empty() else INF
			marks += 1
			worst = maxf(worst, gap)
			bad += 1 if gap > TOLERANCE_M else 0
		print("[SUPERFICIE] %-14s %3d tiros al vehículo (%d no tocaron su colisión, %d sin efecto o sin chapa): entrada de rebotes y perforaciones (%d) a %s de lo visible (tapada %d, en el aire %d); todos los efectos %d: lejos de la malla %d, con chapa delante %d; marcas %d, a más de %.0f cm de la malla %d (peor %.2f m); %.2f ms por tiro" % [
			zone[0], shots, missed, no_fx, errors.size(), _stats(errors), hidden, air, all_fx, all_gap, all_covered, marks,
			TOLERANCE_M * 100.0, bad, worst, usec / 1000.0 / maxf(per_zone, 1)])
		all["effects"] += all_fx
		all["effects_gap"] += all_gap
		all["effects_covered"] += all_covered
		all["fx"] += errors.size()
		all["fx_hidden"] += hidden
		all["fx_air"] += air
		all["marks"] += marks
		all["marks_bad"] += bad
		lab.dev_repair_all()
		await process_frame
	print("[SUPERFICIE] total: %d efectos, lejos de la malla %d, con chapa delante %d" % [all["effects"], all["effects_gap"],
		all["effects_covered"]])
	print("[SUPERFICIE] total: %d entradas de rebotes y perforaciones, tapadas %d, en el aire %d; %d marcas, %d a más de %.0f cm de la malla; marcas sin chapa visible cerca (no dibujadas) %d; mallas armadas %d" % [
		all["fx"], all["fx_hidden"], all["fx_air"], all["marks"], all["marks_bad"], TOLERANCE_M * 100.0, fx.marks_off_surface,
		VehicleVisibleSurface.grids_built])
	quit()


static func _stats(values: PackedFloat32Array) -> String:
	if values.is_empty():
		return "-"
	var sorted := values.duplicate()
	sorted.sort()
	var sum := 0.0
	for x in sorted:
		sum += x
	return "media %.2f m, mediana %.2f, peor %.2f" % [sum / sorted.size(), sorted[sorted.size() / 2], sorted[sorted.size() - 1]]
