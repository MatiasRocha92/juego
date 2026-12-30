#include "leaf_sim.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <cmath>

using namespace godot;

// Los mismos que leaf_fall.gd y leaf_fall.gdshader.
static constexpr double DRAG = 2.2;
static constexpr double SINK = 1.3;
static constexpr double REST_SECONDS = 12.0;
static constexpr double SETTLE_MIN = 0.04;
static constexpr double PI_D = 3.14159265358979323846;

static double glide(double t) {
	return (1.0 - std::exp(-DRAG * t)) / DRAG;
}

static double fall_seconds(double height, double up_speed) {
	double t = std::max((height + up_speed / DRAG) / SINK + 1.0 / DRAG, 0.05);
	for (int i = 0; i < 5; i++) {
		const double left = std::exp(-DRAG * t);
		const double g = (1.0 - left) / DRAG;
		const double step = (height + up_speed * g - SINK * (t - g)) / std::min(up_speed * left - SINK * (1.0 - left), -0.05);
		t = std::max(t - step, 0.0);
		if (std::abs(step) < 0.002) {
			break;
		}
	}
	return t;
}

void LeafSim::setup(const Ref<MultiMesh> &p_mesh, int64_t most, int64_t seed) {
	mesh = p_mesh;
	leaves.assign(most, Leaf());
	rng.seed((unsigned)seed);
}

void LeafSim::launch(int64_t i, const Vector3 &from, const Vector3 &speed, double birth, GroundSampler *ground) {
	Vector3 landing = from + speed / DRAG;
	double floor_y = 0.0;
	double high = 0.0;
	for (int turn = 0; turn < 2; turn++) {
		const double under = ground->exact(landing) + 0.02;
		if (turn == 1 && std::abs(under - floor_y) < 0.02) {
			break;
		}
		floor_y = under;
		high = fall_seconds(from.y - floor_y, speed.y);
		landing = from + speed * glide(high);
	}
	Leaf &leaf = leaves[i];
	leaf.from = from;
	leaf.speed = speed;
	leaf.birth = (float)birth;
	leaf.high = (float)high;
	leaf.floor_y = (float)floor_y;
	leaf.rest = Vector3(landing.x, floor_y, landing.z);
	Basis basis;
	basis.set_column(0, speed);
	basis.set_column(1, Vector3(birth, high, floor_y));
	basis.set_column(2, leaf.look);
	mesh->set_instance_transform(i, Transform3D(basis, from));
}

void LeafSim::drop(const Vector3 &from, const Vector3 &speed, double birth, double size, int64_t kind, const Color &color,
		double random, GroundSampler *ground) {
	const int64_t most = (int64_t)leaves.size();
	ERR_FAIL_COND(most == 0 || ground == nullptr || !ground->ready());
	leaves[next].look = Vector3(size, random, kind);
	launch(next, from, speed, birth, ground);
	mesh->set_instance_color(next, color);
	next = (next + 1) % most;
	dropped++;
	const int64_t now_shown = std::min(std::max(shown, dropped), most);
	if (now_shown != shown) {
		shown = now_shown;
		mesh->set_visible_instance_count(shown);
	}
	last_birth = std::max(last_birth, birth);
}

// Lo de VegetationBlast._drop. `crown`: alto de abajo de la copa, alto del árbol y radio.
void LeafSim::drop_crown(const Transform3D &tree, const Vector3 &origin, double reach, int64_t count, int64_t picks,
		const Vector3 &crown, int64_t kind, const Color &color, double now, GroundSampler *ground) {
	for (int64_t i = 0; i < count; i++) {
		Vector3 from;
		for (int64_t pick = 0; pick < std::max<int64_t>(picks, 1); pick++) {
			const double angle = unit() * PI_D * 2.0;
			const double up = unit();
			const double wide = crown.z * std::sqrt(unit()) * std::sin(PI_D * std::clamp(up * 0.8 + 0.12, 0.0, 1.0));
			const Vector3 spot = tree.xform(Vector3(std::cos(angle) * wide, crown.x + (crown.y - crown.x) * up, std::sin(angle) * wide));
			if (pick == 0 || spot.distance_squared_to(origin) < from.distance_squared_to(origin)) {
				from = spot;
			}
		}
		const Vector3 away = from - origin;
		const double far = std::max((double)away.length(), 1.0);
		const double push = std::min(1.0, std::pow(reach / far, 1.5));
		const Vector3 speed = away / far * push * range(5.0, 20.0) + Vector3(normal(0.0, 0.9), normal(0.4, 0.8), normal(0.0, 0.9));
		const double delay = far / 340.0 + (unit() < 0.65 ? 0.0 : range(0.1, 3.5));
		Color tint = color;
		if (unit() < 0.2) {
			tint = tint.lerp(Color(0.42, 0.33, 0.12), range(0.3, 0.9));
		}
		drop(from, speed, now + delay, range(0.1, 0.22), kind, tint, unit(), ground);
	}
}

// Revisa hasta `most` hojas desde `first`; devuelve por cuál va, o -1 si terminó.
int64_t LeafSim::settle(const Array &boxes, int64_t first, int64_t most, double now, GroundSampler *ground) {
	ERR_FAIL_COND_V(ground == nullptr || !ground->ready(), -1);
	std::vector<AABB> areas;
	for (int64_t k = 0; k < boxes.size(); k++) {
		areas.push_back(boxes[k]);
	}
	const int64_t last = std::min(first + most, shown);
	for (int64_t i = first; i < last; i++) {
		const Leaf &leaf = leaves[i];
		const double age = now - leaf.birth;
		if (age > leaf.high + REST_SECONDS) {
			continue;
		}
		const Vector3 at = leaf.rest;
		bool inside = false;
		for (const AABB &box : areas) {
			if (at.x >= box.position.x && at.x <= box.position.x + box.size.x && at.z >= box.position.z && at.z <= box.position.z + box.size.z) {
				inside = true;
				break;
			}
		}
		if (!inside || std::abs(ground->exact(at) + 0.02 - leaf.floor_y) < SETTLE_MIN) {
			continue;
		}
		if (age < leaf.high) {
			launch(i, Vector3(leaf.from), Vector3(leaf.speed), leaf.birth, ground);
		} else {
			launch(i, at, Vector3(), now, ground);
		}
	}
	return last >= shown ? -1 : last;
}

// Pasó REST_SECONDS desde la última: se empieza de nuevo.
void LeafSim::clear() {
	shown = 0;
	next = 0;
	dropped = 0;
	mesh->set_visible_instance_count(0);
}

void LeafSim::_bind_methods() {
	ClassDB::bind_method(D_METHOD("setup", "mesh", "most", "seed"), &LeafSim::setup);
	ClassDB::bind_method(D_METHOD("drop", "from", "speed", "birth", "size", "kind", "color", "random", "ground"), &LeafSim::drop);
	ClassDB::bind_method(D_METHOD("drop_crown", "tree", "origin", "reach", "count", "picks", "crown", "kind", "color", "now", "ground"), &LeafSim::drop_crown);
	ClassDB::bind_method(D_METHOD("settle", "boxes", "first", "most", "now", "ground"), &LeafSim::settle);
	ClassDB::bind_method(D_METHOD("clear"), &LeafSim::clear);
	ClassDB::bind_method(D_METHOD("rest_point", "i"), &LeafSim::rest_point);
	ClassDB::bind_method(D_METHOD("get_next"), &LeafSim::get_next);
	ClassDB::bind_method(D_METHOD("get_dropped"), &LeafSim::get_dropped);
	ClassDB::bind_method(D_METHOD("get_last_birth"), &LeafSim::get_last_birth);
}
