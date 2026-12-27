# Proposal

## Why

The freestyle feels weird without any single move being wrong, because it repeats like a machine: 30 keep-ups in a row all reach 0.96 m, all take 0.72 s, and put the hips within 3 mm of the same place each time. Timing hardly shows either. With presses up to 0.2 s off, the ball still reaches 0.90 to 0.96 m and the player moves about 2 cm between touches.

## What Changes

- **No two touches the same.** Height, spin and rhythm of every keep-up vary a little, within limits that keep good timing easy to continue.
- **Timing shows.** A perfect touch stays tight. A loose one drifts, and the player visibly steps, stretches or hops to save it.
- **The player sets the rhythm.** A quick tap keeps the ball low and fast, a normal press gives today's height, a held press goes high. Today a quick tap and a normal press do the same, so plain taps will feel lower and faster than before.
- **The body stays alive between touches.** Small steps, weight shifts and arms that balance, following the ball, instead of standing still until the next kick.
- **Aerial tricks fit the ball.** Under a low ball a trick is quick and tight, under a high one slower and bigger, and the same trick is never performed exactly the same way twice.

- **A mistake is not the end.** No press near the ball is ignored: a late one becomes a lunge that saves it, even after a bounce, and after a drop one more touch brings the ball straight back up.
- **A streak can be felt.** Clean touches climb a scale, the count stands at the ball, a gold ribbon follows it, and the own record is there to chase.

The last two were added after the first test build, when the wish was simply that it should be fun to play.

Not part of this: new tricks, challenges, modes, screens, or anything about the hall.

## Capabilities

### New Capabilities
- `juggling`: how keeping the ball up behaves: height, rhythm, variation, and what good and bad timing do to the ball
- `aerial-tricks`: how leg tricks in the air fit themselves to the ball they are played with
- `body-motion`: how a figure moves between and around ball contacts: staying alive, following the ball, saving a loose one

### Modified Capabilities

None. The project has no specs yet.

## Impact

- Code: `scripts/freestyle/freestyle.gd` (touches, clock, launch), `trick_pose.gd` (body between touches), `trick_motion.gd` (variation of the keys), possibly `scripts/player/body_rig.gd` (small steps). The bot, partner and rivals use the same code and change with it.
- Tests: `tests/test_tricks.gd`, `test_lines.gd`, `test_motion.gd`, `test_people.gd`, and `runs`, where a bot plays every challenge.
- Text: the tips for the keep-up in the trickbook and the README.
- Frame rate: stays at a locked 60 fps on highest settings. The only new drawing is the count and a longer ribbon behind the ball.
- Saves, settings, scoring and challenge goals stay as they are.
