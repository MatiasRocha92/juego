#pragma once

#include "common.h"

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/rect2i.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/typed_array.hpp>

#include <unordered_map>
#include <vector>

// JUG-330: el suelo de MapData.height_at con el fondo de las trincheras (TrenchService.ground_height y exact_height) para el
// código en C++. Entre `begin` y `end` guarda las alturas del mapa; fuera, no (si no, cada cambio del terreno las copiaría).
class GroundSampler : public godot::RefCounted {
	GDCLASS(GroundSampler, godot::RefCounted)

	struct Grid {
		int64_t ix, iz, nx, nz;
		godot::PackedFloat32Array heights;
	};
	std::vector<Grid> grids;
	std::unordered_map<int64_t, std::vector<int>> cells;
	godot::PackedFloat32Array heights;
	const float *data = nullptr;
	int64_t size_m = 0;
	godot::PhysicsDirectSpaceState3D *space = nullptr;
	SolidRay ray;

	const std::vector<int> *near_grids(double x, double z) const;

protected:
	static void _bind_methods();

public:
	void set_grids(const godot::Array &p_grids);
	void begin(const godot::PackedFloat32Array &p_heights, int64_t p_size_m, godot::PhysicsDirectSpaceState3D *p_space);
	void end();
	bool ready() const { return data != nullptr; }
	// TerrainSlump.relax sobre la caja `x0, z0, width, depth` de vértices. Devuelve [alturas de la caja, zona que cambió].
	static godot::Array relax(const godot::PackedFloat32Array &heights, int64_t side, const godot::Rect2i &box, const godot::Callable &blocked);
	double terrain(const godot::Vector3 &p) const;
	double ground(const godot::Vector3 &p) const;
	double exact(const godot::Vector3 &p);
};
