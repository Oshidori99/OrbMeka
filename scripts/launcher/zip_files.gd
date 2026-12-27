extends RefCounted
# Lire et écrire un zip de fichiers du joueur (0.1.3.8, #482) : ceux d'OrbMeka (zip_backup.gd), et ceux que le joueur a faits lui-même (« Réparer »).
# - Un zip ouvert (look, unpack, same) est seulement lu. Rien ne s'écrit hors du dossier demandé, et jamais par-dessus un fichier : un nom piégé (« .. », « C: »), en
#   double ou refusé par Windows fait refuser tout le zip, avant d'écrire quoi que ce soit.
# - Les dates des fichiers y sont à la seconde, sans dépendre du fuseau horaire (« extended timestamp », lu aussi par les autres programmes) : « Réparer » s'en sert.
# - Au-delà de 65 535 fichiers ou de 4 Go : la même suite que les autres programmes (zip64), que l'Explorateur de Windows sait ouvrir.
# Écrit ici, et pas avec ZIPPacker : lui ne date qu'à deux secondes près, et ZIPReader rend chaque fichier entier, sans pouvoir s'arrêter.
# Rien du jeu ici : l'écran de départ s'en sert.
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const PIECE := 262144
# Un fichier se compresse entier en mémoire ; ceux du jeu font quelques Mo au plus.
const BIGGEST := 536870912
# Plus de fichiers que ça : la liste seule remplirait la mémoire du PC.
const MOST := 1000000
# Un deflate ne fait jamais mieux : une taille plus grande que ça est fausse.
const TIGHTEST := 1032
const LOCAL := 0x04034b50
const ENTRY := 0x02014b50
const END := 0x06054b50
const END_64 := 0x06064b50
const PLACE_64 := 0x07064b50
const FULL := 0xffffffff
# Drapeaux d'un fichier : protégé par un mot de passe ; nom écrit en UTF-8.
const LOCKED := 1
const UTF_8 := 0x0800
# Les noms d'un vieux zip de Windows, sans ce drapeau (page 850) : les 128 lettres après les ordinaires.
const OLD_LETTERS := "ÇüéâäàåçêëèïîìÄÅÉæÆôöòûùÿÖÜø£Ø×ƒáíóúñÑªº¿®¬½¼¡«»░▒▓│┤ÁÂÀ©╣║╗╝¢¥┐└┴┬├─┼ãÃ╚╔╩╦╠═╬¤ðÐÊËÈıÍÎÏ┘┌█▄¦Ì▀ÓßÔÒõÕµþÞÚÛÙýÝ¯´\u00ad±‗¾¶§÷¸°¨·¹³²■\u00a0"
const BAD_LETTERS := "<>:\"|?*"

const NOT_THERE := "Ce zip n'est pas là."
const USED := "Un autre programme se sert de ce zip : ferme-le, puis réessaie."
const BROKEN := "Ce zip est abîmé, ou pas fini de copier."
const PASSWORD := "Ce zip a un mot de passe : ouvre-le toi-même, puis choisis le dossier obtenu."
const UNKNOWN := "OrbMeka ne sait pas ouvrir cette sorte de zip : ouvre-le toi-même, puis choisis le dossier obtenu."
const BAD_NAME := "Ce zip contient un nom que Windows refuse (« %s ») : ouvre-le toi-même, puis choisis le dossier obtenu."
const TOO_LONG := "L'adresse de « %s » serait trop longue pour Windows : ouvre ce zip toi-même à un endroit plus court, puis choisis le dossier obtenu."
const TOO_BIG := "« %s » est trop gros pour le zip : range-le ailleurs que dans les dossiers d'OrbMeka."
const NOT_WRITTEN := "Impossible d'écrire « %s »."
const NOT_READ := "Impossible de lire « %s »."
const STOPPED := "Arrêté."

# --- Lire ---

