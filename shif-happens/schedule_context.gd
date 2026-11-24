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
