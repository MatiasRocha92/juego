class_name BmisState
extends RefCounted

## JUG-297: estado de la interfaz BMIS, sin nada de dibujo: qué muestra el monitor, con qué aumento y qué unidades
## están elegidas. Los componentes leen de acá y avisan acá; el juego no depende de este estado.

signal source_changed(source: Source)
signal zoom_changed(zoom: float)
signal selection_changed

## Señal de video del monitor. GUNNER es a pantalla completa (GunnerView, JUG-299); POV, con un vehículo elegido; DRONE
## todavía no tiene señal (`has_signal_for`).
enum Source { MAP, GUNNER, DRONE, POV }

const MAP_ZOOMS: Array[float] = [1.0, 2.0, 4.0]

var source: Source = Source.MAP
var available: Array[Source] = [Source.MAP]
var zoom_index: int = 0
var soldiers: Array[Soldier] = []
var vehicles: Array[TrackedVehicle] = []
## Para saber qué está haciendo cada vehículo (null sin vehículos en la partida).
var vehicle_force: VehicleForce


func has_signal_for(which: Source) -> bool:
	return available.has(which)


## Prende o apaga una señal; si se estaba viendo, vuelve al mapa.
func set_signal(which: Source, on: bool) -> void:
	if on and not available.has(which):
		available.append(which)
	elif not on:
		available.erase(which)
		if source == which:
			select_source(Source.MAP)


## Cambia lo que muestra el monitor. Falso si esa señal no existe.
func select_source(which: Source) -> bool:
	if not available.has(which):
		return false
	if source != which:
		source = which
		source_changed.emit(source)
	return true


func map_zoom() -> float:
	return MAP_ZOOMS[zoom_index]


func cycle_zoom() -> void:
	set_zoom_index((zoom_index + 1) % MAP_ZOOMS.size())


func set_zoom_index(index: int) -> void:
	index = clampi(index, 0, MAP_ZOOMS.size() - 1)
	if index != zoom_index:
		zoom_index = index
		zoom_changed.emit(map_zoom())


## RETORNO: vuelve a lo de siempre, el mapa entero.
func go_back() -> void:
	set_zoom_index(0)
	select_source(Source.MAP)


func set_selection(new_soldiers: Array[Soldier], new_vehicles: Array[TrackedVehicle]) -> void:
	if soldiers == new_soldiers and vehicles == new_vehicles:
		return
	soldiers.assign(new_soldiers)
	vehicles.assign(new_vehicles)
	selection_changed.emit()
