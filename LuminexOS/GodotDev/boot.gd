extends Node

## Entry scene: opens Luminex Camera Calibrate (CameraCalibrate.tscn) when launched with
## the --camera-calibrate user argument, otherwise Main.tscn (Luminex Glasses, and Luminex
## Stylus View Calibrate via its own argument). Godot release exports ignore scene paths
## given on the command line, so the choice is made here.

const MAIN_SCENE := "res://Main.tscn"
const CAMERA_CALIBRATE_SCENE := "res://CameraCalibrate.tscn"


func _ready() -> void:
	var calibrate := OS.get_cmdline_user_args().has("--camera-calibrate")
	var scene := CAMERA_CALIBRATE_SCENE if calibrate else MAIN_SCENE
	get_tree().change_scene_to_file.call_deferred(scene)
