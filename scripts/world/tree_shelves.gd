extends "res://scripts/world/world_shelves.gd"
# Mes mondes dans une instance (0.1.3.4, #441) : de vrais dossiers (world_tree.gd) à la place des trois listes. Tout y est dans une seule liste, « default » : ce qui
# demande « dans quelle liste, quel dossier, quelle version ? » marche ainsi des deux côtés.
const WorldTree = preload("res://scripts/world/world_tree.gd")

var tree: WorldTree

func _init(worlds: WorldTree) -> void:
	tree = worlds
	catalogs = {"default": worlds}

func list_of(id: String) -> String:
	return "" if tree.find_world(id).is_empty() else "default"

func folder_of(id: String) -> String:
	return tree.shown_place(tree.places.get(id, ""))

func worlds_in(_list: String, folder: String) -> Array:
	return tree.worlds_in(folder)

func shown_in(list: String) -> Array:
	return tree.worlds if list == "default" else []

func future_worlds() -> Array:
	return tree.blocked.filter(func(each: Dictionary) -> bool: return each.why == "future").map(func(each: Dictionary) -> Dictionary: return {"list": "default", "item": {"id": each.id, "name": each.name}})

func removed_in(list: String) -> Array:
	return Copies.removed_from(tree.data, tree.worlds.map(func(item: Dictionary) -> String: return item.id) + tree.blocked.map(func(each: Dictionary) -> String: return each.id)) if list == "default" else []

func create_folder(_list: String, raw_name: String) -> bool:
	return _said(not tree.create_folder("", raw_name).is_empty())

func delete_folder(_list: String, folder: String) -> bool:
	return _said(tree.delete_folder(folder))

func put_in_folder(id: String, folder: String) -> bool:
	return _said(tree.put(id, folder))

func move_world(id: String, _to: String) -> bool:
	return _said(tree.put(id, ""))

func auto_secure() -> int:
	var count := tree.tidy_old(is_old)
	last_error = tree.last_error
	return count

func _said(ok: bool) -> bool:
	last_error = "" if ok else tree.last_error
	return ok
