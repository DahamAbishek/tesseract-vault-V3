extends "res://tests/test_runner.gd"
## The orbit camera's maths and what the keys mean from each view:
##
##   godot --headless --path godot -s res://tests/run_orbit.gd

const FRAME := 1.0 / 60.0
const SETTLE_FRAMES := 240
const RANDOM_POSES := 100
const CLOSE := 0.0001


func label() -> String:
	return "ORBIT"


func run() -> void:
	_test_default_pose()
	_test_limits()
	_test_outside_the_vault()
	_test_cube_rotations()
	_test_keys_at_the_default_view()
	_test_keys_match_the_web_build()
	_test_keys_match_the_picture()
	_test_presets()
	_test_smoothing()
	_test_nonsense_input()


func _test_default_pose() -> void:
	var rig := OrbitRig.new()
	check(rig.position().distance_to(Layout.CAMERA_POSITION) < CLOSE, "the default pose is Phase 1's camera")
	check(rig.control_frame() == Basis.IDENTITY, "the default view is the identity frame")
	check(rig.is_settled(), "it starts at rest")


func _test_limits() -> void:
	var rig := OrbitRig.new()
	rig.orbit(0.0, 10.0)
	rig.finish()
	check(rig.pitch == Layout.ORBIT_PITCH_LIMIT, "pitch stops short of straight down")
	rig.orbit(0.0, -PI)
	rig.finish()
	check(rig.pitch == -Layout.ORBIT_PITCH_LIMIT, "pitch stops short of straight up")
	rig.zoom(1000.0)
	rig.finish()
	check(rig.distance == Layout.ORBIT_MIN_DISTANCE, "zoom stops outside the vault")
	rig.zoom(-1000.0)
	rig.finish()
	check(rig.distance == Layout.ORBIT_MAX_DISTANCE, "zoom stops far out")
	for turns in 9:
		rig.orbit(TAU * 0.9, 0.0)
		rig.finish()
		check(rig.yaw >= -PI and rig.yaw <= PI, "yaw wraps, but is %f" % rig.yaw)
	var full := OrbitRig.new()
	var before := full.position()
	full.orbit(TAU, 0.0)
	full.finish()
	check(full.position().distance_to(before) < CLOSE, "a full turn ends where it began")


## Also while moving: a hard flick must not carry the camera inside.
func _test_outside_the_vault() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 1
	var rig := OrbitRig.new()
	for pose in RANDOM_POSES:
		rig.orbit(random.randf_range(-TAU, TAU), random.randf_range(-PI, PI))
		rig.zoom(random.randf_range(-30.0, 30.0))
		var nearest := INF
		for _frame in random.randi_range(1, 30):
			rig.step(FRAME)
			nearest = minf(nearest, rig.position().length())
		check(nearest > Layout.VAULT_RADIUS, "pose %d came within %f of the centre" % [pose, nearest])


func _test_cube_rotations() -> void:
	var rotations := OrbitRig.cube_rotations()
	check(rotations.size() == 24, "there are %d cube rotations" % rotations.size())
	for i in rotations.size():
		check(is_equal_approx(rotations[i].determinant(), 1.0), "rotation %d is a mirror image" % i)
		check((rotations[i] * rotations[i].transposed()).is_equal_approx(Basis.IDENTITY), "rotation %d is skewed" % i)
		check(rotations.find(rotations[i]) == i, "rotation %d is a duplicate" % i)
		check(OrbitRig.nearest_cube_rotation(rotations[i]) == rotations[i], "rotation %d is nearest to itself" % i)
		# A nudge must not flip it.
		var nudged := rotations[i] * Basis(Vector3(1, 2, 3).normalized(), 0.3)
		check(OrbitRig.nearest_cube_rotation(nudged) == rotations[i], "rotation %d survives a nudge" % i)


## Phase 1's table, written out again on purpose.
func _test_keys_at_the_default_view() -> void:
	var wanted: Dictionary[Key, String] = {KEY_W: "-z", KEY_D: "+x", KEY_S: "+z", KEY_A: "-x", KEY_R: "+y", KEY_F: "-y"}
	var frame := OrbitRig.new().control_frame()
	for key in wanted:
		check(ViewOrientation.direction_for(Main.STEP_KEYS[key], frame) == wanted[key], "%s at the default view" % OS.get_keycode_string(key))
	for number in range(1, 10):
		var layer := Layer.from_number(number)
		for looks_clockwise: bool in [true, false]:
			var move := ViewOrientation.rotate_move_for(layer, looks_clockwise, ViewOrientation.aligned_camera(frame))
			check(move.clockwise == not looks_clockwise and move.axis == layer.axis and move.layer_index == layer.index,
					"layer %d at the default view" % number)


