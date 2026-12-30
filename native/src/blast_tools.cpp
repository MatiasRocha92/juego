#include "blast_tools.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <cmath>
#include <vector>

using namespace godot;

static constexpr double TAU_D = 6.283185307179586;

static double smooth(double a, double b, double x) {
	const double s = std::clamp((x - a) / (b - a), 0.0, 1.0);
	return s * s * (3.0 - 2.0 * s);
}

static double mix(double a, double b, double t) {
	return a + (b - a) * t;
}

PackedInt32Array BlastTools::broken_bones(const PackedVector3Array &from, const PackedVector3Array &to, const PackedFloat32Array &radius,
		const Vector4i &mask, const Vector3 &local, double power, double reach, double nearest, double scale, double exponent) {
	PackedInt32Array found;
	const Vector3 *a = from.ptr();
	const Vector3 *b = to.ptr();
	const float *r = radius.ptr();
	const int n = (int)std::min({ from.size(), to.size(), radius.size() });
	// El hueso 0 es el tocón: no se parte.
	for (int bone = 1; bone < n; bone++) {
		if ((mask[bone / 30] >> (bone % 30)) & 1) {
			continue;
		}
		const Vector3 along = b[bone] - a[bone];
		const double l2 = along.length_squared();
		const double t = l2 < 1e-20 ? 0.0 : std::clamp((double)along.dot(local - a[bone]) / l2, 0.0, 1.0);
		const double distance = std::max((double)(a[bone] + along * t).distance_to(local), nearest);
		const double strength = power * std::pow(reach / distance, exponent);
		if (r[bone] * scale < strength * 1.35 && r[bone] * scale < strength * range(0.65, 1.35)) {
			found.push_back(bone);
		}
	}
	return found;
}

static double tile_hash(int64_t x, int64_t y) {
	int64_t n = (int64_t)((uint64_t)x * 73856093u) ^ (int64_t)((uint64_t)y * 19349663u);
	n = (int64_t)((uint64_t)(n ^ (n >> 13)) * 1274126177u);
	return ((n ^ (n >> 16)) & 0xFFFF) / 65536.0;
}

int64_t BlastTools::flatten_span(const Ref<Image> &image, int64_t py, int64_t px, int64_t last, int64_t tile_x, int64_t tile_px,
		const Vector2 &corner, const Vector2 &center, double radius, double px_per_m) {
	uint8_t *row = nullptr;
	if (image.is_valid()) {
		ERR_FAIL_COND_V(image->get_format() != Image::FORMAT_RGBA8 || image->get_width() != tile_px, 0);
		const int64_t iy = ((py % tile_px) + tile_px) % tile_px;
		row = image->ptrw() + iy * tile_px * 4;
	}
	const auto byte = [](float value) { return (uint8_t)std::clamp(value * 255.0f, 0.0f, 255.0f); };
	const float half_step = 0.5f / 255.0f;
	const double ry = corner.y + (py + 0.5) / px_per_m - center.y;
	int64_t block = INT64_MIN;
	double edge = 0.0;
	int64_t changed = 0;
	for (; px <= last; px++) {
		if ((px >> 3) != block) {
			block = px >> 3;
			edge = radius * (0.8 + 0.4 * tile_hash(block, py >> 3));
		}
		const double rx = corner.x + (px + 0.5) / px_per_m - center.x;
		const double d = std::sqrt(rx * rx + ry * ry);
		if (d >= edge) {
			continue;
		}
		if (row == nullptr) {
			return -1;
		}
		uint8_t *pixel = row + (px - tile_x * tile_px) * 4;
		const float amount = (float)(1.0 - smooth(edge * 0.5, edge, d));
		if (pixel[2] / 255.0f >= amount) {
			continue;
		}
		if (pixel[0] / 255.0f <= 0.05f) {
			double way = std::fmod(std::atan2(ry, rx), TAU_D);
			way = way < 0.0 ? way + TAU_D : way;
			pixel[1] = byte(std::min((float)(way / TAU_D) + half_step, 1.0f));
		}
		pixel[2] = byte(std::min(amount + half_step, 1.0f));
		changed++;
	}
	return changed;
}

