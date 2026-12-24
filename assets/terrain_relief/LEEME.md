# Microrrelieve del suelo (JUG-265, D525)

Textura generada por el juego (`tools/generate_relief.gd`); no se descargó y no tiene problemas de licencia.

- R: alto de terrones y grano; G y B: pendiente en x y en z. Se repite cada 4 m.
- Para regenerarla: `Godot --headless --path . --script res://tools/generate_relief.gd` y después `--import`.
- La lee `game/maps/terrain_layers.gdshader` (solo en los suelos blandos: ver `MapTerrain.RELIEF_BY_CATEGORY`).
