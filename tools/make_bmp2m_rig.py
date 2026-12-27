"""JUG-295: arma assets/vehicles/red/bmp_2m/rig.json con measures.json (tools/prepare_bmp2m.py) y los datos de juego del BMP-2M.

Uso: python tools/make_bmp2m_rig.py   Ejes de Godot: +X derecha, +Y arriba, -Z frente; origen en el suelo.
"""
import json
import os

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "vehicles", "red", "bmp_2m")
m = json.load(open(os.path.join(HERE, "measures.json"), encoding="utf-8"))
pivot, gun, launcher, grenades, track = m["turret_pivot"], m["gun_pivot"], m["launcher_pivot"], m["grenade_pivot"], m["track"]
R = "res://assets/vehicles/red/bmp_2m/"


def sub(a, b):
    return [round(a[i] - b[i], 4) for i in range(3)]


def region(name, lo, hi, face, mm, frame="hull", **extra):
    return dict({"name": name, "frame": frame, "box_min": lo, "box_max": hi, "face": face, "layers": [{"material": "rha", "mm": mm}]}, **extra)


def mirror(e, name):
    lo, hi = e["box_min"], e["box_max"]
    r = dict(e, name=name, box_min=[-hi[0], lo[1], lo[2]], box_max=[-lo[0], hi[1], hi[2]], face=[-e["face"][0]] + e["face"][1:])
    if "door" in r:
        r["door"] = "right"
    if "plate" in r:
        r["plate"] = r["plate"].replace("left", "right")
    return [e, r]


regions = [
    region("hull_front_upper", [-1.5, 1.05, -3.45], [1.5, 1.75, -1.1], [0, 0.96, -0.28], 10),
    region("hull_front_lower", [-1.5, 0.25, -3.45], [1.5, 1.15, -2.3], [0, -0.72, -0.69], 19),
    region("hull_roof", [-1.4, 1.5, -1.3], [1.4, 1.8, 3.2], [0, 1, 0], 8),
    region("hull_rear", [-1.4, 0.3, 2.85], [1.4, 1.75, 3.3], [0, -0.15, 0.99], 16),
    region("hull_floor", [-1.2, 0.25, -2.6], [1.2, 0.5, 3.2], [0, -1, 0], 7),
    region("turret_front", [-1.05, 1.6, -0.45], [1.05, 2.15, 0.35], [0, 0.6, -0.8], 33, "turret"),
    region("turret_rear", [-1.05, 1.6, 1.2], [1.05, 2.3, 2.0], [0, 0.4, 0.92], 16, "turret"),
    region("turret_roof", [-1.05, 2.0, -0.2], [1.05, 2.4, 1.9], [0, 1, 0], 8, "turret"),
]
regions += mirror(region("hull_door_left", [-0.96, 0.58, 2.8], [-0.02, 1.52, 3.3], [0, 0, 1], 13, door="left"), "hull_door_right")
regions += mirror(region("hull_side_upper_left", [-1.55, 1.0, -2.9], [-1.0, 1.7, 3.3], [-0.97, 0.25, 0], 16), "hull_side_upper_right")
regions += mirror(region("hull_side_lower_left", [-1.55, 0.3, -2.9], [-1.0, 1.1, 3.3], [-1, 0, 0], 18), "hull_side_lower_right")
regions += mirror(region("turret_side_left", [-1.1, 1.6, -0.3], [-0.4, 2.2, 1.95], [-0.8, 0.6, 0], 19, "turret"), "turret_side_right")

# Cara de afuera de cada chapa, medida en la malla (tools/measure_armor_outer.gd; se corre después y se vuelve a armar el rig).
OUTER = os.path.join(HERE, "armor_outer.json")
if os.path.exists(OUTER):
    measured = json.load(open(OUTER, encoding="utf-8"))
    for r in regions:
        if r["name"] in measured:
            r["outer"] = round(measured[r["name"]] / m["grow"], 4)

