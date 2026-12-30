#include "ground_sampler.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <cmath>

using namespace godot;

// Los mismos que MapData, SolidField, TrenchService y Trench.
static constexpr double CELL_M = 1.0;
static constexpr double GRID_STEP = 0.25;
static constexpr double GRID_CELL = 8.0;
static constexpr double EXACT_MARGIN_M = 1.5;
static constexpr double EXACT_ABOVE_M = 0.7;
static constexpr double EXACT_DOWN_M = 6.0; // más que Trench.DEPTH

static int64_t cell_key(int64_t x, int64_t z) {
	return (x << 32) ^ (z & 0xffffffff);
}

void GroundSampler::set_grids(const Array &p_grids) {
	grids.clear();
	cells.clear();
	for (int64_t i = 0; i < p_grids.size(); i++) {
		const Dictionary d = p_grids[i];
		if (d.is_empty()) {
			continue;
		}
		Grid g{ d["ix"], d["iz"], d["nx"], d["nz"], d["heights"] };
		const double x0 = g.ix * GRID_STEP - EXACT_MARGIN_M;
		const double z0 = g.iz * GRID_STEP - EXACT_MARGIN_M;
		const double x1 = (g.ix + g.nx) * GRID_STEP + EXACT_MARGIN_M;
		const double z1 = (g.iz + g.nz) * GRID_STEP + EXACT_MARGIN_M;
		for (int64_t cz = (int64_t)std::floor(z0 / GRID_CELL); cz <= (int64_t)std::floor(z1 / GRID_CELL); cz++) {
			for (int64_t cx = (int64_t)std::floor(x0 / GRID_CELL); cx <= (int64_t)std::floor(x1 / GRID_CELL); cx++) {
				cells[cell_key(cx, cz)].push_back((int)grids.size());
			}
		}
		grids.push_back(g);
	}
}

void GroundSampler::begin(const PackedFloat32Array &p_heights, int64_t p_size_m, PhysicsDirectSpaceState3D *p_space) {
	end();
	ERR_FAIL_COND(p_size_m < 1 || p_heights.size() < (p_size_m + 1) * (p_size_m + 1));
	heights = p_heights;
	data = heights.ptr();
	size_m = p_size_m;
	space = p_space;
}

void GroundSampler::end() {
	data = nullptr;
	heights = PackedFloat32Array();
	space = nullptr;
}

double GroundSampler::terrain(const Vector3 &p) const {
	const double half = size_m * CELL_M * 0.5;
	const double gx = (p.x + half) / CELL_M;
	const double gz = (p.z + half) / CELL_M;
	const int64_t ix = std::clamp<int64_t>((int64_t)std::floor(gx), 0, size_m - 1);
	const int64_t iz = std::clamp<int64_t>((int64_t)std::floor(gz), 0, size_m - 1);
	const double fx = std::clamp(gx - ix, 0.0, 1.0);
	const double fz = std::clamp(gz - iz, 0.0, 1.0);
	const int64_t row = size_m + 1;
	const float *h = data + iz * row + ix;
	const double h00 = h[0], h10 = h[1], h01 = h[row], h11 = h[row + 1];
	if (fx + fz <= 1.0) {
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz;
	}
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz);
}

const std::vector<int> *GroundSampler::near_grids(double x, double z) const {
	if (cells.empty()) {
		return nullptr;
	}
	const auto found = cells.find(cell_key((int64_t)std::floor(x / GRID_CELL), (int64_t)std::floor(z / GRID_CELL)));
	return found == cells.end() ? nullptr : &found->second;
}

double GroundSampler::ground(const Vector3 &p) const {
	double out = terrain(p);
	const std::vector<int> *near = near_grids(p.x, p.z);
	if (near == nullptr) {
		return out;
	}
	for (const int n : *near) {
		const Grid &g = grids[n];
		const int64_t ix = (int64_t)std::floor(p.x / GRID_STEP) - g.ix;
		const int64_t iz = (int64_t)std::floor(p.z / GRID_STEP) - g.iz;
		if (ix < 0 || iz < 0 || ix >= g.nx || iz >= g.nz) {
			continue;
		}
		const float h = g.heights.ptr()[iz * g.nx + ix];
		if (!std::isnan(h)) {
			out = std::min(out, (double)h);
		}
	}
	return out;
}

