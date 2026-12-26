// JUG-277: datos de cada árbol. Los dos materiales (madera y follaje) los declaran iguales y en el mismo orden: el motor lo exige.
// Hojas perdidas por explosiones (0–1): esas ramitas no se dibujan.
instance uniform float leaf_loss : instance_index(0) = 0.0;
// Huesos quebrados (TreeSkeleton.mask_of): sus vértices no se dibujan. La rama caída es otra pieza con la misma malla y los
// demás huesos ocultos.
instance uniform ivec4 hidden_bones : instance_index(1) = ivec4(0);
// Tono de este árbol (TreeModels.tone_of): multiplica el color de la hoja.
instance uniform vec3 leaf_tone : instance_index(2) = vec3(1.0);
// 1.0 si es una rama suelta: no la mueve el viento.
instance uniform float loose : instance_index(3) = 0.0;
instance uniform float bark_tone : instance_index(4) = 1.0;

bool bone_hidden(float stored) {
	int bone = int(stored * 255.0 + 0.5);
	return ((hidden_bones[bone / 30] >> (bone % 30)) & 1) == 1;
}
