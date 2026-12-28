extends SceneTree

## JUG-310: bombardea una bodega o una casa y cuenta lo que queda flotando (FloatProbe).
## Uso: Godot --headless --fixed-fps 60 --path . --script res://tools/measure_floating.gd -- <cellar|house> <semilla> [detalle]
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const HEAVY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const LIGHT: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")

var _lab: MapLab
var _target: DestructibleStructure
var _detail: bool = false
var _worst: int = 0
var _waited: int = 0
var _slowest: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var kind := args[0]
	_detail = args.size() > 2
	var map := MapData.create(128, "flota")
	var item := map.add_object(kind, Vector3.ZERO, 0.0, {"seed": int(args[1])})
	item.y = MapObjectBuilder.auto_base_height(map, item)
	map.spawns = []
	MapLab.pending_map = map
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	_lab = current_scene as MapLab
	for structure in _lab.structures.structures:
		if structure.building != null:
			_target = structure
	await _ghosts("entero")
	seed(int(args[1]) + 77)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args[1]) + 5
	if kind == "cellar":
		var spec := _target.vault.earth.spec
		var middle := spec.neck.get_center()
		var x := spec.half.x - 1.1
		await _hit(HEAVY, middle.x, spec.neck.position.y + 0.5, "entrada")
		await _hit(LIGHT, middle.x, middle.y, "mortero al cuello")
		await _hit(HEAVY, spec.neck.end.x + 0.6, middle.y, "al costado del cuello")
		for k in 3:
			await _hit(HEAVY, x + rng.randf_range(-0.5, 0.5), rng.randf_range(0.0, 1.5), "techo %d" % k)
		_target.vault.damage = CellarVault.HEAVY_SHELL.charge_kg * 7.0
		await _hit(HEAVY, x, 0.6, "derrumbe")
		await _hit(HEAVY, spec.half.x - 0.6, -1.0, "pozo")
		await _hit(HEAVY, middle.x, 0.0, "escalera")
		# JUG-312: cráteres pegados al pozo, y otra vez sobre sus paredes.
		for k in 10:
			var angle := TAU * k / 10.0 + 0.3
			await _hit(HEAVY, cos(angle) * (spec.half.x + (0.9 if k % 2 == 0 else 0.1)), sin(angle) * (spec.half.y + (0.9 if k % 2 == 0 else 0.1)), "alrededor %d" % k)
	else:
		for k in 7:
			await _hit(HEAVY if k % 2 == 0 else LIGHT, rng.randf_range(-4.0, 4.0), rng.randf_range(-3.0, 3.0), "tiro %d" % k)
	print("[FLOTA] %s %s: peor %d" % [kind, args[1], _worst])
	quit()


func _hit(shell: ExplosiveDefinition, x: float, z: float, label: String) -> void:
	var above := _target.to_global(Vector3(x, 14.0, z))
	var hit := _lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 20.0, 1))
	_lab.explosions.detonate(shell, hit["position"])
	for i in 60:
		await physics_frame
	_waited = 0
	for i in 1500:
		_waited = i
		_slowest = maxi(_slowest, _lab.structures.last_physics_usec)
		if _lab.structures.active_debris() == 0 and _lab.structures.fragments.flying_count() == 0 and not _lab.structures.is_settling() and not _target.is_busy():
			break
		await physics_frame
	var space := _lab.get_world_3d().direct_space_state
	var loose := 0
	for rubble in _lab.structures._rubble:
		if is_instance_valid(rubble) and not StructureService._is_tree_piece(rubble):
			loose += 0 if DebrisPhysics.holds(DebrisPhysics.center_of(rubble), _lab.structures.physics.contacts(space, rubble)) else 1
	print("[FLOTA] sin equilibrio %d de %d escombros; quebrados %d, vueltos a caer %d, espera %d, paso más largo %.1f ms" % [loose, _lab.structures._rubble.size(), _lab.structures.physics.split_count, _lab.structures.physics.tipped_count, _waited, _slowest / 1000.0])
	var found := FloatProbe.floating(_lab.structures, _target)
	_worst = maxi(_worst, FloatProbe.total(found))
	print("[FLOTA] %s: cascotes %d, escombros %d, paredes %d, techos %d, tierra %d%s" % [label, found["fragments"].size(), found["rubble"].size(), found["walls"].size(), found["roofs"].size(), found["earth"].size(),
		" · " + str({"f": found["fragments"].slice(0, 8), "r": found["rubble"].slice(0, 6), "w": found["walls"], "t": found["roofs"], "e": found["earth"].slice(0, 12)}) if _detail else ""])
	if label in ["entrada", "derrumbe", "escalera", "alrededor 4", "alrededor 9", "tiro 2", "tiro 6"]:
		await _ghosts(label)


## Superficies que sostienen cosas sin verse (GhostProbe).
func _ghosts(label: String) -> void:
	var at := _target.global_position
	var found: Dictionary = await GhostProbe.find(_lab, _lab.structures, Rect2(at.x - 7.0, at.z - 7.0, 14.0, 14.0), at.y + 12.0, at.y - 1.0, _lab.terrain.cutouts)
	for name: String in found:
		if found[name][0] > 0.08:
			print("[INVISIBLE] %s: %s %.2f m² %s" % [label, name, found[name][0], found[name][1]])
