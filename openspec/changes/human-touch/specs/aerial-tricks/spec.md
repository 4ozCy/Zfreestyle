# Spec Delta

## Purpose

Leg tricks around a ball in the air, such as Around the World and drawn lines: how their size and speed fit the ball, and how one performance differs from the next.

## ADDED Requirements

### Requirement: Tricks fit the height of the ball
An aerial leg trick SHALL be quicker and lower when the ball comes from a low touch, and slower and higher when it comes from a high one. Tricks with a hop or a second touch in the same flight SHALL keep their written time.

#### Scenario: Same trick from a low and a high ball
- **WHEN** Around the World is played once after a quick tap and once after a held press
- **THEN** the one after the quick tap takes less time from the first contact to the next possible touch
- **AND** its ball rises less high

#### Scenario: Limits
- **WHEN** the ball comes from any height
- **THEN** a trick takes no less than 0.9 and no more than 1.15 times its written time
- **AND** a trick with several circles is not slowed down beyond the height the foot can get over

### Requirement: The leg still goes round the ball
Whatever its tempo and variation, an aerial trick MUST keep the foot at the ball at its contacts, and a single circle MUST stay outside the ball everywhere else. Several circles in one flight brush the ball; tempo MUST NOT make that noticeably worse.

#### Scenario: Every line of up to three strokes
- **WHEN** a line is played off a low and off a high ball with either foot
- **THEN** the middle of the boot stays more than 11.5 cm from the middle of the ball for one circle, 9.5 cm for two and 7 cm for three
- **AND** the leg is back in time for the next touch

### Requirement: A trick is never performed exactly the same way twice
Two performances of the same aerial trick SHALL differ visibly in the free leg, trunk and arms.

#### Scenario: Eight in a row
- **WHEN** the same aerial trick is played eight times with perfect timing
- **THEN** the hands at the same moment of the trick are on average at least 4 cm from their mean position
- **AND** the hips are at least 1 cm from theirs

### Requirement: Points and timing stay fair
Tempo and variation MUST NOT change what a trick is worth, how it is recognised, or how precisely it has to be pressed.

#### Scenario: Same press, different height
- **WHEN** a trick is pressed with the same distance to the ideal moment after a low and after a high touch
- **THEN** both get the same rating and the same points

### Requirement: Recorded moves are left alone
Moves that play a motion capture, such as flips, spins and volleys, SHALL keep their recorded speed.

#### Scenario: Backflip under a high ball
- **WHEN** a captured acrobatic move is played after touches of different height
- **THEN** the recording runs at its own speed each time
