@tool
class_name RuleMinWorkersPerDay
extends Rule
## At least `min_workers` DIFFERENT employees must work (have a shift) on each ticked day.
## Not the same as RuleMinStaff, which counts who is in the shop during a given 4h block.
## Example: "every day needs at least 3 workers" -> min_workers = 3, all days ticked.

@export_range(1, 12) var min_workers: int = 3:
	set(v):
		min_workers = v
		_refresh_name()
@export_flags("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun") var days: int = 127:
	set(v):
		days = v
		_refresh_name()


func check(ctx: ScheduleContext, out: Array[String]) -> void:
	for d in ScheduleInfo.DAYS.size():
		if not ScheduleInfo.bit(days, d) or ctx.is_closed(d):
			continue
		var workers := {}
		for s in ctx.shifts:
			if s["day"] == d:
				workers[s["name"]] = true
		if workers.size() < min_workers:
			out.append("On %s only %d different worker%s, at least %d needed" % [
				ScheduleInfo.DAY_NAMES[d], workers.size(), "" if workers.size() == 1 else "s", min_workers])


func auto_text() -> String:
	return "At least %d different workers %s" % [min_workers, ScheduleInfo.days_phrase(days)]
