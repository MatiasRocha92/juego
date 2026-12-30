#pragma once

#include "common.h"

#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <godot_cpp/variant/typed_array.hpp>
#include <godot_cpp/variant/vector4i.hpp>

#include <random>

// JUG-330: cuentas sueltas de una explosión, sin estado propio (salvo el azar): lo que miran o llenan miles de elementos.
class BlastTools : public godot::RefCounted {
	GDCLASS(BlastTools, godot::RefCounted)

	std::mt19937 rng;
	SolidRay ray;
	bool hot = false;
	double range(double a, double b) { return std::uniform_real_distribution<double>(a, b)(rng); }

protected:
	static void _bind_methods();

public:
	// Si lo último que soltaron los chorros llevaba fuego.
	bool was_hot() const { return hot; }
	// Puntos (x, y, z seguidos) llevados por `xform`.
	static godot::PackedFloat32Array move_points(const godot::PackedFloat32Array &points, const godot::Transform3D &xform);
	void seed(int64_t value) { rng.seed((unsigned)value); }
	// TreeBreaker.blast: los huesos que quiebra la explosión.
	godot::PackedInt32Array broken_bones(const godot::PackedVector3Array &from, const godot::PackedVector3Array &to,
			const godot::PackedFloat32Array &radius, const godot::Vector4i &mask, const godot::Vector3 &local, double power,
			double reach, double nearest, double scale, double exponent);
	// GroundMarks._flatten_rows: un renglón dentro de un cuadrado de textura. -1: hace falta la imagen.
	int64_t flatten_span(const godot::Ref<godot::Image> &image, int64_t py, int64_t px, int64_t last, int64_t tile_x, int64_t tile_px,
			const godot::Vector2 &corner, const godot::Vector2 &center, double radius, double px_per_m);
	// SmokeFluid._front_ring: el anillo en registros de 16 números.
	godot::PackedFloat32Array front_ring(const godot::PackedFloat32Array &front, const godot::Vector3 &base, double cell,
			double radius_m, double amount, const godot::Color &dust, double white);
	// SmokeFluid._step_emitters: adelanta los chorros y devuelve los registros que sueltan.
	godot::PackedFloat32Array emitters(godot::Array list, double step, const godot::Vector3 &corner, double cell, bool fire,
			double white, bool solid, godot::PhysicsDirectSpaceState3D *space, int64_t mask);
};
