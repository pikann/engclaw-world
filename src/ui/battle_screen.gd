## A fight with a Mumble, on the screen of spell practice: the same card, spells and result, with each
## side's health over its head and Leave at the top right, to keep the middle clear. A spell is said, it
## takes effect, the Mumble uses a skill, and the result stays up until the next spell. Battle has the
## rules; the world plays it out.
class_name BattleScreen
extends PracticeScreen

signal won                       # the Mumble is beaten and its loot taken
signal struck(blow: Dictionary)  # the Mumble has struck, see Battle.strike
signal again                     # the player wants the same fight over

var battle: Battle
var heads := Callable()  # where on the screen the two heads are: [yours, the Mumble's]
var shown_effect := ""    # the effect whose detail is open: "you/shield", "foe/stone"...
var pause := 2.0    # between the spell and the Mumble's blow
var ended := false  # the card of a fight that is over is up
var loot := 0       # acorns won
var blow := {}      # the Mumble's blow of the turn on show
var _scores: Array = []  # [score, idiom] of each cast
var _wait := 0           # for a pause that ends after the fight has been left
var _plates := Control.new()  # what is not on the card: the two healths and Leave


func _init(fight: Battle, with_inventory: Inventory, with_api: LocalApi) -> void:
	super(with_inventory, with_api)
	battle = fight
	battle.can_seal = inventory.spells.size() > 1
	battle.hp = inventory.hp  # as the last fight left it
	battle.boost = int(Battle.data().drink_boost) if inventory.boosted else 0
	battle.weapon = int(Battle.data().weapon_boost) if inventory.armed() else 0
	for i in inventory.spells.size():  # a Strike spell is in hand to begin with
		if inventory.spells[i].type == "strike":
			picked = i
			break


func _ready() -> void:
	_plates.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plates.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plates)
	super()
	move_child(_plates, -1)  # a detail opens over the card


func _process(_delta: float) -> void:
	if not heads.is_valid():
		return
	var at: Array = heads.call()
	var screen := get_viewport().get_visible_rect().size
	for i in 2:
		var plate: Control = _plates.get_node_or_null(["you", "foe"][i])
		if plate:
			plate.size = plate.get_combined_minimum_size()
			plate.position = (Vector2(at[i]) - Vector2(plate.size.x / 2.0, plate.size.y)).clamp(Vector2(12, 12),
				screen - plate.size - Vector2(12, 12))
	var detail: Control = _plates.get_node_or_null("detail")
	if detail:  # beside the health it belongs to, on whichever side has room
		var owner_plate: Control = _plates.get_node(shown_effect.get_slice("/", 0))
		detail.size = detail.get_combined_minimum_size()
		var right := owner_plate.position.x + owner_plate.size.x + 8.0
		var left := owner_plate.position.x - detail.size.x - 8.0
		var x := right if shown_effect.begins_with("foe") and right + detail.size.x < screen.x - 12.0 else left
		detail.position = Vector2(x, owner_plate.position.y).clamp(Vector2(12, 12), screen - detail.size - Vector2(12, 12))


func choose(index: int) -> void:
	if battle.phase == Battle.TURN:
		super(index)


func press() -> void:
	if battle.phase != Battle.TURN:
		return
	if not spell().is_empty() and spell().idiom == battle.sealed:
		error = "You are muddled: say a different idiom this turn."
		_draw()
		return
	blow = {}
	super()


func close() -> void:
	_wait += 1
	super()


func _on_scored(id: String, score: float, heard: String) -> void:
	var one := spell()
	var was := battle.monster_hp
	var done := battle.cast(one, score, heard)
	if done.is_empty():
		return
	take = id
	inventory.use_boost()  # it lasts this fight
	inventory.set_hp(battle.hp)
	last = {"score": int(score), "heard": heard, "power": done.power, "fizzled": done.fizzled, "was": was,
		"halved": done.halved}
	_scores.append([int(score), one.idiom])
	if battle.phase == Battle.WON:
		loot = inventory.win_battle(battle.kind)  # at once: leaving now loses nothing
	_draw()
	cast.emit(one, done.power, done.fizzled)
	if battle.phase == Battle.WON:
		won.emit()
	_wait += 1
	var wait := _wait
	await get_tree().create_timer(pause).timeout
	if wait != _wait:
		return
	if battle.phase == Battle.STRIKE:
		var had := battle.hp
		blow = battle.strike()
		blow.lost = had - battle.hp
		inventory.set_hp(battle.hp)
		struck.emit(blow)
		if battle.sealed != "":
			_unmuddle()
	ended = battle.over()
	_draw()


