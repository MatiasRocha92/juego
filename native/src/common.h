#pragma once

#include <godot_cpp/classes/physics_direct_space_state3d.hpp>
#include <godot_cpp/classes/physics_ray_query_parameters3d.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/vector3.hpp>

// El rayo de SolidField.fly: devuelve dónde queda lo que va de `from` a `from + move`; `normal` en cero si no choca.
struct SolidRay {
	static constexpr double SURFACE_GAP_M = 0.02; // SolidField.SURFACE_GAP_M
	godot::Ref<godot::PhysicsRayQueryParameters3D> query;

	godot::Vector3 fly(godot::PhysicsDirectSpaceState3D *space, int64_t mask, const godot::Vector3 &from,
			const godot::Vector3 &move, godot::Vector3 &normal) {
		normal = godot::Vector3();
		if (space == nullptr || move == godot::Vector3()) {
			return from + move;
		}
		if (query.is_null()) {
			query.instantiate();
		}
		query->set_from(from);
		query->set_to(from + move);
		query->set_collision_mask((uint32_t)mask);
		const godot::Dictionary hit = space->intersect_ray(query);
		if (hit.is_empty()) {
			return from + move;
		}
		normal = hit["normal"];
		return (godot::Vector3)hit["position"] + normal * SURFACE_GAP_M;
	}
};
