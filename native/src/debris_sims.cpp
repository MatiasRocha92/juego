#include "debris_sims.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <cmath>

using namespace godot;

static constexpr double GRAVITY = 9.8;

// --- Terrones. Los mismos valores que ejecta_clods.gd.
static constexpr double CLOD_REST_SECONDS = 6.0;
static constexpr double CLOD_SINK_SECONDS = 2.0;
static constexpr double CLOD_MAX_FLIGHT_SECONDS = 6.0;

void ClodSim::add(const Vector3 &at, const Vector3 &velocity, const Vector3 &spin, const Basis &basis, double size, const Color &color) {
	clods.push_back(Clod{ at, velocity, spin.normalized(), basis, color, (float)spin.length(), (float)size, 0.0f, 0 });
}

void ClodSim::step(double delta, PhysicsDirectSpaceState3D *space, int64_t mask, const Callable &impact_sink,
		const Callable &mud_sink, const Callable &rest_sink) {
	size_t i = 0;
	const auto remove = [&]() {
		clods[i] = clods.back();
		clods.pop_back();
	};
	while (i < clods.size()) {
		Clod &c = clods[i];
		c.age += (float)delta;
		if (c.state == 2) {
			if (c.age > CLOD_REST_SECONDS + CLOD_SINK_SECONDS) {
				remove();
			} else {
				i++;
			}
			continue;
		}
		if (c.age > CLOD_MAX_FLIGHT_SECONDS) {
			remove();
			continue;
		}
		Vector3 v = c.velocity;
		v.y -= GRAVITY * delta;
		Vector3 normal;
		const Vector3 target = ray.fly(space, mask, c.position, v * delta, normal);
		if (normal != Vector3()) {
			if (mud_sink.is_valid() && (bool)mud_sink.call(target, v, c.size, c.color) && normal.y > 0.5) {
				remove();
				continue;
			}
			if (c.state == 0 && impact_sink.is_valid()) {
				impact_sink.call(target, c.size * std::clamp(v.length() / 12.0, 0.4, 1.5));
			}
			v = v.bounce(normal) * 0.3;
			c.state = 1;
			if (v.length() < 1.5) {
				if (normal.y > 0.5 && rest_sink.is_valid() && (bool)rest_sink.call(target, c.size, c.color)) {
					remove();
					continue;
				}
				c.state = 2;
				c.age = 0.0;
				v = Vector3();
			}
		}
		if (c.state != 2) {
			c.basis = Basis(c.axis, c.spin * delta) * c.basis;
		}
		c.position = target;
		c.velocity = v;
		i++;
	}
	upload();
}

void ClodSim::upload() {
	mesh->set_visible_instance_count((int)clods.size());
	for (int i = 0; i < (int)clods.size(); i++) {
		const Clod &c = clods[i];
		const double sink = c.state == 2 ? std::clamp((c.age - CLOD_REST_SECONDS) / CLOD_SINK_SECONDS, 0.0, 1.0) * c.size * 0.7 : 0.0;
		mesh->set_instance_transform(i, Transform3D(c.basis.scaled(Vector3(c.size, c.size, c.size)), c.position + Vector3(0, c.size * 0.3 - sink, 0)));
		mesh->set_instance_color(i, c.color);
	}
}

void ClodSim::_bind_methods() {
	ClassDB::bind_method(D_METHOD("setup", "mesh"), &ClodSim::setup);
	ClassDB::bind_method(D_METHOD("add", "at", "velocity", "spin", "basis", "size", "color"), &ClodSim::add);
	ClassDB::bind_method(D_METHOD("step", "delta", "space", "mask", "impact_sink", "mud_sink", "rest_sink"), &ClodSim::step);
	ClassDB::bind_method(D_METHOD("count"), &ClodSim::count);
}

// --- Impactos. Los mismos valores que ejecta_impacts.gd.
static constexpr double CHECK_HEIGHT_M = 7.0;
static constexpr double OVERSHOOT_SECONDS = 0.4;
static constexpr double NOT_AIMED = -1.0;

