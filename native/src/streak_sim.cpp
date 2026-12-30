#include "streak_sim.h"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <cmath>

using namespace godot;

// Los mismos valores que ejecta_streaks.gd: cambiar los dos.
static constexpr double GRAVITY = 9.8;
static constexpr int CHECK_FRAMES = 4;
static constexpr double MAX_CHORD_SECONDS = 0.3;
static constexpr double FLOOR_BOUNCE = 0.28;
static constexpr double FLOOR_SLIDE = 0.5;
static constexpr float NO_HIT = -1.0f;
static constexpr double SURFACE_GAP_M = 0.02; // SolidField.SURFACE_GAP_M
static constexpr int FRAME_WORK = 450;
static constexpr int OWN_WORK = 150;

int64_t StreakSim::work_frame = -1;
int StreakSim::work = 0;

StreakSim::StreakSim() {
	ray.instantiate();
}

void StreakSim::setup(const Ref<MultiMesh> &p_mesh) {
	mesh = p_mesh;
}

void StreakSim::add(const Vector3 &at, const Vector3 &velocity, double life, double width, const Color &color,
		double heat, double floor_y) {
	Bit b;
	b.p0 = at;
	b.v0 = velocity;
	b.hit_point = at;
	b.hit_velocity = Vector3();
	b.color = color;
	b.base = b.spawn = b.checked = (float)now;
	b.life = (float)life;
	b.width = (float)width;
	b.heat = (float)heat;
	b.floor_y = (float)floor_y;
	b.hit_time = NO_HIT;
	b.due = frame + 1; // Se comprueba en el próximo paso.
	b.alive = true;
	b.resting = false;
	int i;
	if (free_slots.empty()) {
		i = (int)bits.size();
		bits.push_back(b);
		mesh->set_visible_instance_count(i + 1);
	} else {
		i = free_slots.back();
		free_slots.pop_back();
		bits[i] = b;
	}
	live++;
	upload(i);
}

void StreakSim::step(double delta, bool solid, PhysicsDirectSpaceState3D *space, int64_t mask, double effort) {
	now += delta;
	frame++;
	const int n = (int)bits.size();
	if (live == 0 || n == 0) {
		return;
	}
	if (space != nullptr) {
		ray->set_collision_mask((uint32_t)mask);
	}
	const int64_t now_frame = Engine::get_singleton()->get_process_frames();
	if (work_frame != now_frame || stepped_at == now_frame) {
		work_frame = now_frame;
		work = 0;
	}
	stepped_at = now_frame;
	const double step_delta = std::max(delta, 0.0001);
	int own = 0;
	// Los que no entran en el presupuesto van primeros en el cuadro siguiente: se sigue desde ahí.
	const int first = cursor % n;
	cursor = 0;
	for (int k = 0; k < n; k++) {
		const int i = first + k < n ? first + k : first + k - n;
		if (!bits[i].alive || bits[i].due > frame) {
			continue;
		}
		if (solid && work >= FRAME_WORK * effort && own >= OWN_WORK * effort) {
			cursor = i;
			break;
		}
		const int spent = visit(i, step_delta, solid, space);
		if (solid) {
			own += spent;
			work += spent;
		}
	}
}

int StreakSim::visit(int i, double delta, bool solid, PhysicsDirectSpaceState3D *space) {
	Bit &b = bits[i];
	const double death = (double)b.spawn + b.life;
	if (now >= death) {
		b.alive = false;
		free_slots.push_back(i);
		live--;
		return 1;
	}
	if (b.resting) {
		b.due = frame + frames_until(death, delta, true);
		return 1;
	}
	if (b.hit_time != NO_HIT) {
		if (now < b.hit_time) {
			b.due = frame + frames_until(b.hit_time, delta, true);
			return 1;
		}
		// Llegó al choque anotado: rebota desde ahí, o se para.
		b.p0 = b.hit_point;
		b.base = b.checked = b.hit_time;
		b.hit_time = NO_HIT;
		if (b.hit_velocity.length() < 2.0) {
			b.resting = true;
			b.v0 = Vector3();
			upload(i);
			b.due = frame + frames_until(death, delta, true);
			return 1;
		}
		b.v0 = b.hit_velocity;
		upload(i);
	}
	if (b.checked >= now + delta) {
		b.due = frame + frames_until(b.checked, delta, false);
		return 1;
	}
	int frames = b.checked > b.spawn ? CHECK_FRAMES : 1 + (i % CHECK_FRAMES);
	if (solid) {
		frames = std::max(1, std::min(frames * 2, (int)(MAX_CHORD_SECONDS / delta)));
	}
	const double start = std::max(now, (double)b.checked);
	const double until = start + delta * frames;
	const Vector3 from = position_at(b, b.checked);
	const Vector3 to = position_at(b, until);
	// Plano del suelo (sin lo sólido).
	if (!solid && to.y < b.floor_y && from.y >= b.floor_y) {
		const double t_hit = floor_time(b, b.checked, until);
		const Vector3 v = velocity_at(b, t_hit);
		const Vector3 at = position_at(b, t_hit);
		b.hit_point = Vector3(at.x, b.floor_y + 0.01f, at.z);
		b.hit_velocity = Vector3(v.x * FLOOR_SLIDE, std::abs(v.y) * FLOOR_BOUNCE, v.z * FLOOR_SLIDE);
		b.hit_time = b.checked = (float)t_hit;
		upload(i);
		b.due = frame + frames_until(std::min(t_hit, death), delta, true);
		return 1;
	}
	int spent = 1;
	if (solid && space != nullptr && to != from) {
		spent = 2;
		ray->set_from(from);
		ray->set_to(to);
		const Dictionary hit = space->intersect_ray(ray);
		if (!hit.is_empty()) {
			const Vector3 normal = hit["normal"];
			if (normal != Vector3()) {
				const Vector3 at = (Vector3)hit["position"] + normal * SURFACE_GAP_M;
				const double share = std::clamp((double)from.distance_to(at) / std::max((double)(to - from).length(), 0.0001), 0.0, 1.0);
				const double t_hit = b.checked + (until - b.checked) * share;
				// Rebota poco y pierde casi todo al tocar.
				b.hit_velocity = velocity_at(b, t_hit).bounce(normal) * 0.25;
				b.hit_point = at;
				b.hit_time = b.checked = (float)t_hit;
				upload(i);
				b.due = frame + frames_until(std::min(t_hit, death), delta, true);
				return spent;
			}
		}
	}
	b.checked = (float)until;
	b.due = frame + frames_until(std::min(until, death), delta, until > death);
	return spent;
}

