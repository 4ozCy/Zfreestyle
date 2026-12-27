# Zfreestyle

Football freestyle for Android: one ball, one futsal hall, nine rivals, one cup. Made with Godot 4.7 and GDScript.

![Menu, the cup draw, a goal and the trophy](docs/hall.jpg)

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
| Keep it up; on the ground: foot on the ball, or knock it on while running | Touch | X |
| Tap to pass, hold and let go to shoot; ball in the air: volley and the like | Shoot | LT |
| Trick | Trick | B |
| Second set of tricks, stalls, close control | Mod: tap for the next trick, or hold | LB |
| Interact, ask somebody to play | Use, appears when there is something | Y |
| Bring the ball back | Ball | RB |
| Trickbook, challenges, pause | the three buttons at the top; the back button also pauses | Back, D-pad up, Start |
| Camera behind you, trick shortcuts | | R3, D-pad |

A trick is a button, a direction and what the ball is doing: Trick with the ball on the ground is a stepover, the same button with the ball in the air is a crossover, with a sideways direction an Around the World. In the air, press when the ring closes around the ball. You set the rhythm of the keep-ups: a quick tap keeps the ball low and fast, and it goes higher the longer you stay on the button. The better the timing, the closer the ball stays; a loose touch has to be stepped after. Press late and the foot still lunges for the ball, even after a bounce; after a drop one more Touch flicks it straight back up. While you hold Shoot, any trick button turns it into a fake. The words above the buttons (with a gamepad: the line at the bottom) always say what each one would do right now, and the trickbook demonstrates every move. Every move on the ground has a follow-up: press Trick again as it ends, or as the first leg lands for a real double stepover (Scissors, Heel Chop; Ball Roll, Roll and Stepover). Stick and buttons can be moved and resized in the settings, gamepad buttons can be changed; *Timing help* has three levels.

**Or draw it.** Slide the thumb on one of the three ball buttons and the body does what you draw. The stick stays free, so you can walk or run while you do it:

| Draw | on Trick | on Touch | on Flick |
|---|---|---|---|
| circle, ball in the air | the leg goes round the ball, the way you circle; every further circle once more | | jump and spin (with Mod: pirouette) |
| left, right | the leg goes over the ball | the ball goes to that side | side flip (cartwheel) |
| up | the other leg hops round it | a higher touch; in a stall: on to the thigh, chest, head | back flip (headspring) |
| down | catch it on the foot | catch it with whatever it reaches next; in a stall: one part down | L-kick (roll) |
| up or down to a side | | | butterfly, tornado kick (jump twist, split leap) |
| circle, ball on the ground | a scissors with the foot that goes this way round, then the feet take turns; with Mod: Sole Circle, Hocus Pocus | | |
| any direction, ball on the ground | the trick of that direction | | the flick-up of that direction |

Strokes add up: circle, circle, swipe is one line in one flight, as long as the ball stays up for it. What does not fit waits for the next touch. Let go as the foot meets the ball for a Perfect. Lines you land are kept in the trickbook under *Yours*. Drawing needs a touch screen; on a gamepad the trickbook puts any trick on the D-pad.

**Cheat:** Settings, Cheats, *Unlock everything* makes you a Legend and opens every trick, challenge and outfit. Your own progress stays underneath; switch it off and everything is as before.

## What is in it

