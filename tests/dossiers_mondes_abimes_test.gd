extends "res://tests/dossiers_mondes_test.gd"
# La suite de dossiers_mondes_test.gd (0.1.3.4, #441), à part pour rester courte : fichiers abîmés, copies de sécurité, reprises et déplacements coupés au milieu.

func _parts() -> Array:
	return [_damaged, _wrong_types, _lists_damaged, _notes_damaged, _copies, _copies_of_removed, _copies_same_place, _cut_restore, _cut_revive, _copies_inside, _copies_left, _locked, _cut_moves]
