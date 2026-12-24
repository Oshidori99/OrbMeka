extends RefCounted
# Licences (0.0.4.17) : mentions obligatoires de Godot (licence MIT) et de ses composants, et origine
# des sons CC0 et des polices. Montrées dans le jeu (Paramètres → Licences, dernier onglet) et copiées dans LICENCES.txt, à côté du jeu
# dans chaque zip et sur itch.io (fichier docs/LICENCES.txt, refait par tests/licences_test.gd).

const GAME := "OrbMeka — © 2026 Oshidori99. Tous droits réservés (fichier LICENSE). Code, personnages et formes : créations originales d'OrbMeka."
# 0.1.2.4 (demande de l'utilisateur) : les idées peuvent être reprises, en citant le jeu.
const IDEAS := "Idées : vous pouvez reprendre les idées du jeu (menus, panneau de commandes, mécaniques…) et les refaire à votre façon ; citez alors, par exemple dans vos crédits : « Idée reprise d'OrbMeka, de WERLEN Kélian (Oshidori99) ». Le code, les images, les modèles, les textes et le nom, eux, ne se copient pas."
const SOUNDS := "Sons en CC0 1.0 (domaine public), sauf mention contraire. Animaux : « Meow » (IgnasD, OpenGameArt), « Little Meow of a Cat #1 » n° 494 (Joseph Sardin, BigSoundBank), « Bunny hutch » n° 1376 (Joseph Sardin, BigSoundBank, extrait). Pas, terrain et coups (0.0.8.69), découpés en clips courts et convertis (mono, OGG) : « Impact Sounds » (Kenney, kenney.nl) ; « Fantozzi's Footsteps (Grass/Sand & Stone) » (Fantozzi, OpenGameArt) ; enregistrements de Joseph Sardin (BigSoundBank) : « Ax on Wood », « Broken twigs » n° 1 et 2, « Dig With a Shovel », « Fall of Stone », « Splash, Big » n° 1, « Jumping on Grass » n° 1 et 2, « Jumping on dirt road » n° 1, « Steps on the Twigs », « Footsteps on gravels » n° 1, « Shoes in the Water ». Arbres, feu et eau (0.0.8.70) : « Tree Creaking » (AntumDeluge, d'après Department64, OpenGameArt) ; « tree chop fall thud » (kheetor, OpenGameArt) ; « Impact Sounds » (Kenney) ; enregistrements de Joseph Sardin (BigSoundBank) : « Miscanthus sinensis » n° 4 et 5, « Gasoline fire » n° 1, « Quenching, cooling » n° 1 et 2, « Fireplace » n° 5, « Watercourse » n° 6, « Swirl in the water », et « Fire, Foley » (avec Axeline T.). Musique (0.0.8.71), OpenGameArt, convertie en OGG : « A Small Fire Will Do (Calming Loop) » (Trex0n, Cal McEachern), « Meadow Thoughts » (Écrivain), « Forest Whisper Theme » (Cleyton Kauffman), « Lonely Echoes » (Tsorthan Grove) ; cinq morceaux qui ne sont pas en CC0 (0.0.8.73, 0.0.8.113, 0.0.9.5 : deuxièmes morceaux du jour, de la nuit et de la grotte, pinède, feuillus) : générés par l'outil de musique de DeepAI (deepai.org/music) à partir des indications de l'auteur du jeu (musiques faites par une intelligence artificielle). Inventaire et carnet (0.0.8.72) : « RPG sounds » (Kenney, pris sur OpenGameArt). Gestes et fabrication (0.0.8.76) : « Impact Sounds » (Kenney) ; enregistrements de Joseph Sardin (BigSoundBank) : « Apple crunched » n° 1 et 3, « Nutcracker », « Raw carrot peeled », « Sliding rope » n° 1, « Miscanthus sinensis » n° 1 à 3, « Drumsticks » n° 1, « Gavel, 1 blow », et « Rope » n° 1 et 2 (avec Axeline T.). Nage, sous l'eau et grottes (0.0.8.77) : « 40 CC0 water / splash / slime SFX » (rubberduck, OpenGameArt), « Bubble Sound Effects » (BMacZero, OpenGameArt) ; enregistrements de Joseph Sardin (BigSoundBank) : « Splash, Small » n° 1 et 2, « Drops of water » n° 1 et 2, « Cave » n° 1, et « Water Blop » n° 1 et 2, « Underwater » (avec Axeline T.). Feuillage et récolte (0.0.8.80) : enregistrements de Joseph Sardin (BigSoundBank) : « Miscanthus sinensis » n° 6, « Running in the Tall Grass » (deux prises), « Steps in the long grass », « Horse eating grass » n° 1 et 2. Armes (0.0.8.86) : enregistrements de Joseph Sardin (BigSoundBank) : « Whoosh » n° 2, 5 et 10, « An arrow on a target », « Drumsticks » n° 2. Se faire mal, ortie, outil et sac qui cassent (0.0.8.89) : enregistrements de Joseph Sardin (BigSoundBank) : « Canvas bag on floor », « Velcro tape », « Broken twigs » n° 1 et 2, « Cloth ». Nature vivante (0.0.9.7) : enregistrements de Joseph Sardin (BigSoundBank) : « Robin » n° 4, « Common Blackbird » n° 13, « Eurasian blackcap » n° 1, « Tawny Owl » n° 1 et 2, « Common nightingale » n° 1 et 3, « Insect song » n° 2, « Field cricket », « Flight Bird » n° 1, « Garden dormouse ». Nekoshi (0.0.9.8) : enregistrements de Joseph Sardin (BigSoundBank) : « Cat Purr » n° 436, « Growling cat » n° 1 et 3. Détails : assets/sounds/CREDITS.txt. Autres sons fabriqués par le jeu."
const FONTS := "Polices de secours (version Web) : DejaVu Sans (© Bitstream, Tavmjong Bah ; licence Bitstream Vera / Arev, libre) et Noto Emoji (© 2013 Google LLC ; SIL Open Font License 1.1). Textes complets dans LICENCES.txt."
const FONT_LICENSES := {"DejaVu Sans": "res://assets/fonts/DejaVuSans-LICENSE.txt", "Noto Emoji": "res://assets/fonts/NotoEmoji-OFL.txt"}

