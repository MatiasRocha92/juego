extends SceneTree

## JUG-263: ¿por qué el polvo de la onda vuelve hacia la explosión? Revienta un 155 mm (forma `s=`, abanico por defecto)
## en el laboratorio de explosiones y, a varios tiempos, lee de la GPU el polvo y la velocidad de toda la rejilla.
## Por franjas de distancia al centro, a ras del suelo (< 1,5 m) y más arriba: polvo, velocidad radial media pesada por
## el polvo (+ hacia afuera, − hacia adentro) y altura media del polvo. Con ventana (GPU):
##   Godot --resolution 640x360 --fixed-fps 60 --path . --script res://tools/probe_blast_dust.gd -- [s=<forma>]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const A155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const MOMENTS: Array[float] = [0.2, 0.5, 1.0, 2.0, 3.0, 5.0]
const BANDS: Array[float] = [0.0, 3.0, 5.0, 8.0, 12.0, 18.0]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	ExplosionEffect.forced_style = 0
	for a in args:
		if a.begins_with("s="):
			ExplosionEffect.forced_style = int(a.substr(2))
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	var point := lab.map.on_ground(Vector3(14, 0, 12))
	lab.smoke_volumes.clear()
	for i in 10:
		await process_frame
	lab.explosions.detonate(A155, point)
	var fluid: SmokeFluid = null
	for f in lab.smoke_volumes.volumes:
		if f.active and f.contains(point, 0.0):
			fluid = f
	var age := 0.0
	for moment in MOMENTS:
		while age < moment:
			await process_frame
			age += root.get_process_delta_time()
		_report(fluid, point, moment)
	ExplosionEffect.forced_style = -1
	quit()


func _report(fluid: SmokeFluid, center: Vector3, moment: float) -> void:
	var sca := fluid.read_scalars()
	var vel := fluid.read_velocity()
	var dims := SmokeFluid.DIMS
	var n := BANDS.size() - 1
	var dust_low := PackedFloat32Array(); dust_low.resize(n)
	var rad_low := PackedFloat32Array(); rad_low.resize(n)
	var dust_high := PackedFloat32Array(); dust_high.resize(n)
	var rad_high := PackedFloat32Array(); rad_high.resize(n)
	var height := PackedFloat32Array(); height.resize(n)
	var top := PackedFloat32Array(); top.resize(n)
	for z in dims.z:
		for y in dims.y:
			for x in dims.x:
				var i := ((z * dims.y) + y) * dims.x + x
				var dust := sca.decode_half(i * 8 + 4)
				if dust < 0.02:
					continue
				var at := fluid.cell_center(Vector3i(x, y, z))
				var flat := Vector3(at.x - center.x, 0.0, at.z - center.z)
				var r := flat.length()
				var band := -1
				for b in n:
					if r >= BANDS[b] and r < BANDS[b + 1]:
						band = b
				if band < 0:
					continue
				var v := Vector3(vel.decode_half(i * 8), vel.decode_half(i * 8 + 2), vel.decode_half(i * 8 + 4))
				var radial := v.dot(flat / maxf(r, 0.01))
				var h := at.y - center.y
				if h < 1.5:
					dust_low[band] += dust
					rad_low[band] += radial * dust
				else:
					dust_high[band] += dust
					rad_high[band] += radial * dust
				height[band] += h * dust
				if dust > 0.1:
					top[band] = maxf(top[band], h)
	var rows := PackedStringArray()
	for b in n:
		var total := dust_low[b] + dust_high[b]
		rows.append("%2.0f-%2.0f m: bajo %6.1f (%+5.2f m/s) alto %6.1f (%+5.2f m/s) altura media %4.1f, tope %4.1f" % [
			BANDS[b], BANDS[b + 1], dust_low[b], rad_low[b] / maxf(dust_low[b], 1e-4), dust_high[b],
			rad_high[b] / maxf(dust_high[b], 1e-4), height[b] / maxf(total, 1e-4), top[b]])
	print("[POLVO] %.1f s\n  %s" % [moment, "\n  ".join(rows)])
