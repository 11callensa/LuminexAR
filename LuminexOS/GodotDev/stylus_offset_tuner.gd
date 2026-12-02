class_name StylusOffsetTuner
extends Node

## Live keyboard tuning of where the stylus is drawn, in Luminex Glasses, so the virtual
## ray can be lined up with the real stylus tip. It only changes the stylus's own camera
## offset (GlassesCalibration.stylus_camera_offset); planes are unaffected.
##   Up/Down = up/down, Left/Right = left/right, Page Up/Page Down = further/closer
##   (2 mm a press, Shift = 10 mm); Enter saves for every later launch.

const STEP := 0.002
const SHIFT_STEP := 0.01
const LABEL_SECONDS := 3.0
const FONT_SIZE := 30

var head_anchor: Node3D
var _label: Label
var _hide_at := 0.0


func setup(anchor: Node3D, ui_root: Node) -> void:
	head_anchor = anchor
	_label = Label.new()
	_label.position = Vector2(60, 60)
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.visible = false
	ui_root.add_child(_label)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	var step := SHIFT_STEP if event.shift_pressed else STEP
	var nudge := Vector3.ZERO
	match event.physical_keycode:
		KEY_UP: nudge.y = step
		KEY_DOWN: nudge.y = -step
		KEY_RIGHT: nudge.x = step
		KEY_LEFT: nudge.x = -step
		KEY_PAGEUP: nudge.z = -step  # further away (Godot's -z is forward)
		KEY_PAGEDOWN: nudge.z = step
		KEY_ENTER, KEY_KP_ENTER:
			_show("Saved ✓  " + _offset_text() if head_anchor.calibration.save() else "Could not save — see logs/glasses.log")
			print("Stylus offset saved: ", _offset_text())
			return
		_:
			return
	head_anchor.calibration.stylus_camera_offset += nudge
	_show(_offset_text() + "   (Enter saves)")


func _process(_delta: float) -> void:
	if _label and _label.visible and Time.get_ticks_msec() / 1000.0 > _hide_at:
		_label.visible = false


func _offset_text() -> String:
	var o: Vector3 = head_anchor.calibration.stylus_camera_offset * 1000.0
	return "Stylus offset   right %+.0f mm   up %+.0f mm   back %+.0f mm" % [o.x, o.y, o.z]


func _show(text: String) -> void:
	_label.text = text
	_label.visible = true
	_hide_at = Time.get_ticks_msec() / 1000.0 + LABEL_SECONDS
