#pragma once

#include "ground_sampler.h"

#include <godot_cpp/classes/multi_mesh.hpp>
#include <godot_cpp/variant/color.hpp>

#include <random>
#include <vector>

// JUG-330: lo de LeafFall (leaf_fall.gd) en C++: dónde y cuándo cae cada hoja, y las que vuelven a caer si cambia el suelo.
class LeafSim : public godot::RefCounted {
	GDCLASS(LeafSim, godot::RefCounted)

	struct Leaf {
		godot::Vector3 from, speed, look, rest;
		float birth = 0, high = 0, floor_y = 0;
	};
	std::vector<Leaf> leaves;
	godot::Ref<godot::MultiMesh> mesh;
	std::mt19937 rng;
	int64_t next = 0;
	int64_t dropped = 0;
	int64_t shown = 0;
	double last_birth = -1e30;

	double unit() { return std::uniform_real_distribution<double>(0.0, 1.0)(rng); }
	double range(double a, double b) { return a + (b - a) * unit(); }
	double normal(double mean, double deviation) { return std::normal_distribution<double>(mean, deviation)(rng); }
	void launch(int64_t i, const godot::Vector3 &from, const godot::Vector3 &speed, double birth, GroundSampler *ground);

protected:
	static void _bind_methods();

public:
	void setup(const godot::Ref<godot::MultiMesh> &p_mesh, int64_t most, int64_t seed);
	void drop(const godot::Vector3 &from, const godot::Vector3 &speed, double birth, double size, int64_t kind,
			const godot::Color &color, double random, GroundSampler *ground);
	void drop_crown(const godot::Transform3D &tree, const godot::Vector3 &origin, double reach, int64_t count, int64_t picks,
			const godot::Vector3 &crown, int64_t kind, const godot::Color &color, double now, GroundSampler *ground);
	int64_t settle(const godot::Array &boxes, int64_t first, int64_t most, double now, GroundSampler *ground);
	void clear();
	godot::Vector3 rest_point(int64_t i) const { return leaves[i].rest; }
	int64_t get_next() const { return next; }
	int64_t get_dropped() const { return dropped; }
	double get_last_birth() const { return last_birth; }
};
