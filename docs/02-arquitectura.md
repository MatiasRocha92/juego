# 02 — Arquitectura de implementación

## Base técnica

Alcance vigente: una escaramuza y un mapa grande según [11](11-escaramuza-y-mapa-grande.md). Referencias a Campaign, OperationSnapshot y OperationResult son contratos futuros; no crear esos módulos como requisito de la primera versión. Usar SkirmishSessionState para la partida y mantener IDs y persistencia local.

Godot 4 estable, GDScript con tipos explícitos y composición de nodos. Renderer inicial Forward+ en PC, sujeto a verificar GPU en M0. Registrar renderer y backend físico exactos junto con la versión del motor. Empezar con el backend disponible y soportado por la versión elegida; medir antes de cambiarlo.

Escenas y recursos de texto versionables: `.tscn`, `.tres`, `.gd`. GLB para arte importado cuando corresponda. Git desde M0, ignorando cachés y builds. No introducir C#, GDExtension, ECS ni un framework de plugins antes de justificarlo con mediciones.

Godot aporta renderizado, colisiones, consultas físicas, navegación, animación e interfaz. El juego implementará percepción táctica, decisiones, asignación de cobertura, manifiestos de transporte, logística y campaña. El motor no entrega automáticamente la IA buscada.

## Separación de responsabilidades

| Capa | Responsabilidad | No debe hacer |
|---|---|---|
| Presentación | Cámara, selección, HUD, animación y sonido | Aplicar daño o modificar inventarios por su cuenta |
| Comandos | Validar y aceptar intención del jugador/IA | Teletransportar unidades para completar una orden |
| Simulación táctica | Movimiento, combate, salud, transportes y suministros | Consultar directamente el HUD |
| Campaña | Regiones, roster y resultados | Mantener miles de escenas tácticas activas |
| Persistencia | Serializar estados y restaurar relaciones | Guardar referencias a nodos como identificadores duraderos |

No se exige una simulación pura separada del motor desde el día uno. Reglas como puntuaciones de cobertura, inventarios y reservas sí serán funciones/datos probables sin escena. Los controladores conectan esas reglas con física y navegación.

## Árbol de escena propuesto

```text
BattleRoot
  BattleSession
  WorldRoot
    Terrain / Buildings / NavigationRegions
    Units / Vehicles / Transports / Construction
  Services
    EntityRegistry
    CommandDispatcher
    PerceptionService
    CoverService
    NavigationCoordinator
    DamageService
    LogisticsService
    TacticalScheduler
    ObjectiveService
  Presentation
    TacticalCamera
    SelectionController
    HUD
    DebugOverlay
```

Los servicios pertenecen a una batalla. Autoloads limitados a arranque, configuración y acceso a guardados; no un singleton global para cada sistema.

## Organización propuesta del repositorio

```text
project.godot
AGENTS.md
docs/                    # Plan, decisiones, estado y pruebas manuales
game/core/               # IDs, comandos, registro y resultados
game/units/              # Escenas de soldados, componentes y controladores
game/ai/                 # Percepción, memoria, acciones y tácticas
game/world/              # Edificios, regiones y destrucción
game/vehicles/           # Blindado, transporte ligero y helicóptero
game/logistics/          # Inventario, carga, construcción y suministro
game/campaign/           # Regiones, operaciones y reconciliación
game/ui/                 # Cámara, selección y HUD
content/definitions/     # Resources inmutables de diseño
content/maps/            # Mapas y laboratorios
tests/                   # Runner y escenarios de integración
tools/                   # Validadores y generación reproducible
assets/                  # Modelos, audio, materiales y registro de licencias
```

## Entidades y componentes

Cada entidad persistente tiene `entity_id` estable, `definition_id`, `faction_id`, estado y propietario de ubicación. Nunca usar `get_instance_id()` como ID de guardado.

Soldado: identidad + salud + arma + inventario + motor de locomoción + percepción + cerebro + presentación.

Salud, acción y condición táctica son ejes independientes: un herido puede estar suprimido y siendo arrastrado simultáneamente. HealthComponent es la única autoridad de salud; RescueCoordinator asigna trabajos y reservas; ActionController ejecuta interacciones; presentación deriva gestos y poses. Incorporar estos componentes en su hito, sin crear servicios vacíos en M0. Los contratos ampliados y plazos de salud se definen en [09](09-heridas-rescate-y-senales.md).

Vehículo: identidad + salud por subsistema + motor de movimiento + armamento + carga + presentación.

Separar `UnitDefinition`/`WeaponDefinition`/`TransportDefinition` como Resources de configuración, de `UnitState`/`InventoryState`/`CargoManifest` mutables por instancia. No modificar un Resource compartido para restarle munición a un solo soldado.

