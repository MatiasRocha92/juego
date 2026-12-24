class_name MedicalSupplies
extends RefCounted

## Botiquín de un soldado (D102, doc 09 §«Tratamiento»): cargas de tratamiento. Una carga se
## reserva al empezar un tratamiento con un ID de transacción y se consume al completarlo;
## cancelar la libera. Un ID ya consumido no se puede reservar otra vez: nada se gasta dos
## veces ni cura gratis. Solo lo usa CasualtyCare. La RCP no gasta botiquín.

const DEFAULT_CHARGES: int = 1

var charges: int = DEFAULT_CHARGES
## Transacciones consumidas, en orden (pruebas y depuración).
var consumed: Array[String] = []
var _reserved: Dictionary = {}


## Cargas libres: las que quedan menos las reservadas.
func available() -> int:
	return charges - _reserved.size()


func reserve(transaction_id: String) -> bool:
	if available() <= 0 or _reserved.has(transaction_id) or transaction_id in consumed:
		return false
	_reserved[transaction_id] = true
	return true


func commit(transaction_id: String) -> bool:
	if not _reserved.erase(transaction_id):
		return false
	charges -= 1
	consumed.append(transaction_id)
	return true


func release(transaction_id: String) -> bool:
	return _reserved.erase(transaction_id)
