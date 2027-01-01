class_name FigureView
extends Node3D
## A graybox person: a capsule with a nose that shows which way it faces (+z),
## and an icon above its head. The origin is between its feet.

const ARM_LENGTH := 1.1

var _body_material: StandardMaterial3D
var _icon: MeshInstance3D
## Reaches out to hold someone. Hidden until an arrest.
var _arm := Node3D.new()


func _init(color: Color, icon_mesh: Mesh) -> void:
	_body_material = Palette.lit(color)
	var capsule := CapsuleMesh.new()
	capsule.height = Layout.FIGURE_HEIGHT
	capsule.radius = Layout.FIGURE_RADIUS
	_add_part(capsule, Vector3(0.0, Layout.FIGURE_HEIGHT / 2.0, 0.0), _body_material)

	var nose := BoxMesh.new()
	nose.size = Vector3(0.25, 0.25, 0.7)
	_add_part(nose, Vector3(0.0, Layout.FIGURE_HEIGHT * 0.75, Layout.FIGURE_RADIUS + 0.2), Palette.lit(Color.WHITE))

	_icon = _add_part(icon_mesh, Vector3(0.0, Layout.ICON_HEIGHT, 0.0), Palette.icon(color))

	var sleeve := BoxMesh.new()
	sleeve.size = Vector3(0.22, 0.22, ARM_LENGTH)
	var arm_mesh := _add_part(sleeve, Vector3(0.0, 0.0, ARM_LENGTH / 2.0), _body_material)
	arm_mesh.reparent(_arm, false)
	_arm.position.y = Layout.FIGURE_HEIGHT * 0.6
	add_child(_arm)
	set_reach(0.0)


func _add_part(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	add_child(part)
	return part


## Shape and colour change together, never colour alone.
func set_look(color: Color, icon_mesh: Mesh) -> void:
	_body_material.albedo_color = color
	_icon.mesh = icon_mesh
	(_icon.material_override as StandardMaterial3D).albedo_color = color


## How far the arm is stretched out (0..1), toward `yaw` relative to the figure.
func set_reach(amount: float, yaw: float = 0.0) -> void:
	_arm.visible = amount > 0.0
	_arm.basis = Basis(Vector3.UP, yaw).scaled_local(Vector3(1.0, 1.0, maxf(amount, 0.01)))


func set_icon_scale(factor: float) -> void:
	_icon.scale = Vector3.ONE * factor