## Contratos mínimos

Los nombres siguientes son contratos propios del proyecto, no métodos ya existentes de Godot.

```text
Command:
  command_id, issuer_id, faction_id, issued_tick
  actor_ids[], kind, target_entity_id?, target_position?, parameters

CommandResult:
  command_id, accepted_actor_ids[], rejected_actor_ids[], reason_by_actor

EntityLocation:
  kind: WORLD | CONTAINER | CAMPAIGN_RESERVE
  world_transform? | container_id + slot_id? | region_id?

DamageEvent:
  event_id, source_id, target_id, impact_position, damage_type, amount
  tick, hit_zone, severity_profile_id, effective_amount

CoverCandidate:
  candidate_id, owner_id, revision, position, normal
  stance_options, peek_positions[], reservation?

OperationResult:
  operation_id, result_id, outcome, roster_delta
  inventory_delta, territorial_delta, persistent_world_delta
```

Una unidad tiene exactamente una ubicación lógica. Subir a un transporte conserva el ID; no crea un sustituto. `result_id` evita aplicar dos veces los suministros o las bajas de una misión.

Arrastrar es una relación temporal entre entidades en WORLD, no un cambio a CONTAINER. Solo un controlador mueve a la víctima durante el arrastre. El episodio de herida, la reserva de rescate y cada consumo tienen IDs para rechazar duplicados. Ver [09](09-heridas-rescate-y-senales.md) para HealthState, RescueJob, DragRelation y TacticalSignal.

## Flujo de ejecución

Input/HUD o mando enemigo → comando → validación → controlador de acción → cambios de estado → eventos tipados locales → presentación/objetivos/persistencia.

Usar llamadas explícitas dentro de un módulo y señales en fronteras claras. Evitar un bus global de strings que vuelva invisible el orden de ejecución. Si una orden es duplicada, su `command_id` permite reconocerla.

## Relojes y concurrencia

Un reloj de simulación por batalla gobierna cooldowns, reservas y acciones. La pausa táctica detiene ese reloj; la UI continúa. Física de movimiento a 60 Hz; percepción y decisiones se reparten por entidad en un scheduler configurable. Las frecuencias de partida se definen en el documento de IA y se medirán.

Vencimientos de salud y validación de RCP se resuelven por tick, aunque las decisiones de IA tengan menor frecuencia. Orden autoritativo: daño → incapacidad/vencimientos → inicios/cancelaciones → progreso/finalización → presentación. Una RCP activa válida usa su final de acción y conserva el límite original para interrupciones; no muere por el mero vencimiento de la ventana de inicio. Las reglas exactas están en 09.

No prometer determinismo entre computadoras con física estándar. Semilla fija sirve para reducir variación en pruebas, no garantiza replay exacto. Los workers se reservan para cálculos sobre snapshots de datos puros; las operaciones del árbol de escenas y las consultas físicas se harán en el contexto permitido por la versión elegida [S5].

## Guardado

JSON versionado con `schema_version`, `content_version`, versión del motor, semilla, tick, entidades, ubicaciones, órdenes recuperables, edificios y campaña. No guardar cachés de cobertura, rutas o referencias a nodos.

Guardar al final de un tick coherente. Las transacciones de carga/descarga se completan o revierten antes de producir el snapshot. Escribir temporal, validar y reemplazar conservando respaldo.

Cargar en fases: crear entidades → registrar IDs → resolver contenedores/relaciones → reconstruir navegación y cachés → revalidar órdenes → habilitar simulación. Una ruta antigua nunca autoriza atravesar una pared restaurada.

También conservar episodios, plazos, intento de RCP, progreso, reservas de material y relaciones de arrastre. La carga permanece pausada hasta resolverlos; nunca reinicia cinco segundos ni consume material otra vez. Un vínculo que no pueda restaurarse se cancela mediante su política explícita.

## Terreno modificable

Incorporar WorldDamageCoordinator y estados de teselas/módulos cuando se implemente M5-T. [12](12-terreno-huellas-crateres-y-trincheras.md) define autoridades, secuencia de impacto, persistencia de huellas y coordinación de malla, colisión, navegación y cobertura. No permitir que un efecto visual sea la autoridad de una deformación física.

## Evolución hacia red

Los comandos y IDs reducen acoplamiento, pero no hacen al juego multiplayer-ready. Antes de red habrá que decidir autoridad, replicación, predicción, sincronización de destrucción y carga, ancho de banda y reconexión. No adoptar lockstep sobre física no determinista sin una decisión técnica nueva.