## Back to the spells, with one in hand that can be said.
func _unmuddle() -> void:
	_clear_try()
	for i in inventory.spells.size():
		if inventory.spells[i].idiom != battle.sealed:
			picked = i
			break


## What the Mumble's skill did, in words.
static func tell(mumble: String, did: Dictionary) -> String:
	var used := "The %s used %s!" % [mumble, did.name]
	match did.kind:
		"heal":
			return "%s It got %d health back." % [used, did.healed]
		"harden":
			return "%s Your next Strike will do half." % used
		"charge":
			return "%s It is winding up: brace yourself." % used
	if did.damage == 0:
		used += " Your shield took it all."
	else:
		var shield := " Your shield took %d." % did.blocked if did.blocked > 0 else ""
		used += " You took %d damage.%s" % [did.damage, shield]
	if did.kind == "drain" and did.healed > 0:
		used += " It got %d health back." % did.healed
	return used


## What a skill will do, in words.
static func foretell(skill: Dictionary) -> String:
	match skill.kind:
		"muddle":
			return "%d damage, and you cannot say the same idiom twice running" % int(skill.damage)
		"heal":
			return "it gets %d health back" % int(skill.heal)
		"pierce":
			return "%d damage, straight through a shield" % int(skill.damage)
		"drain":
			return "%d damage, which it takes as health" % int(skill.damage)
		"harden":
			return "your Strike after it does half"
		"charge":
			return "no damage yet, it winds up"
	return "%d damage" % int(skill.damage)


func _input(event: InputEvent) -> void:
	if not ended:
		super(event)
		return
	var key := event as InputEventKey
	if key == null:
		return
	var viewport := get_viewport()  # leaving takes the screen off the tree
	viewport.set_input_as_handled()
	if key.pressed and not key.echo:
		if key.physical_keycode in [KEY_E, KEY_ESCAPE]:
			close()
		elif key.physical_keycode == KEY_R and battle.phase == Battle.LOST:
			again.emit()


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	_draw_plates()
	if not ended:
		super()
		return
	for child in _holder.get_children():
		_holder.remove_child(child)
		child.queue_free()
	var column := _card()
	if battle.phase == Battle.WON:
		_draw_won(column)
	else:
		_draw_lost(column)


## A smaller card than practice's, to leave the two of them room.
func _card() -> VBoxContainer:
	var column := super()
	(column.get_parent() as Control).custom_minimum_size.x = 724
	column.add_theme_constant_override("separation", 9)
	return column


func _draw_head(into: Control) -> void:
	if battle.sealed != "":
		var muddled := LessonScreen._line("The %s muddled you: “%s” won't come out this turn." % [battle.monster().name,
			battle.sealed], 14, Style.RED)
		muddled.name = "muddled"
		into.add_child(muddled)
	if battle.phase == Battle.TURN and last.is_empty():
		var next := LessonScreen._line("The %s is about to use %s: %s" % [battle.monster().name,
			battle.next_attack().name, foretell(battle.next_attack())], 14, Style.SOFT)
		next.name = "next"
		into.add_child(next)


func _spell_card(index: int, one: Dictionary) -> Button:
	var shown := one.duplicate()
	shown.stat = battle.strengthened(one.type, int(one.stat))
	var button := super(index, shown)
	button.custom_minimum_size = Vector2(164, 96)
	button.get_child(0).get_child(1).custom_minimum_size.x = 150  # the idiom
	if one.idiom == battle.sealed:
		button.modulate = Color(1, 1, 1, 0.4)
	return button


func _draw_plates() -> void:
	for child in _plates.get_children():
		_plates.remove_child(child)
		child.queue_free()
	var shown: bool = not blow.is_empty() and not last.is_empty()
	var on_you := _effects_on_you()
	_plates.add_child(_health("you", "You", battle.hp, int(Battle.data().player_hp), Color("3a9d5d"),
		blow.lost if shown else 0, on_you))
	var on_foe: Array = []
	if not (ended and battle.phase == Battle.WON):  # else it is gone
		on_foe = _effects_on_foe()
		_plates.add_child(_health("foe", battle.monster().name, battle.monster_hp, battle.monster_max(), Color("e4572e"),
			0 if last.is_empty() else maxi(0, last.was - battle.monster_hp), on_foe))
	_draw_detail(on_you, on_foe)
	if not ended:
		var leave := LessonScreen._button("close", "Leave", "Esc", close)
		_plates.add_child(leave)
		leave.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_process(0.0)


