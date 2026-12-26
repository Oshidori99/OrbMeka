extends "res://tests/reparer_test.gd"
# Une partie de reparer_test.gd (0.1.3.6, #450), dans son propre programme pour aller plus vite : ce qui ne doit jamais être touché, une réparation arrêtée ou tuée
# en route, les fichiers tenus par un autre programme, et le disque plein.

func _parts() -> Array:
	return [_held, _not_touched, _never_said, _only_kept, _busy, _newest, _alone, _together, _stops, _killed, _no_room, _speed]
