# Vegetación y naturaleza (WB-4)

| Carpeta | Qué va | Dónde buscar |
|---|---|---|
| `trees` | árboles: abedul, roble, pino, álamo, sauce, frutales | Poly Haven (Models → nature), Quaternius |
| `bushes` | arbustos y matorrales | Poly Haven, Quaternius |
| `grass_blades` | textura de briznas o matas de pasto con transparencia (opcional: el pasto lo generamos nosotros) | Poly Haven, ambientCG |
| `rocks` | rocas y piedras sueltas | Poly Haven, Quaternius |

Paisaje de referencia: Ucrania (estepa, campos, hileras de árboles entre campos, bosques de abedul y pino, huertos en los pueblos).

## Formato

- **Modelos: glTF binario `.glb`** (el preferido de Godot). Si el sitio solo da `.gltf`, baja el `.gltf` con su `.bin` y su carpeta de texturas, todo junto. `.fbx` y `.obj` como último recurso.
- **Un modelo por subcarpeta**, por ejemplo `trees/birch_01/birch_01.glb`.
- **Resolución de texturas 1K o 2K.** Los árboles se ven de lejos en un RTS: 4K no hace falta.
- **Pocos polígonos:** menos de 20 000 triángulos por árbol si se puede. Si trae varios niveles de detalle (LOD), bájalos todos.
- **Hojas con transparencia:** PNG con canal alfa (normalmente ya viene así).
- Las texturas sueltas (como `grass_blades`) siguen las mismas reglas que `assets/terrain/LEEME.md`.

## Licencia y origen (obligatorio)

Igual que en el terreno: un `ORIGEN.txt` en cada subcarpeta con sitio, enlace y licencia. Solo CC0 o licencias comerciales anotadas.