# Ce qu'il y a dedans, sans rien écrire. {"files": [{"name", "size", "date"}], "folders": [adresses], "dates": {dossier: secondes}, "size": octets une fois ouvert, "longest": la plus longue adresse,
# comme Windows la compte, "why": pourquoi il est refusé, "" sinon}.
static func look(zip: String) -> Dictionary:
	var found := {"files": [], "folders": [], "dates": {}, "size": 0, "longest": 0, "why": ""}
	var file := Files.open_read(zip) if FileAccess.file_exists(zip) else null
	if file == null:
		found.why = USED if FileAccess.file_exists(zip) else NOT_THERE
		return found
	found.why = _list(file, found)
	if not found.why.is_empty():
		found.files = []
		found.folders = []
		found.size = 0
	return found

# La liste est à la fin du zip. "" : comprise en entier.
static func _list(zip: FileAccess, found: Dictionary) -> String:
	var length := zip.get_length()
	var tail_size := mini(length, 65557)
	zip.seek(length - tail_size)
	var tail := zip.get_buffer(tail_size)
	var end := tail.size() - 22
	while end >= 0 and (tail.decode_u32(end) != END or end + 22 + tail.decode_u16(end + 20) > tail.size()):
		end -= 1
	if end < 0:
		return BROKEN
	var count := tail.decode_u16(end + 10)
	var size := tail.decode_u32(end + 12)
	var start := tail.decode_u32(end + 16)
	if (count == 0xffff or size == FULL or start == FULL) and end >= 20 and tail.decode_u32(end - 20) == PLACE_64:
		var place := tail.decode_u64(end - 12)
		if place < 0 or place > length - 56:
			return BROKEN
		zip.seek(place)
		var more := zip.get_buffer(56)
		if more.decode_u32(0) != END_64:
			return BROKEN
		count = more.decode_u64(32)
		size = more.decode_u64(40)
		start = more.decode_u64(48)
	# Soustraits, jamais ajoutés : deux nombres énormes déborderaient, et passeraient.
	if start < 0 or size < 0 or start > length or size > length - start:
		return BROKEN
	if size > BIGGEST:
		return UNKNOWN
	zip.seek(start)
	var list := zip.get_buffer(size)
	# Windows ne fait pas de différence entre « Lac » et « lac » : {nom en minuscules: vrai si c'est un dossier}.
	var taken := {}
	var at := 0
	var read := 0
	# Jusqu'au bout de la liste, sans croire le nombre écrit : au-delà de 65 535 fichiers, de vieux programmes repartent de zéro, et le reste serait oublié sans rien dire.
	while at + 46 <= list.size() and list.decode_u32(at) == ENTRY:
		read += 1
		if read > MOST:
			return UNKNOWN
		var name_end := at + 46 + list.decode_u16(at + 28)
		var extra_end := name_end + list.decode_u16(at + 30)
		if extra_end > list.size():
			return BROKEN
		var flags := list.decode_u16(at + 8)
		var item := {"name": _name(list.slice(at + 46, name_end), flags), "size": list.decode_u32(at + 24), "date": _date(list.decode_u16(at + 12), list.decode_u16(at + 14)),
			"packed": list.decode_u32(at + 20), "packed_as": list.decode_u16(at + 10), "crc": list.decode_u32(at + 16), "offset": list.decode_u32(at + 42)}
		if not _read_extra(list.slice(name_end, extra_end), item):
			return BROKEN
		at = extra_end + list.decode_u16(at + 32)
		var is_folder: bool = item.name.ends_with("/")
		item.name = item.name.trim_suffix("/")
		var wide := Folders.wide(item.name)
		# Avant de regarder ses dossiers un par un : un seul nom piégé en a des milliers.
		if wide > Folders.DEEPEST:
			return TOO_LONG % item.name.get_file().left(80)
		if not _good_name(item.name, is_folder):
			return BAD_NAME % item.name.left(80)
		var wrong := _take(taken, item.name, is_folder)
		if not wrong.is_empty():
			return BAD_NAME % wrong.left(80)
		found.longest = maxi(found.longest, wide)
		if is_folder:
			found.folders.append(item.name)
			if item.date > 0:
				found.dates[item.name] = item.date
			continue
		if flags & LOCKED:
			return PASSWORD
		if not item.packed_as in [0, 8]:
			return UNKNOWN
		if item.offset < 0 or item.packed < 0 or item.size < 0 or item.offset > length or item.packed > length - item.offset or item.size / TIGHTEST > item.packed:
			return BROKEN
		found.files.append(item)
		found.size += item.size
	return "" if read & 0xffff == count & 0xffff else BROKEN

