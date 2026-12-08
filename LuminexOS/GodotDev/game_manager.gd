extends Node

@export var loading_panel: Control
@export var calibration_panel: Control
@export var plane_selection_panel: Control
@export var workspace: Node3D
@export var stylus: Node3D
@export var sensor_calibration_panel: Control
@export var udp_receiver: Node

@export var glasses_calibration_panel: Control
@export var head_anchor: Node
@export var plane_visualiser: Node
@export var plane_drawing_controller: Node

@export var stylus_ray: Node

@export var calibration_enabled: bool = false
## Plane detection normally shows only the ray; tick to also draw the stylus model.
@export var show_debug_stylus_in_plane_selection: bool = false

@export var fade_duration: float = 0.01
@export var calibration_hold_time: float = 1.0

var _connected: bool = false
## Seconds between starting CAPE and the stylus tracker (see _start_tracker_after_cape).
const TRACKER_START_DELAY := 2.0

## Launched as Luminex Stylus View Calibrate: the same start-up screens, with the stylus
## model's size and position tunable, then a mock plane (no depth camera) for tuning the ray.
var stylus_view_mode: bool = OS.get_cmdline_user_args().has("--stylus-view-calibrate")
var model_tuner: StylusModelTuner
var mock_plane: MockPlane
var ray_tuner: RayTuner

var stylus_receiver_pid: int = -1
var stylus_tracker_pid: int = -1
var cape_pid: int = -1
var head_tracker_pid: int = -1

func _ready():
	GlassesScreen.move_window_to_glasses(get_window())

	stylus_receiver_pid = Services.launch_stylus_receiver()
	head_tracker_pid = Services.launch_head_tracker()

	loading_panel.visible = true
	loading_panel.modulate.a = 1.0
	calibration_panel.visible = false
	plane_selection_panel.visible = false
	stylus_ray.set_ray_visible(false)

	sensor_calibration_panel.visible = false
	glasses_calibration_panel.visible = false        # ADD THIS LINE

	udp_receiver.state_received.connect(_on_state_received)
	stylus.calibrated.connect(_on_calibrated)
	plane_visualiser.plane_frozen.connect(_on_plane_frozen)
	
	workspace.visible = false

	get_tree().root.close_requested.connect(_on_app_closing)

	if stylus_view_mode:
		_start_model_tuning()


func _on_state_received(rotation: Quaternion, wheel: int, wheel_click: bool, mode_button: bool):
	if mode_button and sensor_calibration_panel.visible:
		if sensor_calibration_panel.is_ready_to_proceed():
			sensor_calibration_panel.visible = false

			calibration_panel.visible = true
			calibration_panel.modulate.a = 1.0
			calibration_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	if wheel_click and calibration_panel.visible:
		stylus.calibrate()
	
	if mode_button and glasses_calibration_panel.visible:
		head_anchor.calibrate_head()
		glasses_calibration_panel.visible = false
		_enter_plane_selection()
	
	if mode_button and plane_selection_panel.visible:
		print("Mode button pressed. hovered_index=", plane_visualiser.hovered_index, " plane_initialized=", plane_drawing_controller.plane_initialized)
		if plane_visualiser.hovered_index != -1:
			if plane_visualiser.try_freeze_hovered_plane():
				print("Plane freeze triggered")
		else:
			plane_drawing_controller.handle_point_action()
	
	if plane_selection_panel.visible and plane_drawing_controller.is_shape_enclosed():
		plane_drawing_controller.update_extrusion(wheel)

	if wheel_click and plane_drawing_controller.is_shape_enclosed():
		plane_drawing_controller.finalize_extrusion()
	


func _on_stylus_connected():
	print("Entering sensor calibration")

	_connected = true

	loading_panel.visible = false
	workspace.visible = true
	stylus.visible = true
	stylus.preview = true
	if model_tuner:
		model_tuner.set_active(true)

	if calibration_enabled:
		sensor_calibration_panel.visible = true
	else:
		_enter_plane_selection()


