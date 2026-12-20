# Run separately from GUT with godot --headless --script test/femme_balance.gd
# Play the required fights in a job, skipping optional encounters and consumables.
extends SceneTree

const Femme := preload("res://game/story/battle/femme_round.gd")
const C := StoryParty.Character
const State := ClassicRound.State
const TRIALS := 50
const PACES := [0.65, 1.05, 1.5]
const JOBS := ["slimes", "wolves", "cave"]
var fights := 0
var retries := 0


func _initialize() -> void:
	var forest := preload("res://game/story/overworld/alderfall/forest.tscn").instantiate()
	var mountain := preload("res://game/story/overworld/whitewolf/mountain.tscn").instantiate()
	var cave := preload("res://game/story/overworld/whitewolf/den.tscn").instantiate()
	var fern := forest.get_node("Alderfall/GreenSlime")
	var dew := forest.get_node("Alderfall/BlueSlime")
	var ember := forest.get_node("Alderfall/RedSlime")
	var wolf := mountain.get_node("Pass/Wolf")
	var jobs := [
		[fern, dew, fern, dew, fern, dew, ember],
		[wolf, wolf, wolf, wolf, wolf, wolf, wolf, mountain.get_node("Pass/AlphaWolf")],
		[cave.get_node("Den/Bat"), cave.get_node("Den/Bat2"), cave.get_node("Den/Snake"),
				cave.get_node("Den/Snake2"), cave.get_node("Den/Frog"), cave.get_node("Den/Bear")],
	]
	var boss := OverworldMonster.new()
	print("Wins out of ", TRIALS, " per column. Fast best group, medium first match, slow first match.")
	for route in JOBS + ["mixed", "solo", "sleep"]:
		var wins := [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]]
		for trial in TRIALS:
			var party := StoryParty.new()
			var base := 1000 * (trial + 1)
			_mission(party, [fern, dew, ember], base, false)
			party.rest_at_guild()
			if route != "sleep":
				party.unlock(C.STOICA)
				party.dismiss_companions()
			for day in range(1, 8):
				if route != "sleep":
					if route != "solo":
						party.invite(C.STOICA)
					var index := JOBS.find(route)
					_mission(party, jobs[index if index >= 0 else (day - 1) % 3], base + 10 * day)
					party.dismiss_companions()
				# Check mornings 5–7 plus a late return after the seventh job.
				if day < 7:
					party.sleep()
				if day >= 4:
					_sample(boss, party, base + 100 + day, wins[day - 4])
		print(route, "  days 5, 6, 7, late 7  ", wins)
	print("Pre-boss battles ", fights, ", including retries ", retries)
	for scene in [boss, forest, mountain, cave]:
		scene.free()
	quit()


func _mission(party: StoryParty, enemies: Array, first_seed: int, rescue := true) -> void:
	for i in enemies.size():
		var enemy: OverworldMonster = enemies[i]
		for attempt in 10:
			var fight := StoryBattleRound.new(enemy.health, enemy.encounter,
					first_seed + i + attempt * 100000, party, StoryBattleRound.Opening.NEUTRAL, rescue)
			_play(fight, 0.85, true)
			fight.dismiss_riku()
			fights += 1
			if fight.state == State.WON or (not rescue and i == enemies.size() - 1):
				break
			assert(attempt < 9, "Mission stalled")
			retries += 1
			party.rest_at_guild()


func _sample(boss: OverworldMonster, party: StoryParty, board_seed: int, wins: Array) -> void:
	for i in PACES.size():
		var team := StoryParty.new()
		team.restore(party.snapshot())
		team.invite(C.STOICA)
		team.rest_at_guild()
		Femme.prepare(boss, team)
		var fight := Femme.new(boss.health, boss.encounter, board_seed, team)
		_play(fight, PACES[i], i == 0)
		wins[i] += int(fight.state == State.WON)
		fight.dismiss_riku()


func _play(fight: StoryBattleRound, pace: float, best: bool) -> void:
	for turn in 300:
		if fight.rescue_pending:
			fight.finish_rescue()
		if fight.is_finished():
			return
		fight.advance(pace)
		if fight.state != State.PLAYING or (fight is Femme and fight.locked):
			continue
		if _special(fight):
			continue
		if fight._best_group.is_empty():
			fight.bump()
		elif best:
			fight.clear_at(_cell(fight, fight._best_group[0]))
		else:
			for k in fight.cells.size():
				if fight.cells[k] and fight.clear_at(_cell(fight, k)):
					break
	assert(false, "Fight timed out")


func _special(fight: StoryBattleRound) -> bool:
	for character in [C.YUI, C.STOICA, C.RIKU]:
		if not fight.party.special_ready(character):
			continue
		if fight._all_of_kind(character).size() >= 10 or fight._best_group.is_empty():
			if fight.use_special(character):
				return true
	return false


func _cell(fight: StoryBattleRound, index: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(index % fight.settings.grid_x, index / fight.settings.grid_x)