static func _name(bytes: PackedByteArray, flags: int) -> String:
	var name := ""
	if flags & UTF_8 or _is_utf_8(bytes):
		name = bytes.get_string_from_utf8()
	else:
		for letter in bytes:
			name += char(letter) if letter < 128 else OLD_LETTERS[letter - 128]
	# Certains programmes écrivent des « \ », ou « ./ » devant.
	return name.replace("\\", "/").trim_prefix("./")

# Beaucoup de programmes écrivent en UTF-8 sans le dire. Regardé ici : le moteur se plaindrait à chaque nom qui n'en est pas.
static func _is_utf_8(bytes: PackedByteArray) -> bool:
	var left := 0
	for letter in bytes:
		if left > 0:
			if letter & 0xc0 != 0x80:
				return false
			left -= 1
		elif letter >= 0xf0 and letter < 0xf8:
			left = 3
		elif letter >= 0xe0 and letter < 0xf0:
			left = 2
		elif letter >= 0xc2 and letter < 0xe0:
			left = 1
		elif letter >= 0x80:
			return false
	return left == 0

static func _good_name(name: String, is_folder: bool) -> bool:
	if name.is_empty() or name.begins_with("/"):
		return false
	for part: String in name.split("/"):
		# « . » et « .. » finissent par un point, comme tous ceux que Windows raccourcirait.
		if part.is_empty() or part.ends_with(".") or part.ends_with(" "):
			return false
		for letter in part:
			if letter in BAD_LETTERS or letter.unicode_at(0) < 32:
				return false
	# Écrire dans « nul » ne dit rien, et ne garde rien ; un dossier de ce nom, lui, peut exister (safe_files.gd : make_dirs).
	return is_folder or not Files.refused(name.get_file())

# "" : ce nom est libre, et ceux de ses dossiers aussi ; sinon celui qui est en double.
static func _take(taken: Dictionary, name: String, is_folder: bool) -> String:
	var key := name.to_lower()
	if taken.has(key) and not (is_folder and taken[key]):
		return name
	taken[key] = is_folder
	var above := key.get_base_dir()
	while not above.is_empty() and not taken.has(above):
		taken[above] = true
		above = above.get_base_dir()
	return "" if above.is_empty() or taken[above] else name

# Les suites d'un fichier : ses grands nombres (zip64), et sa date exacte.
static func _read_extra(extra: PackedByteArray, item: Dictionary) -> bool:
	var at := 0
	while at + 4 <= extra.size():
		var id := extra.decode_u16(at)
		var end := at + 4 + extra.decode_u16(at + 2)
		at += 4
		if end > extra.size():
			# Une suite mal écrite par un autre programme : seuls les grands nombres comptent vraiment.
			break
		if id == 0x0001:
			for key: String in ["size", "packed", "offset"]:
				if item[key] == FULL:
					if at + 8 > end:
						return false
					item[key] = extra.decode_u64(at)
					at += 8
		elif id == 0x5455 and end - at >= 5 and extra.decode_u8(at) & 1:
			item.date = extra.decode_u32(at + 1)
		elif id == 0x000a and end - at >= 32 and extra.decode_u16(at + 4) == 1:
			# Celle de Windows : des dixièmes de millionième de seconde depuis 1601.
			item.date = extra.decode_u64(at + 8) / 10000000 - 11644473600
		at = end
	return true

