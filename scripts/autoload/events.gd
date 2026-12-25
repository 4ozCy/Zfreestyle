extends Node
## Signals between systems that do not know each other: play, HUD, audio, challenges, progression.

signal trick_started(trick: Trick)
signal trick_done(trick: Trick, quality: int)  ## contact made and movement finished
signal trick_landed(trick: Trick, quality: int)  ## ball brought back under control afterwards
signal trick_failed(trick: Trick, reason: String)
signal touched(part: StringName, side: int, quality: int)
signal stall_held(part: StringName, seconds: float)
signal ball_grounded  ## an airborne ball hit the floor
signal ball_lost
signal combo_changed(combo: Combo)
signal combo_banked(combo: Combo, points: int, clean: bool)
signal combo_milestone(points: int)

signal challenge_started(challenge: Challenge)
signal challenge_finished(challenge: Challenge, passed: bool, result: Dictionary)

signal district_entered(id: StringName)
signal place_found(id: StringName, title: String)
signal item_collected(id: StringName)
signal progress_changed
signal tier_reached(tier: int)
signal unlocked(title: String)
signal notice(text: String)
