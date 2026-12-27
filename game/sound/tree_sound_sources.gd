class_name TreeSoundSources
extends Resource

## JUG-280: declara los sonidos de los árboles para el laboratorio de sonido y el validador (SoundSourceRegistry.describe).
## Las grabaciones van en `assets/sound/nature/tree_*`.

const BRANCH: String = "tree:any:branch"
const TRUNK: String = "tree:any:trunk"
const FALL: String = "tree:any:fall"
const CRUSH: String = "tree:any:crush"


func sound_sources() -> Array:
	return [
		_source(BRANCH, "rama que se quiebra", "cuando una explosión parte una rama"),
		_source(TRUNK, "tronco que se parte", "cuando una explosión parte el tronco o un blindado voltea el árbol"),
		_source(FALL, "caída al suelo", "cuando un tronco o una rama gruesa da contra el suelo"),
		_source(CRUSH, "aplastado", "cuando un blindado pasa por encima de un árbol caído"),
	]


func _source(key: String, part: String, trigger: String) -> Dictionary:
	return {"key": key, "name": "Árbol", "part_name": part, "category": SoundEventDefinition.Category.IMPACTS, "group": "nature",
		"provisional": "impact_wood", "trigger": trigger, "wired": true}