double StreakSim::floor_time(const Bit &b, double t0, double t1) const {
	double lo = t0;
	double hi = t1;
	for (int k = 0; k < 8; k++) {
		const double mid = (lo + hi) * 0.5;
		if (position_at(b, mid).y < b.floor_y) {
			hi = mid;
		} else {
			lo = mid;
		}
	}
	return lo;
}

int64_t StreakSim::frames_until(double t, double delta, bool reach) const {
	const double frames = (t - now) / delta;
	return std::max<int64_t>(1, (int64_t)(reach ? std::ceil(frames) : std::floor(frames)));
}

Vector3 StreakSim::position_at(const Bit &b, double t) const {
	if (b.resting) {
		return b.p0;
	}
	if (b.hit_time != NO_HIT && t >= b.hit_time) {
		return b.hit_point;
	}
	const double dt = std::max(t - b.base, 0.0);
	const Vector3 g(0.0, -GRAVITY / drag, 0.0);
	return b.p0 + g * dt + (b.v0 - g) * (1.0 - std::exp(-drag * dt)) / drag;
}

Vector3 StreakSim::velocity_at(const Bit &b, double t) const {
	const Vector3 g(0.0, -GRAVITY / drag, 0.0);
	return g + (b.v0 - g) * std::exp(-drag * std::max(t - b.base, 0.0));
}

// Lo mismo que EjectaStreaks._upload.
void StreakSim::upload(int i) {
	const Bit &b = bits[i];
	Basis basis;
	basis.set_column(0, Vector3(b.spawn, b.life, b.heat));
	basis.set_column(1, Vector3(b.base, b.resting ? 1.0 : 0.0, b.hit_time));
	basis.set_column(2, b.hit_point);
	mesh->set_instance_transform(i, Transform3D(basis, b.p0));
	mesh->set_instance_color(i, b.color);
	mesh->set_instance_custom_data(i, Color(b.v0.x, b.v0.y, b.v0.z, b.width));
}

int64_t StreakSim::resting_count() const {
	int64_t n = 0;
	for (const Bit &b : bits) {
		n += b.alive && b.resting ? 1 : 0;
	}
	return n;
}

PackedVector3Array StreakSim::positions() const {
	PackedVector3Array out;
	for (const Bit &b : bits) {
		if (b.alive) {
			out.push_back(position_at(b, now));
		}
	}
	return out;
}

void StreakSim::_bind_methods() {
	ClassDB::bind_method(D_METHOD("setup", "mesh"), &StreakSim::setup);
	ClassDB::bind_method(D_METHOD("set_drag", "drag"), &StreakSim::set_drag);
	ClassDB::bind_method(D_METHOD("add", "at", "velocity", "life", "width", "color", "heat", "floor_y"), &StreakSim::add);
	ClassDB::bind_method(D_METHOD("step", "delta", "solid", "space", "mask", "effort"), &StreakSim::step);
	ClassDB::bind_method(D_METHOD("count"), &StreakSim::count);
	ClassDB::bind_method(D_METHOD("resting_count"), &StreakSim::resting_count);
	ClassDB::bind_method(D_METHOD("time"), &StreakSim::time);
	ClassDB::bind_method(D_METHOD("positions"), &StreakSim::positions);
}
