extends SceneTree
# Chantier d'optimisation (après 0.0.8.89) : l'outil de mesure reste juste quand le jeu change. Le chronomètre du monde
# (world.gd _process_measured) fait exactement les mêmes appels que _process : sinon, une tâche ajoutée au jeu ne serait pas
# comptée (c'était le cas de deux tâches avant ce chantier). Et tools/mesure_tout.gd se lit toujours sans erreur.
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

# Le texte d'une fonction de premier niveau (jusqu'à la suivante).
func body_of(source: String, name: String) -> String:
	var start := source.find("\nfunc %s(" % name)
	if start < 0:
		return ""
	var end := source.length()
	for next in ["\nfunc ", "\nstatic func "]:
		var at := source.find(next, start + 1)
		if at > 0:
			end = mini(end, at)
	return source.substr(start, end - start)

# Les noms appelés dans un texte de code (commentaires retirés).
func calls_in(code: String) -> Dictionary:
	var found := {}
	var pattern := RegEx.new()
	pattern.compile("([A-Za-z_][A-Za-z0-9_]*)\\(")
	for line in code.split("\n"):
		for result in pattern.search_all(line.split("#")[0]):
			found[result.get_string(1)] = true
	return found

func _run() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/world/world.gd")
	var played := body_of(source, "_process")
	var measured := body_of(source, "_process_measured")
	check(not played.is_empty() and not measured.is_empty() and played.contains("_process_measured(delta)"), "world.gd: _process hands over to _process_measured when the stopwatch is on")
	# Ce que fait _process après avoir passé la main au chronomètre.
	var played_calls := calls_in(played.substr(maxi(played.find("_process_measured(delta)"), 0)))
	var measured_calls := calls_in(measured)
	var missing := []
	for name in played_calls:
		if name != "_process_measured" and not measured_calls.has(name):
			missing.append(name)
	check(missing.is_empty(), "every call of _process is also made (and timed) in _process_measured (missing: %s)" % str(missing))
	var extra := []
	for name in measured_calls:
		if not name in ["_process_measured", "_perf", "_perf_next"] and not played_calls.has(name):
			extra.append(name)
	check(extra.is_empty(), "_process_measured does nothing more than _process (extra: %s)" % str(extra))
	check(measured.count("_perf_next(") + measured.count("_perf(") >= 25, "each task has its own stopwatch line (%d)" % (measured.count("_perf_next(") + measured.count("_perf(")))
	var measure_script: Script = load("res://tools/mesure_tout.gd")
	check(measure_script != null and measure_script.can_instantiate(), "tools/mesure_tout.gd compiles")
	var launcher := FileAccess.get_file_as_string("res://tools/mesurer.ps1")
	check(launcher.contains("res://tools/mesure_tout.gd") and launcher.contains("OrbMeka-TestRunner"), "the launcher runs the tool, never at the same time as the tests")
	print("RESULT: %d measure checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