## At the default height the web build turns the four step keys by quarters.
func _test_keys_match_the_web_build() -> void:
	var clockwise: Array[String] = [ViewOrientation.UP_RIGHT, ViewOrientation.DOWN_RIGHT, ViewOrientation.DOWN_LEFT, ViewOrientation.UP_LEFT]
	var directions: Array[String] = ["-z", "+x", "+z", "-x"]
	for degrees in range(-175, 180, 10):
		var rig := OrbitRig.new()
		rig.snap_to(deg_to_rad(degrees), Layout.ORBIT_PITCH, Layout.ORBIT_DISTANCE)
		rig.finish()
		var quarter := posmod(roundi((rig.yaw - PI / 4.0) / (PI / 2.0)), 4)
		var frame := rig.control_frame()
		for i in 4:
			check(ViewOrientation.direction_for(clockwise[i], frame) == directions[posmod(i - quarter, 4)],
					"yaw %d: %s should be %s" % [degrees, clockwise[i], directions[posmod(i - quarter, 4)]])
		check(ViewOrientation.direction_for(ViewOrientation.UP, frame) == "+y", "yaw %d: R climbs" % degrees)
		var camera := ViewOrientation.aligned_camera(frame)
		check(camera.x * rig.position().x > 0.0 and camera.y > 0.0 and camera.z * rig.position().z > 0.0,
				"yaw %d: Q and E are judged from the camera's side" % degrees)


## From any pose, a key leads roughly the way its slot points on screen.
func _test_keys_match_the_picture() -> void:
	var home := OrbitRig.new().camera_transform().basis
	for pitch_degrees in range(-75, 80, 15):
		for yaw_degrees in range(-175, 180, 15):
			var rig := OrbitRig.new()
			rig.snap_to(deg_to_rad(yaw_degrees), deg_to_rad(pitch_degrees), Layout.ORBIT_DISTANCE)
			rig.finish()
			var frame := rig.control_frame()
			var used: Dictionary[String, bool] = {}
			var agreement := 0.0
			for slot in ViewOrientation.SLOT_DIRECTION:
				var direction := ViewOrientation.direction_for(slot, frame)
				used[direction] = true
				var at_home := home.transposed() * Vector3(VaultTypes.DIRECTION_VECTOR[ViewOrientation.SLOT_DIRECTION[slot]])
				var here := rig.camera_transform().basis.transposed() * Vector3(VaultTypes.DIRECTION_VECTOR[direction])
				agreement += at_home.dot(here) / 6.0
			check(used.size() == 6, "yaw %d pitch %d: two keys do the same" % [yaw_degrees, pitch_degrees])
			check(agreement > 0.6, "yaw %d pitch %d: the keys don't match the picture (%.2f)" % [yaw_degrees, pitch_degrees, agreement])


func _test_presets() -> void:
	for quarters in [-3, -1, 0, 1, 2]:
		var rig := OrbitRig.new()
		rig.orbit(0.5, -0.4)
		rig.zoom(3.0)
		for _frame in 20:
			rig.step(FRAME)
		rig.snap_to_corner(quarters)
		_settle(rig)
		check(rig.is_settled(), "corner %d is reached" % quarters)
		check(rig.pitch == Layout.ORBIT_PITCH, "corner %d ends at the default height" % quarters)
		var off := angle_difference(rig.yaw, Layout.ORBIT_YAW + quarters * PI / 2.0)
		check(absf(off) < CLOSE, "corner %d ends %f away" % [quarters, off])
	var home := OrbitRig.new()
	home.orbit(3.0, 0.6)
	home.zoom(-5.0)
	_settle(home)
	home.snap_home()
	_settle(home)
	check(home.position().distance_to(Layout.CAMERA_POSITION) < CLOSE, "home ends on the default view")
	check(home.control_frame() == Basis.IDENTITY, "home has the default keys")
	var short := OrbitRig.new()
	short.snap_to(deg_to_rad(170.0), 0.5, 30.0)
	short.finish()
	short.snap_to(deg_to_rad(-170.0), 0.5, 30.0)
	check(absf(short.target_yaw - short.yaw) < deg_to_rad(21.0), "presets take the short way round")


func _settle(rig: OrbitRig) -> void:
	for _frame in SETTLE_FRAMES:
		rig.step(FRAME)


func _test_smoothing() -> void:
	for frame_time: float in [1.0 / 240.0, 1.0 / 60.0, 1.0 / 15.0]:
		var rig := OrbitRig.new()
		rig.orbit(1.0, -0.5)
		rig.zoom(4.0)
		var left := absf(rig.target_yaw - rig.yaw)
		var steady := true
		for _step in int(4.0 / frame_time):
			rig.step(frame_time)
			var now := rig.target_yaw - rig.yaw
			steady = steady and now >= 0.0 and now <= left and rig.pitch >= rig.target_pitch and rig.distance >= rig.target_distance
			left = now
		check(steady, "no overshoot at %.0f fps" % (1.0 / frame_time))
		check(rig.is_settled(), "settles at %.0f fps" % (1.0 / frame_time))
	# The result must not depend on the frame rate.
	var coarse := OrbitRig.new()
	var fine := OrbitRig.new()
	coarse.orbit(1.0, 0.0)
	fine.orbit(1.0, 0.0)
	coarse.step(0.1)
	for _step in 10:
		fine.step(0.01)
	check(absf(coarse.yaw - fine.yaw) < CLOSE, "the same motion at any frame rate")


func _test_nonsense_input() -> void:
	var rig := OrbitRig.new()
	for value: float in [NAN, INF, -INF, 1e30, -1e30, 1e-30, 0.0]:
		rig.orbit(value, value)
		rig.zoom(value)
		rig.step(value)
		rig.step(FRAME)
		var pose := rig.camera_transform()
		check(pose.is_finite(), "input %s gives a broken camera" % value)
		check(pose.origin.length() > Layout.VAULT_RADIUS, "input %s puts the camera inside" % value)