wheels = []
KINDS = {"Sprocket": "sprocket", "Idler": "idler", "RoadWheel": "road_wheel", "ReturnRoller": "return_roller"}
for name, w in m["wheels"].items():
    kind = KINDS[name.split("_")[0]]
    radius = {"road_wheel": 0.293, "sprocket": 0.288}.get(kind, w["radius"])       # el piñón, sin los dientes
    wheels.append({"node": "Hull/" + name, "type": kind, "side": "left" if name.split("_")[1][0] == "L" else "right",
                   "center": w["center"], "radius": radius, "width": w["width"]})

tubes = []
for side, azimuths in (("left", [26, 16, 6]), ("right", [-6, -16, -26])):
    for t, a in zip(sorted((t for t in m["smoke_tubes"] if t["side"] == side), key=lambda t: t["origin"][0]), azimuths):
        # 902V «Tucha»: tres tubos por lado; en el juego la salva sale abierta en abanico.
        tubes.append({"origin": t["origin"], "azimuth_deg": a, "elevation_deg": 42, "side": side})

doors = []
for side, letter, s in (("left", "L", -1), ("right", "R", 1)):
    d = m["doors"]["Door_" + letter]
    # Bisagras del lado de afuera: la hoja gira hacia atrás y afuera.
    doors.append({"side": side, "region": "hull_door_" + side, "out": [0, 0, 1], "exit_point": [round(s * 0.55, 3), 0.0, 4.35],
                  "sill": [round(s * 0.48, 3), 0.62, 3.25], "leaves": [
                      {"node": "Hull/Door_" + letter, "axis_local": d["axis"], "open_angle_deg": 108 * s, "start": 0.0, "end": 1.0}]})

seats = []
for z in (2.72, 2.2, 1.68):                      # tres por lado, espalda con espalda, mirando a los costados
    seats.append({"position": [-0.5, 0.86, z], "forward": [-1.0, 0.0, 0.0]})
    seats.append({"position": [0.5, 0.86, z], "forward": [1.0, 0.0, 0.0]})
seats.append({"position": [-0.73, 0.86, -0.45], "forward": [0.0, 0.0, -1.0]})   # el séptimo, detrás del conductor


def part(id, kind, lo, hi, health, absorb, frame="hull", **extra):
    return dict({"id": id, "kind": kind, "frame": frame, "shape": "box", "box_min": lo, "box_max": hi, "health": health, "absorb_mm": absorb}, **extra)


# Faldones (cuatro chapas finas por lado): se caen con un impacto.
skirts = []
for side, s in (("left", -1), ("right", 1)):
    for i, (z0, z1) in enumerate(((-3.2, -1.76), (-1.76, 0.12), (0.12, 1.98), (1.98, 3.27))):
        x0, x1 = sorted((s * 1.335, s * 1.62))
        skirts.append({"id": "plate_%s_%d" % (side, i + 1), "kind": "plate", "node": "Hull", "box_min": [x0, 0.7, z0], "box_max": [x1, 1.29, z1],
                       "health": 45, "blast_break_scaled": 0.9, "armor_mm": 4.0, "material": "rha"})

