@tool
extends EditorScript
## Arma el esqueleto físico en la escena abierta (Archivo → Ejecutar, con la escena del soldado abierta).
## Crea o vuelve a crear `PhysicalBoneSimulator3D` bajo cada Skeleton3D, apagado. En el juego lo arma solo `SoldierPhysics` al caer.


func _run() -> void:
	var root := get_scene()
	if root == null:
		push_warning("Abrí primero la escena del soldado.")
		return
	var skeletons: Array[Node] = root.find_children("*", "Skeleton3D", true, false)
	if root is Skeleton3D:
		skeletons.append(root)
	for skeleton: Skeleton3D in skeletons:
		var simulator := PhysicalSkeleton.build(skeleton)
		simulator.owner = root
		var mass := 0.0
		for body: PhysicalBone3D in simulator.get_children():
			body.owner = root
			mass += body.mass
			for shape: Node in body.get_children():
				shape.owner = root
		print("%s: %d cuerpos, %.0f kg" % [skeleton.name, simulator.get_child_count(), mass])
