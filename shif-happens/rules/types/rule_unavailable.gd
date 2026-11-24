@tool
class_name RuleUnavailable
extends Rule
## "Who" can't work on the ticked days / during the ticked periods.
## Tick ONLY what is forbidden. Example: Sarah can't work Wednesdays -> tick only Wed, leave all periods ticked.
## Example: David can't work early mornings -> leave all days ticked, tick only 06-10h.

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
	for s in ctx.shifts:
		if s["name"] != who or not ScheduleInfo.bit(days, s["day"]):
			continue
		if not (ScheduleInfo.bit(periods, s["row"]) or ScheduleInfo.bit(periods, s["row"] + 1)):
			continue
		out.append("On %s, %s has a %s shift but can't work then" % [
			ScheduleInfo.DAY_NAMES[s["day"]], who, ScheduleInfo.SHIFTS[s["row"]].to_lower()])


func auto_text() -> String:
	var when := ScheduleInfo.when_text(days, periods)
	return "%s can't work %s" % [who, when if when != "" else "at all"]


func names() -> PackedStringArray:
	return PackedStringArray([who])
