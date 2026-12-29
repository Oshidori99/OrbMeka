# La souris prise par le jeu : seulement ici. Jamais par un essai (sans fenêtre, ou lancé avec --script : tests, captures, mesures) : l'utilisateur, qui se sert de son
# PC pendant ce temps, perdait la sienne (sa demande, 29.12). Le vrai jeu (F5, .exe, Web) n'a pas de script à sa boucle principale.
static func take() -> void:
	if DisplayServer.get_name() != "headless" and Engine.get_main_loop().get_script() == null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