double GroundSampler::exact(const Vector3 &p) {
	const double open = terrain(p);
	const std::vector<int> *near = near_grids(p.x, p.z);
	if (near == nullptr || space == nullptr) {
		return near == nullptr ? open : ground(p);
	}
	bool close = false;
	for (const int n : *near) {
		const Grid &g = grids[n];
		close = close || (p.x >= g.ix * GRID_STEP - EXACT_MARGIN_M && p.x < (g.ix + g.nx) * GRID_STEP + EXACT_MARGIN_M &&
				p.z >= g.iz * GRID_STEP - EXACT_MARGIN_M && p.z < (g.iz + g.nz) * GRID_STEP + EXACT_MARGIN_M);
	}
	if (!close) {
		return open;
	}
	Vector3 normal;
	const Vector3 hit = ray.fly(space, 1, Vector3(p.x, open + EXACT_ABOVE_M, p.z), Vector3(0, -EXACT_DOWN_M - EXACT_ABOVE_M, 0), normal);
	return normal == Vector3() ? ground(p) : hit.y - normal.y * SolidRay::SURFACE_GAP_M;
}

Array GroundSampler::relax(const PackedFloat32Array &heights, int64_t side, const Rect2i &box, const Callable &blocked) {
	static constexpr double TALUS = 0.75, TALUS_DIAGONAL = TALUS * 1.4142, SHARE = 0.45; // terrain_slump.gd
	static constexpr int MAX_ROUNDS = 40;
	static const int near[8][2] = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, -1 }, { 1, -1 }, { -1, 1 } };
	const int w = box.size.x, d = box.size.y;
	PackedFloat32Array part;
	Array out;
	ERR_FAIL_COND_V(w < 1 || d < 1 || heights.size() < side * side, out);
	part.resize(w * d);
	float *h = part.ptrw();
	const float *all = heights.ptr();
	for (int z = 0; z < d; z++) {
		std::copy_n(all + (box.position.y + z) * side + box.position.x, w, h + z * w);
	}
	std::vector<uint8_t> awake(w * d, 1);
	std::vector<int8_t> asked(w * d, -1);
	const auto is_blocked = [&](int spot) {
		if (asked[spot] < 0) {
			asked[spot] = blocked.is_valid() && (bool)blocked.call((box.position.y + spot / w) * side + box.position.x + spot % w) ? 1 : 0;
		}
		return asked[spot] == 1;
	};
	int low_x = w, low_z = d, high_x = -1, high_z = -1;
	for (int round = 0; round < MAX_ROUNDS; round++) {
		bool moved = false;
		for (int z = 0; z < d; z++) {
			for (int x = 0; x < w; x++) {
				const int spot = z * w + x;
				if (awake[spot] == 0) {
					continue;
				}
				awake[spot] = 0;
				for (const auto &offset : near) {
					const int nx = x + offset[0], nz = z + offset[1];
					if (nx < 0 || nz < 0 || nx >= w || nz >= d) {
						continue;
					}
					const int other = nz * w + nx;
					const double excess = (double)h[spot] - h[other] - (offset[0] == 0 || offset[1] == 0 ? TALUS : TALUS_DIAGONAL);
					if (excess <= 0.002) {
						continue;
					}
					if (is_blocked(spot)) {
						break;
					}
					if (is_blocked(other)) {
						continue;
					}
					const double amount = excess * SHARE * 0.5;
					h[spot] = (float)(h[spot] - amount);
					h[other] = (float)(h[other] + amount);
					moved = true;
					const int ax = std::min(x, nx), bx = std::max(x, nx), az = std::min(z, nz), bz = std::max(z, nz);
					for (int k = std::max(0, az - 1); k < std::min(d, bz + 2); k++) {
						for (int i = std::max(0, ax - 1); i < std::min(w, bx + 2); i++) {
							awake[k * w + i] = 1;
						}
					}
					low_x = std::min(low_x, ax), high_x = std::max(high_x, bx), low_z = std::min(low_z, az), high_z = std::max(high_z, bz);
				}
			}
		}
		if (!moved) {
			break;
		}
	}
	out.push_back(part);
	out.push_back(high_x < 0 ? Rect2i() : Rect2i(box.position.x + low_x, box.position.y + low_z, high_x - low_x + 1, high_z - low_z + 1));
	return out;
}

void GroundSampler::_bind_methods() {
	ClassDB::bind_static_method("GroundSampler", D_METHOD("relax", "heights", "side", "box", "blocked"), &GroundSampler::relax);
	ClassDB::bind_method(D_METHOD("set_grids", "grids"), &GroundSampler::set_grids);
	ClassDB::bind_method(D_METHOD("begin", "heights", "size_m", "space"), &GroundSampler::begin);
	ClassDB::bind_method(D_METHOD("end"), &GroundSampler::end);
	ClassDB::bind_method(D_METHOD("terrain", "point"), &GroundSampler::terrain);
	ClassDB::bind_method(D_METHOD("ground", "point"), &GroundSampler::ground);
	ClassDB::bind_method(D_METHOD("exact", "point"), &GroundSampler::exact);
}
