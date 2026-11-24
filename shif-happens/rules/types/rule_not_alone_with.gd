@tool
class_name RuleNotAloneWith
extends Rule
## "Who" can't be alone (just the two of them) with anyone listed in "Others".
## Counts once per day. Easiest to create with the planner's "+ New rule".

@export var who: String = "":
	set(v):
		who = v
		_refresh_name()
@export var others: Array[String] = []:
	set(v):
		others = v
		_refresh_name()
@export_flags("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun") var days: int = 127:
	set(v):
		days = v
		_refresh_name()
@export_flags("06-10h", "10-14h", "14-18h", "18-22h") var periods: int = 15:
	set(v):
		periods = v
		_refresh_name()


func check(ctx: ScheduleContext, out: Array[String]) -> void:
	for d in ctx.present.size():
		if not ScheduleInfo.bit(days, d):
			continue
		for p in ctx.present[d].size():
			if not ScheduleInfo.bit(periods, p):
				continue
			var here: Dictionary = ctx.present[d][p]
			if here.size() != 2 or not here.has(who):
				continue
			var other := ""
			for n in here.keys():
				if n != who:
					other = n
			if others.has(other):
				out.append("On %s, %s is alone with %s %s" % [
					ScheduleInfo.DAY_NAMES[d], who, other, ScheduleInfo.period_text(p)])
				break


func auto_text() -> String:
	return "%s can't be alone with %s" % [who, ScheduleInfo._join_and(PackedStringArray(others))]


func names() -> PackedStringArray:
	var all := PackedStringArray([who])
	all.append_array(PackedStringArray(others))
	return all
