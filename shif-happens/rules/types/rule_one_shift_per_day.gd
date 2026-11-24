@tool
class_name RuleOneShiftPerDay
extends Rule
## Nobody works two shifts on the same day. With "Who" filled in, it only applies to that person.

@export var who: String = "":
	set(v):
		who = v
		_refresh_name()


func check(ctx: ScheduleContext, out: Array[String]) -> void:
	var counts := {}
	for s in ctx.shifts:
		if who != "" and s["name"] != who:
			continue
		var key := "%s|%d" % [s["name"], s["day"]]
		counts[key] = counts.get(key, 0) + 1
	for key in counts:
		if counts[key] > 1:
			var parts: PackedStringArray = key.split("|")
			out.append("On %s, %s works %d shifts" % [
				ScheduleInfo.DAY_NAMES[int(parts[1])], parts[0], counts[key]])


func auto_text() -> String:
	return "Nobody works two shifts in the same day" if who == "" else "%s never works two shifts in the same day" % who


func names() -> PackedStringArray:
	return PackedStringArray() if who == "" else PackedStringArray([who])
