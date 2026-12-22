# Triple Tile Tap

Repository: https://github.com/Gilgamesh420beans/Triple-Tile-Tap-
Website and privacy policy (GitHub Pages): https://gilgamesh420beans.github.io/Triple-Tile-Tap-/

A triple tile-matching puzzle for iPhone and iPad, built in **Godot 4.8** with GDScript.
Made in memory of a kind and strong grandmother.

## Open and play

1. Install **Godot 4.8 (standard, not .NET)** from godotengine.org.
2. In the Project Manager choose **Import** and select this folder's `project.godot`.
3. Press **F5** (Run). The desktop window is phone-shaped.

## What's in the game

- **1000 levels.** Levels 1–3 teach the game, 4–15 are easy, then difficulty climbs
  from Medium to Hard across the rest. Every 10th level is a breather, every 25th a
  challenge, and a gentle wave keeps neighbouring levels from feeling the same.
- **34 board shapes** (heart, snowflake, spiral, star, flower, butterfly, smiley, moon,
  pine tree, cottage, paw print, kitty, fish, lucky clover, rainbow, crown, sunshine,
  teacup, two hearts and more), each built in **7 layer styles** (Pyramid, Stacked,
  Terraced, Towers, Walls, Scattered, Layer cake), on square or honeycomb grids, rotated
  and mirrored. That gives over 200 different designs across the 1000 levels; shapes are
  dealt like cards so the same one never comes up twice in a row.
- **Levels 100–108: the hidden message.** Each is a block with a gold letter buried at the
  bottom: T, H, A, N, K, Y, O, U and a heart. The letter appears as you dig down and stays
  on the board, in gold, when you finish. Together they spell THANK YOU ♥.
- **After level 108:** a thank-you pop-up.
- **After level 1000:** a thank-you pop-up, a **Master of Triple Tile Tap certificate**
  with the player's name (saved as a picture), and **New Game+**.
- **New Game+:** play all 1000 levels again. Optional "one fewer slot" toggle (4 instead
  of 5) and an Undo button with no limit.
- **Credits** with the dedication and every source.
- **Tray:** 5 slots. A 6th can be added for one level with +1 Slot, or kept forever with
  a one-time purchase.
- **One powerup per level:** Rewind (puts the last 3 tiles back), God tile, or +1 Slot.
  Watch a short ad to use it; free for ad-free players.
- **God tile:** pick any animal still on the board, confirm twice, and its most buried
  tile jumps into the tray.
- **Out of space pop-up:** when the tray fills, offers Rewind or God tile (if the level's
  powerup is unused), the 6th slot purchase, Try again, or Main menu.
- **Difficulty:** levels 1-3 Tutorial, 4-19 Easy, 20-49 Medium, 50-99 Hard, then from 100 a
  repeating Medium, Hard, **Very hard** (the hidden-letter levels 100-108 stay Medium).
  Every level is the same board every time it's played. Every board is checked to be
  winnable with 5 slots (4 in New Game+ minus one). `tests/difficulty_report.gd` prints
  layers and difficulty per level.
- **Very hard levels** are Cascade boards (rows of tiles that each overlap the next, with a
  spine covering the row starts, so one tile is free at the start). Their animals are tuned
  with an exact solver (`tools/solver.c`, run by `python3 tools/tune_levels.py`) so that
  almost every decision has a losing pick and only a few safe deviations exist in the
  whole game. Results are stored in `data/level_seeds.json`; the game checks the stored
  winning order still works when the level loads. Re-run the tuner if layouts change.
- **Purchases:** ad-free for 1 year (auto-renewing, ~$1), ad-free for 10 years (~$10),
  6th tray slot forever (~$2), plus Restore purchases.
- **Test mode:** without the plugins (Windows, editor), ads and purchases are simulated.
- **Dev mode:** every level unlocked, unlimited powerups, no ads, "Win this level". Only in
  the editor and in exports with the custom feature `dev_tools`; never in App Store builds.
- **Dev panel** (Godot editor only; main menu and pause menu): set levels finished, New
  Game+ (unlocked / playing / one fewer slot), the 6th slot and ad-free, and **Beginner
  view**, which shows the game exactly as a brand-new player sees it without touching your
  own save.
- Every board is guaranteed solvable: the generator plays out a legal order first,
  assigns the animals in threes along it, then replays it with the tray rules.

## Editing the personal text

Everything personal is in **`scripts/credits_data.gd`**: the dedication, the two thank-you
messages, an optional "Made by" name, and **the animal art credits, which you need to fill
in** (see `CREDITS.md`).

## Project layout

