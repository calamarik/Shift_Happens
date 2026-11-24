@tool
class_name RuleNotAlone
extends Rule
## "Who" can't be the only person in the shop during the ticked days / periods.
## Example: a trainee can't work alone -> leave everything ticked.
## Example: can't close the shop alone -> tick only 18-22h.
## Counts once per day.

@export var who: String = "":
	set(v):
		who = v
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
			if here.size() == 1 and here.has(who):
				out.append("On %s, %s is alone in the shop %s" % [
					ScheduleInfo.DAY_NAMES[d], who, ScheduleInfo.period_text(p)])
				break


func auto_text() -> String:
	var when := ScheduleInfo.when_text(days, periods)
	return "%s can't be alone in the shop%s" % [who, "" if when == "" else " " + when]


func names() -> PackedStringArray:
	return PackedStringArray([who])
