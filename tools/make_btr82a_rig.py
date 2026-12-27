"""JUG-292: arma assets/vehicles/red/btr_82a/rig.json con measures.json (tools/prepare_btr82a.py) y los datos de juego del BTR-82A.

Uso: python tools/make_btr82a_rig.py   Ejes de Godot: +X derecha, +Y arriba, -Z frente; origen en el suelo.
"""
import json
import os

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "vehicles", "red", "btr_82a")
m = json.load(open(os.path.join(HERE, "measures.json"), encoding="utf-8"))
pivot, gun = m["turret_pivot"], m["gun_pivot"]


def mirror(entry_left, entry_right):
    """Dos regiones iguales, una por costado (se da la izquierda)."""
    def flip(v):
        return [-v[0], v[1], v[2]]
    e = dict(entry_left)
    lo, hi = flip(e["box_min"]), flip(e["box_max"])
    r = dict(e, name=entry_right, box_min=[min(lo[0], hi[0]), lo[1], lo[2]], box_max=[max(lo[0], hi[0]), hi[1], hi[2]], face=flip(e["face"]))
    if "door" in r:
        r["door"] = "right"
    return [e, r]


def region(name, lo, hi, face, mm, frame="hull", **extra):
    return dict({"name": name, "frame": frame, "box_min": lo, "box_max": hi, "face": face, "layers": [{"material": "hhs", "mm": mm}]}, **extra)


regions = [
    region("hull_front_upper", [-1.45, 1.25, -3.9], [1.45, 1.75, -2.6], [0, 0.88, -0.47], 10),
    region("hull_windscreen", [-1.2, 1.55, -2.95], [1.2, 1.95, -2.2], [0, 0.6, -0.8], 10),
    region("hull_front_lower", [-1.45, 0.5, -3.9], [1.45, 1.35, -2.9], [0, -0.45, -0.89], 10),
    region("hull_roof", [-1.1, 1.85, -2.4], [1.1, 2.15, 3.6], [0, 1, 0], 7),
    region("hull_rear", [-1.45, 0.6, 3.3], [1.45, 2.0, 3.9], [0, 0.1, 1], 7),
    region("hull_floor", [-1.2, 0.45, -3.4], [1.2, 0.8, 3.7], [0, -1, 0], 6),
    region("turret_front", [-0.72, 1.9, -1.7], [0.72, 2.95, -0.95], [0, 0.55, -0.83], 9, "turret"),
    region("turret_rear", [-0.75, 1.9, -0.4], [0.75, 2.95, 0.1], [0, 0, 1], 7, "turret"),
    region("turret_roof", [-0.75, 2.45, -1.1], [0.75, 3.0, 0.1], [0, 1, 0], 6, "turret"),
]
regions += mirror(region("hull_side_upper_left", [-1.46, 1.3, -3.3], [-0.95, 1.95, 3.6], [-0.83, 0.56, 0], 9), "hull_side_upper_right")
regions += mirror(region("hull_side_lower_left", [-1.46, 0.5, -3.4], [-0.98, 1.36, 3.7], [-0.99, -0.1, 0], 9), "hull_side_lower_right")
regions += mirror(region("hull_door_left", [-1.5, 0.76, -0.17], [-0.9, 1.84, 0.55], [-0.96, 0.28, 0], 7, door="left"), "hull_door_right")
regions += mirror(region("turret_side_left", [-0.78, 1.9, -1.6], [-0.3, 2.95, 0.1], [-0.95, 0.3, 0], 7, "turret"), "turret_side_right")
# JUG-295: cara de afuera de cada chapa, medida en la malla (tools/measure_armor_outer.gd).
OUTER = os.path.join(HERE, "armor_outer.json")
if os.path.exists(OUTER):
    measured = json.load(open(OUTER, encoding="utf-8"))
    for r in regions:
        if r["name"] in measured:
            r["outer"] = measured[r["name"]]

wheels = []
for name, w in m["wheels"].items():
    wheels.append({"node": "Hull/" + name, "type": "road_wheel", "center": w["center"], "radius": w["radius"], "rim_radius": w["rim_radius"], "tire": "Tire_" + name[6:], "width": w["width"], "axle": int(name[-1])})