PackedFloat32Array BlastTools::front_ring(const PackedFloat32Array &front, const Vector3 &base, double cell, double radius_m,
		double amount, const Color &dust, double white) {
	// SHOCK_FRONT_* de smoke_fluid.gd.
	const int count = std::clamp((int)std::round(TAU_D * radius_m / 0.6), 10, 140);
	const double turn = range(0.0, TAU_D);
	PackedFloat32Array out;
	out.resize(count * 16);
	float *k16 = out.ptrw();
	std::fill(k16, k16 + count * 16, 0.0f);
	const float *f = front.ptr();
	for (int k = 0; k < count; k++, k16 += 16) {
		const double yaw = turn + TAU_D * (k + range(-0.4, 0.4)) / count;
		const double cx = std::cos(yaw), cz = std::sin(yaw);
		const double shape = 1.0 + 0.14 * std::sin(yaw + f[11]) + 0.1 * std::sin(2.0 * yaw + f[12]) + 0.06 * std::sin(5.0 * yaw + f[13]);
		const double rk = radius_m * shape * range(0.96, 1.04);
		const double size = mix(2.3, 0.75, smooth(5.0, 7.0, rk)) * f[14];
		const double push = range(1.0, 3.0);
		k16[0] = base.x + cx * rk / cell;
		k16[1] = base.y + range(0.15, 0.3) * (0.6 + size) / cell;
		k16[2] = base.z + cz * rk / cell;
		k16[3] = range(0.45, 0.7) * size / cell;
		k16[6] = -1.0f;
		k16[7] = range(0.7, 1.1) * amount;
		k16[8] = cx * push;
		k16[9] = range(0.0, 0.4) * size;
		k16[10] = cz * push;
		k16[12] = dust.r;
		k16[13] = dust.g;
		k16[14] = dust.b;
		k16[15] = white;
	}
	return out;
}

