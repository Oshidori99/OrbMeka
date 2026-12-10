extends SceneTree
# 0.0.8.90 (chantier d'optimisation) : compare point par point les images .png de deux dossiers, AVANT et APRES (chemins
# complets, variables d'environnement) : la preuve qu'une optimisation « pure » ne change pas l'image
# (.\tools\mesurer.ps1 -Etapes preuve, une fois avant et une fois après le changement). Sans fenêtre :
#   $env:AVANT = '...'; $env:APRES = '...'; & '<Godot console>' --headless --path . --script res://tools/compare_images.gd
# Une ligne par image : points différents, écart le plus grand (sur 255) ; code de sortie 1 si une image diffère.

func _initialize() -> void:
	var before := OS.get_environment("AVANT")
	var after := OS.get_environment("APRES")
	var different := 0
	var compared := 0
	for name in DirAccess.get_files_at(before):
		if not name.ends_with(".png"):
			continue
		compared += 1
		var a := Image.load_from_file(before.path_join(name))
		var b := Image.load_from_file(after.path_join(name))
		if a == null or b == null or a.get_size() != b.get_size():
			print("%s : absente d'un côté, ou taille différente" % name)
			different += 1
			continue
		a.convert(Image.FORMAT_RGB8)
		b.convert(Image.FORMAT_RGB8)
		var bytes_a := a.get_data()
		var bytes_b := b.get_data()
		var points := 0
		var biggest := 0
		var over_one := 0
		if bytes_a != bytes_b:
			for index in range(0, bytes_a.size(), 3):
				var gap := maxi(maxi(absi(bytes_a[index] - bytes_b[index]), absi(bytes_a[index + 1] - bytes_b[index + 1])), absi(bytes_a[index + 2] - bytes_b[index + 2]))
				if gap > 0:
					points += 1
					biggest = maxi(biggest, gap)
					if gap > 1:
						over_one += 1
		if points > 0:
			different += 1
		print("%s : %d points différents sur %d (dont %d de plus de 1 niveau), écart le plus grand %d / 255" % [name, points, bytes_a.size() / 3, over_one, biggest])
	print("Images comparées : %d ; différentes : %d" % [compared, different])
	quit(1 if different > 0 or compared == 0 else 0)