rig = {
    "asset": R + "bmp_2m.glb",
    "task": "JUG-295 / D564",
    "units": "metros; ejes de Godot: +X derecha, +Y arriba, -Z frente; origen en el suelo en el centro del vehículo",
    "dimensions": {"hull_bounds_min": m["hull_min"], "hull_bounds_max": [m["hull_max"][0], 1.66, m["hull_max"][2]]},
    "nodes": {"hull": "Hull", "interior": "Hull/Interior"},
    "turret": {"node": "Hull/Turret", "pivot": pivot},
    "gun": {"node": "Hull/Turret/Gun", "pivot": gun, "length_pivot_to_muzzle": round(gun[2] - m["muzzle"][2], 4),
            "barrel": {"node": "Hull/Turret/Gun/GunBarrel"},
            "case_ejection_point": [0.25, 0.12, -0.45], "case_ejection_dir": [0.85, 0.4, -0.35], "case_ejection_space": "local",
            "case_scene": "res://assets/vehicles/red/btr_82a/case_30mm.glb",
            "coax_muzzle_local": [-0.2, 0.0, -0.42],
            "depression_vs_hull": [{"turret_yaw_deg": y, "min_elevation_deg_without_hull_contact": e} for y, e in
                                   ((0, -5), (140, -5), (160, -2.5), (180, -2.5), (200, -2.5), (220, -5))]},
    "tow_launcher": {"node": "Hull/Turret/MissileLauncher", "pivot": launcher, "raised_rotation_z_deg": 0, "tubes": m["missile_tubes"],
                     "caps": ["TubeCap_1", "TubeCap_2", "TubeCap_3", "TubeCap_4"],
                     "note": "Dos lanzadores dobles, uno a cada costado de la torreta: no se guardan, solo suben y bajan."},
    "grenade_launcher": {"node": "Hull/Turret/GrenadeLauncher", "pivot": grenades, "muzzle_local": sub(m["grenade_muzzle"], grenades)},
    "wheels": wheels,
    "track": {"width": track["width"], "pitch": track["pitch"], "link_thickness": track["thickness"], "clearance_wheel_to_inner_face": 0.0,
              "center_x": {"left": -1.262, "right": 1.257}, "link_scene": R + "track_link.glb"},
    "center_of_mass": [0.0, 0.92, 0.05],
    "side_doors": {"note": "Dos puertas traseras con bisagras afuera; adentro llevan un tanque de combustible cada una.", "doors": doors},
    "troop_compartment": {"capacity": 7, "seats": seats, "exit_point": [0.0, 0.0, 4.35], "floor_y": 0.5},
    "exhaust": {"point": [1.25, 1.66, -0.66], "direction": [0.5, 0.85, 0.15]},
    "smoke_launchers": {"node": "Hull/Turret", "tubes": tubes},
    "armor": {"task": "JUG-295", "margin": 0.12, "note": "Acero laminado. Espesores aproximados de fuentes abiertas; la torreta frontal aguanta 23 mm de frente.", "regions": regions},
    "components": {"note": "Motor y transmisión adelante a la derecha, tanque central entre los asientos, uno en cada puerta, munición bajo la torreta.", "parts": [
        part("engine", "engine", [-0.05, 0.5, -2.3], [1.0, 1.35, -0.75], 110, 30, fire_chance=0.16),
        part("transmission", "transmission", [-0.85, 0.45, -2.95], [0.95, 0.95, -2.35], 90, 25),
        part("fuel_lower", "fuel", [-0.27, 0.5, 1.6], [0.27, 1.45, 2.95], 60, 6, fire_chance=0.14, label="tanque central"),
        part("fuel_upper", "fuel", [-0.9, 0.68, 3.08], [0.9, 1.42, 3.28], 45, 4, fire_chance=0.1, label="tanques de las puertas"),
        part("ammo_ready", "ammo", [-0.45, 0.75, 0.35], [0.45, 1.2, 1.15], 40, 8, "turret", ignite_chance=0.45, label="cintas de la torreta"),
        part("ammo_stowed", "ammo", [0.55, 0.55, 0.2], [0.95, 1.0, 1.1], 40, 8, ignite_chance=0.35, label="munición estibada"),
        {"id": "turret_ring", "kind": "turret_ring", "frame": "hull", "shape": "ring", "center": [pivot[0], 1.6, pivot[2]], "inner_radius": 0.78, "outer_radius": 0.96, "height": 0.16, "health": 65, "absorb_mm": 20}]},
    "crew_seats": {"note": "Conductor adelante a la izquierda; en la torreta, artillero a la izquierda y comandante a la derecha.", "seats": [
        {"role": "driver", "frame": "hull", "position": [-0.73, 0.82, -1.27], "forward": [0, 0, -1], "hatch": [-0.73, 1.66, -1.27], "exit": [-2.4, 0.0, -1.3]},
        {"role": "gunner", "frame": "turret", "position": [-0.42, 1.12, 0.95], "forward": [0, 0, -1], "hatch": [-0.5, 2.1, 1.0], "exit": [-2.4, 0.0, 1.0]},
        {"role": "commander", "frame": "turret", "position": [0.42, 1.12, 1.0], "forward": [0, 0, -1], "hatch": [0.46, 2.12, 1.12], "exit": [2.4, 0.0, 1.0]}],
        "occupant_capsule": {"height": 0.85, "radius": 0.22, "head_from": 0.62, "legs_below": 0.18}},
    "turret_hatches": {"commander": [0.47, 0.5, 0.35], "gunner": [-0.49, 0.48, 0.23]},
    "driver_hatch": {"position": [-0.73, 1.66, -1.27]},
    "external_parts": {"road_wheel_health": 50, "road_wheel_note": "Rueda de rodaje de disco; rota, la oruga de ese lado pierde integridad más rápido.", "parts": skirts + [
        {"id": "antenna_rear", "kind": "antenna", "node": "Hull/Turret", "box_min": [0.08, 1.95, 1.7], "box_max": [0.32, 4.1, 2.75], "health": 15, "blast_break_scaled": 1.6},
        {"id": "headlight_left", "kind": "light", "node": "Hull", "box_min": [-1.36, 1.26, -3.02], "box_max": [-1.14, 1.47, -2.82], "health": 10, "blast_break_scaled": 1.4},
        {"id": "headlight_right", "kind": "light", "node": "Hull", "box_min": [1.14, 1.26, -3.05], "box_max": [1.36, 1.47, -2.84], "health": 10, "blast_break_scaled": 1.4},
        {"id": "smoke_launcher_left", "kind": "smoke_launcher", "node": "Hull/Turret", "box_min": [-0.83, 1.73, -0.24], "box_max": [-0.55, 2.05, 0.17], "health": 25, "blast_break_scaled": 0.9, "side": -1},
        {"id": "smoke_launcher_right", "kind": "smoke_launcher", "node": "Hull/Turret", "box_min": [0.5, 1.73, -0.32], "box_max": [0.78, 2.05, 0.09], "health": 25, "blast_break_scaled": 0.9, "side": 1}]},
}
# JUG-296: hasta acá, todo en la medida real; acá se agrandan las distancias (no los ángulos, espesores ni direcciones).
LENGTHS = {"box_min", "box_max", "center", "radius", "width", "pivot", "origin", "exit_point", "sill", "position", "hatch", "exit", "point", "pitch",
           "link_thickness", "length_pivot_to_muzzle", "case_ejection_point", "coax_muzzle_local", "muzzle_local", "tubes", "center_of_mass", "floor_y",
           "inner_radius", "outer_radius", "height", "hull_bounds_min", "hull_bounds_max", "commander", "gunner", "outer", "margin", "left", "right"}


def grow(value, key=""):
    if isinstance(value, dict):
        return {k: v if k == "occupant_capsule" else grow(v, k) for k, v in value.items()}
    if isinstance(value, list):
        return [grow(v, key) for v in value]
    if isinstance(value, float) or (isinstance(value, int) and not isinstance(value, bool)):
        return round(value * m["grow"], 4) if key in LENGTHS else value
    return value


rig = grow(rig)
with open(os.path.join(HERE, "rig.json"), "w", encoding="utf-8", newline="\n") as f:
    json.dump(rig, f, ensure_ascii=False, indent=1)
print("rig.json:", len(wheels), "ruedas,", len(regions), "chapas,", len(seats), "asientos,", len(tubes), "tubos de humo")
