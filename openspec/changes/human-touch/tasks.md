# Tasks

## 1. Measure first

- [x] 1.1 Add a test helper in `tests/` that plays keep-ups or a trick many times and reports spread of height, rhythm, spin, hips and hands, plus how far the hips and feet travel between touches; verify it reproduces the 0.13.0 numbers (0.96 m, 0.72 s, hips 0.3 cm)
- [x] 1.2 Find out why the body moves only about 2 cm between loose touches although the landing scatter is up to 26 cm; verify by writing the cause into design.md under Context

## 2. Touches that vary and show the timing

- [x] 2.1 Add `tempo` to `Freestyle` (clock after the contact, launch height, and the time `TrickPose` reads between physics steps), 1.0 for captured moves; verify all existing suites pass with tempo fixed at 1.0
- [x] 2.2 Let tempo and spin wander from touch to touch, by quality; verify new tests for "Touches vary" and "Variation never costs a good player the ball" pass on all three assist levels
- [x] 2.3 Make landing distance follow quality as specified, using the finding of 1.2; verify a test for "Timing shows in the ball" passes
- [x] 2.4 Run `tricks`, `lines`, `people`, `challenges` and `runs`; verify 0 failed

## 3. Rhythm from the thumb

- [x] 3.1 Low, normal and high keep-ups from how long the button is held; verify tests for all scenarios of "The press sets the height" and "Other ways to play keep their height" pass
- [x] 3.2 Update the tip of the keep-up in the trickbook, the lesson hint if it mentions holding, and the README; verify the `interface` suite passes and the texts describe the three heights
- [x] 3.3 Build an APK with groups 2 and 3 and give it to the user to try the new tap; verify by their answer before tuning anything else (0.13.1; the answer was "just make it fun to play", which is group 6)

## 4. A body that stays alive

- [x] 4.1 Weight, knees and arms between touches, paced by the time to the next contact, fading out in stalls; verify tests for "The body does not wait like a statue" and "Stalls stay calm" pass
- [x] 4.2 Small steps after the ball through the rig's step logic; verify the test for "Feet adjust with steps" and the existing standing-feet tests pass
- [x] 4.3 Step, lowering, stretch and opposite arm driven by how far off the ball will come down; verify a test for "A loose ball is saved visibly" passes
- [x] 4.4 Film standing keep-ups, loose keep-ups and a rival through the game camera next to 0.13.0; verify nothing looks nervous, slides or pops

## 5. Tricks that fit the ball

- [x] 5.1 Choose the tempo of aerial leg tricks from the height of the ball they are played from, within 0.9 to 1.15; verify tests for "Tricks fit the height of the ball", "Points and timing stay fair" and "Recorded moves are left alone" pass
- [x] 5.2 Vary trunk, arms and free leg per performance, fading out near the ball; verify tests for "A trick is never performed exactly the same way twice" and "The leg still goes round the ball" pass, the latter for every line of up to three strokes
- [x] 5.3 Film Around the World, Crossover and two drawn lines at low, normal and high tempo; verify the foot clears the ball (Crossover jumps and so keeps its time; more than one circle in a flight brushes the ball as before, see the spec)

## 6. Fun to play

- [x] 6.1 Measure with thumbs of different precision what ends a run; verify the biggest cause is written down in design.md
- [x] 6.2 No press by the ball is lost, saves after a bounce, one-touch restart after a drop; verify tests for "No press is lost" and "A drop costs no time" pass
- [x] 6.3 A streak can be heard and seen: rising notes, count at the ball, gold ribbon, record to chase; verify tests for "A streak can be felt" pass and the ribbon reads as gold on film

## 7. Integration

- [x] 7.1 Compare the cost of the game logic with 0.13.0 on the same computer; verify at most 0.1 ms more in the air and on the ground
- [x] 7.2 Run the full suite and the start check of the exported release; verify 0 failed and a clean start
- [x] 7.3 Raise the version, build the APK, update the pull request and send the APK to the user; verify the version shown by the package is the new one