void ImpactSim::add(const Vector3 &at, const Vector3 &velocity, double size, double ground_y) {
	const double vy = velocity.y;
	const double drop = at.y - ground_y;
	const double land = (vy + std::sqrt(std::max(vy * vy + 2.0 * GRAVITY * drop, 0.0))) / GRAVITY;
	const double disc = vy * vy + 2.0 * GRAVITY * (drop - CHECK_HEIGHT_M);
	const double check = disc >= 0.0 ? (vy + std::sqrt(disc)) / GRAVITY : std::max(vy / GRAVITY, 0.0);
	impacts.push_back(Impact{ at, velocity, at, age, age + std::min(std::max(check, 0.0), std::max(land, 0.0)), age + land, NOT_AIMED, (float)size });
}

void ImpactSim::step(double delta, bool solid, PhysicsDirectSpaceState3D *space, int64_t mask, const Callable &impact_sink) {
	age += delta;
	const auto position_at = [](const Impact &m, double t) {
		const double dt = t - m.spawn;
		return m.p0 + m.v0 * dt + Vector3(0, -0.5 * GRAVITY * dt * dt, 0);
	};
	size_t i = 0;
	while (i < impacts.size()) {
		Impact &m = impacts[i];
		if (m.hit == NOT_AIMED) {
			if (age >= m.check) {
				if (!solid) {
					m.hit = m.land;
					m.hit_point = position_at(m, m.land);
				} else {
					const double until = m.land + OVERSHOOT_SECONDS;
					const Vector3 a = position_at(m, m.check);
					const Vector3 b = position_at(m, until);
					Vector3 normal;
					const Vector3 hit = ray.fly(space, mask, a, b - a, normal);
					if (normal == Vector3()) {
						// Cayó fuera de lo sólido (borde del mapa): se quita sin bocanada.
						m.hit = age;
						m.size = 0.0;
					} else {
						const double share = std::clamp((double)a.distance_to(hit) / std::max((double)a.distance_to(b), 0.001), 0.0, 1.0);
						m.hit = std::max(m.check + (until - m.check) * share, age);
						m.hit_point = hit;
					}
				}
			}
			i++;
			continue;
		}
		if (age >= m.hit) {
			if (m.size > 0.0) {
				landed++;
				if (impact_sink.is_valid()) {
					impact_sink.call(m.hit_point, m.size, m.v0 + Vector3(0, -GRAVITY * (m.hit - m.spawn), 0));
				}
			}
			impacts[i] = impacts.back();
			impacts.pop_back();
			continue;
		}
		i++;
	}
}

void ImpactSim::_bind_methods() {
	ClassDB::bind_method(D_METHOD("add", "at", "velocity", "size", "ground_y"), &ImpactSim::add);
	ClassDB::bind_method(D_METHOD("step", "delta", "solid", "space", "mask", "impact_sink"), &ImpactSim::step);
	ClassDB::bind_method(D_METHOD("count"), &ImpactSim::count);
	ClassDB::bind_method(D_METHOD("get_landed"), &ImpactSim::get_landed);
}

// --- Astillas. Los mismos valores que splinter_field.gd.
static constexpr double AIR_DRAG = 0.25;
static constexpr double REST_SECONDS = 5.0;
static constexpr double SINK_SECONDS = 1.5;
static constexpr double MAX_FLIGHT_SECONDS = 8.0;
static constexpr int MAX_BOUNCES = 3;
static constexpr double BOUNCE = 0.35;
static constexpr double REST_SPEED = 1.2;
static constexpr int STRIDE = 16;

void SplinterSim::add(const Transform3D &transform, const Vector3 &size, const Vector3 &velocity, const Vector3 &spin, const Color &color) {
	splinters.push_back(Splinter{ transform.origin, velocity, spin.normalized(), size, transform.basis.orthonormalized(), color,
			(float)spin.length(), 0.0f, 0, false });
	dirty = true;
}

// Queda acostado: su lado más corto, vertical.
static Basis lie_flat(const Basis &basis, const Vector3 &size) {
	int shortest = 0;
	for (int k = 1; k < 3; k++) {
		if (size[k] < size[shortest]) {
			shortest = k;
		}
	}
	Vector3 up = basis.get_column(shortest).normalized();
	if (up.y < 0.0) {
		up = -up;
	}
	return Basis(Quaternion(up, Vector3(0, 1, 0))) * basis;
}

