extends GutTest
## Server-side collection and return; ticks are stepped by hand.

const PICKUP_SCENE := preload("res://scenes/pickups/healing_pickup.tscn")
const CAT_SCENE := preload("res://scenes/player/cat.tscn")
const TICK := 1.0 / 60.0


func _pickup() -> HealingPickup:
	var pickup: HealingPickup = PICKUP_SCENE.instantiate()
	add_child_autofree(pickup)
	pickup.set_physics_process(false)
	return pickup


## A cat standing `at`, after taking `damage`.
func _cat(at: Vector3, damage: int = 70) -> Cat:
	var cat: Cat = CAT_SCENE.instantiate()
	cat.position = at
	(cat.get_node("Health") as Health).setup(100)
	add_child_autofree(cat)
	cat.set_physics_process(false)
	cat.health.take_damage(damage)
	return cat


func _tick(pickup: HealingPickup, delta: float = TICK) -> void:
	pickup._physics_process(delta)


func test_server_ticks_on_its_own_and_heals_exactly_once() -> void:
	var pickup: HealingPickup = PICKUP_SCENE.instantiate()
	add_child_autofree(pickup)
	var cat := _cat(Vector3(0.9, 3, 0)) # Height does not count.

	await wait_physics_frames(5)

	assert_eq(cat.health.current, 70)
	assert_false(pickup.available)
	assert_false(pickup.visible)


func test_full_dead_distant_and_leaving_cats_do_not_use_it() -> void:
	var pickup := _pickup()
	var full := _cat(Vector3.ZERO, 0)
	var dead := _cat(Vector3.ZERO, 100)
	var distant := _cat(Vector3(1.1, 0, 0))
	var leaving := _cat(Vector3.ZERO)
	leaving.queue_free()

	_tick(pickup)

	assert_eq([full.health.current, dead.health.current, distant.health.current, leaving.health.current],
			[100, 0, 30, 30])
	assert_true(pickup.available)
	assert_true(pickup.visible)


func test_a_cat_hurt_while_standing_on_it_is_healed() -> void:
	var pickup := _pickup()
	var cat := _cat(Vector3.ZERO, 0)
	_tick(pickup)
	assert_true(pickup.available)

	cat.health.take_damage(20)
	_tick(pickup)

	assert_eq(cat.health.current, 100)
	assert_false(pickup.available)


func test_only_the_nearest_of_two_hurt_cats_is_healed() -> void:
	var pickup := _pickup()
	var far := _cat(Vector3(0.8, 0, 0))
	var near := _cat(Vector3(0, 0, 0.3))

	_tick(pickup)

	assert_eq([far.health.current, near.health.current], [30, 70])


func test_a_tie_goes_to_the_first_cat_in_the_tree() -> void:
	var pickup := _pickup()
	var first := _cat(Vector3(0.5, 0, 0))
	var second := _cat(Vector3(-0.5, 0, 0))

	_tick(pickup)

	assert_eq([first.health.current, second.health.current], [70, 30])


func test_returns_in_place_after_the_delay_and_heals_a_waiting_cat() -> void:
	var pickup := _pickup()
	pickup.position = Vector3(4, 0, 6)
	var cat := _cat(Vector3(4, 0, 6), 90)
	_tick(pickup)
	assert_eq(cat.health.current, 50)

	_tick(pickup, 19.5)

	assert_eq(cat.health.current, 50, "still unavailable")
	assert_false(pickup.visible)

	_tick(pickup, 0.5)

	assert_eq(cat.health.current, 90)
	assert_eq(pickup.position, Vector3(4, 0, 6))

	cat.health.restore()
	_tick(pickup, 20.0)

	assert_true(pickup.available)
	assert_true(pickup.visible)
