## One fight with a Mumble, in turns, with no scenery and no screen. The player casts an idiom spell by
## saying it, then the Mumble uses a skill; which one comes next is known beforehand, so that it can be
## answered. The kinds and their skills are in data/battle.json: a skill may hit, go through a shield
## ("pierce"), take the player's health for itself ("drain"), heal, stop an idiom being said again
## ("muddle"), halve the next Strike ("harden") or only wind up ("charge"). Losing costs nothing:
## nothing here touches what the player owns.
class_name Battle
extends RefCounted

const FILE := "res://data/battle.json"
const TURN := "turn"      # the player casts
const STRIKE := "strike"  # the spell has been cast, the Mumble has yet to strike
const WON := "won"
const LOST := "lost"

static var _data := {}

var kind: String
var phase := TURN
var turn := 0
var hp: int
var monster_hp: int
var shield := 0  # lasts until attacks have used it up
var weaken := 0  # per cent off the next attack that does damage
var sealed := ""       # the idiom that will not come out this turn
var hardened := false  # a Strike does half this turn
var winding := false   # the Mumble is winding up for a big skill
var can_seal := true   # false for whoever has no other spell to say
var boost := 0         # per cent more from every spell: a drink
var weapon := 0        # per cent more from a Strike: the weapon held
var _said := ""        # the idiom of the last cast


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


## Whether these spells can win a fight: only a Strike spell hurts a Mumble.
static func ready_with(spells: Array) -> bool:
	return spells.any(func(one: Dictionary) -> bool: return one.type == "strike")


func _init(which: String) -> void:
	kind = which
	hp = int(data().player_hp)
	monster_hp = monster_max()


func monster() -> Dictionary:
	return data().mumbles[kind]


func monster_max() -> int:
	return int(monster().hp)


func over() -> bool:
	return phase in [WON, LOST]


## The skill the Mumble uses next: they come round in the order they are written.
func next_attack() -> Dictionary:
	var attacks: Array = monster().attacks
	return attacks[turn % attacks.size()]


## What a spell of this type gives with the drink and the weapon added.
func strengthened(type: String, power: int) -> int:
	return roundi(power * (100 + boost + (weapon if type == "strike" else 0)) / 100.0)


## The player's turn: `spell` said with this score. What it gave: {"power", "fizzled", "halved"}, or {}
## when it is not the player's turn or the idiom is sealed.
func cast(spell: Dictionary, score: float, heard: String) -> Dictionary:
	if phase != TURN or spell.idiom == sealed:
		return {}
	var halved: bool = hardened and spell.type == "strike"
	var power := strengthened(spell.type, Idioms.power(spell.idiom, int(spell.stat), score, heard))
	if halved:
		power = roundi(power / 2.0)
	_said = spell.idiom
	match spell.type:
		"strike":
			monster_hp = maxi(0, monster_hp - power)
		"guard":
			shield = maxi(shield, power)
		"support":
			hp = mini(int(data().player_hp), hp + power)
		"tactics":
			weaken = maxi(weaken, power)
	phase = WON if monster_hp == 0 else STRIKE
	return {"power": power, "fizzled": Idioms.fizzled(score), "halved": halved}


## The Mumble's turn: {"name", "kind", "fx", "blocked", "damage", "healed"}, or {} when it is not its turn.
func strike() -> Dictionary:
	if phase != STRIKE:
		return {}
	var skill := next_attack()
	var out := {"name": skill.name, "kind": skill.kind, "fx": skill.fx, "blocked": 0, "damage": 0, "healed": 0}
	sealed = ""  # each lasts one turn
	hardened = false
	winding = false
	if skill.has("damage"):
		var blow := roundi(float(skill.damage) * (100 - weaken) / 100.0)
		weaken = 0  # it was for this attack
		if skill.kind != "pierce":
			out.blocked = mini(shield, blow)
			shield -= out.blocked
		out.damage = blow - out.blocked
		hp = maxi(0, hp - out.damage)
	match skill.kind:
		"muddle":
			if can_seal:
				sealed = _said
		"heal", "drain":
			out.healed = mini(monster_max() - monster_hp, int(skill.heal) if skill.kind == "heal" else int(out.damage))
			monster_hp += out.healed
		"harden":
			hardened = true
		"charge":
			winding = true
	turn += 1
	phase = LOST if hp == 0 else TURN
	return out
