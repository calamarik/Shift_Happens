@tool
class_name RuleNeverTogether
extends Rule
## These two can't be in the shop at the same time (during the ticked days / periods).
## Counts once per day.

@export var who: String = "":
	set(v):
		who = v
		_refresh_name()
@export var with_who: String = "":
	set(v):
		with_who = v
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
			if here.has(who) and here.has(with_who):
				out.append("On %s, %s and %s are in the shop together %s" % [
					ScheduleInfo.DAY_NAMES[d], who, with_who, ScheduleInfo.period_text(p)])
				break


func auto_text() -> String:
	return "%s and %s can't be in the shop at the same time" % [who, with_who]


func names() -> PackedStringArray:
	return PackedStringArray([who, with_who])
