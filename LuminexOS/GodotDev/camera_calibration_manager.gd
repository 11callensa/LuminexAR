extends Node

## Luminex Camera Calibrate ("Luminex RealSense Calibrate" or "Luminex Arducam Calibrate",
## after the branch's camera): a separate, stylus-free app for lining the glasses' virtual
## planes up with real surfaces. Only head tracking and CAPE plane detection run; the stylus
## services are never started. The result is saved for this camera (see GlassesCalibration)
## and used by every app.
##   Space: set "straight ahead" (again at any time, e.g. after drift)
##   Then the alignment panel's keys; Esc (or Alt+F4) quits.

@export var head_anchor: Node3D
@export var ui_root: CanvasLayer

const PROMPT := "%s alignment\n\nLook straight ahead at a wall or corner,\nthen press Space."
const PROMPT_FONT_SIZE := 40
## A depth range change restarts CAPE; waiting lets the old process release the camera and
## turns a burst of key presses into one restart.
const CAPE_RESTART_DELAY := 0.6

var head_tracker_pid := -1
var cape_pid := -1
var alignment: AlignmentCalibration
var prompt: Label
var _cape_restart: Timer


func _ready() -> void:
	GlassesScreen.move_window_to_glasses(get_window())
	head_tracker_pid = Services.launch_head_tracker()
	cape_pid = Services.launch_cape(head_anchor.calibration.disparity_shift)
	prompt = _make_prompt()
	get_tree().root.close_requested.connect(_quit)
	_cape_restart = Timer.new()
	_cape_restart.one_shot = true
	_cape_restart.wait_time = CAPE_RESTART_DELAY
	_cape_restart.timeout.connect(_restart_cape)
	add_child(_cape_restart)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_SPACE:
			_set_straight_ahead()
		KEY_ESCAPE:
			_quit()


func _set_straight_ahead() -> void:
	head_anchor.calibrate_head()
	prompt.visible = false
	if alignment == null:
		alignment = AlignmentCalibration.new()
		add_child(alignment)
		alignment.start(head_anchor, ui_root)
		alignment.depth_range_changed.connect(_on_depth_range_changed)


func _on_depth_range_changed(_disparity_shift: int) -> void:
	Services.kill(cape_pid, false)
	cape_pid = -1
	_cape_restart.start()


func _restart_cape() -> void:
	cape_pid = Services.launch_cape(head_anchor.calibration.disparity_shift)


func _quit() -> void:
	Services.kill(cape_pid, false)
	Services.kill(head_tracker_pid)
	get_tree().quit()


func _make_prompt() -> Label:
	var label := Label.new()
	label.text = PROMPT % Cameras.display_name()
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", PROMPT_FONT_SIZE)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	ui_root.add_child(label)
	return label
