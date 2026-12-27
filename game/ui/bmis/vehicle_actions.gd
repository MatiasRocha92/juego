class_name BmisVehicleActions
extends RefCounted

## JUG-298 (D576): une la página de vehículos de la matriz con VehicleForce: qué dice cada tecla según los vehículos
## elegidos, por qué está apagada y qué hace. Manda por los mismos métodos que el teclado (CommandInput) y no guarda
## estado. Dos teclas cambian de función según el vehículo: la cuarta es la puerta en los que tienen puertas y el humo
## de motor en los demás; la octava, la evacuación médica, que en los que no la admiten también es el humo de motor.

var _state: BmisState
var _force: VehicleForce


func _init(state: BmisState, force: VehicleForce) -> void:
	_state = state
	_force = force


func bind(matrix: BmisActionMatrix) -> void:
	matrix.bind_checked("weapon", func() -> void: _force.cycle_weapon(_picked()), _weapon_refusal, Callable(), _weapon_face)
	matrix.bind_checked("missile", func() -> void: _force.toggle_missile_aim(_picked()), _missile_refusal,
		func() -> bool: return _force.missile_aiming, _missile_face)
	matrix.bind_checked("smoke_salvo", func() -> void: _force.order_smoke(_picked()),
		func() -> String: return "" if _any(_has_smoke) else "no tiene lanzador de granadas de humo")
	matrix.bind_checked("door", _press_door, _door_refusal, func() -> bool: return _doors() == null and _any(_engine_smoking), _door_face)
	matrix.bind_checked("dismount", func() -> void: _force.order_dismount(_picked()), _dismount_refusal,
		func() -> bool: return _any(func(v: TrackedVehicle) -> bool: return v.crew != null and (v.crew.is_dismounting() or v.crew.dismount_group.is_boarding())),
		_dismount_face)
	matrix.bind_checked("ramp", func() -> void: _force.order_ramp(_picked()),
		func() -> String: return "" if _any(func(v: TrackedVehicle) -> bool: return v.ramp != null) else "no tiene rampa ni puertas",
		func() -> bool: return _any(func(v: TrackedVehicle) -> bool: return v.ramp != null and not v.ramp.is_closed()), _ramp_face)
	matrix.bind_checked("escort", func() -> void: _force.toggle_escort(_picked()),
		func() -> String: return "" if _any(_has_crew) else "no lleva infantería",
		func() -> bool: return _any(func(v: TrackedVehicle) -> bool: return _has_crew(v) and v.crew.dismount_group.escort_enabled))
	matrix.bind_checked("medevac", _press_medevac, _medevac_refusal,
		func() -> bool: return _any(_medevac_active) if _any(_has_medevac) else _doors() != null and _any(_engine_smoking), _medevac_face)
	matrix.bind_checked("repair", func() -> void: _force.order_repair(_picked()), _repair_refusal,
		func() -> bool: return _any(func(v: TrackedVehicle) -> bool: return v.damage_model != null and v.damage_model.is_repairing()), _repair_face)
	matrix.bind_checked("bail_out", func() -> void: _force.order_evacuate(_picked()),
		func() -> String: return "" if _any(func(v: TrackedVehicle) -> bool: return v.crew != null and v.crew.count() > 0) else "no hay nadie adentro",
		func() -> bool: return _any(_bailing), func() -> Dictionary: return {"label": "CANCELAR\nABANDONO" if _any(_bailing) else "ABANDONAR"})
	matrix.bind_checked("stop", func() -> void: _force.order_stop(_picked()), func() -> String: return "")


# --- Teclas --------------------------------------------------------------------------------

func _weapon_refusal() -> String:
	return "" if _any(func(v: TrackedVehicle) -> bool: return v.weapon_choices() > 1) else "tiene una sola arma"


func _weapon_face() -> Dictionary:
	var first := _first(func(v: TrackedVehicle) -> bool: return v.weapon_choices() > 1)
	first = first if first != null else _first(func(v: TrackedVehicle) -> bool: return v.active_gun() != null)
	if first == null or first.active_gun() == null:
		return {"label": "ARMA"}
	var definition := first.active_gun().definition
	return {"label": "ARMA\n%s" % (definition.short_name if not definition.short_name.is_empty() else definition.display_name).to_upper()}


func _missile_refusal() -> String:
	var v := _first(_has_missile)
	if v == null:
		return "no lleva misiles"
	if _any(func(each: TrackedVehicle) -> bool: return _has_missile(each) and each.missile_launcher.ready_count() + each.missile_launcher.reserve > 0) \
			or _force.missile_aiming or v.missile_launcher.missile != null:
		return ""
	return "no le quedan misiles"


func _missile_face() -> Dictionary:
	var v := _first(_has_missile)
	if v == null:
		return {"label": "MISIL"}
	var missile_name := v.missile_launcher.definition.short_name.to_upper()
	return {"label": "MARCAR\nBLANCO" if _force.missile_aiming else "MISIL\n%s" % missile_name}


func _press_door() -> void:
	if _doors() != null:
		_force.cycle_doors(_picked())
	else:
		_force.order_engine_smoke(_picked())


func _door_refusal() -> String:
	return "" if _doors() != null or _any(_has_smoke) else "no tiene humo de motor"


