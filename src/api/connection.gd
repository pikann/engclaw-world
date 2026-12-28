## Connects the game to Engclaw, or to the fake server when it was started without Engclaw.
class_name Connection
extends RefCounted


## Adds the client (and, if needed, the fake server) under `parent`.
static func open(parent: Node) -> LocalApi:
	var api := LocalApi.new()
	parent.add_child(api)
	var server := LocalApi.find_server()
	if server.is_empty() or "--fake" in OS.get_cmdline_user_args():
		# A release build must not pretend to hear the player.
		if not OS.is_debug_build():
			return api
		var fake := FakeEngclaw.new()
		parent.add_child(fake)
		server = {"port": fake.start(), "token": fake.token}
	api.open(server.port, server.token)
	return api
