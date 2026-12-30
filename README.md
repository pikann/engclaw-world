# Engclaw World

A small 3D town where you practise English by speaking with the people in it. Built with
[Godot](https://godotengine.org) 4.8 and GDScript, and played through
[Engclaw](https://github.com/pikann/engclaw), which owns the microphone, the speech models and the AI.

Early development: you can walk around the town square and into all its shops, and talk with all 21 named
townsfolk. Each has their own manner and voice. So far only Mia, Theo, Lulu and Juno sell anything.

## Run

Open the folder in Godot 4.8, or:

```sh
godot --path .
```

**WASD** or arrows walk, **Shift** runs, **E** uses a door or a seat, drag turns, the wheel zooms and
The bar in the corner holds the map (**Tab**), bag (**I**), spell book (**B**), friends (**O**) and home
(**H**). The map shows the places to travel to, and Home takes you to your front door;
besides them, only the bag works so far; `godot --path . -- --sample-bag` fills it with examples.

A new player wakes up in their attic room. The front door leads to the yard, and the gate to the
town square. **H** brings you home again.

Order from Mia by voice and confirm the card to buy. A new player has 50 acorns, with no way to earn
more yet. Acorns, the bag, the player's look and where the furniture stands are saved in `save.json` in
Godot's user folder.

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
and farm plots. Ask what there is, what something needs, or to see the catalogue. Materials will be
grown in the yard; until then a player starts with a pile of them. A new player's 50 acorns buy only
the cheapest things, such as a square of paving or a plot; `--sample-bag` gives 5000 to try it with.

At home and in the yard, **F** (or Arrange) lets you furnish the place. Everything that stands there to
begin with can be moved too, down to the trees and the paving; only the house, the fence and the gate
stay. Click a piece to pick it up, or one in storage, and click again to put it down; **R** or a right
click turns it, **X** puts it away, dragging turns the view, **WASD** pans and **Esc** lets go or
finishes. Square paving and plots keep to a grid, so squares side by side make a path or a field; nothing can
stand on a plot, which is for planting (not open yet).

To do it by voice, ring Juno with **J**, hold **V** and say where things go, such as "put the sofa under
the window". You can buy from her on the phone too.

Walk up to anyone and press **E** to talk. Hold **V** to speak; **R** replays, **C** hides captions, **F** shows
how you said it and **Esc** leaves. Real replies need an Engclaw that serves `/v1/chat`, which is not
released yet; the fake server has a short script instead. Each character's own voice needs an Engclaw whose
`/v1/speak` takes `voice` and `speed`; an older one reads everyone in your practice voice, and Mandarin is
always read by the system's voice. Either way the game raises or lowers the pitch for children, the old and
the big.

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
| `data/looks.json` | What the player can look like, and what each costs |
| `data/parts.json` | How the character parts are built, and those only the townsfolk wear |
| `data/crowd.json` | How the guests and stand-ins look |
| `data/rules.json` | What every character is told by the AI: the rules, the player's level, the opening |
| `data/furniture.json` | What Juno sells and what each piece costs, and how the house and yard start out |
| `src/api` | The Local API client and the fake server |
| `src/npc` | Conversations |
| `src/ui` | The talk screen, the task bar, the bag, the style book, the catalogue and the arranging panel |
| `src/game` | What the player owns, the save, the shop, the wardrobe and the furniture |
| `src/world` | The player, the camera and the areas you can walk in |
| `src/dev` | Developer screens, not part of the game |
| `assets` | Models, textures, fonts and sounds; each one listed in `ASSET_LICENSES.md` |
| `tests` | Headless tests |

## Large files

Assets are stored in Git directly, **without Git LFS**, so that a fork or a plain clone gets
everything. Keep each file under 10 MB; if the game ever needs bigger ones, decide again.

## Licence

Code: [GPL-3.0-or-later](LICENSE). Assets: see [ASSET_LICENSES.md](ASSET_LICENSES.md).
