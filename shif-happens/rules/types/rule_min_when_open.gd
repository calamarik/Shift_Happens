@tool
class_name RuleMinWhenOpen
extends Rule
## Whenever the shop is open (at least one person present), at least `min_people` must be there.
## So nobody is left alone, but it doesn't force the shop to open. Counts once per day.

@export_range(1, 12) var min_people: int = 2:
	set(v):
		min_people = v
		_refresh_name()


func check(ctx: ScheduleContext, out: Array[String]) -> void:
	for d in ctx.present.size():
		if ctx.is_closed(d):
			continue
		for p in ctx.present[d].size():
			var n: int = ctx.present[d][p].size()
			if n > 0 and n < min_people:
				out.append("On %s there are only %s %s, at least %d needed when the shop is open" % [
					ScheduleInfo.DAY_NAMES[d], ScheduleInfo.people(n), ScheduleInfo.period_text(p), min_people])
				break


func auto_text() -> String:
	return "At least %d people whenever the shop is open" % min_people