## What is on the player now: {"id" (its picture), "name", "about"} for each.
func _effects_on_you() -> Array:
	var on: Array = []
	if battle.shield > 0:
		on.append({"id": "shield", "name": "Shield %d" % battle.shield,
			"about": "Takes damage before your health does. Stays until it is used up. Some skills go through it."})
	if battle.sealed != "":
		on.append({"id": "muddled", "name": "Muddled",
			"about": "“%s” will not come out: say a different idiom. Lasts this turn." % battle.sealed})
	if battle.boost > 0:
		on.append({"id": "drink", "name": "Warm drink",
			"about": "Every spell does %d%% more. Lasts this fight." % battle.boost})
	if battle.weapon > 0:
		on.append({"id": "weapon", "name": "Weapon in hand",
			"about": "Strike spells do %d%% more, while you hold it." % battle.weapon})
	return on


func _effects_on_foe() -> Array:
	var on: Array = []
	if battle.weaken > 0:
		on.append({"id": "weakened", "name": "Attack −%d%%" % battle.weaken,
			"about": "Its next attack does %d%% less. Stays until it attacks." % battle.weaken})
	if battle.hardened:
		on.append({"id": "stone", "name": "Stone skin", "about": "Your Strike does half. Lasts this turn."})
	if battle.winding:
		var next := battle.next_attack()
		on.append({"id": "winding", "name": "Winding up",
			"about": "%s comes next: %d damage. Guard or weaken it." % [next.name, int(next.damage)]})
	return on


## A name, its health in figures and a bar, to hang over a head; what was `lost` just now is shown in
## yellow past what is left. Under the box, a picture for each effect that is on them, to click.
func _health(id: String, who: String, value: int, most: int, colour: Color, lost: int, effects: Array) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.name = id
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 5)
	var plate := PanelContainer.new()
	plate.name = "box"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 12, Vector3(10, 6, 8))))
	stack.add_child(plate)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(150, 0)
	box.add_theme_constant_override("separation", 3)
	plate.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	head.add_child(Style.label(who, 14))
	head.add_child(LessonScreen._gap())
	var figures := Style.label("%d / %d" % [value, most], 12, Style.SOFT)
	figures.name = "hp"
	head.add_child(figures)
	var bar := ProgressBar.new()
	bar.max_value = most
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 11)
	var back := Style.box(Color("e8ddcc"), 6, Vector3.ZERO, 2)
	back.set_border_width_all(2)
	bar.add_theme_stylebox_override("background", back)
	var fill := Style.box(colour, 6, Vector3.ZERO, 2)
	fill.set_border_width_all(2)
	bar.add_theme_stylebox_override("fill", fill)
	if value == 0:
		bar.add_theme_stylebox_override("fill", StyleBoxEmpty.new())
	if lost > 0:  # a second bar behind, as far as the health was before
		var before: ProgressBar = bar.duplicate()
		before.value = value + lost
		var yellow := Style.box(Color("ffd23f"), 6, Vector3.ZERO, 2)
		yellow.set_border_width_all(2)
		before.add_theme_stylebox_override("fill", yellow)
		before.show_behind_parent = true
		before.set_anchors_preset(Control.PRESET_FULL_RECT)
		bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
		bar.add_child(before)
	box.add_child(bar)
	if not effects.is_empty():
		var row := HBoxContainer.new()
		row.name = "effects"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 5)
		stack.add_child(row)
		for one: Dictionary in effects:
			row.add_child(_effect(id, one))
	return stack


## The picture of an effect: click it for its detail, and again to shut it.
func _effect(side: String, one: Dictionary) -> TextureButton:
	var button := TextureButton.new()
	button.name = one.id
	button.texture_normal = load("res://assets/ui/effects/%s.svg" % one.id)
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size = Vector2(32, 32)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = one.name
	var key := "%s/%s" % [side, one.id]
	button.pressed.connect(func() -> void:
		shown_effect = "" if shown_effect == key else key
		_draw_plates.call_deferred())
	return button


