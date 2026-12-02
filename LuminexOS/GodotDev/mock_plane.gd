class_name MockPlane
extends Node3D

## Luminex Stylus View Calibrate's stand-in for plane detection, with no depth camera: a
## flat panel fixed in the room 1 m in front of where the user was looking when it
## appeared (kept in place by head tracking), with a marker where the stylus ray meets it.

const DISTANCE := 1.0
const SIZE := Vector2(0.8, 0.5)
const PANEL_COLOR := Color(0.2, 0.5, 1.0, 0.35)
const MARKER_COLOR := Color(1, 0.85, 0.1)
const MARKER_RADIUS := 0.008

var ray: Node
var _marker: MeshInstance3D


## Call after adding to the tree: places the panel facing the user.
func setup(head_anchor: Node3D, stylus_ray: Node) -> void:
	ray = stylus_ray
	var head := head_anchor.global_transform
	global_transform = Transform3D(head.basis.orthonormalized(), head.origin - head.basis.z.normalized() * DISTANCE)

	var panel := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = SIZE
	panel.mesh = quad
	panel.material_override = _unshaded(PANEL_COLOR)
	add_child(panel)

	_marker = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = MARKER_RADIUS
	sphere.height = MARKER_RADIUS * 2.0
	_marker.mesh = sphere
	_marker.material_override = _unshaded(MARKER_COLOR)
	_marker.visible = false
	add_child(_marker)


func _process(_delta: float) -> void:
	if ray == null:
		return
	var hit: Variant = Plane(global_transform.basis.z.normalized(), global_position).intersects_ray(
		ray.get_ray_origin(), ray.get_ray_direction())
	if hit == null:
		_marker.visible = false
		return
	var local: Vector3 = global_transform.affine_inverse() * hit
	_marker.visible = absf(local.x) <= SIZE.x / 2.0 and absf(local.y) <= SIZE.y / 2.0
	_marker.global_position = hit


func _unshaded(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
