class_name TuningPanel
extends PanelContainer

## A head-locked panel showing live-tuned values and the keys that change them, used by
## the Luminex Stylus View Calibrate tuners.

const FONT_SIZE := 28
const TITLE_COLOR := Color(1, 0.85, 0.1)
const MESSAGE_SECONDS := 1.5

var _values: Label
var _hint: Label
var _hint_text := ""


func setup(title: String, hint: String, ui_root: Node) -> void:
	position = Vector2(60, 60)
	var box := VBoxContainer.new()
	add_child(box)
	box.add_child(_make_label(title, TITLE_COLOR))
	_values = _make_label("", Color.WHITE)
	box.add_child(_values)
	_hint_text = hint
	_hint = _make_label(hint, Color(1, 1, 1, 0.8))
	box.add_child(_hint)
	ui_root.add_child(self)


func show_values(text: String) -> void:
	_values.text = text


## Shows a short message (e.g. "Saved ✓") in place of the key hint.
func flash(message: String) -> void:
	_hint.text = message
	await get_tree().create_timer(MESSAGE_SECONDS).timeout
	if is_instance_valid(_hint):
		_hint.text = _hint_text


func _make_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	return label
