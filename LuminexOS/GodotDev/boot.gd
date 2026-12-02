extends Node

## Entry scene: opens Luminex Arducam Calibrate (ArducamCalibrate.tscn) when launched with
## the --arducam-calibrate user argument, otherwise Main.tscn (Luminex Glasses, and Luminex
## Stylus View Calibrate via its own argument). Godot release exports ignore scene paths
## given on the command line, so the choice is made here.

const MAIN_SCENE := "res://Main.tscn"
const ARDUCAM_CALIBRATE_SCENE := "res://ArducamCalibrate.tscn"


func _ready() -> void:
	var arducam := OS.get_cmdline_user_args().has("--arducam-calibrate")
	var scene := ARDUCAM_CALIBRATE_SCENE if arducam else MAIN_SCENE
	get_tree().change_scene_to_file.call_deferred(scene)
