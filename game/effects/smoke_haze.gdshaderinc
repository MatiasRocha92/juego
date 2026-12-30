// JUG-335 (D649): el humo no recibe la bruma iluminada (LightShafts): se dibujaba delante y le borraba la forma al fuego.
// Escribir FOG la reemplaza; acá va la misma niebla de lejanía de siempre (battlefield_day.tres: densidad 0,001).
vec4 smoke_haze(vec3 vertex, vec3 ambient) {
	return vec4(vec3(0.342, 0.393, 0.477) * ambient, 1.0 - exp(-length(vertex) * 0.001));
}