- **The Cup**: eight in the draw, three rounds, lose and you are out. Whoever you meet plays their own game, a duel or a battle. Win the final and the trophy goes up over your head. It opens once you have beaten Milo and Tess.
- **Matches like on TV**: the two are introduced, the camera comes down from the roof, cuts to whoever scored, shows your goals again in slow motion from behind the net, and the winner gets the boards, the stands and confetti.
- **Celebrations**: jump for joy, toprock, kick dance or backflip, all from motion capture. The rivals have theirs too.
- **A real crowd**: the hall murmurs, roars at goals, gasps at near misses and balls through the legs, and groans when a long combo falls apart.
- **Players**: eight faces, a ponytail that swings, cloth with folds that trails behind, eyes that follow the ball, breath that gets heavier with running.
- **Movement**: motion matching. Eight times a second the body looks through nearly three minutes of captured movement for the moment that fits what you want and where the feet are, and carries on from there, so starts, stops, cuts and turns are steps a person took, also under a ball that is kept up on the move. Feet that stand stay where they are.
- **Awareness**: on top of that every body near you minds itself. The hips have weight and lag behind what a pose asks for, the trunk leans with every change of speed and stays over the feet, ankles stop where an ankle stops, legs and hands go around each other, a foot that is behind swings through before a skill begins, and the head turns before the body does. The nearest people at the side do the same, turn with steps and make room.
- **Ball**: a rigid body with drag, spin lift, and its own bounce on floor, boards and nets. Tricks and shots strike it at real contacts; nothing is glued to the foot.
- **Shots**: volley, half volley and side volley are built from a captured full-power kick, the ones off the ground are modelled on it. Hold Shoot and the leg draws back, further the harder it gets; a tap is a side-foot pass. With the ball in the air it is a volley or half volley; with the stick to the side a side volley, back a bicycle kick, with Mod a header. With Mod on the ground: rabona and backheel. You get under the ball by yourself, a ball that is too low is flicked up first, and a goal that lies that way is aimed at: the better the timing, the truer. The bicycle kick is a real recording, fall and getting up included.
- **80 tricks and your own lines**: juggling, aerial, flick-ups (sombrero and overhead flick among them), stalls, 29 moves on the ground, 12 acrobatic ones, 7 shots. 48 are open from the start, the rest come with the tiers. On top of that any string of circles and crossovers that fits into one flight is a trick with a name, 159 of them, none locked.
- **Dribbles that go somewhere**: under 17 of the ground moves the body does what somebody really did past a defender, drop of the shoulder, wide plant and push-off included; the feet are led to the ball on top of that. You run on after the ball where the stick points.
- **A streak you can hear and see**: every clean touch is a note, one higher than the last, the count stands where you met the ball, and the ball draws a gold ribbon while everything goes right. Your best is there to chase.
- **Moves under the ball**: flips, cartwheel, butterfly, spins, a roll and more, each one a real recording of the whole body, with the ball kicked just high enough to come down where the move ends.
- **Freedom to move**: walk, run and turn with the ball in the air, send ground tricks where the stick points, pass the ball from foot to thigh to chest to head.
- **Nine rivals**: freestyle battles, round against round, and 1 v 1 duels to five points on a small court, where a ball through the legs counts double.
- **38 challenges and one that changes daily**: keep-ups, execution, score, variety, targets, time attack, ground and air control, stalls, free expression, battles, duels, exams, and a two-minute lesson.
- **People**: a good combo brings them over from the touchline, a clean finish earns tips. Roll the ball to somebody and they play it back, or ask them to play keepy uppy.
- **Replay**: the last nine seconds at any speed from five cameras.
- **Combos and progress**: multiplier from variety, difficulty, timing and rhythm; five tiers from Rookie to Legend, trick mastery, records, coins, 41 pieces of clothing, hair and ball designs, 4 celebrations. Nothing costs real money.
- **Settings**: stick and button layout, sensitivity, vibration, interface size, effects, automatic or fixed resolution, a speed test that finds the faster graphics driver, volumes, gamepad buttons, cheat.

## Where things are

```
scenes/      world, player, football, interface (main scene: scenes/ui/boot.tscn)
scripts/
  autoload/      event bus, settings, sound
  player/        body, motion matching, animation rig, input, camera, clothes
  football/      ball physics, dribbling, trail and contact effects
  freestyle/     tricks as data, the trick runner, combos, a bot that can play them
  challenges/    challenges and rivals as data, objectives, the runner that judges them, duels, the cup
  progression/   progress, wardrobe catalogue, versioned save files
  world/         the hall, people, shows, replay, ambience
  ui/            every screen, HUD, touch controls
assets/      meshes, animation, materials, audio, fonts, icons
tests/       headless test suites
tools/       the scripts that built the assets (not needed to play)
```

To add a trick, a challenge, a rival or a piece of clothing, add an entry to `scripts/freestyle/trick_library.gd`, `scripts/challenges/challenge_library.gd`, `scripts/challenges/rivals.gd` or `scripts/progression/closet.gd`. The formats are described at the top of the files, and the tests pick new entries up on their own.

## Tests

```
godot --headless --fixed-fps 60 -s tests/run_tests.gd               # everything
godot --headless --fixed-fps 60 -s tests/run_tests.gd -- tricks save   # some suites
```