# La date d'un zip ordinaire : l'heure d'ici, à deux secondes près. 0 : pas de date.
static func _date(time: int, day: int) -> int:
	if day == 0:
		return 0
	# Le jour à part : le moteur refuse un 31 dans un mois de 30 jours.
	return Time.get_unix_time_from_datetime_dict({"year": 1980 + (day >> 9), "month": clampi(day >> 5 & 15, 1, 12), "day": 1,
		"hour": mini(time >> 11, 23), "minute": mini(time >> 5 & 63, 59), "second": mini((time & 31) * 2, 59)}) + (maxi(day & 31, 1) - 1) * 86400 - _bias()

static func _bias() -> int:
	return int(Time.get_time_zone_from_system().bias) * 60

# Un fichier du zip, morceau par morceau : each.call(morceau) -> bool. Un deflate est ce qu'il y a dans un gzip : avec son début et sa fin, le moteur vérifie aussi la
# somme de contrôle. Un fichier pas compressé passe par le même chemin, en blocs « tels quels ».
static func _read_one(zip: FileAccess, item: Dictionary, each: Callable, stop: Callable) -> String:
	zip.seek(item.offset)
	var head := zip.get_buffer(30)
	if head.size() < 30 or head.decode_u32(0) != LOCAL:
		return BROKEN
	zip.seek(item.offset + 30 + head.decode_u16(26) + head.decode_u16(28))
	if item.size == 0:
		return "" if item.crc == 0 else BROKEN
	var as_is: bool = item.packed_as == 0
	if as_is and item.packed != item.size:
		return BROKEN
	var gzip := StreamPeerGZIP.new()
	gzip.start_decompression(false, clampi(item.size + 4096, 8192, PIECE * 4))
	var pending := PackedByteArray([0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 255])
	var left: int = item.packed
	var written := 0
	while left > 0 or not pending.is_empty():
		if stop.is_valid() and stop.call():
			return STOPPED
		if pending.is_empty():
			pending = zip.get_buffer(mini(left, 65535 if as_is else PIECE))
			if pending.is_empty():
				return BROKEN
			left -= pending.size()
			if as_is:
				var block := PackedByteArray([1 if left == 0 else 0, 0, 0, 0, 0])
				block.encode_u16(1, pending.size())
				block.encode_u16(3, pending.size() ^ 0xffff)
				pending = block + pending
			if left == 0:
				var end := pending.size()
				pending.resize(end + 8)
				pending.encode_u32(end, item.crc)
				pending.encode_u32(end + 4, item.size & FULL)
		var sent := gzip.put_partial_data(pending)
		var data: PackedByteArray = gzip.get_partial_data(gzip.get_available_bytes())[1]
		if sent[0] != OK or (sent[1] == 0 and data.is_empty()):
			return BROKEN
		pending = pending.slice(sent[1])
		written += data.size()
		if written > item.size:
			return BROKEN
		if not data.is_empty() and not each.call(data):
			return NOT_WRITTEN % item.name
	return "" if written == item.size else BROKEN

