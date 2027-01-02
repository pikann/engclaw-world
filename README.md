# Engclaw World

A small 3D town where you practise English by speaking with the people in it. Built with
[Godot](https://godotengine.org) 4.8 and GDScript, and played through
[Engclaw](https://github.com/pikann/engclaw), which owns the microphone, the speech models and the AI.

Early development: you can walk around the town square and into all its shops, and talk with all 21 named
townsfolk. Each has their own manner and voice. So far only Mia, Theo, Lulu, Juno and Brokk sell anything.

## Run

Open the folder in Godot 4.8, or:

```sh
godot --path .
```

Each Mumble beaten drops a magic crystal of its size: small from a Murmur, medium from a Hush, large from a
Grumble. **Penny Hart**, the estate agent, sells six houses (`data/houses.json`), most with a floor upstairs,
and two widenings of the home island, for acorns and those crystals (`data/estate.json`). Moving house puts the indoor
furniture in storage. To look at one as it is on moving in, its rooms empty and your furniture in storage, without
touching your save: `godot --path . -- --house=garden_house` (or `storybook_cottage`, `japanese_house`, `stone_tower_house`, `timber_manor`, `ship_house`).

**WASD** or arrows walk, **Shift** runs, **E** uses a door or a seat, drag turns, the wheel zooms and
Once the Transform spell is learned, hold **Q**, say the name of a thing and let go to turn into it;
point at someone first to change them for a few seconds instead. Say “me” to change back. A better said
name lasts longer. What can be turned into is in `data/transform.json`; the lesson that teaches the spell
is not in the game yet, so try it with `--sample-bag`.

The bar in the corner holds the map (**Tab**), bag (**I**), spell book (**B**), friends (**O**) and home
(**H**). The map shows the places to travel to, and Home takes you to your front door;
besides them, the bag and the spell book work; `godot --path . -- --sample-bag` fills it with examples.

The square has four arches: Coven Academia to the north, the Waterfall to the south, the Knights' Barracks
to the west and Sproutsong Farm to the east.

**Hushwood**, through the west gate of the barracks or by the map, is the forest where the Mumbles are. Walk up to one and press **E** to fight it,
with at least one Strike spell registered. It is fought in turns: pick a spell (**1** to **4**), say it
(hold **V**), and the Mumble uses a skill; which one comes next is told beforehand. A Murmur throws burrs,
muddles you out of saying the same idiom twice running, or naps to heal. A Hush charges, raises thorns
that go through a shield, or drains your health into its own. A Grumble throws rocks, hardens so that your
next Strike does half, or winds up for a Log slam. How well a spell is said decides its strength. Winning
gives acorns; losing costs no items and you wake by the camp fire. The skills and numbers are in
`data/battle.json`.

Health stays as a fight leaves it; whoever is beaten wakes with half. Eat a restaurant dish from the bag
to heal. A drink from the coffee shop makes every spell 10% stronger for your next fight, and holding
one of Brokk's weapons adds 10% to Strike spells.

A new player wakes up in their attic room. The front door leads to the yard, and the gate to the
town square. **H** brings you home again.

**Sproutsong Farm**, through the arch on the east side of the square or by the map, is Grandpa Moss's
farm on its own island, as big as the square. A stream runs from the windmill hill round a great tree
hung with chimes and lanterns, and four bridges cross it. A dirt path winds up the hill's ledges to the windmill. Moss stands at the crossing before the west
bridge; talk with him about growing things. The planting itself is done at home.

**The Waterfall**, through the south arch of the square or by the map, is where you fish. Walk on to one of its seven stone steps and press **E**: each
fish wants four sentences with phrasal verbs, said one after another (hold **V**) to cast, hook, reel and land it.
A weak try never loses the fish. What you catch goes in your bag and in the spell book (**B**), where its
sentences can be heard and practised. The fish and their sentences are in `data/fish.json`.

**The Knights' Barracks**, through the west arch of the square or by the map, is the knights' own island: the keep on its terrace, the training
yard, the spell circle, the bunkhouse, the forge and the archery range. Captain Rowan, Bram and Ivy are
there to talk with, and Brokk is inside his forge: its fire and anvil, his work bench, the weapons on show
and a spot for trying them. Brokk sells eight weapons to hold: a wand, sword, bow, spell book, staff,
crystal ball, war hammer and shotgun. Ask to see them, or ask for one by name; you try it on the spot and
confirm before paying. Their runes and crystals can glow in nine colours, changed free on a weapon you
own. Holding one makes your Strike spells 10% stronger in a fight. Lessons there and registering spells are
still to come. The
gate on the east side leads back to the square, and the wooden gate on the west side leads to Hushwood.

Order from Mia by voice and confirm the card to buy. At the restaurant, order a dish from Marco and
ask for the bill: a dish takes acorns and fish you have caught. Ask either of them to show you the
menu to see it with pictures and order with a click. A new player has 50 acorns, and earns more by
selling what they grow. Acorns, the bag, the player's look and where the furniture stands are saved
in `save.json` in Godot's user folder.

**Theo** at the barber's changes skin tone, hair, hair colour, beard, eyes, eyebrows and mouth, and **Lulu** at the
boutique sells outfits, things to hold, such as a balloon or a teddy bear, and things for the face,
such as glasses or freckles. Ask them to show you the choices and their book
opens; **Esc** or Close shuts it. Ask aloud or click a picture to
see a choice on yourself, then keep it. Each part of an outfit or a thing takes its own colour, and
what you own can be recoloured for free. A visit to Theo costs 50 acorns; a new player has a welcome
voucher for one haircut and one hoodie. Outfits and things you own are in the bag, under Outfits and
Things.

**Juno** at the furniture store sells things for the house and the yard, for acorns and materials:
chairs, sofas and lamps, trees, bushes and flowers, rocks, benches, street lamps and mailboxes, paving
and farm plots. Ask what there is, what something needs, or to see the catalogue. Materials are
grown in the yard, and a piece asks for particular ones: a sofa takes melons, mangoes and tomatoes,
so furnishing a home takes practising the sounds. Every sound is wanted by something
(`data/furniture.json`). A player also starts with some. A new player's 50 acorns buy only
the cheapest things, such as a square of paving or a plot; `--sample-bag` gives 5000 to try it with.

At home and in the yard, **F** (or Arrange) lets you furnish the place. Everything that stands there to
begin with can be moved too, down to the trees and the paving; only the house, the fence and the gate
stay. Click a piece to pick it up, or one in storage, and click again to put it down; **R** or a right
click turns it, **X** puts it away, dragging turns the view, **WASD** pans and **Esc** lets go or
finishes. Square paving and plots keep to a grid, so squares side by side make a path or a field; nothing can
stand on a plot, which is for planting, and a planted plot can be moved but not put away.

**Planting.** **Barnaby** at the seed shop sells a seed for each of the 39 English sounds, and buys what you
grow. Ask him, or click a seed and buy it. At home, press **E** at a plot in the yard to plant one, then grow
it by speaking: hear a word and pick which of two it was, say each word, then a sentence with them in it.
**Mouth & tongue** shows how each sound is made, and **T** puts it away. The plant grows as you go and waits
as long as you like; harvest it for one to three stars and two to four of its plant. Each sound has a
plant of its own: thistles for “th”, strawberries for “s”. A sound you have harvested
once needs only two words and the sentence. **Grandpa Moss** at Sproutsong Farm explains it all. Judging a
sound needs an Engclaw that can score one (ENGC-361), which is not released yet; the fake server can.

To do it by voice, ring Juno with **J**, hold **V** and say where things go, such as "put the sofa under
the window". You can buy from her on the phone too.

Walk up to anyone and press **E** to talk. Hold **V** to speak; **R** replays, **C** hides captions, **F** shows
how you said it: the words heard, the sounds that came out differently, the mouth and tongue for them, and
your own recording with **P**, also in a lesson. **Esc** leaves. Real replies need an Engclaw that serves `/v1/chat`, which is not
released yet; the fake server has a short script instead. Each character's own voice needs an Engclaw whose
`/v1/speak` takes `voice` and `speed`; an older one reads everyone in your practice voice, and Mandarin is
always read by the system's voice. Either way the game raises or lowers the pitch for children, the old and
the big.

Each character knows only their own life and work. Ask them about anything else and they send you to
**Mr. Quill** at the library, who knows the world: its history (told only when you ask) and whom to see
for what. That is in `data/lore.json`; update its guide when a character or place is added.

To try speaking, open the developer screen with `godot --path . res://src/dev/main.tscn`, then hold
**V**, speak and release.

Without Engclaw, a debug build starts a **fake server** that "hears" a fixed sentence, so you can
work on the game alone. To force it: `godot --path . -- --fake`.

To use a real Engclaw from a development checkout, start Engclaw and the game with the same file:

```sh
ENGCLAW_LOCAL_API_FILE=/tmp/engclaw-api.json bun run dev   # in the engclaw repository
ENGCLAW_LOCAL_API_FILE=/tmp/engclaw-api.json godot --path .  # here
```

The file holds that launch's secret. Engclaw writes it readable by you only.

When Engclaw starts the game it passes `ENGCLAW_API_PORT` and `ENGCLAW_API_TOKEN`.

## Test

```sh
godot --headless --path . --import
godot --headless --path . -s tests/run.gd
```

The two WebSocket errors in the output are expected: one test connects with a wrong secret.

## Export

With Godot's export templates installed:

```sh
mkdir -p build
godot --headless --path . --export-release macOS build/EngclawWorld-macos.zip
godot --headless --path . --export-release Windows build/EngclawWorld.exe
godot --headless --path . --export-release Linux build/EngclawWorld.x86_64
```

## Layout

| Folder | What is in it |
| --- | --- |
| `data/npcs` | The townsfolk, one file each: their look, what they are doing, where they work or stand, who they are and how they talk, their voice and their tools |
| `data/sounds.json`, `data/articulation.json` | The 39 sound lessons, and how the mouth and tongue move, written by `bun tools/build_sounds.ts` from Engclaw's |
| `data/lore.json` | What Mr. Quill knows: the history of the world and a guide to its people and places |
| `data/looks.json` | What the player can look like, and what each costs |
| `data/parts.json` | How the character parts are built, and those only the townsfolk wear |
| `data/crowd.json` | How the guests and stand-ins look |
| `data/rules.json` | What every character is told by the AI: the rules, the player's level, the opening |
| `data/furniture.json` | What Juno sells and what each piece costs, and how the house and yard start out |
| `data/battle.json` | The Mumbles' health, skills and loot |
| `data/farm.json` | Seed and harvest prices, the plant of each sound, and how to make each sound |
| `src/api` | The Local API client and the fake server |
| `src/npc` | Conversations |
| `src/ui` | The talk screen, the task bar, the bag, the style book, the catalogue, the arranging panel, the seed counter, the lesson and the mouth and tongue panel |
| `src/game` | What the player owns, the save, the shop, the wardrobe, the furniture, the plants and their lessons |
| `src/world` | The player, the camera and the areas you can walk in |
| `src/dev` | Developer screens, not part of the game |
| `assets` | Models, textures, fonts and sounds; each one listed in `ASSET_LICENSES.md` |
| `tests` | Headless tests |

## Large files

Assets are stored in Git directly, **without Git LFS**, so that a fork or a plain clone gets
everything. Keep each file under 10 MB; if the game ever needs bigger ones, decide again.

## Licence

Code: [GPL-3.0-or-later](LICENSE). Assets: see [ASSET_LICENSES.md](ASSET_LICENSES.md).
