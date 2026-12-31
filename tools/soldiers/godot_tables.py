"""Tablas y ajustes de importación para Godot (JUG-348). python tools/soldiers/godot_tables.py, después de exportar y antes de `Godot --import`."""
import glob, json, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "characters", "soldiers_v2")
S = os.path.join(R, "source")
j = lambda n: json.load(open(os.path.join(S, n), encoding="utf8"))
load, faces, guns = j("loadouts.json"), j("faces.json"), j("weapons.json")["soldiers"]
KIT = {"blue_regular": "BR", "blue_sof": "BS", "red_regular": "RR", "red_sof": "RS"}
roles = {}
for r, parts in load.items():
    g = r.rsplit("_", 1)[0]
    roles[r] = {"group": g, "kit": KIT[g], "weapon": guns[r], "tape": "blue" if g[0] == "b" else "white", "pack": any(p.startswith("pack_") for p in parts)}
RIFLE = {g: guns[g + "_rifleman"] for g in KIT}
for r in roles.values():                                                      # el antitanque lleva además el fusil de su bando y equipo
    if r["weapon"] in ("rpg7", "rpg7v2", "carl_gustaf"):
        r["launcher"], r["weapon"] = r["weapon"], RIFLE[r["group"]]


def godot(s):
    """Matriz 3x4 de Blender (arma -> modelo en reposo) a ejes de Godot."""
    Y = lambda v: (v[0], v[2], -v[1])
    col = lambda i: (s[i], s[4 + i], s[8 + i])
    x, y, z, t = Y(col(0)), Y(col(2)), Y([-q for q in col(1)]), Y(col(3))
    return [round(q, 5) for q in (*x, *y, *z, *t)]


slings = {k: godot(v) for k, v in j("slings.json").items()}
slings["rpg7v2"] = slings["rpg7"]
heads = {g: [e["parts"][0][5:] for e in v] for g, v in faces.items()}
json.dump({"roles": roles, "heads": heads, "slings": slings}, open(os.path.join(R, "soldiers.json"), "w"), indent=1)
TEX = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="%s"

[params]

compress/mode=2
compress/high_quality=true
compress/normal_map=%d
mipmaps/generate=true
roughness/mode=0
detect_3d/compress_to=0
"""
GLB = """[remap]

importer="scene"
importer_version=1
type="PackedScene"

[deps]

source_file="%s"

[params]

meshes/ensure_tangents=true
meshes/generate_lods=false
meshes/create_shadow_meshes=true
meshes/light_baking=0
skins/use_named_skins=true
animation/import=%s
animation/fps=30
animation/remove_immutable_tracks=false
import_script/path="%s"
gltf/naming_version=2
"""
n = 0
for p in glob.glob(os.path.join(R, "*", "*")):
    d, f = os.path.basename(os.path.dirname(p)), os.path.basename(p)
    if d == "source" or os.path.exists(p + ".import") or not f.endswith((".png", ".glb")):
        continue
    res = "res://assets/characters/soldiers_v2/%s/%s" % (d, f)
    a = d == "anims"
    open(p + ".import", "w", newline="\n").write(TEX % (res, 1 if "_normal" in f else 2) if f.endswith(".png") else GLB % (res, "true" if a else "false", "res://game/units/soldiers_v2/soldier_anims_import.gd" if a else ""))
    n += 1
print("tablas listas;", n, "importaciones nuevas;", {g: len(v) for g, v in heads.items()})
