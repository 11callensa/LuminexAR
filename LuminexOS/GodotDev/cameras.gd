class_name Cameras

## Which camera setup this branch uses, from shared/cameras.json ("depth_camera"):
## "arducam" (Arducam ToF + 8MP USB RGB camera) or "r200" (Intel RealSense R200).
## Calibration files and CAPE's camera option follow it, so switching branches switches
## cameras without one camera's calibration overwriting the other's.

static var _data: Dictionary = {}


static func depth_camera() -> String:
	return _load().get("depth_camera", "arducam")


static func is_r200() -> bool:
	return depth_camera() == "r200"


## Name shown to the user, e.g. in "Luminex RealSense Calibrate".
static func display_name() -> String:
	return "RealSense" if is_r200() else "Arducam"


## A per-camera user:// file: the Arducam keeps the original names, other cameras add a
## suffix (glasses_calibration.json -> glasses_calibration_r200.json).
static func user_file(base_name: String) -> String:
	if depth_camera() == "arducam":
		return "user://%s.json" % base_name
	return "user://%s_%s.json" % [base_name, depth_camera()]


static func _load() -> Dictionary:
	if _data.is_empty():
		var path := Repo.root().path_join("shared/cameras.json")
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("Could not read " + path)
	return _data
