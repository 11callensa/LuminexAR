class_name RayTuner
extends Node

## Luminex Stylus View Calibrate, mock plane scene: line the stylus ray up with the real
## stylus tip, independently of the model settings from the earlier screens.
##   Up/Down, Left/Right: shift the ray (2 mm a press, Shift = 10 mm)
##   [ / ]: thinner/thicker   ·   Enter: save

const STEP := 0.002
const SHIFT_STEP := 0.01
const THICKNESS_STEP := 0.00025
const THICKNESS_RANGE := Vector2(0.0005, 0.01)

var ray: Node
var panel: TuningPanel


func setup(stylus_ray: Node, ui_root: Node) -> void:
	ray = stylus_ray
	panel = TuningPanel.new()
	panel.setup("Stylus ray",
		"Arrows shift  ·  [ / ] thinner/thicker  ·  Shift bigger steps  ·  Enter save",
		ui_root)
	_refresh()


func _exit_tree() -> void:
	if is_instance_valid(panel):
		panel.queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	var view := StylusViewSettings.shared()
	var step := SHIFT_STEP if event.shift_pressed else STEP
	match event.physical_keycode:
		KEY_UP: view.ray_offset.y += step
		KEY_DOWN: view.ray_offset.y -= step
		KEY_RIGHT: view.ray_offset.x += step
		KEY_LEFT: view.ray_offset.x -= step
		KEY_BRACKETLEFT: _set_thickness(view.ray_thickness - THICKNESS_STEP)
		KEY_BRACKETRIGHT: _set_thickness(view.ray_thickness + THICKNESS_STEP)
		KEY_ENTER, KEY_KP_ENTER:
			panel.flash("Saved ✓" if view.save() else "Could not save — see logs/glasses.log")
			print("Stylus ray saved: ", _values_text().replace("\n", "  "))
			return
		_:
			return
	_refresh()


func _set_thickness(radius: float) -> void:
	var view := StylusViewSettings.shared()
	view.ray_thickness = clampf(radius, THICKNESS_RANGE.x, THICKNESS_RANGE.y)
	ray.apply_thickness()


func _refresh() -> void:
	panel.show_values(_values_text())


func _values_text() -> String:
	var view := StylusViewSettings.shared()
	var o := view.ray_offset * 1000.0
	return "Shift   right %+.0f mm   up %+.0f mm\nThickness %.1f mm" % [o.x, o.y, view.ray_thickness * 2000.0]