tubes = []
for p in sorted(m["smoke_tubes"], key=lambda p: p[0]):
    left = p[0] < 0
    # 902V «Tucha»: 81 mm, tres tubos por lado que tiran al frente abiertos en abanico.
    k = len([t for t in tubes if (t["side"] == "left") == left])
    azimuth = [28, 18, 8][k] if left else [-8, -18, -28][k]
    tubes.append({"origin": p, "azimuth_deg": azimuth, "elevation_deg": 45, "side": "left" if left else "right"})

doors = []
for side, letter, s in (("left", "L", -1), ("right", "R", 1)):
    up, low = m["doors"]["DoorUpper_" + letter], m["doors"]["DoorLower_" + letter]
    doors.append({
        "side": side, "region": "hull_door_" + side, "exit_point": [round(s * 2.2, 3), 0.0, 0.16],
        "sill": [round(s * 1.45, 3), 0.62, 0.16],
        "leaves": [
            {"node": "Hull/DoorUpper_" + letter, "axis_local": up["axis"], "open_angle_deg": 125 * s, "start": 0.0, "end": 0.55},
            {"node": "Hull/DoorLower_" + letter, "axis_local": low["axis"], "open_angle_deg": 60 * s, "start": 0.45, "end": 1.0}]})

seats = []
for i in range(4):
    z = round(1.17 - 0.41 * i, 3)
    seats.append({"position": [0.26, 0.9, z], "forward": [1.0, 0.0, 0.0]})
    if i < 3:
        seats.append({"position": [-0.26, 0.9, z], "forward": [-1.0, 0.0, 0.0]})


def part(id, kind, lo, hi, health, absorb, frame="hull", **extra):
    return dict({"id": id, "kind": kind, "frame": frame, "shape": "box", "box_min": lo, "box_max": hi, "health": health, "absorb_mm": absorb}, **extra)


