# Design

## Context

See proposal.md for why. What matters for the approach:

- One runner plays everything. `Freestyle` has a clock `t` whose 0 is the contact, keys and events are written against that clock, and `_launch()` computes a flight that comes down at a given spot. `TrickPose` turns the state into a body pose every drawn frame, and `BodyRig` handles weight, balance and joints on top (0.13.0).
- `_launch()` already scatters the landing spot by quality (`SPREAD`: 26, 13, 6, 2 cm), but the height never depends on anything except the held button.
- The body moves only about 2 cm between touches even with loose timing, less than that scatter suggests. Why is not known yet and has to be found first (task 1.2).
- `Freestyle.rng` is seeded per figure, so tests can repeat a run exactly.
- There is no free motion capture of ball juggling. The torso and arms under keep-ups already come from other captures; the legs are keyed by hand. This change cannot be solved by swapping in recordings.

## Goals / Non-Goals

**Goals:**
- Fix the sameness where it is made (launch, clock, pose), so that all tricks and all figures get it at once.
- Keep every random choice in `Freestyle.rng`, so tests stay repeatable.

**Non-Goals:**
- Writing several versions of each trick by hand.
- Changing ground tricks, captured moves or the running animation.
- New settings. The assist level already covers how forgiving it is.

## Decisions

### 1. One `tempo` per performance instead of separate changes to speed and height
A flight's time grows with the square root of its height. Running the clock at `delta / tempo` after the contact and multiplying the launch height by `tempo²` keeps foot and ball together without touching a single key. It covers three things with one number: the variation of keep-ups (about ±3 %), tricks under low and high balls (0.9 to 1.15), and small differences between two performances.

- *Alternative, stretching the keys per performance:* copies arrays on every touch and does the same thing in more code.
- *Alternative, varying only the height:* the leg would arrive early or late at the next contact.

`t` before 0 is left alone, because there it counts down to a contact that physics has fixed. That also keeps the timing windows as they are. Tricks with a `clip` always get tempo 1.

### 2. Variation wanders, it does not jump
A person's rhythm drifts; it is not a dice roll per touch. Tempo and the pose offsets follow a value that moves part of the way to a new random target with each touch. The amounts depend on quality: smallest when perfect.

- *Alternative, independent random values:* reads as jitter, and can put two extremes side by side.

### 3. Height comes from the state of the button at the contact, then once more shortly after
Released before the contact is low, held is normal, and still held about 0.1 s after the contact lifts the ball to high. Bending a touch just after the contact exists already for drawn strokes (`_launch(..., true)`), so the same path is used.

- *Alternative, measuring how long it was held before the contact:* the ideal press is only 0.1 s before the contact, too short to tell three heights apart.
- *Alternative, separate buttons:* more on the screen, and nobody asked for it.

Only a real press has this meaning. `perform()`, which the bot, rivals and trickbook use, and passes to a partner keep the normal height.

### 4. Saves come from one number: how far off the ball will come down
`fall()` already predicts the landing spot. The gap between it and the comfortable spot, in body space, drives the step, the lowering, the stretch and the opposite arm. Because all of it grows with the gap, there is no separate "save" animation that could start and stop visibly.

### 5. Life between touches is added in `TrickPose`, feet stay with `BodyRig`
Sway, knees and arms are targets for springs that exist. Steps use the step logic of the rig, which already keeps standing feet from sliding. The pace comes from the time to the next contact, so it follows the player's rhythm. It fades to nothing in a stall and while a captured move plays.

### 6. Differences within a trick go only where the ball is not
Pose offsets apply fully to trunk, arms and the free leg and fade out near keys tied to the ball or a contact. That is what keeps the foot out of the ball.

## Risks / Trade-offs

- [Taps feel different: many players let go before the contact without thinking, so plain tapping becomes lower and faster] → This is the point of the rhythm control, but the biggest change in feel. Low is not lower than 35 cm, the boundary is one constant, and it goes to the user's phone before anything else is polished.
- [Variation makes juggling annoying] → It is smallest when timing is good, and a spec scenario demands 150 perfect touches without a drop.
- [Bots that play every challenge start to drop the ball] → Run the `runs` suite after every group, not only at the end.
- [A faster trick makes a leg snap] → Tempo limits, and the existing test for joints that turn too far in one frame.
- [Constant small movement looks nervous] → Film it next to 0.13.0 through the game camera and judge with the eye, not only by the numbers.
- [It still feels weird afterwards] → The measurements prove the repetition, not that it is the only cause. The user decides after trying it on the phone.

## Migration Plan

Nothing to migrate: saves, settings and challenge data do not change. To go back, revert the commits. The groups in tasks.md can be shipped one by one.
