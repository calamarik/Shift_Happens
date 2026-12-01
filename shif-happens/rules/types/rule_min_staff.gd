@tool
class_name RuleMinStaff
extends Rule
## At least "min_people" people must be in the shop during each ticked period of each ticked day.
## Counts once per day (the first period that is short).
## Example: Friday afternoon needs 3 -> tick only Fri, tick only 14-18h, min_people = 3.

@export_range(1, 12) var min_people: int = 2:
	set(v):
		min_people = v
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
		if not ScheduleInfo.bit(days, d) or ctx.is_closed(d):
			continue
		for p in ctx.present[d].size():
			if not ScheduleInfo.bit(periods, p) or ctx.is_closed_at(d, p):
				continue
			var n: int = ctx.present[d][p].size()
			if n < min_people:
				out.append("On %s there are only %s %s, at least %d needed" % [
					ScheduleInfo.DAY_NAMES[d], ScheduleInfo.people(n), ScheduleInfo.period_text(p), min_people])
				break


func default_soft() -> bool:
	return true   # more people at busy hours = extra income, not an obligation


func bonus_slots(ctx: ScheduleContext) -> Vector2i:
	var done := 0
	var total := 0
	for d in ctx.present.size():
		if not ScheduleInfo.bit(days, d) or ctx.is_closed(d):
			continue
		for p in ctx.present[d].size():
			if ScheduleInfo.bit(periods, p) and not ctx.is_closed_at(d, p):
				total += 1
				if ctx.present[d][p].size() >= min_people:
					done += 1
	return Vector2i(done, total)


func auto_text() -> String:
	var when := ScheduleInfo.when_text(days, periods)
	return "At least %d people %s" % [min_people, "in the shop at all times" if when == "" else when]
