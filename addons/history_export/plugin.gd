@tool
extends EditorPlugin

var history_exporter := preload("res://addons/history_export/history_exporter.gd").new()
var start_exporter := preload("res://addons/demarrage_windows/exporter.gd").new()

func _enter_tree() -> void:
	add_export_plugin(history_exporter)
	add_export_plugin(start_exporter)

func _exit_tree() -> void:
	remove_export_plugin(history_exporter)
	remove_export_plugin(start_exporter)