rig = {
    "asset": "res://assets/vehicles/red/btr_82a/btr_82a.glb",
    "task": "JUG-292 / D558",
    "units": "metros; ejes de Godot: +X derecha, +Y arriba, -Z frente; origen en el suelo en el centro del vehículo",
    "dimensions": {"hull_bounds_min": [m["hull_min"][0], m["hull_min"][1], m["hull_min"][2]], "hull_bounds_max": [m["hull_max"][0], 2.07, m["hull_max"][2]]},
    "nodes": {"hull": "Hull", "interior": "Hull/Interior"},
    "turret": {"node": "Hull/Turret", "pivot": pivot},
    "gun": {"node": "Hull/Turret/Gun", "pivot": gun, "length_pivot_to_muzzle": round(gun[2] - m["muzzle"][2], 4),
            "barrel": {"node": "Hull/Turret/Gun/GunBarrel"},
            "case_ejection_point": [0.12, 0.2, -0.35], "case_ejection_dir": [0.85, 0.4, -0.35], "case_ejection_space": "local",
            "case_scene": "res://assets/vehicles/red/btr_82a/case_30mm.glb",
            "coax_muzzle_local": [round(m["coax_muzzle"][i] - gun[i], 4) for i in range(3)]},
    "wheeled": {"steer_axles": [1, 2], "tire_width": 0.40,
                "note": "8x8: doblan las cuatro ruedas de adelante; las de atrás son fijas. Sin oruga."},
    "wheels": wheels,
    "center_of_mass": [0.0, 1.02, 0.12],
    "side_doors": {"note": "Puerta de dos hojas en cada costado, entre el segundo y el tercer eje. start/end: parte del recorrido de cada hoja al abrir (la de arriba primero, hacia adelante; la de abajo cae y queda de escalón).", "doors": doors},
    "troop_compartment": {"capacity": 7, "seats": seats, "exit_point": [-2.2, 0.0, 0.16], "floor_y": 0.73},
    "exhaust": {"point": [1.2, 1.45, 3.35], "direction": [0.35, 0.35, 0.87]},
    "smoke_launchers": {"node": "Hull/Turret", "tubes": tubes},
    "armor": {"task": "JUG-292", "margin": 0.12, "note": "Acero de alta dureza de 5 a 10 mm (para 7,62 perforante; el frente, 12,7). Espesores aproximados de fuentes abiertas.", "regions": regions},
    "components": {"note": "Motor KamAZ-740 atrás, tanques a sus costados, conductor y comandante adelante, torreta de uno con su munición.", "parts": [
        part("engine", "engine", [-0.5, 0.75, 1.95], [0.5, 1.6, 3.35], 110, 30, fire_chance=0.15),
        part("transmission", "transmission", [-0.35, 0.55, 1.35], [0.35, 0.95, 1.95], 90, 25),
        part("fuel_lower", "fuel", [-1.0, 0.8, 2.0], [-0.55, 1.5, 3.2], 55, 6, fire_chance=0.12, label="tanque izquierdo"),
        part("fuel_upper", "fuel", [0.55, 0.8, 2.0], [1.0, 1.5, 3.2], 55, 6, fire_chance=0.12, label="tanque derecho"),
        part("ammo_ready", "ammo", [-0.62, 1.95, -0.75], [-0.25, 2.35, -0.3], 40, 8, "turret", ignite_chance=0.35, label="cintas de la torreta"),
        part("ammo_stowed", "ammo", [-0.95, 0.75, -1.3], [-0.6, 1.15, -0.5], 40, 8, ignite_chance=0.3, label="cintas estibadas"),
        {"id": "turret_ring", "kind": "turret_ring", "frame": "hull", "shape": "ring", "center": pivot, "inner_radius": 0.58, "outer_radius": 0.72, "height": 0.14, "health": 60, "absorb_mm": 20}]},
    "crew_seats": {"note": "Conductor adelante a la izquierda, comandante a la derecha, artillero colgado bajo la torreta.", "seats": [
        {"role": "driver", "frame": "hull", "position": [-0.4, 0.95, -2.0], "forward": [0, 0, -1], "hatch": [-0.38, 1.95, -1.9], "exit": [-2.4, 0.0, -1.9]},
        {"role": "commander", "frame": "hull", "position": [0.4, 0.95, -2.0], "forward": [0, 0, -1], "hatch": [0.36, 1.95, -1.92], "exit": [2.4, 0.0, -1.9]},
        {"role": "gunner", "frame": "turret", "position": [0.0, 1.05, -0.7], "forward": [0, 0, -1], "hatch": [-0.61, 1.97, 0.77], "exit": [-2.4, 0.0, 1.6]}],
        "occupant_capsule": {"height": 0.85, "radius": 0.22, "head_from": 0.62, "legs_below": 0.18}},
    "turret_hatches": {"commander": [0.0, 0.65, 0.5], "gunner": [0.0, 0.45, -0.25]},
    "driver_hatch": {"position": [-0.38, 1.95, -1.9]},
    "external_parts": {"road_wheel_health": 45, "road_wheel_note": "Neumático con apoyo interno: aguanta unas pocas balas; roto, la rueda baja, agarra menos y tira hacia su lado.", "parts": [
        {"id": "antenna_rear", "kind": "antenna", "node": "Hull", "box_min": [0.5, 1.99, 1.1], "box_max": [0.72, 2.95, 1.33], "health": 15, "blast_break_scaled": 1.6},
        {"id": "smoke_launcher_left", "kind": "smoke_launcher", "node": "Hull/Turret", "box_min": [-0.52, 2.36, -1.06], "box_max": [-0.24, 2.72, -0.7], "health": 25, "blast_break_scaled": 0.9, "side": -1},
        {"id": "smoke_launcher_right", "kind": "smoke_launcher", "node": "Hull/Turret", "box_min": [0.12, 2.36, -1.06], "box_max": [0.4, 2.72, -0.7], "health": 25, "blast_break_scaled": 0.9, "side": 1}]},
}
with open(os.path.join(HERE, "rig.json"), "w", encoding="utf-8", newline="\n") as f:
    json.dump(rig, f, ensure_ascii=False, indent=1)
print("rig.json:", len(wheels), "ruedas,", len(regions), "chapas,", len(seats), "asientos")
