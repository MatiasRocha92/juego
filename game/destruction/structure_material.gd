class_name StructureMaterial
extends Resource

## F8-1 (D296, doc 17 §3.1): material de un elemento estructural (definición compartida e inmutable).
## Las resistencias están en kilos de peso por metro cuadrado de contacto: un enlace aguanta
## `área de contacto × resistencia` kilos según cómo trabaje (apoyado encima: compresión; colgado
## debajo: tracción; de lado: cortante y flexión). Son valores de juego, no de ingeniería.
## `blast_z`: distancia escalada (Hopkinson–Cranz, Z = R / W^(1/3), en m/kg^(1/3)) a la que una
## explosión rompe el elemento de una vez; más lejos acumula daño ((blast_z / Z)³ por explosión).

@export var material_id: String = ""
@export var display_name: String = ""
## kg/m³.
@export var density: float = 1800.0
@export var compression: float = 200000.0
@export var tension: float = 1500.0
@export var shear: float = 4000.0
@export var blast_z: float = 0.8
@export var color: Color = Color(0.7, 0.45, 0.35)
