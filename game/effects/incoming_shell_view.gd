class_name IncomingShellView
extends Node3D

## JUG-260 (video de artillería en cámara lenta): el proyectil se ve llegar en las últimas décimas antes de estallar,
## bajando por su trayectoria (ExplosiveDefinition.descent_deg) a su rapidez de llegada. Solo presentación: escucha
## IndirectFireService.launched y lee el reloj de simulación; no cambia nada. Se dibuja como un cuerpo oscuro estirado
## en la dirección del movimiento (lo que recorre en medio cuadro, como en una foto), así que a velocidad normal es una
## raya fugaz y en cámara lenta se ve el proyectil.

## Segundos antes del impacto desde los que se ve.
const SHOW_SECONDS: float = 0.4
const MAX_VISIBLE: int = 16
const BODY_COLOR := Color(0.12, 0.12, 0.11)
## Parte del recorrido de un cuadro que se estira el cuerpo (estela de movimiento).
const SMEAR: float = 0.5
## Las herramientas lo apagan para comparar.
static var enabled: bool = true

var _clock: SimulationClock
var _shells: Array[IndirectFireService.Shell] = []
var _bodies: Array[MeshInstance3D] = []
## Cuerpos dibujados (pruebas).
var shown_count: int = 0


func setup(service: IndirectFireService, clock: SimulationClock) -> void:
	_clock = clock
	service.launched.connect(_on_launched)
	service.impacted.connect(func(shell: IndirectFireService.Shell, _report: ExplosionService.ExplosionReport) -> void:
		_shells.erase(shell))


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 1
	var material := StandardMaterial3D.new()
	material.albedo_color = BODY_COLOR
	material.roughness = 0.6
	material.metallic = 0.3
	mesh.material = material
	for i in MAX_VISIBLE:
		var body := MeshInstance3D.new()
		body.mesh = mesh
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.visible = false
		add_child(body)
		_bodies.append(body)


func _on_launched(shell: IndirectFireService.Shell) -> void:
	if shell.definition.flight_time_s > 0.0:
		_shells.append(shell)


## Dónde está `shell` cuando faltan `remaining` s (sobre su línea de llegada).
static func position_at(shell: IndirectFireService.Shell, remaining: float) -> Vector3:
	return shell.target - shell.incoming() * shell.definition.arrival_speed() * remaining


func _process(delta: float) -> void:
	var used := 0
	if enabled and _clock != null:
		var now := float(_clock.tick) + Engine.get_physics_interpolation_fraction()
		for shell in _shells:
			if used >= MAX_VISIBLE:
				break
			var remaining := (float(shell.impact_tick) - now) / SimulationClock.TICKS_PER_SECOND
			if remaining > SHOW_SECONDS or remaining <= 0.0:
				continue
			var dir := shell.incoming()
			var speed := shell.definition.arrival_speed()
			var length := shell.definition.shell_length() + speed * delta * Engine.time_scale * SMEAR
			var radius := clampf(shell.definition.shell_length() * 0.075, 0.04, 0.12)
			var center := position_at(shell, remaining) - dir * length * 0.5
			var up := dir
			var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
			var basis := Basis(side.cross(up).normalized() * radius * 2.0, up * length, side * radius * 2.0)
			var body := _bodies[used]
			body.global_transform = Transform3D(basis, center)
			if not body.visible:
				shown_count += 1
			body.visible = true
			used += 1
	for i in range(used, _bodies.size()):
		_bodies[i].visible = false
