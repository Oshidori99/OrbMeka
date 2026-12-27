extends "res://tests/reparer_zip_test.gd"
# « Réparer un autre dossier », à part (0.1.3.8, #482) : une copie réparée à côté de l'original, ou ailleurs, sans rien mettre dans le jeu.

func _parts() -> Array:
	return [_apart, _apart_several, _apart_backup, _apart_broken, _places, _other_disk, _apart_stopped, _pulled]