func _door_face() -> Dictionary:
	var doors := _doors()
	if doors == null:
		return _engine_smoke_face()
	return {"label": "PUERTA\n%s" % doors.mode_name().to_upper(), "icon": "door",
		"help": "Por qué puerta sube y baja la infantería. Automático: las dos; bajo fuego, solo la del lado contrario al enemigo"}


func _engine_smoke_face() -> Dictionary:
	return {"label": "HUMO DE\nMOTOR", "icon": "engine_smoke", "help": "Prende o apaga el humo de motor (Mayús + G)"}


func _dismount_refusal() -> String:
	if _inside() == 0 and _outside() == 0:
		return "no hay infantería adentro ni afuera. Para subir a otros: selecciónalos y clic derecho sobre el vehículo"
	return ""


func _dismount_face() -> Dictionary:
	if _inside() > 0 or _outside() == 0:
		return {"label": "DESEM-\nBARCAR" if _inside() == 0 else "BAJAR\n%d" % _inside(), "icon": "dismount",
			"help": "Los pasajeros bajan y se abren en abanico (U)"}
	return {"label": "SUBIR\n%d" % _outside(), "icon": "embark", "help": "Suben los que bajaron (U)"}


func _ramp_face() -> Dictionary:
	var open := _any(func(v: TrackedVehicle) -> bool: return v.ramp != null and not v.ramp.is_closed() and v.ramp.state != VehicleRamp.State.RAISING)
	if _doors() != null:
		return {"label": "CERRAR\nPUERTAS" if open else "ABRIR\nPUERTAS", "help": "Abre o cierra las puertas (B)"}
	return {"label": "SUBIR\nRAMPA" if open else "BAJAR\nRAMPA", "help": "Baja o sube la rampa trasera (B)"}


func _press_medevac() -> void:
	if _any(_has_medevac):
		_force.order_medevac(_picked())
	else:
		_force.order_engine_smoke(_picked())


func _medevac_refusal() -> String:
	if not _any(_has_medevac):
		if _doors() != null and _any(_has_smoke):
			return ""
		return "este vehículo no sirve para evacuar heridos"
	if _any(_medevac_active):
		return ""
	var reason := ""
	for v in _picked():
		if _has_medevac(v):
			reason = v.crew.medevac.blocker()
			if reason.is_empty():
				return ""
	return reason


func _medevac_face() -> Dictionary:
	if not _any(_has_medevac) and _doors() != null:
		return _engine_smoke_face()
	return {"label": "CANCELAR\nEVACUACIÓN" if _any(_medevac_active) else "EVACUACIÓN\nMÉDICA", "icon": "medevac",
		"help": "Baja la rampa, junta a los heridos a menos de %.0f m, los carga y los atiende a bordo. Otra vez: la corta (X)" % VehicleMedevac.COLLECT_RADIUS}


func _repair_refusal() -> String:
	if _any(func(v: TrackedVehicle) -> bool: return v.damage_model != null and v.damage_model.is_repairing()):
		return "ya la está reparando"
	if _any(_is_worn):
		return ""
	return "las ruedas están sanas" if _wheeled() else "las orugas están sanas"


func _repair_face() -> Dictionary:
	return {"label": "CAMBIAR\nRUEDAS" if _wheeled() else "REPARAR\nORUGAS"}


# --- Lo que hay elegido ----------------------------------------------------------------------

func _picked() -> Array[TrackedVehicle]:
	var list: Array[TrackedVehicle] = []
	for v in _state.vehicles:
		if is_instance_valid(v):
			list.append(v)
	return list


func _first(test: Callable) -> TrackedVehicle:
	for v in _picked():
		if test.call(v):
			return v
	return null


func _any(test: Callable) -> bool:
	return _first(test) != null


func _doors() -> VehicleSideDoors:
	var v := _first(func(each: TrackedVehicle) -> bool: return each.ramp is VehicleSideDoors)
	return v.ramp as VehicleSideDoors if v != null else null


func _inside() -> int:
	var n := 0
	for v in _picked():
		n += _force.passengers_inside(v) if v.crew != null else 0
	return n


func _outside() -> int:
	var n := 0
	for v in _picked():
		n += v.crew.dismount_group.count() if v.crew != null else 0
	return n


func _wheeled() -> bool:
	return _any(func(v: TrackedVehicle) -> bool: return v.rig.wheeled)


static func _has_smoke(v: TrackedVehicle) -> bool:
	return v.smoke_launcher != null


static func _engine_smoking(v: TrackedVehicle) -> bool:
	return v.smoke_launcher != null and v.smoke_launcher.engine_smoke_on


static func _has_missile(v: TrackedVehicle) -> bool:
	return v.missile_launcher != null


static func _has_crew(v: TrackedVehicle) -> bool:
	return v.crew != null


static func _has_medevac(v: TrackedVehicle) -> bool:
	return v.crew != null and v.crew.medevac != null


static func _medevac_active(v: TrackedVehicle) -> bool:
	return _has_medevac(v) and v.crew.medevac.is_active()


static func _bailing(v: TrackedVehicle) -> bool:
	return v.crew != null and v.crew.is_evacuating()


static func _is_worn(v: TrackedVehicle) -> bool:
	if v.damage_model == null:
		return false
	if v.tires != null:
		return v.tires.damaged_count() > 0
	for track in 2:
		if v.is_track_broken(track) or v.state.track_integrity[track] < v.definition.track_integrity:
			return true
	return false
