#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>

// JUG-330: el recorrido de la cinta de una oruga (track_path.gd) y el lugar de cada eslabón (track_belt.gd) en C++.
class BeltSim : public godot::RefCounted {
	GDCLASS(BeltSim, godot::RefCounted)

	godot::PackedFloat32Array buffer;
	godot::PackedVector3Array positions, tangents;
	double length = 0.0, tight = 0.0, max_sag = 0.0, stretch = 0.0;

protected:
	static void _bind_methods();

public:
	void update(const godot::PackedVector2Array &centers, const godot::PackedFloat32Array &radii, const godot::PackedByteArray &hanging,
			double track_length, double sag_ratio, double phase, int64_t count, double track_x);
	godot::PackedFloat32Array get_buffer() const { return buffer; }
	godot::PackedVector3Array get_positions() const { return positions; }
	godot::PackedVector3Array get_tangents() const { return tangents; }
	// Largo, largo tenso, caída mayor y lo que falta de cinta.
	godot::PackedFloat32Array get_measures() const;
};
