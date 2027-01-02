## A stand-in for Engclaw, so the game can be developed and tested without it. It speaks the same
## HTTP and WebSocket protocol, so the game uses the same client either way.
class_name FakeEngclaw
extends Node

const WS_GUID := "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

## What the player "says" in every recording.
var heard := "Could I have a coffee, please?"
var score := 82
var miss_sound := false  # the lesson sound is not heard
var missed_words := [0]   # the words it is missed in
var mistakes := []        # the sounds that came out as others, in a score
var wrong_words := []     # the words a score flags
var sounds_of := {}       # word -> its phones, where "h", "aɪ" will not do
## Set to an error code, such as MODEL_MISSING, to make speech requests fail.
var fail_with := ""
## What was last asked to be said: {"text", "voice", "speed"}.
var last_spoken := {}
var token := Crypto.new().generate_random_bytes(16).hex_encode()

var _server := TCPServer.new()
var _peers: Array[Dictionary] = []
var _listeners: Array[StreamPeerTCP] = []
var _take := ""
var _takes := {}
var _count := 0


func start() -> int:
	var error := _server.listen(0, "127.0.0.1")
	assert(error == OK, "the fake server could not listen")
	return _server.get_local_port()


func _exit_tree() -> void:
	_server.stop()


func _process(_delta: float) -> void:
	while _server.is_connection_available():
		_peers.append({"tcp": _server.take_connection(), "data": PackedByteArray()})
	for peer: Dictionary in _peers.duplicate():
		var tcp: StreamPeerTCP = peer.tcp
		tcp.poll()
		if tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_peers.erase(peer)
			continue
		if tcp.get_available_bytes() > 0:
			peer.data.append_array(tcp.get_data(tcp.get_available_bytes())[1])
		_handle(peer)


func _handle(peer: Dictionary) -> void:
	var text: String = peer.data.get_string_from_utf8()
	var end := text.find("\r\n\r\n")
	if end < 0:
		return
	var lines := text.substr(0, end).split("\r\n")
	var headers := {}
	for line in lines.slice(1):
		headers[line.get_slice(":", 0).to_lower()] = line.substr(line.find(":") + 1).strip_edges()
	var body := text.substr(end + 4)
	if body.to_utf8_buffer().size() < int(headers.get("content-length", "0")):
		return
	_peers.erase(peer)
	var tcp: StreamPeerTCP = peer.tcp
	var method := lines[0].get_slice(" ", 0)
	var path := lines[0].get_slice(" ", 1)
	if headers.get("authorization", "") != "Bearer " + token or headers.has("origin"):
		_reply(tcp, 403, {"error": "FORBIDDEN"})
	elif path == "/v1/events":
		_upgrade(tcp, headers.get("sec-websocket-key", ""))
	else:
		_route(tcp, method, path, JSON.parse_string(body) if body != "" else {})


func _route(tcp: StreamPeerTCP, method: String, path: String, body: Variant) -> void:
	var parts := path.trim_prefix("/v1/").split("/")
	if method == "GET" and path == "/v1/status":
		var ready := fail_with != "MODEL_MISSING"
		_reply(tcp, 200, {"version": "fake", "language": "en", "microphone": "granted",
			"models": {"transcribe": ready, "score": ready, "speak": ready}})
	elif fail_with != "":
		_reply(tcp, 409, {"error": fail_with, "message": "made to fail by the fake server"})
	elif method == "POST" and path == "/v1/takes":
		if _take != "":
			_reply(tcp, 409, {"error": "ALREADY_RECORDING", "message": "a recording is running"})
			return
		_count += 1
		_take = "00000000-0000-4000-8000-%012d" % _count
		_emit({"type": "recording", "on": true, "id": _take})
		_reply(tcp, 200, {"id": _take})
	elif method == "DELETE" and parts.size() == 2 and parts[0] == "takes":
		if parts[1] == _take:
			_takes[_take] = true
			_emit({"type": "recording", "on": false, "id": _take})
			_take = ""
		if not _takes.has(parts[1]):
			_reply(tcp, 404, {"error": "NO_TAKE", "message": "no such recording"})
			return
		_reply(tcp, 200, {"id": parts[1], "text": heard, "seconds": 2.0, "peak": 0.5})
	elif method == "POST" and parts.size() == 3 and parts[2] == "score":
		if not _takes.has(parts[1]):
			_reply(tcp, 404, {"error": "NO_TAKE", "message": "no such recording"})
			return
		var result := {"score": score, "heard": heard, "wordsWithErrors": wrong_words, "mistakes": mistakes}
		if body.has("sound"):
			result["sound"] = {"total": 2, "hits": 0 if miss_sound else 2,
				"heardInstead": "s" if miss_sound else null, "missedWords": missed_words if miss_sound else []}
		_reply(tcp, 200, result)
	elif method == "GET" and parts.size() == 3 and parts[2] == "audio":
		if not _takes.has(parts[1]):
			_reply(tcp, 404, {"error": "NO_TAKE", "message": "no such recording"})
			return
		_send_bytes(tcp, 200, "audio/wav", _beep())
	elif method == "POST" and path == "/v1/chat":
		_reply(tcp, 200, _chat(body.messages, body.get("tools", [])))
	elif method == "POST" and path == "/v1/phonemize":
		var words: Array = Array(str(body.text).split(" ", false))
		_reply(tcp, 200, {"words": words.map(func(w: String) -> Dictionary: return {"word": w, "phones": sounds_of.get(w.to_lower().rstrip(".,!?"), ["h", "aɪ"])})})
	elif method == "POST" and path == "/v1/speak":
		last_spoken = body
		_send_bytes(tcp, 200, "audio/wav", _beep())
	else:
		_reply(tcp, 404, {"error": "NOT_FOUND", "message": "no such route"})


