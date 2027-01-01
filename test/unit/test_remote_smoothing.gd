extends GutTest
## Remote copies ease toward the synced state and snap when far behind.


func test_eases_toward_a_close_target() -> void:
	var body: Node3D = autofree(Node3D.new())

	RemoteSmoothing.apply(body, Vector3(1, 0, 0), 1.0, 0.05)

	assert_between(body.position.x, 0.3, 0.7)
	assert_between(body.rotation.y, 0.3, 0.7)


func test_snaps_beyond_the_snap_distance() -> void:
	var body: Node3D = autofree(Node3D.new())

	RemoteSmoothing.apply(body, Vector3(10, 0, 0), 1.0, 0.05)

	assert_eq(body.position, Vector3(10, 0, 0))
	assert_almost_eq(body.rotation.y, 1.0, 0.0001)
