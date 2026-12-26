# Zfreestyle

Open-world football freestyle for Android: one ball, a small city by the sea, no opponents. Made with Godot 4.7 and GDScript.

![Solana Plaza at golden hour](docs/plaza.jpg)

## Run it

**On a phone:** copy the APK over, open it and allow the installation. 64-bit ARM, Android 7 or newer. It needs no permissions. The very first start compiles shaders and takes longer than later ones.

**Build it:** needs [Godot 4.7.2](https://godotengine.org/download) with export templates, an Android SDK and a JDK 17+ in the editor settings, and your key in `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD`.

```
godot --headless --import
rm -rf .godot/exported
mkdir -p build/android
godot --headless --export-release Android build/android/zfreestyle.apk
```

`.godot/exported` keeps converted copies and may hold outdated ones: until 0.5.1 every tall house was black on phones because of that. To check the packed game:

```
godot --headless --export-pack Android build/game.zip
cd build && godot --headless --main-pack game.zip -s "$PWD/../tests/check_pack.gd"
```

**Try changes quickly:** open `project.godot` in Godot and press F5. The mouse acts as one finger.

## Controls

| | Touch | Gamepad |
|---|---|---|
| Move | stick, bottom left | left stick |
| Look | swipe anywhere free | right stick |
| Sprint | Run: tap, lasts until you let go of the stick | RT |
| Flick the ball up, jump | Flick | A |
| Touch; hold and release to strike | Touch | X |
| Trick | Trick | B |
| Second set of tricks, stalls, close control | Mod: tap for the next trick, or hold | LB |
| Interact, ask somebody to play | Use, appears when there is something | Y |
| Bring the ball back | Ball | RB |
| Trickbook, map, pause | Tricks, Map, Pause; the back button also pauses | Back, D-pad up, Start |
| Camera behind you, trick shortcuts | | R3, D-pad |

A trick is a button, a direction and what the ball is doing: Trick with the ball on the ground is a stepover, the same button with the ball in the air is a crossover, with a sideways direction an Around the World. In the air, press when the ring closes around the ball. The words above the buttons (with a gamepad: the line at the bottom) always say what each one would do right now, and the trickbook demonstrates every move. Every move on the ground has a follow-up: press Trick again as it ends (Scissors, Heel Chop; Ball Roll, Roll and Stepover). Stick and buttons can be moved and resized in the settings, gamepad buttons can be changed; *Timing help* has three levels.

**Cheat:** Settings, Cheats, *Unlock everything* makes you a Legend and opens every trick, challenge, place and outfit, and the rooftop. Your own progress stays underneath; switch it off and everything is as before.

## What is in it

- **Ball**: rigid body with drag, spin lift and different grip, bounce and roll on stone, asphalt, turf, sand, wood, metal and netting. Tricks strike it at real contacts; nothing is glued to the foot, and feet do not pass through it.
- **52 tricks**: juggling, aerial, flick-ups, stalls and body moves, 22 ground moves. 29 are open from the start, the rest come with the tiers.
- **Combos**: multiplier from variety, difficulty, timing and rhythm; repeats earn less; a drop loses the multiplier.
- **28 challenges and one that changes daily**: keep-ups, execution, score, variety, targets, time attack, ground and air control, stalls, free expression, two master exams, and a two-minute lesson.
- **People to play with**: roll the ball to somebody and they play it back, sometimes at once, sometimes after a trick or two. Stand next to somebody and *Use* asks them to play keepy uppy: Touch sends the ball over, tricks keep it, and the longest rally is remembered.
- **City**: downtown, cage, skatepark, beach and pier, training grounds, rooftops. 16 places, 24 hidden golden balls, people who walk around things and each other, five lights of the day, benches to skip to the next one.
- **Progress**: five tiers from Rookie to Legend, trick mastery, records, coins, 27 pieces of clothing, hair and ball designs. Nothing costs real money.
- **Sound**: three layered songs that follow your play, effects per surface and body part, city, sea, birds and crowd.
- **Feel**: vibration on contact, a ring that shows how clean the touch was, camera kicks, a beat of slow motion on perfect hard tricks. Vibration and camera motion can be switched off.
- **Settings**: stick and button layout, sensitivity, vibration, interface size, effects, automatic or fixed resolution, a speed test that finds the faster graphics driver, volumes, gamepad buttons, cheat.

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

Last full run: 1653 checks, 0 failed.

| Suites | Checks | What they look at |
|---|---|---|
| ball, player, combo | 61 | bounce, roll, spin and flight; no tunnelling through walls; movement, stairs, recovery; scoring rules |
| motion | 57 | the animated body frame by frame through all tricks and dribbling: no joint flips over, standing feet stay where they are |
| tricks | 260 | every trick is started by its own input, every ground move flows into a follow-up, hits the ball where the foot is, ends safely, and fails when mistimed; the rainbow really comes from behind and over the head |
| challenges | 255 | valid data, no reward for just standing there, timers, drops, areas, restarts, rewards paid once |
| runs | 36 | a bot plays every challenge to the end with the real ball, including all seven daily ones |
| people | 30 | passes come back, at once or after a trick; keepy uppy together; they go home afterwards; travelling or a challenge ends it |
| world, sound | 274 | all places reachable and solid, nobody walks into anything, pickups, ramps, falling out of the world; automatic resolution; sounds, loops, mix |
| interface | 619 | every button on every screen answers a finger, lists scroll, several fingers at once, camera cutouts, the stick, the back button, four screen shapes at two sizes, gamepad focus, the cheat |
| save, boot | 61 | progress and settings survive a restart and damaged files; the game starts from the real first scene |

## Good to know

- **Hardly tested on a phone.** The package builds and is signed; touch was tested with simulated fingers, camera cutout included, and the look with the phone renderer on a computer.
- **Frame rate is not confirmed on a phone.** On the one phone it was tried on, 0.3.0 ran at 13 fps and 0.4.0 at 30 with a low 3D resolution. 0.5.0 draws about a third fewer things per picture, counted on a computer, and at low 3D resolutions the interface gets lighter too. *Automatic resolution* lowers the sharpness of the 3D picture until it runs smoothly. *Settings, Gameplay, Show frame rate* writes the numbers at the bottom left: frames per second, lines, time spent in scripts, drawing and graphics, graphics chip.
- **Nobody has listened to the audio yet.** It is computed by code and was checked by measurement only: tuning, loops, levels.
- Gamepad input was tested with simulated events, not with a pad in hand.
- If the game is killed rather than closed, up to 20 seconds of progress are lost.

Not made: more trick footage (upper-body motion of most tricks is authored by hand, only walking, running, idling and gestures come from motion capture), replays or a photo mode, online features, other languages, district streaming (the whole city fits in memory).

## Credits

- Motion capture: "The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217."
- Fonts: Barlow and Barlow Condensed by Jeremy Tribby, SIL Open Font License.
- Everything else (meshes, textures, songs, sounds, interface) was made for this project by the scripts in `tools/`.
- `.claude/skills` is a copy of [GodotPrompter](https://github.com/jame581/GodotPrompter).