## A scripted character: greets, sells what is ordered by name, looks at the menu when asked about
## it, shows and keeps looks, otherwise plays along.
func _chat(messages: Array, tools: Array) -> Dictionary:
	var last: Dictionary = messages[-1]
	var phone := tools.any(func(one: Dictionary) -> bool: return one.name == "place_item")
	var furniture := tools.any(func(one: Dictionary) -> bool: return one.name == "sell_furniture")
	var estate := tools.any(func(one: Dictionary) -> bool: return one.name == "buy_house")
	if last.role == "tool" and estate:
		if last.result.has("sold"):
			return {"text": "Lovely! It's all yours." if last.result.sold else "Now then, not today: %s." % last.result.reason}
		if last.result.has("houses"):
			return {"text": "We have %d houses for you." % last.result.houses.size()}
		return {"text": "Lovely! Have a look."}
	if last.role == "tool" and last.result.has("open") and tools.any(func(one: Dictionary) -> bool: return one.name == "sell_seed"):
		return {"text": "Ho ho! Fine seeds. Which sound would you like?"}
	if last.role == "tool" and last.result.has("open"):
		return {"text": "Here you are. I think something warm would suit you."}
	if last.role == "tool" and phone and last.result.has("done"):
		return {"text": "Nice! It's done." if last.result.get("done", false)
			else "Okay, so... that did not work. Somewhere else?"}
	if last.role == "tool" and last.result.has("still_missing"):
		return {"text": "You still need %s." % last.result.still_missing}
	if last.role == "tool" and last.result.has("showing"):
		return {"text": "How about this? Say cut it when you like it."}
	if last.role == "tool" and last.result.has("done"):
		return {"text": "All done. You look wonderful!" if last.result.done else "No rush. Shall we try something else?"}
	if last.role == "tool" and last.result.has("wearing_to_look"):
		return {"text": "That suits you! Shall I wrap it up?"}
	if last.role == "tool" and last.result.has("player_has") and last.result.has("bought"):
		return {"text": "Which one? You have %s." % ", ".join(last.result.player_has)}
	if last.role == "tool" and last.result.has("bought"):
		return {"text": "Ho ho! A fine trade." if last.result.bought else "No trade today, then."}
	if last.role == "tool" and last.result.has("steps"):
		return {"text": "First, a seed from Barnaby."}
	if last.role == "tool" and last.result.has("crops"):
		return {"text": "You have %d growing." % last.result.crops.size()}
	if last.role == "tool" and last.result.has("ordered"):
		return {"text": "Excellent choice! Is that all?" if last.result.ordered
			else "I'm sorry, %s." % last.result.reason}
	if last.role == "tool" and last.result.has("sold"):
		return {"text": "Here is your %s. Enjoy!" % last.result.item if last.result.sold
			else "No problem. Can I get you anything else?"}
	if last.role == "tool":
		var items: Array = last.result.get("items", [])
		return {"text": "Today we have %s." % ", ".join(items.map(
			func(item: Dictionary) -> String: return "%s for %d acorns" % [item.name, item.price]))}
	if messages.size() == 1:  # only the request to open the talk
		if phone:
			return {"text": "Juno here! Where shall we put things?"}
		return {"text": "Hello there! Nice to see you." if tools.is_empty()
			else "Hi there! Welcome in. What can I get started for you today?"}
	var said := str(last.get("content", "")).to_lower()
	var call := func(tool: String, arguments: Dictionary) -> Dictionary:
		return {"toolCall": {"id": "call-%d" % messages.size(), "name": tool, "arguments": arguments}}
	if phone or furniture:
		return _furniture_chat(said, call, phone)
	if estate:
		var house := Estate.find(said)
		if "wider" in said or "island" in said:
			return call.call("expand_island" if "buy" in said else "show_house", {"house": "island"})
		if house != "":
			return call.call("buy_house" if "buy" in said else "show_house", {"house": Estate.name_of(house)})
		return call.call("list_houses", {})
	var has := func(name: String) -> bool: return tools.any(func(one: Dictionary) -> bool: return one.name == name)
	var bare := said.replace("?", "").replace(".", "").replace("!", "")
	if has.call("take_order"):  # Marco
		if "show me" in bare:
			return call.call("show_book", {})
		if "bill" in bare:
			return call.call("serve_bill", {})
		for dish: String in ["minnow fritters", "lemon trout", "fish and chips", "salmon soup", "pike fishcakes",
				"fisher's pie", "weekend feast"]:
			if dish in bare:
				return call.call("take_order", {"item": dish})
		return call.call("get_menu", {})
	if has.call("sell_seed") and "buy" in bare and "seed" in bare:
		return call.call("sell_seed", {"sound": bare.get_slice("seed", 0).get_slice("buy", 1).strip_edges()
			.trim_prefix("a ").trim_prefix("the ")})
	if has.call("buy_harvest") and "sell" in bare:
		return call.call("buy_harvest", {"plant": bare.get_slice("sell", 1).replace(" my ", "").strip_edges()})
	if has.call("explain_plot") and "plant" in bare:
		return call.call("check_crop" if "my plant" in bare else "explain_plot", {})
	if "cut it" in said or "keep it" in said:
		return call.call("apply_haircut", {})
	var wanted := {}
	for choice: String in ["porcelain", "fair", "peach", "warm", "bronze", "tan", "brown", "deep"]:
		if choice + " skin" in said:
			wanted["skin"] = choice
	for choice: String in ["bob", "long", "ponytail", "braids", "messy", "quiff", "curls", "bun"]:
		if choice in said.replace("?", " ").replace(",", " ").replace(".", " ").split(" "):
			wanted["style"] = choice
	for choice: String in ["chestnut", "black", "honey", "auburn", "rose", "midnight"]:
		if choice + " hair" in said:
			wanted["colour"] = choice
	for choice: String in ["stubble", "moustache", "goatee", "short beard", "full beard"]:
		if choice in said:
			wanted["beard"] = choice
	for choice: String in ["blue", "green", "brown", "hazel", "grey", "violet"]:
		if choice + " eyes" in said:
			wanted["eyes"] = choice
	for choice: String in ["bright", "gentle", "sharp", "sleepy", "round", "happy"]:
		if choice + " eyes" in said:
			wanted["eye_shape"] = choice
	for choice: String in ["soft", "thick", "arched", "straight", "worried", "stern"]:
		if choice + " eyebrows" in said:
			wanted["eyebrows"] = choice
	for choice: String in ["small smile", "open smile", "cat smile", "neutral mouth", "pout", "tooth grin"]:
		if choice in said:
			wanted["mouth"] = choice.trim_suffix(" mouth")
	if not wanted.is_empty():
		return call.call("preview_hair", wanted)
	var clothes := {}
	for item: String in ["hoodie", "overalls", "sweater", "sundress", "jacket", "adventurer", "lollipop",
			"candy floss", "ice cream", "balloon", "pinwheel", "flowers", "teddy", "umbrella", "round gold glasses",
			"half-moon glasses", "square glasses", "sunglasses", "freckles", "plaster"]:
		if item in said:
			clothes["item"] = item
	for part: String in ["shorts", "trousers", "apron", "cardigan", "tie", "cape"]:
		if part in said.replace("?", " ").replace(",", " ").replace(".", " ").split(" ") and not clothes.has("item"):
			clothes["part"] = part
	var colours := []  # in the order they were said
	for word: String in said.replace("?", " ").replace(",", " ").replace(".", " ").split(" ", false):
		if not Looks.tone(word).is_empty():
			colours.append(word)
	for i in mini(colours.size(), 2):
		clothes[["colour", "second_colour"][i]] = colours[i]
	var forge: bool = has.call("sell_weapon")
	if forge:
		if "blue" in bare.split(" ") and not clothes.has("colour"):
			clothes["colour"] = "blue"
		if "runes" in bare:
			clothes["part"] = "runes"
		elif "crystal" in bare.replace("crystal ball", ""):
			clothes["part"] = "crystal"
		for item: String in ["wand", "sword", "spell book", "staff", "crystal ball", "war hammer", "shotgun", "bow"]:
			if item in bare.split(" ") or " " in item and item in bare:
				clothes["item"] = item
				break
	if clothes.has("item") or clothes.has("part") or forge and clothes.has("colour"):
		var selling := "sell_weapon" if forge else "sell_clothes"
		return call.call(selling if "buy" in said or "take" in said else "try_on", clothes)
	if tools.any(func(one: Dictionary) -> bool: return one.name == "show_book") and ("show me" in said or "book" in said):
		return call.call("show_book", {})
	for item: String in ["espresso", "cappuccino", "matcha latte", "croissant"]:
		if item in said:
			return {"toolCall": {"id": "call-%d" % messages.size(), "name": "sell_item", "arguments": {"item": item}}}
	if "menu" in said or "coffee" in said or "drink" in said:
		return {"toolCall": {"id": "call-%d" % messages.size(), "name": "get_menu", "arguments": {}}}
	return {"text": "Lovely. Would you like to hear what's on the menu?"}


