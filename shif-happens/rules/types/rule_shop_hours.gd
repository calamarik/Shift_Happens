@tool
class_name RuleShopHours
extends Rule
## The shop is only open during the ticked hour blocks on the ticked days. Outside them nobody can work
## (the planner greys those hours out and refuses cards there). Other rules skip the closed hours.

@export_flags("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun") var days: int = 127:
	set(v):
		days = v
		_refresh_name()
## The hour blocks the shop IS open.
@export_flags("06-10h", "10-14h", "14-18h", "18-22h") var periods: int = 15:
	set(v):
		periods = v
		_refresh_name()


func check(ctx: ScheduleContext, out: Array[String]) -> void:
	for s in ctx.shifts:
		var d: int = s["day"]
		if not ScheduleInfo.bit(days, d) or ctx.is_closed(d):
			continue
		for p in [s["row"], s["row"] + 1]:
			if not ScheduleInfo.bit(periods, p):
				out.append("%s works on %s %s but the shop is closed then" % [s["name"], ScheduleInfo.DAY_NAMES[d], ScheduleInfo.period_text(p)])
				break


func auto_text() -> String:
	var when := ScheduleInfo.when_text(days, periods)
	return "The shop is only open " + ("all day" if when == "" else when)
