#include "litter_sim.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <cmath>

using namespace godot;

// Los mismos que trench_litter.gd.
static constexpr double GRAVITY = 9.8;
static constexpr double ROLL_SLOPE = 0.55;
static constexpr double MAX_SECONDS = 6.0;

static double wrap(double x, double y) {
	const double r = std::fmod(x, y);
	return r < 0.0 ? r + y : r;
}

static double rest_height(double size, double floor_y) {
	return floor_y + size * 0.22;
}

void LitterSim::setup(const Ref<MultiMesh> &p_mesh, int64_t p_most) {
	mesh = p_mesh;
	most = p_most;
}

void LitterSim::add(const Vector3 &at, const Vector3 &velocity, double size, const Color &color, const Vector3 &turn,
		double wait, bool still) {
	int k = (int)pieces.size();
	if (k < most) {
		pieces.push_back(Piece());
		pieces[k].turn = turn;
		mesh->set_visible_instance_count(k + 1);
	} else {
		// La más vieja que esté quieta.
		k = (int)next;
		for (int64_t tries = 0; tries < most && !pieces[k].still; tries++) {
			k = (int)((k + 1) % most);
		}
		if (!pieces[k].still) {
			return;
		}
		next = (k + 1) % most;
	}
	Piece &p = pieces[k];
	p.position = at;
	p.velocity = velocity;
	p.size = (float)size;
	p.color = color;
	p.age = (float)-wait;
	p.still = still;
	if (!still) {
		flying.push_back(k);
	}
	mesh->set_instance_color(k, color);
	write(k);
}

void LitterSim::step(double delta, GroundSampler *ground) {
	ERR_FAIL_COND(ground == nullptr || !ground->ready());
	size_t n = 0;
	while (n < flying.size()) {
		if (advance(flying[n], delta, ground)) {
			n++;
		} else {
			flying[n] = flying.back();
			flying.pop_back();
		}
	}
}

bool LitterSim::advance(int k, double delta, const GroundSampler *ground) {
	Piece &p = pieces[k];
	p.age += (float)delta;
	if (p.age < 0.0) {
		return true;
	}
	const Vector3 at = p.position;
	Vector3 v = p.velocity;
	v.y -= GRAVITY * delta;
	Vector3 to = at + v * delta;
	const double rest = rest_height(p.size, ground->ground(to));
	if (to.y < rest) {
		if (rest - at.y > 0.12 + p.size * 0.5) {
			// Pared de frente: rebota hacia atrás y sigue cayendo donde estaba.
			v = Vector3(-v.x * 0.25, std::min((double)v.y, 0.0), -v.z * 0.25);
			to = Vector3(at.x, at.y + v.y * delta, at.z);
			to.y = std::max((double)to.y, rest_height(p.size, ground->ground(to)));
		} else {
			to.y = rest;
			const double sx = (ground->ground(to + Vector3(0.14, 0, 0)) - ground->ground(to - Vector3(0.14, 0, 0))) / 0.28;
			const double sz = (ground->ground(to + Vector3(0, 0, 0.14)) - ground->ground(to - Vector3(0, 0, 0.14))) / 0.28;
			const double slope = std::sqrt(sx * sx + sz * sz);
			if (slope > ROLL_SLOPE) {
				const double pull = -std::min(slope, 2.0) / slope * GRAVITY * 0.35 * delta;
				v = Vector3(v.x * 0.97 + sx * pull, std::max(-v.y * 0.15, 0.0), v.z * 0.97 + sz * pull);
			} else {
				const double hit = -v.y;
				v = Vector3(v.x * 0.6, hit > 1.2 ? hit * 0.22 : 0.0, v.z * 0.6);
				if (v.length() < 0.25 || p.age > MAX_SECONDS) {
					p.position = to;
					p.still = true;
					write(k);
					return false;
				}
			}
		}
	} else if (p.age > MAX_SECONDS) {
		p.position = Vector3(to.x, rest, to.z);
		p.still = true;
		write(k);
		return false;
	}
	p.turn += Vector3(v.z, 0.0, -v.x) * delta / std::max(p.size * 0.5, 0.05) * 0.5;
	p.position = to;
	p.velocity = v;
	write(k);
	return true;
}

void LitterSim::ground_changed(const AABB &box, GroundSampler *ground) {
	ERR_FAIL_COND(ground == nullptr || !ground->ready());
	for (int k = 0; k < (int)pieces.size(); k++) {
		Piece &p = pieces[k];
		if (!p.still || p.size <= 0.0 || !box.has_point(p.position)) {
			continue;
		}
		const double gap = p.position.y - rest_height(p.size, ground->ground(p.position));
		if (gap > 0.05) {
			p.age = 0.0;
			p.still = false;
			p.velocity = Vector3();
			flying.push_back(k);
		} else if (gap < -p.size * 0.6) {
			if (gap < -0.45 - p.size) {
				p.size = 0.0;
			} else {
				p.position.y -= gap;
			}
			write(k);
		}
	}
}

void LitterSim::write(int k) {
	const Piece &p = pieces[k];
	const Vector3 squash(0.8 + 0.4 * wrap(k * 0.37, 1.0), 0.65 + 0.3 * wrap(k * 0.61, 1.0), 0.8 + 0.4 * wrap(k * 0.83, 1.0));
	mesh->set_instance_transform(k, Transform3D(Basis::from_euler(p.turn).scaled_local(squash * std::max((double)p.size, 0.0001)), p.position));
}

Array LitterSim::capture() const {
	Array out;
	for (const Piece &p : pieces) {
		if (!p.still || p.size <= 0.0) {
			continue;
		}
		const double tau = 6.283185307179586;
		for (const double value : { (double)p.position.x, (double)p.position.y, (double)p.position.z, (double)p.size,
					 (double)p.color.r, (double)p.color.g, (double)p.color.b, wrap(p.turn.x, tau), wrap(p.turn.y, tau), wrap(p.turn.z, tau) }) {
			out.push_back(std::round(value * 1000.0) / 1000.0);
		}
	}
	return out;
}

void LitterSim::_bind_methods() {
	ClassDB::bind_method(D_METHOD("setup", "mesh", "most"), &LitterSim::setup);
	ClassDB::bind_method(D_METHOD("add", "at", "velocity", "size", "color", "turn", "wait", "still"), &LitterSim::add);
	ClassDB::bind_method(D_METHOD("step", "delta", "ground"), &LitterSim::step);
	ClassDB::bind_method(D_METHOD("ground_changed", "box", "ground"), &LitterSim::ground_changed);
	ClassDB::bind_method(D_METHOD("count"), &LitterSim::count);
	ClassDB::bind_method(D_METHOD("flying_count"), &LitterSim::flying_count);
	ClassDB::bind_method(D_METHOD("position_of", "k"), &LitterSim::position_of);
	ClassDB::bind_method(D_METHOD("size_of", "k"), &LitterSim::size_of);
	ClassDB::bind_method(D_METHOD("capture"), &LitterSim::capture);
}
