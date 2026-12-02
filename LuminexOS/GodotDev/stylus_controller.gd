extends Node3D

signal calibrated

@export var target_rest_euler_degrees: Vector3 = Vector3(0, 0, 0)
## Converts tracker positions, which are relative to the glasses' camera, into world space.
@export var head_anchor: Node3D
## Draws the 3D model smaller than the real stylus, scaled about the tip so the tip and
## ray stay put. At real size the model mostly falls outside the glasses' narrow view.
@export_range(0.1, 1.0, 0.05) var model_scale: float = 0.6
## Where the model is shown, relative to the eyes (metres; x right, y up, z backwards),
## while in preview: before plane detection the tip tracker is not running yet, so the
## model is held in view to show the IMU orientation during the calibration screens.
@export var preview_offset: Vector3 = Vector3(0.0, -0.03, -0.35)

var calibration_offset := Quaternion.IDENTITY
var is_calibrated := false
## True until plane detection starts tip tracking (set by GameManager).
var preview := true


func _ready():
	# The node's origin is the tip, so scaling the children's transforms (position too)
	# shrinks the model towards the tip.
	for child in get_children():
		if child is Node3D:
			child.transform = child.transform.scaled(Vector3.ONE * model_scale)


func _process(_delta):
	if preview and head_anchor:
		global_position = head_anchor.global_transform * preview_offset


# Restored — orientation is back to coming from the IMU via
# UDPReceiver's state_received signal.
func _on_state_received(raw_rotation: Quaternion, wheel: int, wheel_click: bool, mode_button: bool):
	var imu_rotation = Quaternion(
		raw_rotation.y,
		-raw_rotation.x,
		-raw_rotation.z,
		-raw_rotation.w
	)

	if is_calibrated:
		quaternion = calibration_offset * imu_rotation
	else:
		quaternion = imu_rotation

	# calibrate() is no longer triggered here directly — GameManager
	# decides when a wheel click should count as a calibration action,
	# based on which panel is currently active.


# ArUco-era: wheel/buttons used to arrive on their own signal
# (UDPReceiver no longer emits buttons_received — wheel_click now
# comes through state_received above instead). Left here for reference.
# func _on_udp_receiver_buttons_received(wheel: int, wheel_click: bool, mode_button: bool):
# 	if wheel_click:
# 		calibrate()


# ArUco-era: position/orientation used to come from stylus_tracker.py
# via StylusTipReceiver. Not currently connected to anything — left
# here in case ArUco tracking is revisited later.
# func _on_stylus_tip_receiver_tip_updated(is_visible: bool, tip_position: Vector3, tip_orientation: Quaternion):
# 	if not is_visible:
# 		return
# 	position = tip_position
# 	set_orientation(tip_orientation)
#
# func set_orientation(new_rotation: Quaternion):
# 	if is_calibrated:
# 		quaternion = calibration_offset * new_rotation
# 	else:
# 		quaternion = new_rotation


func calibrate():
	if is_calibrated:
		return

	var target_rotation = Quaternion.from_euler(Vector3(
		deg_to_rad(target_rest_euler_degrees.x),
		deg_to_rad(target_rest_euler_degrees.y),
		deg_to_rad(target_rest_euler_degrees.z)
	))

	calibration_offset = target_rotation * quaternion.inverse()
	is_calibrated = true

	emit_signal("calibrated")
	print("Stylus calibrated")


func reset_calibration():
	calibration_offset = Quaternion.IDENTITY
	is_calibrated = false


func set_position_from_tracker(camera_position: Vector3):
	if preview:
		return
	if head_anchor:
		# Head orientation plus the stylus's own camera offset, not the plane alignment
		# calibration, which is tuned by eye for planes and displaced the stylus.
		var offset: Vector3 = head_anchor.calibration.stylus_camera_offset
		global_position = head_anchor.global_transform * (offset + camera_position)
	else:
		position = camera_position


func _on_stylus_tip_receiver_tip_updated(is_visible: bool, tip_position: Vector3, tip_orientation: Quaternion):
	if not is_visible:
		return

	# Orientation comes from the IMU (see _on_state_received) — the
	# orientation data in this signal is intentionally ignored.
	set_position_from_tracker(tip_position)