# Dans un fil. Tout dans « to », un dossier déjà fait où aucun de ces noms n'est pris, avec les dates des fichiers et des dossiers. progress.call(fait, total), en octets ;
# stop() -> bool l'arrête. "" : tout y est, relu ; sinon pourquoi (ce qui est déjà dans « to » est à effacer par celui qui l'a demandé).
static func unpack(zip: String, to: String, progress := Callable(), stop := Callable()) -> String:
	if not to.is_absolute_path() or to.contains("://") or not DirAccess.dir_exists_absolute(to):
		return NOT_WRITTEN % to.get_file()
	var found := look(zip)
	if not found.why.is_empty():
		return found.why
	for item: Dictionary in found.files:
		if Folders.wide(to.path_join(item.name)) > Folders.DEEPEST:
			return TOO_LONG % item.name.get_file()
	for name: String in found.folders:
		if not Files.make_dirs(to.path_join(name)):
			return (TOO_LONG if Folders.wide(to.path_join(name)) > Folders.DEEPEST else NOT_WRITTEN) % name.get_file()
	var file := Files.open_read(zip)
	if file == null:
		return USED
	var dates := PackedStringArray()
	var done := {"bytes": 0}
	for item: Dictionary in found.files:
		var path := to.path_join(item.name)
		if FileAccess.file_exists(path) or not Files.make_dirs(path.get_base_dir()):
			return NOT_WRITTEN % item.name
		var out := FileAccess.open(path, FileAccess.WRITE)
		if out == null:
			return NOT_WRITTEN % item.name
		var sum := HashingContext.new()
		sum.start(HashingContext.HASH_MD5)
		var wrong := _read_one(file, item, func(data: PackedByteArray) -> bool:
			sum.update(data)
			done.bytes += data.size()
			if progress.is_valid():
				progress.call(done.bytes, found.size)
			return out.store_buffer(data)
		, stop)
		out.flush()
		out.close()
		if not wrong.is_empty():
			return wrong
		if FileAccess.get_size(path) != item.size or FileAccess.get_md5(path) != sum.finish().hex_encode():
			return NOT_WRITTEN % item.name
		if item.date > 0:
			dates.append("%d\t%s" % [item.date, path])
	# Les dossiers à la fin : y poser un fichier change leur date. « Réparer » s'en sert pour savoir laquelle de deux moitiés est la plus récente.
	for name: String in found.dates:
		dates.append("%d\t%s" % [found.dates[name], to.path_join(name)])
	put_dates(to, dates)
	return STOPPED if stop.is_valid() and stop.call() else ""

# Le moteur ne sait pas donner une date à un fichier. Un seul programme pour toutes ; les adresses sont lues dans un fichier (dans « home », le temps qu'il faut),
# jamais comme une commande. dates : « secondes, tabulation, adresse ».
static func put_dates(home: String, dates: PackedStringArray) -> void:
	if dates.is_empty() or not OS.has_feature("windows"):
		return
	var list := home.path_join(".dates-%d.txt" % OS.get_process_id())
	var file := FileAccess.open(list, FileAccess.WRITE)
	if file == null:
		return
	file.store_string("\n".join(dates))
	file.close()
	OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "foreach ($line in [IO.File]::ReadAllLines('%s')) { $each = $line.Split([char]9); try { $date = [DateTimeOffset]::FromUnixTimeSeconds([long]$each[0]).UtcDateTime; if ([IO.Directory]::Exists($each[1])) { [IO.Directory]::SetLastWriteTimeUtc($each[1], $date) } else { [IO.File]::SetLastWriteTimeUtc($each[1], $date) } } catch { } }" % _quoted(list)])
	DirAccess.remove_absolute(list)

# Dans un texte de PowerShell. Il le ferme aussi avec une apostrophe courbe : « l’été » arrêterait la commande, et un zip au nom piégé en lancerait une autre.
static func _quoted(text: String) -> String:
	for mark in "'‘’‚‛":
		text = text.replace(mark, mark + mark)
	return text

# Dans un fil. "" : tout s'y relit, avec ses sommes de contrôle ; sinon pourquoi.
static func whole(zip: String, stop := Callable()) -> String:
	var found := look(zip)
	var file := Files.open_read(zip) if found.why.is_empty() else null
	if file == null:
		return USED if found.why.is_empty() else found.why
	for item: Dictionary in found.files:
		var wrong := _read_one(file, item, func(_data: PackedByteArray) -> bool: return true, stop)
		if not wrong.is_empty():
			return wrong
	return ""

