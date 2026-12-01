@tool
class_name RuleOpenHours
extends Rule
## The shop must be open (at least one person present) during every ticked period of every ticked day.
## Closed days (RuleClosedDay) are skipped. Counts once per day.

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
			if ScheduleInfo.bit(periods, p) and not ctx.is_closed_at(d, p) and ctx.present[d][p].is_empty():
				out.append("On %s nobody is in the shop %s" % [ScheduleInfo.DAY_NAMES[d], ScheduleInfo.period_text(p)])
				break


## Used when the rule is soft (an optional wish of the customers): slots open / slots wished.
func bonus_slots(ctx: ScheduleContext) -> Vector2i:
	var done := 0
	var total := 0
	for d in ctx.present.size():
		if not ScheduleInfo.bit(days, d) or ctx.is_closed(d):
			continue
		for p in ctx.present[d].size():
			if ScheduleInfo.bit(periods, p) and not ctx.is_closed_at(d, p):
				total += 1
				if not ctx.present[d][p].is_empty():
					done += 1
	return Vector2i(done, total)


func auto_text() -> String:
	var when := ScheduleInfo.when_text(days, periods)
	return "The shop must be open " + ("every day, all day" if when == "" else when)
