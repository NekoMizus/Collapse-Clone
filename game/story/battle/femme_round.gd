extends StoryBattleRound

const BattleMode := ClassicSettings.BattleMode
const STYLES := [BattleMode.CLASSIC, BattleMode.STRATEGY, BattleMode.PANIC]
const RISES := 5
const STOP_SECONDS := 3.0
# Expected normal hits to exhaust the starting party, before levelling and Kuro.
const PARTY_HITS := 16.0
const SKIP_ROWS := 2
const SKIP_INTERVAL := 0.35

var stopped := 0.0
var skip_left := 0
var _skip_timer := 0.0
var _power := 0
var locked: bool:
	get:
		return stopped > 0.0 or skip_left > 0


# Weight by HP so a visiting level-one Stoica doesn't halve a veteran's difficulty.
# Take a single reading at the start so levelling up during the fight helps.
static func prepare(enemy: OverworldMonster, team: StoryParty) -> void:
	var attack := 0
	var defence := 0
	var pool := 0
	for character in StoryParty.ROSTER:
		if team.is_active(character):
			var weight := team.member_max_hp(character)
			pool += weight
			attack += weight * team.skills_for(character).level(&"attack")
			defence += weight * team.skills_for(character).level(&"defence")
	var guard := float(defence) / pool
	var strength := float(attack) / pool
	enemy.health = 290 + mini(54, roundi(strength * 6))
	enemy.encounter = ClassicSettings.new()
	enemy.encounter.ability = Ability.TIME
	enemy.encounter.favor = StoryParty.Character.YUI
	enemy.encounter.rise_speed = 30.0
	enemy.encounter.enemy_stats = {
		&"attack": roundi(guard), &"defence": roundi(strength),
		&"speed": roundi(guard), &"hp": 3,
	}


func _init(hp: int, rules: ClassicSettings, random_seed: int, team: StoryParty,
		first_hit := Opening.NEUTRAL, allow_rescue := true, tuning := StoryDifficulty.new()) -> void:
	super(hp, rules, random_seed, team, first_hit, allow_rescue, tuning)
	# Scale the hit separately so a large HP pool doesn't multiply Attack XP.
	var durability := 0
	for character in StoryParty.ROSTER:
		if party.is_active(character):
			durability += party.member_max_hp(character) * party.skills_for(character).level(&"defence")
	_power = maxi(1, roundi(durability / PARTY_HITS))


func _incoming_damage(target: int, _level: int) -> int:
	return super(target, _power)


func _can_clear_kind(kind: int) -> bool:
	return not locked and super(kind)


func use_special(character: int) -> int:
	return 0 if locked else super(character)


func try_escape() -> bool:
	return false


func bump() -> void:
	if skip_left > 0:
		return
	var before := bumps
	super()
	if bumps == before or bumps % RISES != 0 or is_finished():
		return
	@warning_ignore("integer_division")
	settings.battle_mode = STYLES[(bumps / RISES) % STYLES.size()]
	rise_on_clear = settings.battle_mode == BattleMode.STRATEGY
	drop_on_clear = settings.battle_mode == BattleMode.PANIC
	# Strategy normally waits for input. Steal its first two rises instead.
	if rise_on_clear:
		skip_left = SKIP_ROWS
		_skip_timer = SKIP_INTERVAL
	else:
		stopped = STOP_SECONDS
	_refresh_hint()


func advance(seconds: float) -> void:
	# Split at each clock boundary. Leftover time belongs to the new style.
	while seconds > 0.0 and state == State.PLAYING:
		if skip_left > 0:
			var slice := minf(seconds, _skip_timer)
			super(slice)
			seconds -= slice
			_skip_timer -= slice
			if _skip_timer <= 0.0:
				skip_left -= 1
				_skip_timer = SKIP_INTERVAL
				super.bump()
			continue
		if rise_on_clear:
			super(seconds)
			return
		var step := minf(seconds, row_seconds - elapsed)
		if stopped > 0.0:
			stopped = maxf(0.0, stopped - step)
			if stopped == 0.0:
				_refresh_hint()
		super(step)
		seconds -= step