# Texte de la page Licences : OrbMeka, Godot (licence MIT complète), sons, et la liste des composants.
static func summary() -> String:
	var lines := [GAME, "", IDEAS, "", "Moteur : Godot Engine (https://godotengine.org), licence MIT :", "", Engine.get_license_text(), "", SOUNDS, "", FONTS, "", "Composants de Godot inclus (textes complets dans LICENCES.txt, à côté du jeu) :"]
	for component in Engine.get_copyright_info():
		var licenses := []
		for part in component.parts:
			if not part.license in licenses:
				licenses.append(part.license)
		lines.append("· %s — %s" % [component.name, ", ".join(licenses)])
	return "\n".join(lines)

# LICENCES.txt : le résumé, puis chaque composant (copyright) et le texte de chaque licence.
static func full_text() -> String:
	var lines := [summary(), "", "", "=== COPYRIGHTS DES COMPOSANTS ==="]
	for component in Engine.get_copyright_info():
		lines.append("")
		lines.append(str(component.name))
		for part in component.parts:
			for holder in part.copyright:
				lines.append("  Copyright " + str(holder))
			lines.append("  Licence : " + str(part.license))
	lines.append("")
	lines.append("")
	lines.append("=== TEXTES DES LICENCES ===")
	for font in FONT_LICENSES:
		lines.append("")
		lines.append("--- Police " + font + " ---")
		lines.append(FileAccess.get_file_as_string(FONT_LICENSES[font]).replace("\r\n", "\n").strip_edges())
	var info := Engine.get_license_info()
	var names := info.keys()
	names.sort()
	for license_name in names:
		lines.append("")
		lines.append("--- " + str(license_name) + " ---")
		lines.append(str(info[license_name]))
	return "\n".join(lines) + "\n"
