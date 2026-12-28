extends "res://tests/bureau_porte_test.gd"
# 0.1.3.11 (#496) : une version d'OrbMeka Bureau qui ne s'ouvre pas (abîmée, arrêtée tout de suite, ou juste après son signe) ne bloque jamais les autres, et c'est dit une fois.
# Les mêmes vrais départs que bureau_porte_test.gd, dans un deuxième essai : ensemble, ils seraient trop longs.

func _checks() -> void:
	await _check_troubles()

func _check_troubles() -> void:
	# Abîmé : Windows refuse de l'ouvrir. Puis un arrêt tout de suite, et un arrêt juste après son signe.
	for trouble: String in ["damaged", "stops", "falls"]:
		pc(["0.3", "0.5"], "0.4")
		var bad := func() -> void:
			if trouble == "damaged":
				erase(program("0.5"))
				assert(not FileAccess.file_exists(program("0.5")))
				write(program("0.5"), "abîmé")
			else:
				write(trial.path_join("rate-0.5" if trouble == "stops" else "tombe-0.5"), "")
		bad.call()
		if trouble == "falls":
			start(download("0.3"))
			while not alive().is_empty():
				await create_timer(0.05).timeout
			await create_timer(1.5).timeout
			while Versions.Files.held(home, Instances.DESK_SIGN):
				await create_timer(0.05).timeout
			began.clear()
		check(await opens([download("0.3")]) == "0.3 : " + Versions.STAYED % ["0.5", "0.3"], "%s: the file he opened opens itself, and says it" % trouble)
		check(await opens([download("0.3")]) == "0.3", "%s: not tried again" % trouble)
		pc(["0.4", "0.5"], "0.3")
		bad.call()
		if trouble != "falls":
			check(await opens([place()]) == "0.4 : " + Versions.STAYED % ["0.5", "0.4"] and note("place.json") == "0.4", "%s: from the fixed place, the next newest, which says it" % trouble)
	# Celle qu'il utilisait ne s'ouvre plus, ou n'est plus là.
	pc(["0.3", "0.4"], "0.4", true)
	write(home.path_join("choix.json"), JSON.stringify({"version": "0.3"}))
	write(trial.path_join("rate-0.3"), "")
	check(await opens([download("0.2") if not olds else place()]) == "0.4 : " + Versions.DID_NOT_OPEN % "0.3" and note("choix.json") == "", "the last one used does not open: the newest, and it is said")
	write(home.path_join("choix.json"), JSON.stringify({"version": "0.3.5"}))
	check(await opens([place()]) == "0.4 : " + Versions.GONE % "0.3.5", "it is no longer here: the newest says it")
	# Les fichiers 0.1 et 0.2 déjà téléchargés posent toujours leur question, une seule fois.
	if olds:
		for old: String in PUBLISHED:
			pc([old, "0.4"], "0.4")
			check(await opens([download(old)]) == "0.4" and of("question").size() == 1, "%s downloaded long ago: asks, then the newest" % old)
