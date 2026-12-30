#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <godot_cpp/variant/typed_array.hpp>

#include <cstdint>

// JUG-330: el armado de un trozo de SolidField (solid_field.gd) en C++: las mismas cuentas, forma por forma, sobre un trozo que
// se guarda acá entre `begin` y `result`. `mesh_cells`, `make_bins` y `columns` no tienen estado (se llaman desde otro hilo).
class ChunkRaster : public godot::RefCounted {
	GDCLASS(ChunkRaster, godot::RefCounted)

	static constexpr int CHUNK = 16;
	uint8_t data[CHUNK * CHUNK * CHUNK] = {};
	godot::Vector3 origin;
	bool any = false;

protected:
	static void _bind_methods();

public:
	void begin(const godot::Vector3 &p_origin);
	godot::PackedByteArray result() const;
	bool is_marked() const { return any; }
	void box(const godot::Transform3D &xform, const godot::Vector3 &half);
	void capsule(const godot::Vector3 &a, const godot::Vector3 &b, double radius);
	void convex(const godot::Array &planes, const godot::PackedVector3Array &points, const godot::Transform3D &xform);
	void tops(const godot::PackedInt32Array &list);
	void cells(const godot::PackedInt32Array &list);
	void grid(const godot::Vector3i &key, const godot::Dictionary &grid);
	godot::PackedInt32Array mesh_cells(const godot::PackedVector3Array &faces, const godot::PackedInt32Array &list, const godot::Vector3 &p_origin) const;
	godot::Dictionary make_bins(const godot::PackedVector3Array &source, const godot::Transform3D &xform) const;
	godot::Array columns(const godot::Vector3 &p_origin, const godot::Vector3 &t, int64_t width, int64_t depth, const godot::PackedFloat32Array &heights) const;
};
