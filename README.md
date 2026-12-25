# Zfreestyle

Open-world football freestyle: one ball, a small city by the sea, no opponents. Made with Godot 4.7 and GDScript.

![Solana Plaza at golden hour](docs/plaza.jpg)

## Run it

**From source** (desktop)

1. Get [Godot 4.7.2](https://godotengine.org/download), the standard version.
2. In Godot choose *Import*, pick `project.godot`, wait for the import to finish.
3. Press F5.

Without the editor: `godot --headless --import` once, then `godot` in this folder.

**Builds** for Windows, Linux and Android come out of the presets in `export_presets.cfg` (needs the export templates; Android also needs an SDK and a JDK 17+ in the editor settings, and your key in `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD`):

```
mkdir -p build/windows build/linux build/android
godot --headless --export-release Windows build/windows/Zfreestyle.exe
godot --headless --export-release Linux build/linux/zfreestyle.x86_64
godot --headless --export-release Android build/android/zfreestyle.apk
```

The very first start compiles shaders and takes longer than later ones. Saves live in Godot's user folder (`%APPDATA%\Godot\app_userdata\Zfreestyle`, `~/.local/share/godot/app_userdata/Zfreestyle`).

## Controls

| | Keyboard and mouse | Gamepad | Touch |
|---|---|---|---|
| Move, look | WASD, mouse | sticks | stick, swipe |
| Sprint | Shift | RT | Run |
| Flick the ball up, jump | Space | A | Flick |
| Touch; hold and release to strike | left button | X | Touch |
| Trick | right button | B | Trick |
| Modifier: close control, stalls, second set of tricks | Q | LB | Mod |
| Interact | E | Y | Use |
| Bring the ball back | R | RB | Ball |
| Camera behind you, zoom | C, wheel | R3 | |
| Trick shortcuts | 1 to 4 | D-pad | |
| Trickbook, map, pause | Tab, M, Esc | Back, D-pad up, Start | round buttons |

A trick is a button, a direction and what the ball is doing: Trick with the ball on the ground is a stepover, the same button with the ball in the air is a crossover, with a sideways direction an Around the World. In the air, press when the ring closes around the ball. The line at the bottom always shows what each button would do right now, and the trickbook demonstrates every move. Keys and buttons can be rebound in the settings; *Timing help* has three levels.

## What is in it

- **Ball**: rigid body with drag, spin lift and different grip, bounce and roll on stone, asphalt, turf, sand, wood, metal and netting. Tricks strike it at real contacts; nothing is glued to the foot.
- **42 tricks**: juggling, aerial, flick-ups, stalls and body moves, ground moves. 25 are open from the start, the rest come with the tiers.
- **Combos**: multiplier from variety, difficulty, timing and rhythm; repeats earn less; a drop loses the multiplier.
- **28 challenges and one that changes daily**: keep-ups, execution, score, variety, targets, time attack, ground and air control, stalls, free expression, two master exams, and a two-minute lesson.
- **City**: downtown, cage, skatepark, beach and pier, training grounds, rooftops. 16 places, 24 hidden golden balls, people, five lights of the day, benches to skip to the next one.
- **Progress**: five tiers from Rookie to Legend, trick mastery, records, coins, 27 pieces of clothing, hair and ball designs. Nothing costs real money.
- **Sound**: three layered songs that follow your play, effects per surface and body part, city, sea, birds and crowd.
- **Settings**: window, resolution, VSync, shadows, effects, 3D resolution, interface size, volumes, sensitivity, bindings, touch layout.

## Where things are

```
scenes/      world, player, football, interface (main scene: scenes/ui/boot.tscn)
scripts/
  autoload/      event bus, settings, sound
  player/        body, animation rig, input, camera, clothes
  football/      ball physics, dribbling, trail and contact effects
  freestyle/     tricks as data, the trick runner, combos, a bot that can play them
  challenges/    challenges as data, objectives, the runner that judges them
  progression/   progress, wardrobe catalogue, versioned save files
  world/         city, places, light, crowd, ambience
  ui/            every screen, HUD, touch controls
assets/      meshes, animation, materials, audio, fonts, icons
tests/       headless test suites
tools/       the scripts that built the assets (not needed to play)
```

To add a trick, a challenge, a place or a piece of clothing, add an entry to `scripts/freestyle/trick_library.gd`, `scripts/challenges/challenge_library.gd`, `scripts/world/places.gd` or `scripts/progression/closet.gd`. The formats are described at the top of the files, and the tests pick new entries up on their own.

## Tests

```
godot --headless --fixed-fps 60 -s tests/run_tests.gd               # everything
godot --headless --fixed-fps 60 -s tests/run_tests.gd -- tricks save   # some suites
```

Last full run: 1379 checks, 0 failed.

| Suites | Checks | What they look at |
|---|---|---|
| ball, player, combo | 61 | bounce, roll, spin and flight; no tunnelling through walls; movement, stairs, recovery; scoring rules |
| tricks | 200 | every trick is started by its own input, hits the ball where the foot is, ends safely, and fails when mistimed |
| challenges | 253 | valid data, no reward for just standing there, timers, drops, areas, restarts, rewards paid once |
| runs | 36 | a bot plays every challenge to the end with the real ball, including all seven daily ones |
| world, sound | 253 | all places reachable and solid, pickups, ramps, falling out of the world; sounds, loops, mix |
| interface | 516 | every button does something, back always leads back, every screen fits four window shapes at two sizes, gamepad focus, touch |
| save, boot | 60 | progress and settings survive a restart and damaged files; the game starts from the real first scene |

## Good to know

- **Frame rate is not measured on a real graphics card.** The machine this was made on has none. Scripts, animation and physics take under 2 ms per frame there; the plaza, the busiest place, needs about 1100 draw calls on high and 570 on low settings.
- **Android is not tested on a phone.** The package builds and is signed, the touch layout and the mobile renderer were checked on a desktop. Phones start on light settings.
- **Windows was built, not started.** Its packed data boots fine in the Linux engine. The Linux build was played with mouse and keyboard.
- **Nobody has listened to the audio yet.** It is computed by code and was checked by measurement only: tuning, loops, levels.
- Gamepad and touch input were tested with simulated events, not with a pad or a phone in hand.
- If the game is killed rather than closed, up to 20 seconds of progress are lost.

Not made: more trick footage (upper-body motion of most tricks is authored by hand, only walking, running, idling and gestures come from motion capture), replays or a photo mode, online features, other languages, a browser version, district streaming (the whole city fits in memory).

## Credits

- Motion capture: "The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217."
- Fonts: Barlow and Barlow Condensed by Jeremy Tribby, SIL Open Font License.
- Everything else (meshes, textures, songs, sounds, interface) was made for this project by the scripts in `tools/`.
- `.claude/skills` is a copy of [GodotPrompter](https://github.com/jame581/GodotPrompter).
