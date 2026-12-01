class_name ScheduleContext
extends RefCounted
## A snapshot of the schedule that rules look at.
##   shifts:  Array of {"name": String, "day": int, "row": int}  (a shift covers periods row and row+1)
##   roster:  Array of employee names
##   present: present[day][period] = { employee name: true }  -> who is in the shop at that time

var shifts: Array
var roster: Array
var shifts_per_week: int     # default contract
var contracts := {}          # employee name -> shifts per week in their contract
var present: Array = []
var closed_days := 0     # bit mask of the days the shop is closed (from RuleClosedDay rules)
var closed_hours: Array = [0, 0, 0, 0, 0, 0, 0]   # per day: bit mask of the hour blocks the shop is closed (RuleShopHours)


func _init(p_shifts: Array, p_roster: Array, p_shifts_per_week: int) -> void:
	shifts = p_shifts
	roster = p_roster
	shifts_per_week = p_shifts_per_week
	for d in ScheduleInfo.DAYS.size():
		var periods: Array = []
		for p in ScheduleInfo.PERIODS.size():
			periods.append({})
		present.append(periods)
	for s in shifts:
		for p in [s["row"], s["row"] + 1]:
			present[s["day"]][p][s["name"]] = true


func is_closed(day: int) -> bool:
	return (closed_days >> day) & 1 == 1


## Is this hour block closed (closed day, or outside the opening hours)?
func is_closed_at(day: int, period: int) -> bool:
	return is_closed(day) or (int(closed_hours[day]) >> period) & 1 == 1


## Fills closed_days and closed_hours from the rules.
func apply_closures(rules: Array[Rule]) -> void:
	closed_days = closed_mask(rules)
	closed_hours = closed_hours_of(rules)


## Per day, the mask of hour blocks closed by the RuleShopHours rules in this list.
static func closed_hours_of(rules: Array[Rule]) -> Array:
	var out: Array = [0, 0, 0, 0, 0, 0, 0]
	# Automatic: once a "must be open" rule exists, every hour none of them asks for is closed.
	var asked: Array = [0, 0, 0, 0, 0, 0, 0]
	var mentioned := 0
	for r in rules:
		if r is RuleOpenHours:
			for d in 7:
				if ScheduleInfo.bit(r.days, d):
					asked[d] |= r.periods
					mentioned |= 1 << d
	if mentioned != 0:   # as soon as one opening rule exists, everything not asked for is closed (whole days included)
		for d in 7:
			out[d] |= (~int(asked[d])) & ScheduleInfo.ALL_PERIODS
	for r in rules:
		if r is RuleShopHours:
			for d in 7:
				if ScheduleInfo.bit(r.days, d):
					out[d] |= (~r.periods) & ScheduleInfo.ALL_PERIODS
	return out


## The days closed by the RuleClosedDay rules in this list.
static func closed_mask(rules: Array[Rule]) -> int:
	var m := 0
	for r in rules:
		if r is RuleClosedDay:
			m |= r.days
	return m


## Shifts per week in this employee's contract (the default if unknown).
func contract_of(who: String) -> int:
	return contracts.get(who, shifts_per_week)