## Juno's script: "buy a chair" in the shop or on the phone, and there "put the chair next to the window".
func _furniture_chat(said: String, call: Callable, phone: bool) -> Dictionary:
	var words := said.replace("?", "").replace(".", "").replace(",", "").replace("please", "").strip_edges()
	if phone:
		for relation: String in ["next to", "left of", "right of", "in front of", "behind", "under", "in the middle of"]:
			if relation in words:
				var item := words.get_slice(relation, 0).replace("put", "").replace("move", "").replace(" the ", " ")
				var target := words.get_slice(relation, 1)
				return call.call("move_item" if "move" in words else "place_item",
					{"item": item.strip_edges().trim_prefix("the "), "relation": relation,
					"target": target.strip_edges().trim_prefix("the ")})
		if "put away" in words:
			return call.call("put_away", {"item": words.get_slice("put away", 1).strip_edges().trim_prefix("the ")})
		if "turn" in words:
			return call.call("turn_item", {"item": words.get_slice("turn", 1).strip_edges().trim_prefix("the "),
				"direction": "left"})
	if "show me" in words or "catalogue" in words:
		return call.call("show_book", {})
	var id := Furniture.find(words, Furniture.data().sold.keys())
	if id != "":
		return call.call("sell_furniture" if "buy" in words or "take" in words else "request_materials",
			{"item": Furniture.name_of(id)})
	return {"text": "Tell me what goes where." if phone else "Okay, so... would you like to see what I make?"}


