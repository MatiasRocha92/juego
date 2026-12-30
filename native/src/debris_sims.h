#pragma once

#include "common.h"

#include <godot_cpp/classes/multi_mesh.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>

#include <vector>

// JUG-330: lo de EjectaClods (ejecta_clods.gd) en C++: terrones que vuelan, chocan, levantan polvo y se hunden.
class ClodSim : public godot::RefCounted {
	GDCLASS(ClodSim, godot::RefCounted)

	struct Clod {
		godot::Vector3 position, velocity, axis;
		godot::Basis basis;
		godot::Color color;
		float spin, size, age;
		int state; // 0: vuela; 1: ya golpeó; 2: parado
	};
	std::vector<Clod> clods;
	godot::Ref<godot::MultiMesh> mesh;
	SolidRay ray;
	void upload();

protected:
	static void _bind_methods();

public:
	void setup(const godot::Ref<godot::MultiMesh> &p_mesh) { mesh = p_mesh; }
	void add(const godot::Vector3 &at, const godot::Vector3 &velocity, const godot::Vector3 &spin, const godot::Basis &basis,
			double size, const godot::Color &color);
	void step(double delta, godot::PhysicsDirectSpaceState3D *space, int64_t mask, const godot::Callable &impact_sink,
			const godot::Callable &mud_sink, const godot::Callable &rest_sink);
	int64_t count() const { return (int64_t)clods.size(); }
};

// JUG-330: lo de EjectaImpacts (ejecta_impacts.gd): dónde y cuándo cae la tierra que no se dibuja.
class ImpactSim : public godot::RefCounted {
	GDCLASS(ImpactSim, godot::RefCounted)

	struct Impact {
		godot::Vector3 p0, v0, hit_point;
		double spawn, check, land, hit;
		float size;
	};
	std::vector<Impact> impacts;
	double age = 0.0;
	int64_t landed = 0;
	SolidRay ray;

protected:
	static void _bind_methods();

public:
	void add(const godot::Vector3 &at, const godot::Vector3 &velocity, double size, double ground_y);
	void step(double delta, bool solid, godot::PhysicsDirectSpaceState3D *space, int64_t mask, const godot::Callable &impact_sink);
	int64_t count() const { return (int64_t)impacts.size(); }
	int64_t get_landed() const { return landed; }
};

// JUG-330: lo de SplinterField (splinter_field.gd): astillas y pedazos de valla.
class SplinterSim : public godot::RefCounted {
	GDCLASS(SplinterSim, godot::RefCounted)

	struct Splinter {
		godot::Vector3 position, velocity, axis, size;
		godot::Basis basis;
		godot::Color color;
		float spin, age;
		int bounces;
		bool resting;
	};
	std::vector<Splinter> splinters;
	godot::Ref<godot::MultiMesh> mesh;
	godot::PackedFloat32Array buffer;
	bool dirty = false;
	SolidRay ray;
	void upload();

protected:
	static void _bind_methods();

public:
	void setup(const godot::Ref<godot::MultiMesh> &p_mesh) { mesh = p_mesh; }
	void add(const godot::Transform3D &transform, const godot::Vector3 &size, const godot::Vector3 &velocity,
			const godot::Vector3 &spin, const godot::Color &color);
	void step(double delta, godot::PhysicsDirectSpaceState3D *space, int64_t mask);
	int64_t count() const { return (int64_t)splinters.size(); }
	int64_t flying_count() const;
};
