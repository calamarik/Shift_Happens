@tool
class_name RuleShiftsPerWeek
extends Rule
## Every employee must work exactly the number of shifts in THEIR CONTRACT (Employee > Shifts Per Week),
## so part-timers work fewer. Setting "count" above 0 overrides the contracts: everybody works that number.

@export_range(0, 14) var count: int = 0:
	set(v):
		count = v
		_refresh_name()


func check(ctx: ScheduleContext, out: Array[String]) -> void:
	var counts := {}
	for s in ctx.shifts:
		counts[s["name"]] = counts.get(s["name"], 0) + 1
	for who in ctx.roster:
		var wanted := count if count > 0 else ctx.contract_of(who)
		var n: int = counts.get(who, 0)
		if n != wanted:
			out.append("%s works %d shift%s, needs %d" % [who, n, "" if n == 1 else "s", wanted])


func auto_text() -> String:
	return "Everyone works %s shifts" % (str(count) if count > 0 else "their contract")
