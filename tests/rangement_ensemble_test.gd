extends "res://tests/rangement_mondes_test.gd"
# 0.1.3.4 (#441) : trois vrais programmes rangent la même instance d'essai en même temps, dans des sens opposés : un seul à la fois, aucun monde perdu ni
# oublié (scripts/world/world_layout.gd : _alone). Windows seulement : ailleurs, un fichier ouvert n'empêche rien, et les instances n'existent pas.

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 4 and args[0] == "ranger":
		_play_as(NEW)
		while Time.get_unix_time_from_system() < float(args[3]):
			OS.delay_msec(1)
		var ok := Layout.arrange(args[1], args[2])
		_write(args[1].get_base_dir().path_join("dit-%d.txt" % OS.get_process_id()), "%s %s %s" % [args[2], ok, Layout.last_error])
		quit()
		return
	if OS.has_feature("windows"):
		_forget_old()
		for turn in range(4):
			_round(turn, [NEW, OLD, NEW if turn < 2 else OLD])
		Essais.effacer(PLACE)
		check(not DirAccess.dir_exists_absolute(place), "nothing is left behind")
	print("RESULT: %d worlds arranged together checks, %d failures" % [checks, failures])
	quit(mini(failures, 100))

func _round(turn: int, versions: Array) -> void:
	_fresh()
	_build()
	if turn % 2 == 1:
		_change(NEW)
	var when := Time.get_unix_time_from_system() + 2.0
	var pids := versions.map(func(to: String) -> int: return OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/rangement_ensemble_test.gd", "--", "ranger", data, to, "%f" % when]))
	var start := Time.get_ticks_msec()
	while pids.any(func(pid: int) -> bool: return OS.is_process_running(pid)) and Time.get_ticks_msec() - start < 30000:
		OS.delay_msec(50)
	var said := Array(DirAccess.get_files_at(place)).filter(func(name: String) -> bool: return name.begins_with("dit-")).map(func(name: String) -> String: return FileAccess.get_file_as_string(place.path_join(name)))
	check(said.size() == versions.size(), "round %d: every program has finished: %s" % [turn, said])
	clean(_whole(), "round %d: no world lost" % turn)
	clean(_ghosts(), "round %d: no list line names a missing folder" % turn)
	if Layout.settled(data, OLD):
		clean(_differences(_seen(OLD), BACK), "round %d: ready for 0.1.3.3, which sees every world" % turn)
	else:
		clean(_differences(_placed(), AFTER), "round %d: ready for 0.1.3.4, each world at its place" % turn)
	check(_change(NEW), "round %d: arranged once more" % turn)
	clean(_differences(_placed(), AFTER), "round %d: each world at its place in the end" % turn)
	clean(_whole(), "round %d: every byte the same" % turn)
