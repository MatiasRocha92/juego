#include "chunk_raster.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/plane.hpp>
#include <godot_cpp/variant/vector2.hpp>

#include <algorithm>
#include <cmath>
#include <cstring>
#include <limits>
#include <map>
#include <vector>

using namespace godot;

// Los mismos que solid_field.gd.
static constexpr int CHUNK = 16;
static constexpr double CELL = 0.25;
static constexpr double CHUNK_M = CELL * CHUNK;
static constexpr double MARGIN = CELL * 0.75;
static constexpr double TERRAIN_TOL = 0.1;

static int at_index(int x, int y, int z) {
	return (y * CHUNK + z) * CHUNK + x;
}

static Vector3 cell_center(const Vector3 &origin, int x, int y, int z) {
	return origin + (Vector3(x, y, z) + Vector3(0.5, 0.5, 0.5)) * CELL;
}

static Vector3i chunk_key(const Vector3 &p) {
	return Vector3i((int)std::floor(p.x / CHUNK_M), (int)std::floor(p.y / CHUNK_M), (int)std::floor(p.z / CHUNK_M));
}

static bool cells_in(const Vector3 &origin, const AABB &bounds, Vector3i &low, Vector3i &high) {
	const Vector3 end = bounds.position + bounds.size;
	for (int k = 0; k < 3; k++) {
		if (end[k] < origin[k] || bounds.position[k] > origin[k] + CHUNK_M) {
			return false;
		}
		low[k] = std::clamp((int)std::floor((bounds.position[k] - origin[k]) / CELL), 0, CHUNK - 1);
		high[k] = std::clamp((int)std::floor((end[k] - origin[k]) / CELL), 0, CHUNK - 1);
	}
	return true;
}

static Vector3 closest_on_segment(const Vector3 &p, const Vector3 &a, const Vector3 &b) {
	const Vector3 n = b - a;
	const double l2 = n.length_squared();
	if (l2 < 1e-20) {
		return a;
	}
	const double d = n.dot(p - a) / l2;
	return d <= 0.0 ? a : (d >= 1.0 ? b : a + n * d);
}

static Vector3 closest_on_triangle(const Vector3 &p, const Vector3 &a, const Vector3 &b, const Vector3 &c) {
	const Vector3 ab = b - a, ac = c - a, ap = p - a;
	const double d1 = ab.dot(ap), d2 = ac.dot(ap);
	if (d1 <= 0.0 && d2 <= 0.0) {
		return a;
	}
	const Vector3 bp = p - b;
	const double d3 = ab.dot(bp), d4 = ac.dot(bp);
	if (d3 >= 0.0 && d4 <= d3) {
		return b;
	}
	const double vc = d1 * d4 - d3 * d2;
	if (vc <= 0.0 && d1 >= 0.0 && d3 <= 0.0) {
		return a + ab * (d1 / (d1 - d3));
	}
	const Vector3 cp = p - c;
	const double d5 = ab.dot(cp), d6 = ac.dot(cp);
	if (d6 >= 0.0 && d5 <= d6) {
		return c;
	}
	const double vb = d5 * d2 - d1 * d6;
	if (vb <= 0.0 && d2 >= 0.0 && d6 <= 0.0) {
		return a + ac * (d2 / (d2 - d6));
	}
	const double va = d3 * d6 - d5 * d4;
	if (va <= 0.0 && (d4 - d3) >= 0.0 && (d5 - d6) >= 0.0) {
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)));
	}
	const double denom = 1.0 / (va + vb + vc);
	return a + ab * (vb * denom) + ac * (vc * denom);
}

static bool near_triangle_2d(const Vector2 &p, const Vector2 &a, const Vector2 &b, const Vector2 &c, double margin) {
	const auto side = [&](const Vector2 &u, const Vector2 &v) { return (v - u).cross(p - u); };
	const double s1 = side(a, b), s2 = side(b, c), s3 = side(c, a);
	if ((s1 >= 0.0 && s2 >= 0.0 && s3 >= 0.0) || (s1 <= 0.0 && s2 <= 0.0 && s3 <= 0.0)) {
		return true;
	}
	const auto near = [&](const Vector2 &u, const Vector2 &v) {
		const Vector2 n = v - u;
		const double l2 = n.length_squared();
		const double d = l2 < 1e-20 ? 0.0 : std::clamp((double)n.dot(p - u) / l2, 0.0, 1.0);
		return (u + n * d).distance_to(p) <= margin;
	};
	return near(a, b) || near(b, c) || near(c, a);
}

void ChunkRaster::begin(const Vector3 &p_origin) {
	origin = p_origin;
	any = false;
	std::memset(data, 0, sizeof(data));
}

