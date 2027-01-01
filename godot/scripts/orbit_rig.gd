class_name OrbitRig
extends RefCounted
## Where the orbit camera is and where it is heading. Pure maths, no nodes.
##
## The pose is yaw, pitch and distance around the vault's centre. Input moves
## the TARGET pose, and step() eases the real one after it.

## Cosmetic: below this the last bit of the glide is finished at once, so a
## preset ends exactly on its numbers.
const SETTLED := 0.00001

var yaw := Layout.ORBIT_YAW
var pitch := Layout.ORBIT_PITCH
var distance := Layout.ORBIT_DISTANCE

var target_yaw := yaw
var target_pitch := pitch
var target_distance := distance

var _velocity := Vector3.ZERO


# --- input ------------------------------------------------------------------------

## Turns by these angles (radians). Nonsense input is ignored.
func orbit(by_yaw: float, by_pitch: float) -> void:
	if not is_finite(by_yaw) or not is_finite(by_pitch):
		return
	# More than a full turn in one event is a glitch, and huge numbers would
	# cost the yaw its precision.
	target_yaw += clampf(by_yaw, -TAU, TAU)
	target_pitch = clampf(target_pitch + clampf(by_pitch, -PI, PI), -Layout.ORBIT_PITCH_LIMIT, Layout.ORBIT_PITCH_LIMIT)


## Positive steps move in. Each step is the same RATIO, so it feels even.
func zoom(steps: float) -> void:
	if not is_finite(steps):
		return
	var factor := pow(Layout.ORBIT_ZOOM_STEP, clampf(steps, -100.0, 100.0))
	target_distance = clampf(target_distance * factor, Layout.ORBIT_MIN_DISTANCE, Layout.ORBIT_MAX_DISTANCE)


## Glides to a pose, the short way round.
func snap_to(to_yaw: float, to_pitch: float, to_distance: float) -> void:
	target_yaw = yaw + angle_difference(yaw, to_yaw)
	target_pitch = clampf(to_pitch, -Layout.ORBIT_PITCH_LIMIT, Layout.ORBIT_PITCH_LIMIT)
	target_distance = clampf(to_distance, Layout.ORBIT_MIN_DISTANCE, Layout.ORBIT_MAX_DISTANCE)


func snap_home() -> void:
	snap_to(Layout.ORBIT_YAW, Layout.ORBIT_PITCH, Layout.ORBIT_DISTANCE)


## To the nearest corner view at the default height, `quarters` further round.
## These are the poses where the keys line up with the picture exactly.
func snap_to_corner(quarters: int = 0) -> void:
	var nearest := roundf((target_yaw - Layout.ORBIT_YAW) / (PI / 2.0)) + quarters
	snap_to(Layout.ORBIT_YAW + nearest * PI / 2.0, Layout.ORBIT_PITCH, target_distance)


# --- motion ------------------------------------------------------------------------

## Moves `delta` seconds toward the target: a critically damped spring, which
## is the fastest approach that doesn't overshoot. Exact for any delta.
func step(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	var offset := Vector3(yaw - target_yaw, pitch - target_pitch, distance - target_distance)
	var decay := exp(-Layout.ORBIT_STIFFNESS * delta)
	var change := (_velocity + offset * Layout.ORBIT_STIFFNESS) * delta
	_velocity = (_velocity - change * Layout.ORBIT_STIFFNESS) * decay
	offset = (offset + change) * decay
	if offset.length() < SETTLED and _velocity.length() < SETTLED:
		offset = Vector3.ZERO
		_velocity = Vector3.ZERO
		# At rest, so it is safe to fold whole turns away.
		target_yaw = wrapf(target_yaw, -PI, PI)
	yaw = target_yaw + offset.x
	# A flick can carry speed into a limit, and the camera must not follow it.
	pitch = clampf(target_pitch + offset.y, -Layout.ORBIT_PITCH_LIMIT, Layout.ORBIT_PITCH_LIMIT)
	distance = clampf(target_distance + offset.z, Layout.ORBIT_MIN_DISTANCE, Layout.ORBIT_MAX_DISTANCE)


## Jumps to the target. For tests and screenshots.
func finish() -> void:
	target_yaw = wrapf(target_yaw, -PI, PI)
	yaw = target_yaw
	pitch = target_pitch
	distance = target_distance
	_velocity = Vector3.ZERO


func is_settled() -> bool:
	return yaw == target_yaw and pitch == target_pitch and distance == target_distance


# --- the pose ----------------------------------------------------------------------------

func position() -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance


func camera_transform() -> Transform3D:
	var at := position()
	return Transform3D(Basis.looking_at(-at, Vector3.UP), at)


# --- what the keys mean from here ------------------------------------------------------------

## How far the camera has turned from the default view, rounded to one of the
## 24 ways to turn a cube. The keys follow it (see ViewOrientation).
##
## Relative to the default view, because that looks along a diagonal: it is
## equally far from several axis-aligned views, so "the nearest of those"
## would be a coin toss exactly where the game starts.
func control_frame() -> Basis:
	var default_view := Basis.looking_at(-Layout.CAMERA_POSITION, Vector3.UP)
	return nearest_cube_rotation(camera_transform().basis * default_view.transposed())


## Judges the whole orientation at once. Rounding each axis on its own could
## pick the same axis twice.
static func nearest_cube_rotation(rotation: Basis) -> Basis:
	var best := Basis.IDENTITY
	var best_trace := -INF
	for candidate in cube_rotations():
		# The trace of transposed(candidate) * rotation: 3 if equal, less the
		# further apart they are.
		var trace := candidate.x.dot(rotation.x) + candidate.y.dot(rotation.y) + candidate.z.dot(rotation.z)
		if trace > best_trace + 0.0001:
			best = candidate
			best_trace = trace
	return best


## The 24 ways to turn a cube onto itself, no turn at all first.
static func cube_rotations() -> Array[Basis]:
	var rotations: Array[Basis] = [Basis.IDENTITY]
	for x: Vector3i in VaultTypes.DIRECTION_VECTOR.values():
		for y: Vector3i in VaultTypes.DIRECTION_VECTOR.values():
			if Vector3(x).dot(Vector3(y)) != 0.0:
				continue
			# The cross product keeps it a turn, never a mirror image.
			var rotation := Basis(Vector3(x), Vector3(y), Vector3(x).cross(Vector3(y)))
			if rotation != Basis.IDENTITY:
				rotations.append(rotation)
	return rotations