func _enter_plane_selection():
	stylus.preview = false
	stylus.visible = show_debug_stylus_in_plane_selection
	stylus_ray.set_ray_visible(true)

	if stylus_view_mode:
		stylus_tracker_pid = Services.launch_stylus_tracker()
		_enter_mock_plane_scene()
		return

	cape_pid = Services.launch_cape(head_anchor.calibration.disparity_shift)
	_start_tracker_after_cape()
	plane_selection_panel.visible = true
	plane_selection_panel.modulate.a = 0.0
	await _fade_control(plane_selection_panel, 0.0, 1.0)


# The R200 rejects being opened by two programs at the same instant: CAPE's projector
# and depth setup then fail and the camera stays stuck until re-plugged. So CAPE sets the
# camera up first and the tracker (colour stream) starts once that is done.
func _start_tracker_after_cape():
	var cape_at_start := cape_pid
	await get_tree().create_timer(TRACKER_START_DELAY).timeout
	# Skip if the stylus disconnected (and plane selection was torn down) meanwhile.
	if _connected and cape_pid == cape_at_start and stylus_tracker_pid == -1:
		stylus_tracker_pid = Services.launch_stylus_tracker()


func _start_model_tuning():
	model_tuner = StylusModelTuner.new()
	add_child(model_tuner)
	model_tuner.setup(stylus, loading_panel.get_parent())
	model_tuner.set_active(false)  # shown once the stylus connects


# Stands in for plane detection without the depth camera: a fixed panel in front of the
# user, and ray tuning instead of plane selection.
func _enter_mock_plane_scene():
	model_tuner.queue_free()
	model_tuner = null
	mock_plane = MockPlane.new()
	workspace.add_child(mock_plane)
	mock_plane.setup(head_anchor, stylus_ray)
	ray_tuner = RayTuner.new()
	add_child(ray_tuner)
	ray_tuner.setup(stylus_ray, loading_panel.get_parent())


func _on_calibrated():
	print("Calibration finished")
	_calibration_finished_sequence()


func _calibration_finished_sequence():
	await get_tree().create_timer(calibration_hold_time).timeout

	if not _connected:
		return

	await _fade_control(calibration_panel, 1.0, 0.0)

	if not _connected:
		return

	calibration_panel.visible = false

	glasses_calibration_panel.visible = true


func _fade_control(control: Control, from_alpha: float, to_alpha: float) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var tween = create_tween()
	tween.tween_property(control, "modulate:a", to_alpha, fade_duration).from(from_alpha)

	await tween.finished

	var visible_now = to_alpha > 0.0
	control.mouse_filter = Control.MOUSE_FILTER_STOP if visible_now else Control.MOUSE_FILTER_IGNORE


func _on_stylus_disconnected():
	print("Stylus Disconnected")

	_connected = false

	workspace.visible = false
	stylus.visible = false
	stylus_ray.set_ray_visible(false)

	sensor_calibration_panel.visible = false
	glasses_calibration_panel.visible = false

	calibration_panel.visible = false
	calibration_panel.modulate.a = 1.0

	plane_selection_panel.visible = false
	plane_selection_panel.modulate.a = 1.0

	loading_panel.visible = true
	loading_panel.modulate.a = 1.0

	Services.kill(stylus_tracker_pid)
	Services.kill(cape_pid, false)
	stylus_tracker_pid = -1
	cape_pid = -1

	# A reconnect starts the stylus view screens over.
	if stylus_view_mode:
		for node in [mock_plane, ray_tuner, model_tuner]:
			if is_instance_valid(node):
				node.queue_free()
		mock_plane = null
		ray_tuner = null
		_start_model_tuning()

	if stylus.has_method("reset_calibration"):
		stylus.reset_calibration()

	if head_anchor.has_method("reset_head_calibration"):
		head_anchor.reset_head_calibration()
		

func _on_app_closing():
	Services.kill(stylus_receiver_pid, false)
	Services.kill(stylus_tracker_pid)
	Services.kill(cape_pid, false)
	Services.kill(head_tracker_pid)
	get_tree().quit()


func _on_plane_frozen():
	print("Plane frozen — stopping CAPE plane detection")
	Services.kill(cape_pid, false)
	cape_pid = -1
