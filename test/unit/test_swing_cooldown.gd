extends GutTest
## Cooldown with an optional early tolerance that never raises the average rate.


func test_refuses_a_second_use_until_the_duration_passes() -> void:
	var cooldown := SwingCooldown.new(0.4)

	assert_true(cooldown.try_use(10.0))
	assert_false(cooldown.try_use(10.39))
	assert_true(cooldown.try_use(10.4))


func test_tolerance_accepts_an_early_swing_only_within_the_window() -> void:
	var cooldown := SwingCooldown.new(0.4)
	cooldown.try_use(10.0, 0.15)

	assert_false(cooldown.try_use(10.24, 0.15))
	assert_true(cooldown.try_use(10.26, 0.15))


func test_early_swings_cannot_raise_the_average_rate() -> void:
	var cooldown := SwingCooldown.new(0.4)
	var accepted := 0
	for step in 400: # One attempt every 10 ms for 4 s.
		if cooldown.try_use(step * 0.01, 0.15):
			accepted += 1

	assert_eq(accepted, 11) # 10 per 4 s, plus the single tolerated head start.