PackedByteArray ChunkRaster::result() const {
	PackedByteArray out;
	out.resize(sizeof(data));
	std::memcpy(out.ptrw(), data, sizeof(data));
	return out;
}

void ChunkRaster::box(const Transform3D &xform, const Vector3 &half) {
	const Transform3D inverse = xform.affine_inverse();
	const Vector3 scale = xform.basis.get_scale();
	const Vector3 grown = half + Vector3(MARGIN / std::max((double)scale.x, 0.001), MARGIN / std::max((double)scale.y, 0.001), MARGIN / std::max((double)scale.z, 0.001));
	Vector3i low, high;
	if (!cells_in(origin, xform.xform(AABB(-grown, grown * 2.0)), low, high)) {
		return;
	}
	for (int y = low.y; y <= high.y; y++) {
		for (int z = low.z; z <= high.z; z++) {
			for (int x = low.x; x <= high.x; x++) {
				const Vector3 p = inverse.xform(cell_center(origin, x, y, z));
				if (std::abs(p.x) <= grown.x && std::abs(p.y) <= grown.y && std::abs(p.z) <= grown.z) {
					data[at_index(x, y, z)] = 1;
					any = true;
				}
			}
		}
	}
}

void ChunkRaster::capsule(const Vector3 &a, const Vector3 &b, double radius) {
	const double r = radius + MARGIN;
	AABB bounds(a, Vector3());
	bounds.expand_to(b);
	Vector3i low, high;
	if (!cells_in(origin, bounds.grow(r), low, high)) {
		return;
	}
	for (int y = low.y; y <= high.y; y++) {
		for (int z = low.z; z <= high.z; z++) {
			for (int x = low.x; x <= high.x; x++) {
				const Vector3 p = cell_center(origin, x, y, z);
				if (closest_on_segment(p, a, b).distance_to(p) <= r) {
					data[at_index(x, y, z)] = 1;
					any = true;
				}
			}
		}
	}
}

void ChunkRaster::convex(const Array &planes, const PackedVector3Array &points, const Transform3D &xform) {
	if (points.is_empty()) {
		return;
	}
	AABB bounds(xform.xform(points[0]), Vector3());
	for (int64_t i = 1; i < points.size(); i++) {
		bounds.expand_to(xform.xform(points[i]));
	}
	bounds = bounds.grow(MARGIN);
	Vector3i low, high;
	if (!cells_in(origin, bounds, low, high)) {
		return;
	}
	std::vector<Plane> world;
	for (int64_t i = 0; i < planes.size(); i++) {
		world.push_back(xform.xform((Plane)planes[i]));
	}
	for (int y = low.y; y <= high.y; y++) {
		for (int z = low.z; z <= high.z; z++) {
			for (int x = low.x; x <= high.x; x++) {
				const Vector3 p = cell_center(origin, x, y, z);
				// Sin caras (demasiados puntos): su caja.
				bool inside = !world.empty() || bounds.has_point(p);
				for (const Plane &plane : world) {
					if (plane.distance_to(p) > MARGIN) {
						inside = false;
						break;
					}
				}
				if (inside) {
					data[at_index(x, y, z)] = 1;
					any = true;
				}
			}
		}
	}
}

void ChunkRaster::tops(const PackedInt32Array &list) {
	const int32_t *top = list.ptr();
	const int n = (int)std::min<int64_t>(list.size(), CHUNK * CHUNK);
	for (int i = 0; i < n; i++) {
		for (int y = 0; y <= std::min(top[i], CHUNK - 1); y++) {
			data[y * CHUNK * CHUNK + i] = 1;
			any = true;
		}
	}
}

void ChunkRaster::cells(const PackedInt32Array &list) {
	const int32_t *at = list.ptr();
	for (int64_t i = 0; i < list.size(); i++) {
		data[at[i] & (CHUNK * CHUNK * CHUNK - 1)] = 1;
	}
	any = any || !list.is_empty();
}

