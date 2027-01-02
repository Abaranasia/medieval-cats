extends GutTest
## Characterizes NetworkManager's input validation and player id registry.
## No test here opens a socket.


func after_each() -> void:
	NetworkManager._reset_session()
	NetworkManager.take_message()


func test_accepts_ipv4_addresses_and_hostnames() -> void:
	for address: String in ["127.0.0.1", "192.168.1.20", "localhost", "my-host.example.com"]:
		assert_true(NetworkManager._is_valid_address(address), address)


func test_rejects_malformed_addresses() -> void:
	# IPv6 literals are currently rejected too.
	for address: String in ["", "999.1.1.1", "1.2.3", "-host", "host-", "a..b", "my host", "::1"]:
		assert_false(NetworkManager._is_valid_address(address), "'%s'" % address)


func test_join_rejects_invalid_input_and_stays_offline() -> void:
	assert_eq(NetworkManager.join("999.1.1.1"), ERR_INVALID_PARAMETER)
	assert_eq(NetworkManager.join("localhost", 0), ERR_INVALID_PARAMETER)
	assert_eq(NetworkManager.join("localhost", 65536), ERR_INVALID_PARAMETER)
	assert_eq(NetworkManager.state, NetworkManager.State.OFFLINE)


func test_host_rejects_out_of_range_port_and_stays_offline() -> void:
	assert_eq(NetworkManager.host(0), ERR_INVALID_PARAMETER)
	assert_eq(NetworkManager.host(65536), ERR_INVALID_PARAMETER)
	assert_eq(NetworkManager.state, NetworkManager.State.OFFLINE)


func test_host_and_join_are_refused_while_a_session_exists() -> void:
	NetworkManager.state = NetworkManager.State.LOBBY

	assert_eq(NetworkManager.host(), ERR_ALREADY_IN_USE)
	assert_eq(NetworkManager.join("localhost"), ERR_ALREADY_IN_USE)


func test_player_ids_are_only_the_host_id_when_offline() -> void:
	assert_eq(NetworkManager.get_player_ids(), [1] as Array[int])


func test_reset_clears_the_map_seed() -> void:
	NetworkManager.map_seed = 42

	NetworkManager._reset_session()

	assert_eq(NetworkManager.map_seed, 0)


func test_player_ids_are_sorted() -> void:
	NetworkManager._registry = {900: true, 1: true, 42: true}

	assert_eq(NetworkManager.get_player_ids(), [1, 42, 900] as Array[int])
