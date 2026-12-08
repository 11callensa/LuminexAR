extends Node

## Luminex Arducam Calibrate: a separate, stylus-free app for lining the glasses' virtual planes up
## with real surfaces. Only head tracking and CAPE plane detection run; the stylus services
## are never started. The result is saved for both apps (see GlassesCalibration).
##   Space: set "straight ahead" (again at any time, e.g. after drift)
##   Then the alignment panel's keys; Esc (or Alt+F4) quits.

@export var head_anchor: Node3D
@export var ui_root: CanvasLayer

const PROMPT := "Glasses alignment\n\nLook straight ahead at a wall or corner,\nthen press Space."
const PROMPT_FONT_SIZE := 40

var head_tracker_pid := -1
var cape_pid := -1
var alignment: AlignmentCalibration
var prompt: Label


func _ready() -> void:
	GlassesScreen.move_window_to_glasses(get_window())
	head_tracker_pid = Services.launch_head_tracker()
	cape_pid = Services.launch_cape(head_anchor.calibration.disparity_shift)
	prompt = _make_prompt()
	get_tree().root.close_requested.connect(_quit)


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


func _quit() -> void:
	Services.kill(cape_pid, false)
	Services.kill(head_tracker_pid)
	get_tree().quit()


func _make_prompt() -> Label:
	var label := Label.new()
	label.text = PROMPT
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", PROMPT_FONT_SIZE)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	ui_root.add_child(label)
	return label
