#pragma once

#include "ground_sampler.h"

#include <godot_cpp/classes/multi_mesh.hpp>
#include <godot_cpp/variant/color.hpp>

#include <vector>

// JUG-330: lo de TrenchLitter (trench_litter.gd) en C++: los terrones que ruedan dentro de las trincheras.
class LitterSim : public godot::RefCounted {
	GDCLASS(LitterSim, godot::RefCounted)

	struct Piece {
		godot::Vector3 position, velocity, turn;
		godot::Color color;
		float size = 0;
		float age = 0; // negativo: todavía no se soltó
		bool still = false;
	};
	std::vector<Piece> pieces;
	std::vector<int> flying;
	godot::Ref<godot::MultiMesh> mesh;
	int64_t most = 0;
	int64_t next = 0;

	bool advance(int k, double delta, const GroundSampler *ground);
	void write(int k);

protected:
	static void _bind_methods();

public:
	void setup(const godot::Ref<godot::MultiMesh> &p_mesh, int64_t p_most);
	void add(const godot::Vector3 &at, const godot::Vector3 &velocity, double size, const godot::Color &color,
			const godot::Vector3 &turn, double wait, bool still);
	void step(double delta, GroundSampler *ground);
	void ground_changed(const godot::AABB &box, GroundSampler *ground);
	int64_t count() const { return (int64_t)pieces.size(); }
	int64_t flying_count() const { return (int64_t)flying.size(); }
	godot::Vector3 position_of(int64_t k) const { return pieces[k].position; }
	double size_of(int64_t k) const { return pieces[k].size; }
	godot::Array capture() const;
};
