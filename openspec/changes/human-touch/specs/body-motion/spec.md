# Spec Delta

## Purpose

How a figure's body behaves around and between ball contacts, so that it looks like a person who watches the ball, keeps their balance and works to keep it up.

## ADDED Requirements

### Requirement: The body does not wait like a statue
While the ball is kept up, the body SHALL keep moving between two touches: weight goes over the standing leg, knees give, and the arms balance.

#### Scenario: Standing keep-ups
- **WHEN** the ball is kept up on the spot with perfect timing
- **THEN** the hips travel at least 3 cm while the ball is in the air and no foot is working
- **AND** at the same moment of 30 touches with one foot the hips are on average at least 1 cm and the hands at least 4 cm from their mean position

### Requirement: Feet adjust with steps
The feet SHALL follow the ball with small steps, and a foot that carries weight MUST NOT slide.

#### Scenario: Ten seconds of keep-ups
- **WHEN** the ball is kept up on the spot for ten seconds
- **THEN** each foot is set down in a new place at least three times
- **AND** a standing foot moves less than 0.05 m/s on average

### Requirement: A loose ball is saved visibly
When the ball comes down away from the comfortable spot, the figure SHALL go and get it with a movement that grows with the distance.

#### Scenario: A little off
- **WHEN** the ball will come down 8 to 20 cm off
- **THEN** the figure takes a step towards it before the contact

#### Scenario: Far off but reachable
- **WHEN** the ball will come down more than 20 cm off and can still be reached
- **THEN** the figure lowers itself, stretches the leg towards the ball and swings the opposite arm out
- **AND** it is back in its normal stance within one touch once the ball is under control

### Requirement: Stalls stay calm
While the ball is held still on the body, the movement between touches SHALL fade out so that balancing looks concentrated.

#### Scenario: Foot stall
- **WHEN** the ball rests on the foot for longer than half a second
- **THEN** the standing foot stays where it is
- **AND** only the balancing movements that belong to the stall remain

### Requirement: Everybody who plays moves like this
The player, rivals, partners and the figures of the trickbook SHALL all follow these requirements.

#### Scenario: Rival in a battle
- **WHEN** a rival keeps the ball up in a freestyle battle
- **THEN** their body meets the same measures as the player's

### Requirement: The frame rate holds
The added movement MUST NOT endanger 60 frames per second on the highest settings.

#### Scenario: Cost of the game logic
- **WHEN** the median time of the game logic per frame is measured against version 0.13.0 on the same computer
- **THEN** it is at most 0.1 ms higher, both with the ball in the air and on the ground