# Dans un fil. "" : ce zip contient exactement les fichiers de ce dossier, relus un par un ; skipped : des noms, juste dans ce dossier, qui n'y sont pas.
static func same(zip: String, from: String, skipped := [], progress := Callable(), stop := Callable()) -> String:
	var found := look(zip)
	if not found.why.is_empty():
		return found.why
	var there := _all_in(from, skipped)
	if there.files.size() != found.files.size() or there.folders.size() != found.folders.size():
		return BROKEN
	var file := Files.open_read(zip)
	if file == null:
		return USED
	var done := {"bytes": 0}
	for item: Dictionary in found.files:
		var sum := HashingContext.new()
		sum.start(HashingContext.HASH_MD5)
		var wrong := _read_one(file, item, func(data: PackedByteArray) -> bool:
			sum.update(data)
			done.bytes += data.size()
			if progress.is_valid():
				progress.call(done.bytes, found.size)
			return true
		, stop)
		if not wrong.is_empty():
			return wrong
		if FileAccess.get_md5(from.path_join(item.name)) != sum.finish().hex_encode():
			return BROKEN
	return ""

# --- Écrire ---

# Tous les fichiers et dossiers de « from », leurs adresses à partir de lui.
static func _all_in(from: String, skipped: Array, inside := "", found := {"files": [], "folders": []}) -> Dictionary:
	var here := from.path_join(inside) if not inside.is_empty() else from
	for name: String in Folders.names_in(here, true):
		if not (inside.is_empty() and name in skipped):
			found.files.append(inside.path_join(name))
	for name: String in Folders.names_in(here):
		if not (inside.is_empty() and name in skipped):
			found.folders.append(inside.path_join(name))
			_all_in(from, skipped, inside.path_join(name), found)
	return found

# Dans un fil. Tout ce qui est dans « from » (sans lien : un brouillon de backup.gd), sauf skipped. zip : une adresse libre. dates : {adresse dans le zip: secondes} ; sans
# elle, celle du fichier ; tout ce qu'elles nomment doit y être. "" : écrit (à relire : same) ; sinon pourquoi, et le zip commencé est à effacer.
static func pack(from: String, zip: String, dates := {}, skipped := [], progress := Callable(), stop := Callable()) -> String:
	if not zip.is_absolute_path() or zip.contains("://") or FileAccess.file_exists(zip):
		return NOT_WRITTEN % zip.get_file()
	var found := _all_in(from, skipped)
	# Un antivirus peut en enlever un au dernier moment : same, qui regarde le même dossier, ne le verrait pas.
	var there := {}
	for name: String in found.folders + found.files:
		there[name] = true
	for name: String in dates:
		if not there.has(name):
			return NOT_READ % name
	var total := 0
	for name: String in found.files:
		total += maxi(FileAccess.get_size(from.path_join(name)), 0)
	var out := FileAccess.open(zip, FileAccess.WRITE)
	if out == null:
		return NOT_WRITTEN % zip.get_file()
	var list := []
	var done := 0
	for name: String in found.folders + found.files:
		if stop.is_valid() and stop.call():
			return STOPPED
		var path := from.path_join(name)
		var is_folder: bool = list.size() < found.folders.size()
		var data := PackedByteArray()
		if not is_folder:
			var size := FileAccess.get_size(path)
			if size > BIGGEST:
				return TOO_BIG % name.get_file()
			data = FileAccess.get_file_as_bytes(path)
			if data.size() != size:
				return NOT_READ % name
		var item := {"name": (name + ("/" if is_folder else "")).to_utf8_buffer(), "date": int(dates.get(name, FileAccess.get_modified_time(path))), "size": data.size(), "crc": 0, "packed_as": 0,
			"offset": out.get_position(), "folder": is_folder}
		if not data.is_empty():
			# Un gzip : 10 octets de début, le deflate, puis la somme de contrôle et la taille.
			var gzip := data.compress(FileAccess.COMPRESSION_GZIP)
			if gzip.size() < 18:
				return NOT_READ % name
			item.crc = gzip.decode_u32(gzip.size() - 8)
			if gzip.size() - 18 < data.size():
				item.packed_as = 8
				data = gzip.slice(10, gzip.size() - 8)
		item.packed = data.size()
		if not out.store_buffer(_head(item, false)) or (not data.is_empty() and not out.store_buffer(data)):
			return NOT_WRITTEN % name
		list.append(item)
		done += item.size
		if progress.is_valid():
			progress.call(done, total)
	var start := out.get_position()
	for item: Dictionary in list:
		if not out.store_buffer(_head(item, true)):
			return NOT_WRITTEN % zip.get_file()
	if not out.store_buffer(_end(list.size(), start, out.get_position())):
		return NOT_WRITTEN % zip.get_file()
	var length := out.get_position()
	out.flush()
	var well := out.get_error() == OK
	out.close()
	return "" if well and FileAccess.get_size(zip) == length else NOT_WRITTEN % zip.get_file()