func _reply(tcp: StreamPeerTCP, code: int, data: Dictionary) -> void:
	_send_bytes(tcp, code, "application/json", JSON.stringify(data).to_utf8_buffer())


func _send_bytes(tcp: StreamPeerTCP, code: int, type: String, body: PackedByteArray) -> void:
	var head := "HTTP/1.1 %d OK\r\nContent-Type: %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [code, type, body.size()]
	tcp.put_data(head.to_utf8_buffer() + body)


func _upgrade(tcp: StreamPeerTCP, key: String) -> void:
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA1)
	sha.update((key + WS_GUID).to_utf8_buffer())
	var accept := Marshalls.raw_to_base64(sha.finish())
	tcp.put_data(("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
		+ "Sec-WebSocket-Accept: %s\r\n\r\n" % accept).to_utf8_buffer())
	_listeners.append(tcp)


func _emit(data: Dictionary) -> void:
	var payload := JSON.stringify(data).to_utf8_buffer()
	assert(payload.size() < 126)
	for tcp in _listeners:
		tcp.put_data(PackedByteArray([0x81, payload.size()]) + payload)


## Half a second of a soft tone, as 16-bit mono WAV.
func _beep() -> PackedByteArray:
	var rate := 16000
	var pcm := PackedByteArray()
	pcm.resize(rate)
	for i in rate / 2:
		pcm.encode_s16(i * 2, int(sin(TAU * 440.0 * i / rate) * 4000.0))
	var wav := "RIFF".to_ascii_buffer()
	var header := PackedByteArray()
	header.resize(40)
	header.encode_u32(0, 36 + pcm.size())
	for i in 8:
		header[4 + i] = "WAVEfmt ".unicode_at(i)
	header.encode_u32(12, 16)
	header.encode_u16(16, 1)
	header.encode_u16(18, 1)
	header.encode_u32(20, rate)
	header.encode_u32(24, rate * 2)
	header.encode_u16(28, 2)
	header.encode_u16(30, 16)
	for i in 4:
		header[32 + i] = "data".unicode_at(i)
	header.encode_u32(36, pcm.size())
	wav.append_array(header)
	wav.append_array(pcm)
	return wav