The tests run far faster than play. On an overloaded computer that can crash Godot itself, in its audio thread (it frees a sound's old volume after two frames, however short they are); run the suite again then.

Last full run: 2651 checks, 0 failed.

| Suites | Checks | What they look at |
|---|---|---|
| ball, player, combo | 61 | bounce, roll, spin and flight; no tunnelling through walls; movement, recovery; scoring rules |
| motion | 128 | the animated body frame by frame through all tricks and dribbling: no joint flips over, the hips have weight, ankles keep to their limits, hands stay out of legs, standing feet stay where they are, gestures, celebrations, eyes and breath |
| touch | 84 | keep-ups differ from each other, timing and press length show in the ball, no press by the ball is ever lost, saves, a body that lives between touches |
| lines | 570 | drawing: every line of up to three strokes lands with either foot, strokes added in flight, letting go in time, stalls from part to part, what a thumb draws is read right, tricks fit the height of the ball |
| tricks | 423 | every trick is started by its own input, flows into a follow-up, dribbles travel with the ball, hits the ball where the foot is, ends safely, and fails when mistimed; shots meet the ball standing and running, and stay under the bar |
| shots | 45 | volleys, header and bicycle kick meet the ball and go in, an early press waits for the ball, Touch no longer shoots, a trigger is one press, dribble skills are slow enough to read |
| challenges | 343 | valid data, no reward for just standing there, timers, drops, areas, restarts, rewards paid once, battles and duels |
| runs | 45 | a bot plays every challenge to the end with the real ball, including all daily ones |
| people, replay | 82 | passes come back; keepy uppy together; shows, tips; people step aside for you and turn with steps; the replay shows what happened |
| world, sound | 346 | the ball stays in the hall, goals count, everybody stands where they belong and nobody in front of the star; the hall celebrates; automatic resolution; sounds, loops, mix |
| interface | 651 | every button on every screen answers a finger, lists scroll, several fingers at once, camera cutouts, the back button, four screen shapes at two sizes, gamepad focus, the cheat, a whole duel from line-up to replay, a cup from draw to trophy |
| save, boot | 134 | progress, settings and the cup survive a restart and damaged files; the game starts from the real first scene |

## Good to know

- **Little tested on a phone.** 0.9.0 ran at a steady 60 fps at the highest settings on the one phone it was tried on. This version has not been on a phone yet. The package builds and is signed; touch was tested with simulated fingers, camera cutout included, and the look with both phone renderers on a computer.
- **A picture costs what it did in 0.9.0** (measured on a computer without graphics chip). If a phone cannot keep up, the automatic resolution goes down a step. *Settings, Gameplay, Show frame rate* writes the numbers at the bottom left.
- **Nobody has listened to the audio yet.** Songs and effects are computed by code, the crowd is cut from recordings; all of it was checked by measurement only: tuning, loops, levels.
- Gamepad input was tested with simulated events, not with a pad in hand.
- If the game is killed rather than closed, up to 20 seconds of progress are lost.

Not made: captured ball juggling, because nobody gives any away under a free licence (walking, running, turning, idling, gestures, balancing on one leg, the 12 acrobatic moves, the volleys and the bicycle kick are motion capture; the tricks with the ball are keyed by hand after slow-motion footage of real players, shots follow captured kicks, where a foot meets the ball is authored by hand); juggling while sitting; saving a replay as a video, online features, other languages.

## Credits

- Motion capture: "The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217."
- Movement: [100STYLE](https://zenodo.org/record/8127870) by Ian Mason, Sebastian Starke and Taku Komura, CC BY 4.0; parts of it were retargeted to this skeleton.
- Bodies, skin, hair and the cut of the clothes started from [MakeHuman](http://www.makehumancommunity.org) and its asset packs, all listed there as CC0: MakeHuman team; short messy hair by Cortu; hair 02 by culturalibre; hair bun by Rehman Polanski; cap by Margaret Toigo. The files of hair 02 and the bun still carry an older AGPL3 note inside; the pack's own list says CC0.
- Crowd, all given away as CC0 on freesound.org: [Crowd reaction at ice hockey match](https://freesound.org/s/268932/) by icmusic, [Millerntor Stadium Crowd Reaction Goal](https://freesound.org/s/829455/) by itmightgetloud, [Crowd Ooohs and Ahhhs in Excitement](https://freesound.org/s/264499/) by noah0189, [Crowd Ouch](https://freesound.org/s/324897/) by a user who has left.
- Fonts: Barlow and Barlow Condensed by Jeremy Tribby, SIL Open Font License.
- Everything else (hall, trophy, textures, songs, other sounds, interface) was made for this project by the scripts in `tools/`. `build_character.py` needs the MakeHuman data next to it, see the top of `tools/human.py`; `build_crowd.gd` and `build_portraits.gd` photograph the finished players for the stands and the menus.
- `.claude/skills` is a copy of [GodotPrompter](https://github.com/jame581/GodotPrompter).