# Ce qu'il y a devant un fichier, et sa ligne dans la liste de la fin : presque la même chose.
static func _head(item: Dictionary, listed: bool) -> PackedByteArray:
	var far: bool = listed and item.offset >= FULL
	var extra := PackedByteArray()
	extra.resize(9)
	extra.encode_u16(0, 0x5455)
	extra.encode_u16(2, 5)
	extra.encode_u8(4, 1)
	extra.encode_u32(5, clampi(item.date, 0, FULL))
	if far:
		extra.resize(21)
		extra.encode_u16(9, 0x0001)
		extra.encode_u16(11, 8)
		extra.encode_u64(13, item.offset)
	var made := Time.get_datetime_dict_from_unix_time(clampi(item.date + _bias(), 315532800, 4354819199))
	var head := PackedByteArray()
	head.resize(46 if listed else 30)
	head.encode_u32(0, ENTRY if listed else LOCAL)
	# La suite est la même, deux octets plus loin dans la liste : « fait par ».
	var at := 4
	if listed:
		head.encode_u16(4, 45)
		at = 6
	head.encode_u16(at, 45 if far else 20)
	head.encode_u16(at + 2, UTF_8)
	head.encode_u16(at + 4, item.packed_as)
	head.encode_u16(at + 6, made.hour << 11 | made.minute << 5 | made.second >> 1)
	head.encode_u16(at + 8, made.year - 1980 << 9 | made.month << 5 | made.day)
	head.encode_u32(at + 10, item.crc)
	head.encode_u32(at + 14, item.packed)
	head.encode_u32(at + 18, item.size)
	head.encode_u16(at + 22, item.name.size())
	head.encode_u16(at + 24, extra.size())
	if listed:
		head.encode_u32(38, 16 if item.folder else 0)
		head.encode_u32(42, FULL if far else item.offset)
	return head + item.name + extra

static func _end(count: int, start: int, end: int) -> PackedByteArray:
	var result := PackedByteArray()
	if count >= 0xffff or start >= FULL or end - start >= FULL:
		result.resize(76)
		result.encode_u32(0, END_64)
		result.encode_u64(4, 44)
		result.encode_u16(12, 45)
		result.encode_u16(14, 45)
		result.encode_u64(24, count)
		result.encode_u64(32, count)
		result.encode_u64(40, end - start)
		result.encode_u64(48, start)
		result.encode_u32(56, PLACE_64)
		result.encode_u64(64, end)
		result.encode_u32(72, 1)
	var last := PackedByteArray()
	last.resize(22)
	last.encode_u32(0, END)
	last.encode_u16(8, mini(count, 0xffff))
	last.encode_u16(10, mini(count, 0xffff))
	last.encode_u32(12, mini(end - start, FULL))
	last.encode_u32(16, mini(start, FULL))
	return result + last
