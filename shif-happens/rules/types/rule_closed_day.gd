@tool
class_name RuleClosedDay
extends Rule
## The shop is closed on the ticked days: nobody can work then, and the other rules
## (opening hours, minimum staff...) don't apply on those days.

@export_flags("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun") var days: int = 0:
	set(v):
		days = v
		_refresh_name()


func check(ctx: ScheduleContext, out: Array[String]) -> void:
	for s in ctx.shifts:
		if ScheduleInfo.bit(days, s["day"]):
			out.append("%s works on %s but the shop is closed" % [s["name"], ScheduleInfo.DAY_NAMES[s["day"]]])


func auto_text() -> String:
	return "The shop is closed on " + ScheduleInfo.day_text(days)
