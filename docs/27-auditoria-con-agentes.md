# 27. Auditoría con agentes

Pedido del usuario del 28/12/2026: agentes que revisen la arquitectura, el código, la seguridad y el riesgo de patentes, y otros más especializados que revisen a los primeros. Están en `.claude/agents/`.

## Quién revisa a quién

| Tema | Nivel 1: busca | Nivel 2: intenta refutar y busca lo omitido |
|---|---|---|
| Estructura y arquitectura | `auditor-arquitectura` | `verificador-arquitectura` |
| Errores de código | `auditor-codigo` | `verificador-codigo` (reproduce cada fallo) |
| Seguridad | `auditor-seguridad` | `verificador-seguridad` (prueba local inofensiva) |
| Licencias de recursos | `auditor-licencias` | `verificador-legal` |
| Patentes, marcas y parecido con otros juegos | `auditor-patentes` | `verificador-legal` |

Pruebas, rendimiento y tácticas siguen a cargo de `ingeniero-pruebas`, `ingeniero-rendimiento-simulacion` y `operador-tactico`.

## Cómo se hace una auditoría

1. El usuario pide el tema y, si quiere, la zona. Por ejemplo: «audita la seguridad» o «audita el código de game/ai».
2. El agente principal lanza el auditor y guarda su informe en `logs/auditoria/<fecha>/<tema>-<zona>.md`. Los de temas distintos pueden ir a la vez.
3. Le pasa el informe completo al verificador y guarda el veredicto al lado.
4. Al usuario le llega solo lo confirmado, y aparte lo que quedó sin comprobar. Lo refutado se cuenta, sin detalle.
5. Nadie arregla nada durante la auditoría. El usuario elige y cada arreglo va con su tarjeta en `docs/tareas/`.

Los auditores no escriben archivos: entregan texto. `verificador-codigo` y `verificador-seguridad` escriben solo en `logs/auditoria/`, que no se sube a GitHub.

## Zonas

Un agente no puede leer bien todo el código de una vez. Se audita por zonas:

1. `game/ai`
2. `game/units`
3. `game/combat` y `game/core`
4. `game/destruction` y `game/world`
5. `game/maps` y `content`
6. `game/effects`
7. `game/ui` y `game/sound`

Seguridad, licencias y patentes se auditan sobre todo el proyecto.

## Formato del informe (nivel 1)

Resumen de tres líneas y, por cada hallazgo:

- **ID** (`ARQ-01`, `COD-01`, `SEG-01`, `LIC-01`, `PAT-01`) y **gravedad**.
- **Dónde:** `archivo:línea`, o enlace y fecha si es una fuente externa.
- **Qué pasa**, en una frase que se entienda sin saber programar.
- **Evidencia:** lo que se leyó o se midió.
- **Cuándo hace daño:** situación concreta y consecuencia.
- **Propuesta** y lo que cuesta.
- **Confianza:** alta, media o baja, y qué falta para subirla.

| Gravedad | Significado |
|---|---|
| Crítica | Pierde datos, permite ejecutar código ajeno o impide vender el juego |
| Alta | El jugador lo sufre en una partida normal, o hay un riesgo legal concreto |
| Media | Pasa en situaciones poco comunes, o encarece mucho el trabajo futuro |
| Baja | Conviene saberlo |

## Veredicto (nivel 2)

Por cada hallazgo: **confirmado**, **refutado** o **sin comprobar**, con la prueba propia del verificador, la gravedad corregida y una opinión sobre el arreglo. Después, los hallazgos que faltaban y una nota sobre el trabajo del auditor: cuántos acertó y qué zonas dejó sin mirar.

## Límites

- Ningún agente puede asegurar que no se infringe una patente. Dicen qué buscaron y qué encontraron; antes de vender hace falta un abogado de propiedad intelectual.
- Una auditoría sin hallazgos no prueba que no haya errores.
