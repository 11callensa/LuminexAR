extends Node

## Entry scene: opens Luminex Glasses (Main.tscn), or Luminex Calibrate (Calibrate.tscn)
## when launched with the --calibrate user argument. Godot release exports ignore scene
## paths given on the command line, so the choice is made here.

const MAIN_SCENE := "res://Main.tscn"
const CALIBRATE_SCENE := "res://Calibrate.tscn"


func _ready() -> void:
	var scene := CALIBRATE_SCENE if OS.get_cmdline_user_args().has("--calibrate") else MAIN_SCENE
	get_tree().change_scene_to_file.call_deferred(scene)