void SplinterSim::step(double delta, PhysicsDirectSpaceState3D *space, int64_t mask) {
	size_t i = 0;
	const auto remove = [&]() {
		splinters[i] = splinters.back();
		splinters.pop_back();
		dirty = true;
	};
	while (i < splinters.size()) {
		Splinter &s = splinters[i];
		s.age += (float)delta;
		if (s.resting) {
			dirty = dirty || s.age > REST_SECONDS;
			if (s.age > REST_SECONDS + SINK_SECONDS) {
				remove();
			} else {
				i++;
			}
			continue;
		}
		dirty = true;
		if (s.age > MAX_FLIGHT_SECONDS) {
			remove();
			continue;
		}
		Vector3 v = s.velocity;
		v.y -= GRAVITY * delta;
		v *= 1.0 - AIR_DRAG * delta;
		Vector3 normal;
		const Vector3 target = ray.fly(space, mask, s.position, v * delta, normal);
		if (normal != Vector3()) {
			v = v.bounce(normal) * BOUNCE;
			s.bounces++;
			if (v.length() < REST_SPEED || s.bounces >= MAX_BOUNCES) {
				s.resting = true;
				s.age = 0.0;
				v = Vector3();
				s.basis = lie_flat(s.basis, s.size);
			}
		}
		if (!s.resting) {
			s.basis = Basis(s.axis, s.spin * delta) * s.basis;
		}
		s.position = target;
		s.velocity = v;
		i++;
	}
	// Todo quieto: lo que tiene la placa sigue valiendo.
	if (dirty) {
		upload();
		dirty = false;
	}
}

void SplinterSim::upload() {
	const int64_t need = (int64_t)mesh->get_instance_count() * STRIDE;
	if (buffer.size() != need) {
		buffer.resize(need);
		buffer.fill(0.0);
	}
	float *out = buffer.ptrw();
	const int64_t n = std::min<int64_t>((int64_t)splinters.size(), need / STRIDE);
	for (int64_t i = 0; i < n; i++) {
		const Splinter &s = splinters[i];
		double scale = 1.0;
		double lift = 0.0;
		if (s.resting) {
			const double sink = std::clamp((s.age - REST_SECONDS) / SINK_SECONDS, 0.0, 1.0);
			scale = 1.0 - sink * 0.85;
			lift = -sink * 0.05;
		}
		const Vector3 size = s.size * scale;
		const Vector3 x = s.basis.get_column(0) * size.x;
		const Vector3 y = s.basis.get_column(1) * size.y;
		const Vector3 z = s.basis.get_column(2) * size.z;
		const Vector3 o = s.position + Vector3(0, (s.resting ? std::min(std::min(size.x, size.y), size.z) * 0.5 : 0.0) + lift, 0);
		float *k = out + i * STRIDE;
		k[0] = x.x, k[1] = y.x, k[2] = z.x, k[3] = o.x;
		k[4] = x.y, k[5] = y.y, k[6] = z.y, k[7] = o.y;
		k[8] = x.z, k[9] = y.z, k[10] = z.z, k[11] = o.z;
		k[12] = s.color.r, k[13] = s.color.g, k[14] = s.color.b, k[15] = s.color.a;
	}
	mesh->set_buffer(buffer);
	mesh->set_visible_instance_count((int)n);
}

int64_t SplinterSim::flying_count() const {
	int64_t n = 0;
	for (const Splinter &s : splinters) {
		n += s.resting ? 0 : 1;
	}
	return n;
}

void SplinterSim::_bind_methods() {
	ClassDB::bind_method(D_METHOD("setup", "mesh"), &SplinterSim::setup);
	ClassDB::bind_method(D_METHOD("add", "transform", "size", "velocity", "spin", "color"), &SplinterSim::add);
	ClassDB::bind_method(D_METHOD("step", "delta", "space", "mask"), &SplinterSim::step);
	ClassDB::bind_method(D_METHOD("count"), &SplinterSim::count);
	ClassDB::bind_method(D_METHOD("flying_count"), &SplinterSim::flying_count);
}
