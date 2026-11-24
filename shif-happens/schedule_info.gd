@tool
class_name ScheduleInfo
extends RefCounted
## Names and helpers shared by the rules.
##
## A day is 0 (Mon) to 6 (Sun). A period is a 4h block: 0 = 06-10h, 1 = 10-14h, 2 = 14-18h, 3 = 18-22h.
## A shift covers 2 periods: Morning = 0-1, Afternoon = 1-2, Evening = 2-3.
## In the Inspector, days and periods are ticked with checkboxes (internally a bit mask).

## Fallback only: used when res://employees has no files.
const EMPLOYEES := ["Sarah", "Jenny", "David", "Nigel", "Marc", "Clara"]


## Names of the employees (one file each in res://employees). They fill the "Who" dropdowns.
static func roster_names() -> PackedStringArray:
	var out := PackedStringArray()
	for e in Employee.load_all("res://employees"):
		out.append(e.employee_name)
	return out if not out.is_empty() else PackedStringArray(EMPLOYEES)
const DAYS := ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
const PERIODS := ["06-10h", "10-14h", "14-18h", "18-22h"]
const SHIFTS := ["Morning", "Afternoon", "Evening"]
const ALL_DAYS := 127      # all 7 boxes ticked
const ALL_PERIODS := 15    # all 4 boxes ticked


## Is box number `i` ticked in this mask?
static func bit(mask: int, i: int) -> bool:
	return (mask >> i) & 1 == 1


static func names_of(mask: int, names: Array) -> String:
	var parts := PackedStringArray()
	for i in names.size():
		if bit(mask, i):
			parts.append(names[i])
	return "/".join(parts)


const DAY_NAMES := ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
const HOUR_MARKS := ["6:00", "10:00", "14:00", "18:00", "22:00"]   # start of each 4h block, then the end of the day


## "Monday", "Monday to Friday", "Monday, Wednesday and Friday", "every day".
static func day_text(mask: int) -> String:
	if mask == ALL_DAYS:
		return "every day"
	var parts := PackedStringArray()
	var d := 0
	while d < 7:
		if not bit(mask, d):
			d += 1
			continue
		var e := d
		while e + 1 < 7 and bit(mask, e + 1):
			e += 1
		if e - d >= 2:
			parts.append("%s to %s" % [DAY_NAMES[d], DAY_NAMES[e]])
		else:
			for k in range(d, e + 1):
				parts.append(DAY_NAMES[k])
		d = e + 1
	return _join_and(parts)


## "on Monday to Friday" or "every day".
static func days_phrase(mask: int) -> String:
	return "every day" if mask == ALL_DAYS else "on " + day_text(mask)


## "from 10:00 to 18:00" (several blocks: "from 6:00 to 10:00 and from 18:00 to 22:00"). "" when every block is ticked.
static func hours_text(mask: int) -> String:
	if mask == ALL_PERIODS:
		return ""
	var parts := PackedStringArray()
	var p := 0
	while p < 4:
		if not bit(mask, p):
			p += 1
			continue
		var e := p
		while e + 1 < 4 and bit(mask, e + 1):
			e += 1
		parts.append("from %s to %s" % [HOUR_MARKS[p], HOUR_MARKS[e + 1]])
		p = e + 1
	return _join_and(parts)


## "between 10:00 and 14:00" (one 4h block).
static func period_text(p: int) -> String:
	return "between %s and %s" % [HOUR_MARKS[p], HOUR_MARKS[p + 1]]


## "on Monday to Friday from 10:00 to 18:00", "every day from 6:00 to 14:00", "on Wednesday", or "" when everything is ticked.
static func when_text(days: int, periods: int) -> String:
	if days == ALL_DAYS and periods == ALL_PERIODS:
		return ""
	if periods == ALL_PERIODS:
		return days_phrase(days)
	return days_phrase(days) + " " + hours_text(periods)


static func _join_and(parts: PackedStringArray) -> String:
	if parts.size() <= 1:
		return "" if parts.is_empty() else parts[0]
	return ", ".join(parts.slice(0, parts.size() - 1)) + " and " + parts[parts.size() - 1]


static func people(n: int) -> String:
	return "1 person" if n == 1 else "%d people" % n
