extends "res://tests/poubelle_test.gd"
# La suite de poubelle_test.gd (0.1.3.6, #444), à part pour rester courte : un programme arrêté après chacune des écritures de la Poubelle.

func _parts() -> Array:
	return [_cuts, _damaged_cuts, _erase_cuts]