## The open detail, if its effect is still on.
func _draw_detail(on_you: Array, on_foe: Array) -> void:
	var side := shown_effect.get_slice("/", 0)
	var found: Array = (on_you if side == "you" else on_foe).filter(
		func(one: Dictionary) -> bool: return one.id == shown_effect.get_slice("/", 1))
	if found.is_empty():
		shown_effect = ""
		return
	var detail := PanelContainer.new()
	detail.name = "detail"
	detail.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 12, Vector3(12, 8, 10))))
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(210, 0)
	column.add_theme_constant_override("separation", 4)
	detail.add_child(column)
	column.add_child(Style.label(found[0].name, 15))
	var about := Style.label(found[0].about, 13, Style.SOFT)
	about.name = "about"
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(210, 0)
	column.add_child(about)
	_plates.add_child(detail)


func _draw_result(into: Control) -> void:
	super(into)
	if last.halved:
		var halved := LessonScreen._line("Stone skin: only half got through.", 14, Style.SOFT)
		halved.name = "halved"
		into.add_child(halved)
	if not blow.is_empty():
		var line := LessonScreen._line(tell(battle.monster().name, blow), 15, Style.RED if blow.damage > 0 else Style.TEAL)
		line.name = "blow"
		into.add_child(line)
		if not battle.over():
			var next := LessonScreen._line("Next: %s, %s" % [battle.next_attack().name, foretell(battle.next_attack())],
				14, Style.SOFT)
			next.name = "next"
			into.add_child(next)


func _draw_foot(foot: Control) -> void:
	if battle.phase == Battle.TURN:
		super(foot)
		return
	var wait := LessonScreen._line("The %s is about to use %s…" % [battle.monster().name, battle.next_attack().name] if
		battle.phase == Battle.STRIKE else "The %s is coming apart…" % battle.monster().name, 15, Style.SOFT)
	wait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wait.custom_minimum_size = Vector2(0, 40)
	wait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(wait)


func _draw_won(into: Control) -> void:
	var title := LessonScreen._line("The %s comes apart!" % battle.monster().name, 24, Style.INK)
	title.name = "won"
	into.add_child(title)
	into.add_child(LessonScreen._line("The words it was made of drift away.", 15, Style.SOFT))
	var spoils := HBoxContainer.new()
	spoils.alignment = BoxContainer.ALIGNMENT_CENTER
	into.add_child(spoils)
	var acorns := Style.acorns("+%d" % loot, 24)
	acorns.name = "loot"
	spoils.add_child(acorns)
	var crystal: String = battle.monster().crystal
	var found := HBoxContainer.new()
	found.name = "crystal"
	found.add_theme_constant_override("separation", 4)
	var art := TextureRect.new()
	art.texture = load(Inventory.picture(crystal))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.custom_minimum_size = Vector2(52, 52)
	found.add_child(art)
	var named := Style.label("+1 " + Inventory.catalogue()[crystal].name.to_lower(), 18)
	named.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	found.add_child(named)
	spoils.add_theme_constant_override("separation", 18)
	spoils.add_child(found)
	var sum := 0
	var best: Array = _scores[0]
	for one: Array in _scores:
		sum += one[0]
		if one[0] > best[0]:
			best = one
	var casts := LessonScreen._line("Casts: %d · average score %d · best: “%s” %d" % [_scores.size(),
		roundi(float(sum) / _scores.size()), best[1], best[0]], 14, Style.SOFT)
	casts.name = "casts"
	into.add_child(casts)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	into.add_child(foot)
	foot.add_child(LessonScreen._button("done", "Back to the forest", "E", close, Style.TEAL))


func _draw_lost(into: Control) -> void:
	var title := LessonScreen._line("The %s was too much this time" % battle.monster().name, 22, Style.INK)
	title.name = "lost"
	into.add_child(title)
	var kept := LessonScreen._line("Your acorns, bag and spells are safe. You wake with %d HP: a dish heals more." %
		inventory.hp, 15, Style.SOFT)
	kept.name = "kept"
	into.add_child(kept)
	var tip := LessonScreen._line("Tip: guard before a big attack, or say a spell again until all of it lands.", 14,
		Style.TEAL)
	tip.name = "tip"
	into.add_child(tip)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 10)
	into.add_child(foot)
	foot.add_child(LessonScreen._button("again", "Try again", "R", func() -> void: again.emit()))
	foot.add_child(LessonScreen._button("done", "Back to the camp", "E", close, Style.TEAL))