| Path | What it does |
|---|---|
| `scripts/credits_data.gd` | Dedication, thank-you messages, art credits |
| `scripts/shapes.gd` | The 34 board shapes, plus the THANK YOU letters |
| `scripts/layout_builder.gd` | Turns a shape into stacked layers (the 7 styles) |
| `scripts/level_data.gd` | Difficulty and design for each of the 1000 levels |
| `scripts/board_generator.gd` | Solvable animal placement and verification |
| `scripts/screens/game_screen.gd` | Board, tray, matching, boosters, win/lose |
| `scripts/screens/menu_screen.gd`, `level_select_screen.gd`, `credits_screen.gd` | Menus |
| `scripts/ui/popups.gd` | Letter reveals, thank-you pop-ups, New Game+ panel |
| `scripts/ui/certificate.gd` | Certificate drawing, preview and saving |
| `scripts/autoload/settings.gd` | Saved progress, settings, New Game+, boosters, dev mode |
| `scripts/autoload/shop.gd` | Rewarded ads and ad-free purchases (values marked REPLACE) |
| `docs/` | Website for GitHub Pages: privacy policy and support page |
| `.github/workflows/tests.yml` | Runs the automated test on GitHub on every push |
| `scripts/autoload/sfx.gd` | Sounds and music (generated in code) |
| `scripts/animals.gd` | Which images are tile types |
| `art/animals/` | The 26 tile images from the Unity project |
| `tests/` | Automated check |

Grid coordinates match the Unity `TileModel.gridPos`: a tile spans 2 grid units, so an
offset of 1 is half a tile, and a tile is covered by anything in a higher layer within ±1.

### Common changes

- **Difficulty:** `hardness()` and `level_cfg()` in `level_data.gd`.
- **New shapes:** add an entry to `INFO` and a case to `inside()` in `shapes.gd`.
- **New layer styles:** add to `STYLES` in `layout_builder.gd`.
- **The hidden message:** `MESSAGE` and `GLYPHS` in `shapes.gd` (one level per glyph,
  starting at level 100).
- **Animals:** `NAMES` in `animals.gd`. `gallic-rooster` and `panda-bear` are held back
  because they look like `chicken` and `panda`.

## Automated test

```
godot --headless --path . res://tests/test.tscn
```

Generates all 1000 levels and checks each is solvable and that the letter levels have the
right letter, plays levels through the real game screen (including a letter level and
New Game+), and opens every pop-up, the certificate and the credits.

## Memory and stability

- Each level's board, tray, undo history and data are released as soon as the level
  ends or the screen closes (`_release()` in `game_screen.gd`).
- Undo history is capped at 60 steps; iOS low-memory warnings trim it to 3.
- Animations check the screen still exists after every `await`.
- Settings are saved at most every 0.5 s, and immediately when the app is backgrounded.
- The automated test plays and abandons 15 levels and checks node counts return to the
  start with 0 orphan nodes.

## Putting it on an iPhone

The full step-by-step guide (GitHub, testing, Mac, AdMob, in-app purchases, TestFlight,
App Store review) is in the separate setup guide document.


Godot can only export iOS builds **from a Mac with Xcode installed**; Windows can run and
edit the game but not do this step. Options: your own Mac, a friend's for an afternoon,
a used Mac mini, or a rented cloud Mac.

On the Mac:

1. Install Xcode (App Store) and Godot 4.8. Sign into Xcode with your Apple ID
   (Xcode > Settings > Accounts).
2. In Godot: **Editor > Manage Export Templates > Download and Install**.
3. **Project > Export > Add… > iOS** and set:
   - **App Store Team ID**: your 10-character team ID (with a free account Xcode shows a
     "Personal Team").
   - **Bundle Identifier**: e.g. `com.yourname.tripletiletap`.
   - **User Data > Accessible From Files App**: **On**. This is what lets the saved
     certificate show up in the Files app (On My iPhone > Triple Tile Tap), where it can
     be shared, printed or saved to Photos.
   - **Icons**: use `icon.png` (1024 × 1024) for the App Store icon.
4. **Export Project** to an empty folder with no spaces in the name.
5. Open the `.xcodeproj` in Xcode, plug in the iPhone, pick it as the run target, set
   your team under **Signing & Capabilities**, and press **Run**.
6. First time on the phone: Settings > General > VPN & Device Management > trust your
   developer certificate, and turn on Settings > Privacy & Security > Developer Mode.

A **free Apple ID** works, but the app stops opening after about 7 days and has to be
reinstalled from Xcode. The **paid Apple Developer Program** removes that limit and adds
TestFlight.

## Licences

- Font: Fredoka, SIL Open Font License (`fonts/OFL.txt`).
- Engine: Godot, MIT License (shown in-game under Credits > Open-source licences).
- Tile art: see `CREDITS.md`.
