#pragma once

#include <godot_cpp/classes/multi_mesh.hpp>
#include <godot_cpp/classes/physics_direct_space_state3d.hpp>
#include <godot_cpp/classes/physics_ray_query_parameters3d.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/vector3.hpp>

#include <vector>

// JUG-329: el cálculo de EjectaStreaks (ejecta_streaks.gd) en C++: mismo vuelo, mismas citas, mismos choques.
// EjectaStreaks sigue siendo el nodo; esto guarda los trocitos y los sube al MultiMesh.
class StreakSim : public godot::RefCounted {
	GDCLASS(StreakSim, godot::RefCounted)

	struct Bit {
		godot::Vector3 p0, v0, hit_point, hit_velocity;
		godot::Color color;
		float base, spawn, life, width, heat, floor_y, checked, hit_time;
		int64_t due;
		bool alive, resting;
	};

	std::vector<Bit> bits;
	std::vector<int> free_slots;
	godot::Ref<godot::MultiMesh> mesh;
	godot::Ref<godot::PhysicsRayQueryParameters3D> ray;
	double now = 0.0;
	double drag = 0.25;
	int64_t frame = 0;
	int live = 0;
	int cursor = 0;
	// Presupuesto por cuadro, entre todos los StreakSim (como FRAME_WORK y OWN_WORK del guion).
	static int64_t work_frame;
	static int work;
	int64_t stepped_at = -1;

	godot::Vector3 position_at(const Bit &b, double t) const;
	godot::Vector3 velocity_at(const Bit &b, double t) const;
	double floor_time(const Bit &b, double t0, double t1) const;
	int64_t frames_until(double t, double delta, bool reach) const;
	void upload(int i);
	int visit(int i, double delta, bool solid, godot::PhysicsDirectSpaceState3D *space);

protected:
	static void _bind_methods();

public:
	StreakSim();
	void setup(const godot::Ref<godot::MultiMesh> &p_mesh);
	void set_drag(double p_drag) { drag = p_drag; }
	void add(const godot::Vector3 &at, const godot::Vector3 &velocity, double life, double width,
			const godot::Color &color, double heat, double floor_y);
	void step(double delta, bool solid, godot::PhysicsDirectSpaceState3D *space, int64_t mask, double effort);
	int64_t count() const { return live; }
	int64_t resting_count() const;
	double time() const { return now; }
	godot::PackedVector3Array positions() const;
};
