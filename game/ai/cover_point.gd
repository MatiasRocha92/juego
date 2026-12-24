class_name CoverPoint
extends Marker3D

## Posición de cobertura colocada a mano en un laboratorio (doc 03 §2, etapa A). Va en el
## suelo, junto al objeto que protege. Su −Z local apunta hacia ese objeto (de donde
## debería venir la amenaza) y `peek_offsets` son los puntos locales por los que se puede
## asomar: donde quedan sus ojos al inclinarse desde detrás del borde (D134; se para a lo que
## se desplazan los ojos, Lean.OFFSETS, antes de ellos), así que deben quedar algo más allá
## del borde del objeto. La protección real no se
## declara aquí: la calcula CoverEvaluator con rayos contra la física, igual que con
## cualquier candidato.

## Nodo del objeto que da la cobertura; si se destruye, el candidato deja de valer.
@export var cover_owner: Node3D
@export var peek_offsets: Array[Vector3] = []


func peek_positions() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for offset in peek_offsets:
		points.append(global_transform * offset)
	return points


## Dirección hacia el objeto que cubre, en horizontal.
func toward_cover() -> Vector3:
	return GroundMath.flat(-global_basis.z).normalized()
