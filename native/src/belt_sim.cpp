#include "belt_sim.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <cmath>
#include <vector>

using namespace godot;

// Los mismos que track_path.gd.
static constexpr double ARC_STEP = 0.04;
static constexpr int SAG_SEGMENTS = 8;
static constexpr double MAX_SAG_RATIO = 0.15;
static constexpr double CONCAVE_LIMIT = 0.6;
static constexpr double TAU_D = 6.283185307179586;

struct P2 {
	double x = 0.0, y = 0.0;
	P2 operator+(const P2 &o) const { return { x + o.x, y + o.y }; }
	P2 operator-(const P2 &o) const { return { x - o.x, y - o.y }; }
	P2 operator*(double k) const { return { x * k, y * k }; }
	double size() const { return std::sqrt(x * x + y * y); }
};

static P2 tangent_normal(const P2 &a, double ra, const P2 &b, double rb) {
	const P2 offset = b - a;
	const double distance = offset.size();
	if (distance < 0.0001) {
		return { 0.0, -1.0 };
	}
	const double angle = -std::acos(std::clamp((ra - rb) / distance, -1.0, 1.0));
	const P2 d = offset * (1.0 / distance);
	return { d.x * std::cos(angle) - d.y * std::sin(angle), d.x * std::sin(angle) + d.y * std::cos(angle) };
}

