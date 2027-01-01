extends GutTest
## Characterizes CameraRig following. _process() is called with a fixed delta.

var _rig: CameraRig
var _target: Node3D


func before_each() -> void:
	_rig = add_child_autofree(CameraRig.new())
	_target = add_child_autofree(Node3D.new())


func test_stays_put_without_a_target() -> void:
	_rig.global_position = Vector3(1, 2, 3)

	_rig._process(0.1)

	assert_eq(_rig.global_position, Vector3(1, 2, 3))


func test_follow_snaps_to_the_new_target() -> void:
	_target.global_position = Vector3(5, 0, -7)

	_rig.follow(_target)

	assert_eq(_rig.target, _target)
	assert_eq(_rig.global_position, Vector3(5, 0, -7))


func test_process_smooths_toward_a_moved_target() -> void:
	_rig.follow(_target)
	_target.global_position = Vector3(10, 0, 0)

	_rig._process(0.1)

	var expected_x := 10.0 * (1.0 - exp(-_rig.follow_speed * 0.1))
	assert_almost_eq(_rig.global_position, Vector3(expected_x, 0, 0), Vector3.ONE * 0.001)
