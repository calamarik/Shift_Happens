class_name TriggerEngine
extends RefCounted
## Remembers how each employee was scheduled, week after week, and creates rules and perks when a habit
## adds up (see trigger.gd and the files in res://triggers).
##   record_week()  after the player validates a week
##   rules_for()    the trigger rules that apply to the next week (old ones expire, new ones come with a story)

const MAX_HISTORY := 12
const MAX_NEW_PER_WEEK := 2

var triggers: Array[Trigger] = []
var history: Array = []          # one entry per validated week: {employee name: {stat: value}}
var _live: Array = []            # {"rule", "who", "trigger", "until"}: until = first week it no longer applies (0 = for good)
var _fired := {}                 # "who|title" -> week it last fired


func _init(p_triggers: Array[Trigger]) -> void:
	triggers = p_triggers


## The schedule of the validated week ({"name","day","row"} per shift).
func record_week(shifts: Array, roster: Array) -> void:
	var ctx := ScheduleContext.new(shifts, roster, 5)
	var week := {}
	for who in roster:
		week[who] = _stats_of(who, shifts, ctx)
	history.append(week)
	while history.size() > MAX_HISTORY:
		history.pop_front()


func _stats_of(who: String, shifts: Array, ctx: ScheduleContext) -> Dictionary:
	var mine: Array = shifts.filter(func(s: Dictionary) -> bool: return s["name"] == who)
	var per_day := {}
	var weekend := 0
	var all_night := not mine.is_empty()
	var all_early := not mine.is_empty()
	for s in mine:
		per_day[s["day"]] = per_day.get(s["day"], 0) + 1
		if s["day"] >= 5:
			weekend += 1
		if s["row"] != 2:
			all_night = false
		if s["row"] != 0:
			all_early = false
	var doubles := 0
	for d in per_day:
		if per_day[d] >= 2:
			doubles += 1
	var closing := 0
	for d in 7:
		var here: Array = ctx.present[d][3].keys()
		if here.size() == 1 and here[0] == who:
			closing += 1
	return {
		"double_days": doubles,
		"night_weeks": 1 if all_night else 0,
		"early_weeks": 1 if all_early else 0,
		"closing_alone_days": closing,
		"weekend_shifts": weekend,
	}


## The trigger rules in force during `week` (call it after record_week, with the week that is about to start).
func rules_for(week: int, roster: Array) -> Array[Rule]:
	_live = _live.filter(func(l: Dictionary) -> bool: return l["until"] == 0 or l["until"] > week)
	var fired := 0
	for t in triggers:
		for who in roster:
			if fired >= MAX_NEW_PER_WEEK:
				break
			if not _can_fire(t, who, week) or _count(t, who) < t.at_least:
				continue
			var rule := _make_rule(t, who)
			if rule == null:
				continue
			rule.story = t.story.replace("{who}", who)
			_live.append({"rule": rule, "who": who, "trigger": t, "until": 0 if t.lasts_weeks == 0 else week + t.lasts_weeks})
			_fired["%s|%s" % [who, t.title]] = week
			fired += 1
	var out: Array[Rule] = []
	for l in _live:
		out.append(l["rule"])
	return out


func _count(t: Trigger, who: String) -> int:
	var total := 0
	for h in history.slice(maxi(0, history.size() - t.within_weeks)):
		if h.has(who):
			total += int(h[who].get(t.stat, 0))
	return total


func _can_fire(t: Trigger, who: String, week: int) -> bool:
	for l in _live:
		if l["who"] == who and l["trigger"] == t:
			return false
	var key := "%s|%s" % [who, t.title]
	if not _fired.has(key):
		return true
	if t.lasts_weeks == 0:
		return false           # a perk is earned once
	return week - int(_fired[key]) >= t.cooldown_weeks


func _make_rule(t: Trigger, who: String) -> Rule:
	match t.effect:
		"no_double_shift":
			var r := RuleOneShiftPerDay.new()
			r.who = who
			return r
		"no_closing_alone":
			var r2 := RuleNotAlone.new()
			r2.who = who
			r2.days = ScheduleInfo.ALL_DAYS
			r2.periods = 8
			return r2
		"weekends_off":
			var r3 := RuleUnavailable.new()
			r3.who = who
			r3.days = 96
			r3.periods = ScheduleInfo.ALL_PERIODS
			return r3
		"night_owl", "early_bird":
			var r4 := RuleShiftPerk.new()
			r4.who = who
			r4.row = 2 if t.effect == "night_owl" else 0
			return r4
	return null
