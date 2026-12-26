extends "res://tests/reparer_test.gd"
# Une partie de reparer_test.gd (0.1.3.6, #450), dans son propre programme pour aller plus vite : les fichiers des mondes, les réglages, les notes du launcher,
# les dossiers et la page.

func _parts() -> Array:
	return [_page, _on_the_web, _world_files, _restores, _played_since, _returns, _small_files, _folders, _plans]