void ChunkRaster::grid(const Vector3i &key, const Dictionary &grid) {
	if (grid.is_empty()) {
		return;
	}
	const PackedFloat32Array heights = grid["heights"];
	const int64_t nx = grid["nx"], nz = grid["nz"];
	const int64_t base_x = (int64_t)key.x * CHUNK - (int64_t)grid["ix"];
	const int64_t base_z = (int64_t)key.z * CHUNK - (int64_t)grid["iz"];
	if (base_x + CHUNK <= 0 || base_z + CHUNK <= 0 || base_x >= nx || base_z >= nz) {
		return;
	}
	const double origin_y = key.y * CHUNK_M;
	const float *h = heights.ptr();
	for (int64_t z = std::max<int64_t>(0, -base_z); z < std::min<int64_t>(CHUNK, nz - base_z); z++) {
		for (int64_t x = std::max<int64_t>(0, -base_x); x < std::min<int64_t>(CHUNK, nx - base_x); x++) {
			const double top_y = h[(base_z + z) * nx + base_x + x];
			if (std::isnan(top_y)) {
				continue;
			}
			const int top = (int)std::min((double)CHUNK - 1, std::floor((top_y + MARGIN - origin_y) / CELL));
			for (int y = 0; y <= top; y++) {
				data[at_index((int)x, y, (int)z)] = 1;
				any = true;
			}
		}
	}
}

PackedInt32Array ChunkRaster::mesh_cells(const PackedVector3Array &faces, const PackedInt32Array &list, const Vector3 &p_origin) const {
	uint8_t scratch[CHUNK * CHUNK * CHUNK] = {};
	const Vector3 *v = faces.ptr();
	for (int64_t n = 0; n < list.size(); n++) {
		const int32_t i = list[n];
		const Vector3 a = v[i], b = v[i + 1], c = v[i + 2];
		Vector3 normal = (b - a).cross(c - a);
		if (normal.length_squared() < 1e-10) {
			continue;
		}
		normal = normal.normalized();
		AABB bounds(a, Vector3());
		bounds.expand_to(b);
		bounds.expand_to(c);
		Vector3i low, high;
		if (!cells_in(p_origin, bounds.grow(MARGIN), low, high)) {
			continue;
		}
		if (std::abs(normal.y) > 0.5) {
			const Vector2 a2(a.x, a.z), b2(b.x, b.z), c2(c.x, c.z);
			for (int z = low.z; z <= high.z; z++) {
				for (int x = low.x; x <= high.x; x++) {
					const Vector2 p2(p_origin.x + (x + 0.5) * CELL, p_origin.z + (z + 0.5) * CELL);
					const double plane = a.y - ((double)normal.x * (p2.x - a.x) + (double)normal.z * (p2.y - a.z)) / normal.y;
					const int y0 = std::max(low.y, (int)std::floor((plane - MARGIN - p_origin.y) / CELL));
					const int y1 = std::min(high.y, (int)std::floor((plane + MARGIN - p_origin.y) / CELL));
					bool pending = false;
					for (int y = y0; y <= y1; y++) {
						pending = pending || scratch[at_index(x, y, z)] == 0;
					}
					if (!pending || !near_triangle_2d(p2, a2, b2, c2, MARGIN)) {
						continue;
					}
					for (int y = y0; y <= y1; y++) {
						scratch[at_index(x, y, z)] = 1;
					}
				}
			}
			continue;
		}
		for (int y = low.y; y <= high.y; y++) {
			for (int z = low.z; z <= high.z; z++) {
				for (int x = low.x; x <= high.x; x++) {
					uint8_t &cell = scratch[at_index(x, y, z)];
					const Vector3 p = cell_center(p_origin, x, y, z);
					if (cell == 0 && closest_on_triangle(p, a, b, c).distance_to(p) <= MARGIN) {
						cell = 1;
					}
				}
			}
		}
	}
	PackedInt32Array out;
	for (int i = 0; i < CHUNK * CHUNK * CHUNK; i++) {
		if (scratch[i] != 0) {
			out.push_back(i);
		}
	}
	return out;
}

Dictionary ChunkRaster::make_bins(const PackedVector3Array &source, const Transform3D &xform) const {
	PackedVector3Array faces;
	faces.resize(source.size());
	const Vector3 *in = source.ptr();
	Vector3 *out = faces.ptrw();
	double top = -std::numeric_limits<double>::infinity();
	std::map<Vector3i, std::vector<int32_t>> bins;
	for (int64_t i = 0; i + 2 < source.size(); i += 3) {
		AABB bounds;
		for (int k = 0; k < 3; k++) {
			out[i + k] = xform.xform(in[i + k]);
			top = std::max(top, (double)out[i + k].y);
			if (k == 0) {
				bounds = AABB(out[i], Vector3());
			} else {
				bounds.expand_to(out[i + k]);
			}
		}
		bounds = bounds.grow(MARGIN);
		const Vector3i low = chunk_key(bounds.position);
		const Vector3i high = chunk_key(bounds.position + bounds.size);
		for (int y = low.y; y <= high.y; y++) {
			for (int z = low.z; z <= high.z; z++) {
				for (int x = low.x; x <= high.x; x++) {
					bins[Vector3i(x, y, z)].push_back((int32_t)i);
				}
			}
		}
	}
	Dictionary lists;
	for (const auto &bin : bins) {
		PackedInt32Array list;
		list.resize((int64_t)bin.second.size());
		std::copy(bin.second.begin(), bin.second.end(), list.ptrw());
		lists[bin.first] = list;
	}
	Dictionary made;
	made["xform"] = xform;
	made["faces"] = faces;
	made["bins"] = lists;
	made["top"] = top;
	made["marked"] = Dictionary();
	return made;
}

