class_name StylusViewSettings
extends RefCounted

## How the stylus is drawn on the glasses: the model's size and its preview position (used
## before plane detection, when the tip tracker is not running), and the tracked ray's
## offset and thickness. Tuned in Luminex Stylus View Calibrate and used by every app.
## Saved on the Pi under user://, so deploys never overwrite it. Kept apart from
## GlassesCalibration, whose values are tuned by eye for planes and displaced the stylus.

## Per camera (see Cameras.user_file): the ray offset depends on where the tracking camera sits.
static func save_path() -> String:
	return Cameras.user_file("stylus_view")

static var _shared: StylusViewSettings

## Model size relative to the real stylus; at full size it mostly falls outside the
## glasses' narrow view. Scaled about the tip, so the tip and ray stay put.
var model_scale: float = 0.6
## Where the model is held before plane detection, relative to the eyes (metres; x right,
## y up, z backwards).
var preview_offset := Vector3(0.0, -0.03, -0.35)
## RGB camera position used to place the tracked tip, and so the ray (same axes).
## Measured default: centred, 30 mm above and 20 mm in front of the eyes.
var ray_offset := Vector3(0.0, 0.03, -0.02)
## Ray radius in metres; the eye cameras' narrow FOV magnifies it.
var ray_thickness: float = 0.0015


## The settings every node shares, loaded on first use.
static func shared() -> StylusViewSettings:
	if _shared == null:
		_shared = load_or_default()
	return _shared


func save() -> bool:
	var file := FileAccess.open(save_path(), FileAccess.WRITE)
	if file == null:
		push_error("Could not save stylus view settings to " + save_path())
		return false
	file.store_string(JSON.stringify({
		"model_scale": model_scale,
		"preview_offset": _to_array(preview_offset),
		"ray_offset": _to_array(ray_offset),
		"ray_thickness": ray_thickness,
	}, "  "))
	print("Stylus view settings saved to ", ProjectSettings.globalize_path(save_path()))
	return true


static func load_or_default() -> StylusViewSettings:
	var settings := StylusViewSettings.new()
	if not FileAccess.file_exists(save_path()):
		print("No saved stylus view settings; using defaults")
		return settings
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path()))
	if not data is Dictionary:
		push_error("Unreadable stylus view settings " + save_path() + "; using defaults")
		return settings
	settings.model_scale = data.get("model_scale", settings.model_scale)
	settings.preview_offset = _to_vector(data.get("preview_offset"), settings.preview_offset)
	settings.ray_offset = _to_vector(data.get("ray_offset"), settings.ray_offset)
	settings.ray_thickness = data.get("ray_thickness", settings.ray_thickness)
	print("Loaded stylus view settings from ", ProjectSettings.globalize_path(save_path()))
	return settings


static func _to_array(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _to_vector(value: Variant, fallback: Vector3) -> Vector3:
	if value is Array and value.size() == 3:
		return Vector3(value[0], value[1], value[2])
	return fallback