PackedFloat32Array BlastTools::emitters(Array list, double step, const Vector3 &corner, double cell, bool fire, double white,
		bool solid, PhysicsDirectSpaceState3D *space, int64_t mask) {
	static constexpr double GRAVITY = 9.8, DUST = 2.6, JET_WARP = 3.5, JET_WARP_SECONDS = 0.3, FIRE_JET_SECONDS = 0.07;
	static constexpr int LOOK_AHEAD = 4;
	std::vector<float> out;
	hot = false;
	int64_t i = 0;
	while (i < list.size()) {
		PackedFloat32Array packed = list[i];
		float *e = packed.ptrw();
		const double warp = 1.0 + (JET_WARP - 1.0) * std::exp(-e[9] / JET_WARP_SECONDS);
		const double dt = step * warp;
		e[9] += step;
		e[7] += dt;
		if (e[7] >= e[6]) {
			list.remove_at(i);
			continue;
		}
		const Vector3 pos(e[0], e[1], e[2]);
		const bool plume = packed.size() > 14;
		float &clear = e[packed.size() - 1];
		Vector3 vel = Vector3(e[3], e[4], e[5]) * std::exp(-(plume ? e[20] + 0.3 : 0.3) * dt);
		vel.y -= GRAVITY * (plume ? e[13] : 1.0) * dt;
		Vector3 to = pos + vel * dt;
		if (clear > 0.0f) {
			clear -= 1.0f;
		} else if (solid) {
			Vector3 normal;
			bool open = false;
			if (clear < 0.0f) {
				clear += 1.0f;
			} else {
				const double ahead = dt * LOOK_AHEAD;
				ray.fly(space, mask, pos, vel * ahead + Vector3(0, -GRAVITY * 0.5 * ahead * ahead, 0), normal);
				open = normal == Vector3();
				clear = open ? LOOK_AHEAD - 1.0f : 1.0f - LOOK_AHEAD;
			}
			if (!open) {
				to = ray.fly(space, mask, pos, vel * dt, normal);
			}
			if (normal != Vector3()) {
				vel = vel.bounce(normal) * 0.2;
			}
		}
		const double fade = 1.0 - e[7] / e[6];
		const Vector3 drift = vel * 0.35;
		const auto put = [&](const Vector3 &at, double radius, double smoke, double heat, double dust, double soot) {
			hot = hot || heat > 1.0;
			const Vector3 c = (at - corner) / cell;
			for (const double value : { (double)c.x, (double)c.y, (double)c.z, radius / cell, smoke, heat, -1.0, dust, (double)drift.x,
						 (double)drift.y, (double)drift.z, soot, (double)e[10], (double)e[11], (double)e[12], white }) {
				out.push_back((float)value);
			}
		};
		const int pieces = std::clamp((int)std::ceil(pos.distance_to(to) / std::max((double)e[8], 0.3)), 1, 4);
		for (int p = 0; p < pieces; p++) {
			const Vector3 at = pos.lerp(to, double(p + 1) / pieces);
			if (plume) {
				const double r = e[8] + e[19] * e[9];
				put(at, r, e[14] * fade, 0.0, DUST * e[17] * fade, mix(e[15], e[16], e[7] / e[6]));
				if (fire && e[9] < e[18]) {
					put(at, std::max(r * 0.85, 0.5), 0.0, 1.0 + e[21] * (1.0 - e[9] / e[18]), 0.0, 0.0);
				}
			} else {
				put(at, e[8], 0.15 * fade, 0.0, DUST * fade, 0.12 * fade);
				if (fire && e[9] < FIRE_JET_SECONDS) {
					put(at, std::max(e[8] * 0.9, 0.6), 0.0, 1.0 + (1.0 - e[9] / FIRE_JET_SECONDS), 0.0, 0.0);
				}
			}
		}
		e[0] = to.x;
		e[1] = to.y;
		e[2] = to.z;
		e[3] = vel.x;
		e[4] = vel.y;
		e[5] = vel.z;
		list[i] = packed;
		i++;
	}
	PackedFloat32Array data;
	data.resize((int64_t)out.size());
	std::copy(out.begin(), out.end(), data.ptrw());
	return data;
}

PackedFloat32Array BlastTools::move_points(const PackedFloat32Array &points, const Transform3D &xform) {
	PackedFloat32Array out = points;
	float *p = out.ptrw();
	for (int64_t i = 0; i + 2 < out.size(); i += 3) {
		const Vector3 at = xform.xform(Vector3(p[i], p[i + 1], p[i + 2]));
		p[i] = at.x;
		p[i + 1] = at.y;
		p[i + 2] = at.z;
	}
	return out;
}

void BlastTools::_bind_methods() {
	ClassDB::bind_static_method("BlastTools", D_METHOD("move_points", "points", "xform"), &BlastTools::move_points);
	ClassDB::bind_method(D_METHOD("was_hot"), &BlastTools::was_hot);
	ClassDB::bind_method(D_METHOD("seed", "value"), &BlastTools::seed);
	ClassDB::bind_method(D_METHOD("broken_bones", "from", "to", "radius", "mask", "local", "power", "reach", "nearest", "scale", "exponent"), &BlastTools::broken_bones);
	ClassDB::bind_method(D_METHOD("flatten_span", "image", "py", "px", "last", "tile_x", "tile_px", "corner", "center", "radius", "px_per_m"), &BlastTools::flatten_span);
	ClassDB::bind_method(D_METHOD("front_ring", "front", "base", "cell", "radius_m", "amount", "dust", "white"), &BlastTools::front_ring);
	ClassDB::bind_method(D_METHOD("emitters", "list", "step", "corner", "cell", "fire", "white", "solid", "space", "mask"), &BlastTools::emitters);
}