// SolidField._terrain_columns: [suelo por columna (NAN fuera de la forma), margen (-1 junto al borde)].
Array ChunkRaster::columns(const Vector3 &p_origin, const Vector3 &t, int64_t width, int64_t depth, const PackedFloat32Array &heights) const {
	Array out;
	ERR_FAIL_COND_V(width < 2 || depth < 2 || heights.size() < width * depth, out);
	int64_t index[2][CHUNK];
	double share[2][CHUNK];
	bool edge[2][CHUNK];
	const int64_t sides[2] = { width, depth };
	for (int k = 0; k < CHUNK; k++) {
		const Vector3 local = p_origin + Vector3((k + 0.5) * CELL, 0.0, (k + 0.5) * CELL) - t;
		for (int s = 0; s < 2; s++) {
			const double last = (double)(sides[s] - 1);
			const double g = (s == 0 ? local.x : local.z) + last * 0.5;
			index[s][k] = -1;
			share[s][k] = 0.0;
			edge[s][k] = false;
			if (g >= 0.0 && g <= last) {
				index[s][k] = std::min((int64_t)std::floor(g), sides[s] - 2);
				share[s][k] = g - index[s][k];
				edge[s][k] = g > TERRAIN_TOL && g < last - TERRAIN_TOL;
			}
		}
	}
	PackedFloat32Array grounds, tols;
	grounds.resize(CHUNK * CHUNK);
	tols.resize(CHUNK * CHUNK);
	float *ground = grounds.ptrw();
	float *tol = tols.ptrw();
	const float *h = heights.ptr();
	for (int z = 0; z < CHUNK; z++) {
		for (int x = 0; x < CHUNK; x++) {
			const int n = z * CHUNK + x;
			ground[n] = std::numeric_limits<float>::quiet_NaN();
			tol[n] = -1.0f;
			if (index[0][x] < 0 || index[1][z] < 0) {
				continue;
			}
			const float *at = h + index[1][z] * width + index[0][x];
			const double h00 = at[0], h10 = at[1], h01 = at[width], h11 = at[width + 1];
			const double fx = share[0][x], fz = share[1][z];
			const double y = fx >= fz ? h00 + (h10 - h00) * fx + (h11 - h10) * fz : h00 + (h11 - h01) * fx + (h01 - h00) * fz;
			ground[n] = (float)y + t.y;
			if (edge[0][x] && edge[1][z]) {
				tol[n] = (float)(TERRAIN_TOL + (std::max({ h00, h10, h01, h11 }) - std::min({ h00, h10, h01, h11 })) / 128.0);
			}
		}
	}
	out.push_back(grounds);
	out.push_back(tols);
	return out;
}

void ChunkRaster::_bind_methods() {
	ClassDB::bind_method(D_METHOD("begin", "origin"), &ChunkRaster::begin);
	ClassDB::bind_method(D_METHOD("result"), &ChunkRaster::result);
	ClassDB::bind_method(D_METHOD("is_marked"), &ChunkRaster::is_marked);
	ClassDB::bind_method(D_METHOD("box", "xform", "half"), &ChunkRaster::box);
	ClassDB::bind_method(D_METHOD("capsule", "a", "b", "radius"), &ChunkRaster::capsule);
	ClassDB::bind_method(D_METHOD("convex", "planes", "points", "xform"), &ChunkRaster::convex);
	ClassDB::bind_method(D_METHOD("tops", "list"), &ChunkRaster::tops);
	ClassDB::bind_method(D_METHOD("cells", "list"), &ChunkRaster::cells);
	ClassDB::bind_method(D_METHOD("grid", "key", "grid"), &ChunkRaster::grid);
	ClassDB::bind_method(D_METHOD("mesh_cells", "faces", "list", "origin"), &ChunkRaster::mesh_cells);
	ClassDB::bind_method(D_METHOD("make_bins", "source", "xform"), &ChunkRaster::make_bins);
	ClassDB::bind_method(D_METHOD("columns", "origin", "t", "width", "depth", "heights"), &ChunkRaster::columns);
}
