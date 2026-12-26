extends "res://tests/reparer_test.gd"
# Une partie de reparer_test.gd (0.1.3.6, #450), dans son propre programme pour aller plus vite : les reprises de copies coupées, ce qui ne se devine pas, et les
# endroits inhabituels (raccourcis de Windows, adresses très longues ou très courtes, instances dans un dossier).

func _parts() -> Array:
	return [_restores_there, _behind_a_link, _rivals, _hidden, _odd_places, _family, _recent, _deep, _short_paths, _no_guess]
