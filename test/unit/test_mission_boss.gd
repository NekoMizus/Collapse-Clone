extends GutTest

const MissionBoss := preload("res://game/story/cutscenes/mission_boss.gd")
const Missions := preload("res://game/story/missions/missions.gd")
const Character := StoryParty.Character


func test_each_boss_has_a_different_scene_for_each_traveling_party() -> void:
	var boss := OverworldMonster.new()
	autofree(boss)
	var party := StoryParty.new()
	party.unlock(Character.STOICA)
	party.unlock(Character.PATRICIA)
	var scenes := []
	for job in Missions.JOBS:
		boss.title = Missions.JOBS[job].boss
		boss.sprite_frames = Missions.JOBS[job].icon
		for companions in [[], [Character.STOICA], [Character.PATRICIA], StoryParty.COMPANIONS]:
			party.dismiss_companions()
			for member in companions:
				party.invite(member)
			var lines := MissionBoss.intro(job, boss, party)
			var speakers := []
			var script := []
			for cue in lines:
				speakers.append(cue.speaker)
				script.append(cue.text)
				if cue.speaker == boss.title.to_upper():
					assert_not_null(cue.portrait)
			assert_has(speakers, "YUI")
			assert_eq("STOICA" in speakers, Character.STOICA in companions)
			assert_eq("PATRICIA" in speakers, Character.PATRICIA in companions)
			assert_does_not_have(scenes, script)
			scenes.append(script)


func test_fainted_members_do_not_speak() -> void:
	var boss := OverworldMonster.new()
	autofree(boss)
	boss.title = "Bear"
	boss.sprite_frames = Missions.JOBS[Missions.Job.BEAR].icon
	var party := StoryParty.new()
	party.unlock(Character.STOICA)
	party.unlock(Character.PATRICIA)
	party.take_damage(Character.STOICA, 999)
	var lines := MissionBoss.intro(Missions.Job.BEAR, boss, party)
	for cue in lines:
		assert_ne(cue.speaker, "STOICA")
	party.take_damage(Character.YUI, 999)
	lines = MissionBoss.intro(Missions.Job.BEAR, boss, party)
	assert_false(lines.is_empty())
	for cue in lines:
		assert_eq(cue.speaker, "PATRICIA")
	party.take_damage(Character.PATRICIA, 999)
	assert_true(MissionBoss.intro(Missions.Job.BEAR, boss, party).is_empty())
