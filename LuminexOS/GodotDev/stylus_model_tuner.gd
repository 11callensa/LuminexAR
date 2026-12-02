class_name StylusModelTuner
extends Node

## Luminex Stylus View Calibrate, before plane detection: size and position the stylus model
## held in front of the eyes during the stylus calibration screens.
##   Arrows: move up/down/left/right   ·   Page Up/Page Down: further/closer
##   (5 mm a press, Shift = 20 mm)   ·   + / -: size   ·   Enter: save

const MOVE_STEP := 0.005
const SHIFT_MOVE_STEP := 0.02
const SCALE_STEP := 0.05
const SCALE_RANGE := Vector2(0.1, 1.5)

var stylus: Node3D
var panel: TuningPanel


func setup(target: Node3D, ui_root: Node) -> void:
	stylus = target
	panel = TuningPanel.new()
	panel.setup("Stylus model",
		"Arrows move  ·  Page Up/Down further/closer  ·  +/- size  ·  Shift bigger steps  ·  Enter save",
		ui_root)
	_refresh()


## The panel and keys only apply while the stylus calibration screens are showing.
func set_active(active: bool) -> void:
	panel.visible = active


func _exit_tree() -> void:
	if is_instance_valid(panel):
		panel.queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if not panel.visible or not (event is InputEventKey and event.pressed):
		return
	var view: StylusViewSettings = stylus.view
	var step := SHIFT_MOVE_STEP if event.shift_pressed else MOVE_STEP
	match event.physical_keycode:
		KEY_UP: view.preview_offset.y += step
		KEY_DOWN: view.preview_offset.y -= step
		KEY_RIGHT: view.preview_offset.x += step
		KEY_LEFT: view.preview_offset.x -= step
		KEY_PAGEUP: view.preview_offset.z -= step  # further away (Godot's -z is forward)
		KEY_PAGEDOWN: view.preview_offset.z += step
		KEY_EQUAL, KEY_KP_ADD: _set_scale(view.model_scale + SCALE_STEP)
		KEY_MINUS, KEY_KP_SUBTRACT: _set_scale(view.model_scale - SCALE_STEP)
		KEY_ENTER, KEY_KP_ENTER:
			panel.flash("Saved ✓" if view.save() else "Could not save — see logs/glasses.log")
			print("Stylus model saved: ", _values_text().replace("\n", "  "))
			return
		_:
			return
	_refresh()


func _set_scale(value: float) -> void:
	stylus.view.model_scale = clampf(snappedf(value, SCALE_STEP), SCALE_RANGE.x, SCALE_RANGE.y)
	stylus.apply_model_scale()


func _refresh() -> void:
	panel.show_values(_values_text())


func _values_text() -> String:
	var view: StylusViewSettings = stylus.view
	var o := view.preview_offset * 1000.0
	return "Size %.0f%%\nPosition   right %+.0f mm   up %+.0f mm   distance %.0f mm" % [
		view.model_scale * 100.0, o.x, o.y, -o.z]
