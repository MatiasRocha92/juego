class_name DamageEvent
extends RefCounted

## Un impacto con daño. Contrato del doc 02 con los campos que añade el doc 09.
## `event_id` es único por batalla: aplicar dos veces el mismo evento no tiene efecto.

var event_id: String = ""
var source_id: String = ""
var target_id: String = ""
var impact_position: Vector3 = Vector3.ZERO
var damage_type: String = ""
var amount: float = 0.0
var tick: int = 0
## "body" (el tronco), "head" (FireControl, por la altura del impacto; D100) o, JUG-053 (D237),
## "arm_left", "arm_right", "leg_left" o "leg_right" (`FireControl.hit_zone_of`).
var hit_zone: String = "body"
## JUG-053: hacia dónde iba lo que impactó (unitario; cero si no se sabe). La presentación empuja
## el cuerpo hacia ahí al morir.
var direction: Vector3 = Vector3.ZERO
## Los rellena HealthComponent: perfil usado y por qué se clasificó así (registro).
var severity_profile_id: String = ""
var severity_reason: String = ""
## Daño realmente aplicado (lo fija HealthComponent; nunca supera la salud restante).
var effective_amount: float = 0.0
