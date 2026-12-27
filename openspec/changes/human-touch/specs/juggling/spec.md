# Spec Delta

## Purpose

Keeping the ball up with single touches: how high it goes, in which rhythm, and how the player's timing shows in the ball.

## ADDED Requirements

### Requirement: Touches vary
Successive keep-ups with the same input SHALL differ from each other in height, rhythm and spin of the ball.

#### Scenario: Thirty perfect keep-ups
- **WHEN** 30 keep-ups in a row are played with perfect timing, the same press and no direction held
- **THEN** the highest point of the ball differs by at least 5 cm and at most 15 cm between the lowest and the highest touch
- **AND** the time between touches differs by at least 0.02 s
- **AND** the ball does not leave every touch with the same spin

### Requirement: Variation never costs a good player the ball
The variation of a well-timed touch MUST stay small enough that the next touch can be played with the same timing, without moving the stick.

#### Scenario: Long run with good timing
- **WHEN** 150 keep-ups in a row are played with perfect timing on any assist level
- **THEN** the ball is never dropped
- **AND** no touch is rated worse because of the variation alone

### Requirement: Timing shows in the ball
The quality of a touch SHALL decide how far the ball comes down from the comfortable spot in front of the foot, so that perfect, great and good touches can be told apart by watching.

#### Scenario: Perfect touch
- **WHEN** a keep-up is played with perfect timing
- **THEN** the ball comes down within 5 cm of the comfortable spot

#### Scenario: Merely good touch
- **WHEN** many keep-ups are played with timing that is rated good, the lowest rating that still counts
- **THEN** the ball comes down 15 cm or more away from the comfortable spot on average
- **AND** every one of them can still be reached and played on

### Requirement: The press sets the height
How long the touch button is held SHALL choose between a low, a normal and a high keep-up.

#### Scenario: Quick tap
- **WHEN** the touch button is pressed in time and let go within 0.07 s
- **THEN** the ball rises 35 to 50 cm above the contact
- **AND** the next touch comes at least 0.1 s sooner than after a normal one

#### Scenario: Normal press
- **WHEN** the touch button is pressed in time and let go after about 0.1 s, as the foot meets the ball
- **THEN** the ball rises about 60 cm above the contact, as it did before this change

#### Scenario: Held press
- **WHEN** the button stays held through the touch
- **THEN** the ball rises at least 1.2 m above the contact
- **AND** the foot goes up with the ball for as long as it gains speed

#### Scenario: Somewhere in between
- **WHEN** a press lasts one sixtieth of a second longer than another one
- **THEN** the ball rises less than 20 cm higher

### Requirement: Other ways to play keep their height
Keep-ups that no finger has pressed, and passes in a keepy uppy with somebody else, SHALL keep a normal height whatever button is held.

#### Scenario: Demonstration in the trickbook
- **WHEN** a figure in the trickbook or a rival keeps the ball up
- **THEN** its touches have the normal height with the usual variation

#### Scenario: Keepy uppy together
- **WHEN** the player taps quickly while keeping the ball up with a partner
- **THEN** the ball still reaches the partner at a height they can play

### Requirement: No press is lost
A press near a ball that is up SHALL always do something. When it comes too late for a normal touch, the figure SHALL save the ball.

#### Scenario: Any moment
- **WHEN** the touch button is pressed anywhere between 0.3 s before and 2 s after the ideal moment, with the ball within reach
- **THEN** the ball is up again within 1.3 s

#### Scenario: Save after the bounce
- **WHEN** the ball has bounced once and the touch button is pressed
- **THEN** the foot gets to it within 0.3 s and the combo goes on
- **AND** the ball rises to about 1.2 m, whether the press was short or long

#### Scenario: Out of reach
- **WHEN** the ball is 2 m away
- **THEN** there is no save

### Requirement: A drop costs no time
After a drop the touch button SHALL bring the ball straight back up.

#### Scenario: One touch
- **WHEN** the ball was dropped less than 2.5 s ago and the touch button is pressed
- **THEN** the ball is flicked up and the next run has begun

### Requirement: A streak can be felt
Touches in a row SHALL be audible and visible, and the longest run so far SHALL be there to beat.

#### Scenario: Clean touches
- **WHEN** great or perfect touches follow each other
- **THEN** each sounds one note higher than the last, up to the top of the scale
- **AND** from eight on the ball draws a gold ribbon

#### Scenario: A sloppy one
- **WHEN** a touch is rated good or worse, or the ball touches the floor
- **THEN** the scale begins anew

#### Scenario: The record
- **WHEN** a run of at least five touches ends below the record
- **THEN** the screen says how many more it would have taken
