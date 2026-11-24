class_name RuleChecker
extends RefCounted
## Checks a schedule against the rules that are active this week.


## Returns {"problems": hard rules broken, "soft": soft rules not met (no blocking), "warnings": mistakes in the
## rules themselves (typo in a name...), "ctx": the ScheduleContext (for the money report)}.
static func check(shifts: Array, roster: Array, shifts_per_week: int, rules: Array[Rule], contracts: Dictionary = {}) -> Dictionary:
	var problems: Array[String] = []
	var soft: Array[String] = []
	var warnings: Array[String] = []
	var ctx := ScheduleContext.new(shifts, roster, shifts_per_week)
	ctx.contracts = contracts
	ctx.closed_days = ScheduleContext.closed_mask(rules)
	for r in rules:
		for n in r.names():
			if n == "":
				warnings.append("Rule \"%s\" has an empty employee name" % r.label())
			elif not roster.has(n):
				warnings.append("Rule \"%s\": unknown employee \"%s\"" % [r.label(), n])
		r.check(ctx, soft if r.is_soft() else problems)
	# built-in: everybody must have placed all the shifts of their contract (not a rule of the list)
	for who in roster:
		var placed := 0
		for s in shifts:
			if s["name"] == who:
				placed += 1
		var wanted := ctx.contract_of(who)
		if placed < wanted:
			var left := wanted - placed
			problems.append("%s still has %d shift%s to place" % [who, left, "" if left == 1 else "s"])
	return {"problems": problems, "soft": soft, "warnings": warnings, "ctx": ctx}


## For every rule (same order as `rules`): the lines explaining why it is not met (empty = met).
static func statuses(shifts: Array, roster: Array, shifts_per_week: int, rules: Array[Rule], contracts: Dictionary = {}) -> Array:
	var ctx := ScheduleContext.new(shifts, roster, shifts_per_week)
	ctx.contracts = contracts
	ctx.closed_days = ScheduleContext.closed_mask(rules)
	var out: Array = []
	for r in rules:
		var msgs: Array[String] = []
		r.check(ctx, msgs)
		out.append(msgs)
	return out