void BeltSim::update(const PackedVector2Array &centers, const PackedFloat32Array &radii, const PackedByteArray &hanging,
		double track_length, double sag_ratio, double phase, int64_t count, double track_x) {
	const int n = (int)centers.size();
	ERR_FAIL_COND(n < 2 || radii.size() < n || count < 1);
	std::vector<P2> c(n), out(n), in(n), way(n), points;
	std::vector<double> r(n), spans(n), sum;
	for (int i = 0; i < n; i++) {
		c[i] = { centers[i].x, centers[i].y };
		r[i] = radii[i];
	}
	for (int i = 0; i < n; i++) {
		const int j = (i + 1) % n;
		const P2 normal = tangent_normal(c[i], r[i], c[j], r[j]);
		out[i] = c[i] + normal * r[i];
		in[j] = c[j] + normal * r[j];
		way[i] = { -normal.y, normal.x };
	}
	// Arcos (o cruce, si la rueda queda adentro).
	std::vector<std::vector<P2>> arcs(n);
	tight = 0.0;
	for (int i = 0; i < n; i++) {
		const P2 before = way[(i - 1 + n) % n];
		const double a_in = std::atan2(in[i].y - c[i].y, in[i].x - c[i].x);
		const double a_out = std::atan2(out[i].y - c[i].y, out[i].x - c[i].x);
		double delta = std::fmod(a_out - a_in, TAU_D);
		delta = delta < 0.0 ? delta + TAU_D : delta;
		if (delta < TAU_D - CONCAVE_LIMIT) {
			const int steps = std::max(1, (int)std::ceil(delta * r[i] / ARC_STEP));
			for (int k = 0; k <= steps; k++) {
				const double angle = a_in + delta * k / steps;
				arcs[i].push_back(c[i] + P2{ std::cos(angle), std::sin(angle) } * r[i]);
			}
			tight += delta * r[i];
		} else {
			P2 kink = (in[i] + out[i]) * 0.5;
			const double denom = way[i].y * before.x - way[i].x * before.y;
			if (std::abs(denom) > 1e-5) {
				const P2 v = in[i] - out[i];
				kink = in[i] + before * ((way[i].x * v.y - way[i].y * v.x) / denom);
			}
			arcs[i].push_back(kink);
			in[i] = kink;
			out[i] = kink;
		}
	}
	double hanging_total = 0.0;
	for (int i = 0; i < n; i++) {
		spans[i] = (out[i] - in[(i + 1) % n]).size();
		tight += spans[i];
		hanging_total += i < hanging.size() && hanging[i] != 0 ? spans[i] : 0.0;
	}
	const double slack = track_length <= 0.0 ? (8.0 * sag_ratio * sag_ratio / 3.0) * hanging_total : track_length - tight;
	stretch = std::max(0.0, -slack);
	const double k_sag = slack > 0.0 && hanging_total > 0.001 ? std::min(std::sqrt(3.0 * slack / (8.0 * hanging_total)), MAX_SAG_RATIO) : 0.0;
	max_sag = 0.0;
	for (int i = 0; i < n; i++) {
		points.insert(points.end(), arcs[i].begin(), arcs[i].end());
		if (i < hanging.size() && hanging[i] != 0 && k_sag > 0.0) {
			const double sag = k_sag * spans[i];
			max_sag = std::max(max_sag, sag);
			for (int k = 1; k < SAG_SEGMENTS; k++) {
				const double t = (double)k / SAG_SEGMENTS;
				points.push_back(out[i] + (in[(i + 1) % n] - out[i]) * t + P2{ 0.0, -4.0 * sag * t * (1.0 - t) });
			}
		}
	}
	points.push_back(points[0]);
	sum.resize(points.size());
	sum[0] = 0.0;
	for (size_t i = 1; i < points.size(); i++) {
		sum[i] = sum[i - 1] + (points[i] - points[i - 1]).size();
	}
	length = sum.back();
	if (length <= 0.0) {
		return;
	}
	if (positions.size() != count) {
		positions.resize(count);
		tangents.resize(count);
		buffer.resize(count * 12);
	}
	Vector3 *at = positions.ptrw();
	Vector3 *along = tangents.ptrw();
	float *b = buffer.ptrw();
	const double spacing = length / count;
	double start = std::fmod(phase, length);
	start = start < 0.0 ? start + length : start;
	size_t segment = std::upper_bound(sum.begin(), sum.end() - 1, start) - sum.begin();
	segment = std::min(segment == 0 ? 0 : segment - 1, points.size() - 2);
	for (int64_t k = 0; k < count; k++, b += 12) {
		double s = start + spacing * k;
		if (s >= length) {
			s -= length;
			if (s < sum[segment]) {
				segment = 0;
			}
		}
		while (segment < points.size() - 2 && sum[segment + 1] < s) {
			segment++;
		}
		const double size = sum[segment + 1] - sum[segment];
		const P2 d = points[segment + 1] - points[segment];
		const P2 t = size > 0.0 ? d * (1.0 / size) : P2{ 1.0, 0.0 };
		const P2 p = points[segment] + (size > 0.0 ? d * ((s - sum[segment]) / size) : P2());
		at[k] = Vector3(track_x, p.y, p.x);
		along[k] = Vector3(0.0, t.y, t.x);
		// Base: X lateral, Z a lo largo de la cinta, Y hacia adentro (hacia las ruedas).
		b[0] = 1.0f, b[1] = 0.0f, b[2] = 0.0f, b[3] = at[k].x;
		b[4] = 0.0f, b[5] = t.x, b[6] = t.y, b[7] = at[k].y;
		b[8] = 0.0f, b[9] = -t.y, b[10] = t.x, b[11] = at[k].z;
	}
}

PackedFloat32Array BeltSim::get_measures() const {
	PackedFloat32Array out;
	for (const double value : { length, tight, max_sag, stretch }) {
		out.push_back(value);
	}
	return out;
}

void BeltSim::_bind_methods() {
	ClassDB::bind_method(D_METHOD("update", "centers", "radii", "hanging", "track_length", "sag_ratio", "phase", "count", "track_x"), &BeltSim::update);
	ClassDB::bind_method(D_METHOD("get_buffer"), &BeltSim::get_buffer);
	ClassDB::bind_method(D_METHOD("get_positions"), &BeltSim::get_positions);
	ClassDB::bind_method(D_METHOD("get_tangents"), &BeltSim::get_tangents);
	ClassDB::bind_method(D_METHOD("get_measures"), &BeltSim::get_measures);
}
