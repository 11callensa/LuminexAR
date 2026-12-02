class_name Services

## Starts and stops the Pi-side sensor services that the Luminex apps (Luminex Glasses and
## the calibration apps) rely on. Paths are relative to the repo root, because the exported
## app runs from inside the repo checkout on the Pi.

const PYTHON := ".venv/bin/python3"
const STYLUS_SCRIPTS_DIR := "LuminexScripts/Stylus/"
const HEAD_TRACKER := "LuminexScripts/Head_Tracker/build/xrealAirHeadTracker"
const CAPE := "LuminexScripts/Depth_Camera/CAPE_depth/build/cape_tof"


static func launch_head_tracker() -> int:
	return launch_native(HEAD_TRACKER, [Protocol.host(), str(Protocol.port("head_orientation"))])


static func launch_cape() -> int:
	return launch_native(CAPE, ["--headless", "--udp-host", Protocol.host(),
		"--udp-port", str(Protocol.port("planes"))])


static func launch_stylus_receiver() -> int:
	return launch_python(STYLUS_SCRIPTS_DIR + "stylus_receiver.py")


static func launch_stylus_tracker() -> int:
	return launch_python(STYLUS_SCRIPTS_DIR + "stylus_tracker.py")


## Runs a repo Python script with the repo's .venv interpreter; returns the pid or -1.
static func launch_python(script: String) -> int:
	return _report(OS.create_process(_path(PYTHON), [_path(script)], false), script)


## Runs a repo executable; returns the pid or -1.
static func launch_native(executable: String, args: PackedStringArray = []) -> int:
	return _report(OS.create_process(_path(executable), args, false), executable)


## Stops a launched service: SIGTERM lets it shut down cleanly, SIGKILL (force) does not.
static func kill(pid: int, force: bool = true) -> void:
	if pid == -1:
		return
	OS.execute("kill", ["-9" if force else "-15", str(pid)])


static func _path(relative: String) -> String:
	return Repo.root().path_join(relative)


static func _report(pid: int, what: String) -> int:
	if pid == -1:
		print("Failed to launch ", what)
	else:
		print("Launched ", what, " (pid ", pid, ")")
	return pid
