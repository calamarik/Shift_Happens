@tool
class_name Trigger
extends Resource
## A rule (or perk) that appears when an employee's habits add up: "worked 3 double shifts in 4 weeks, so
## no more double shifts". One file per trigger in res://triggers. Edit them in the Inspector.

@export var title: String = ""
## What is counted for each employee, week after week.
##  double_days         days with two shifts
##  night_weeks         weeks where ALL their shifts are evening shifts
##  early_weeks         weeks where ALL their shifts are morning shifts
##  closing_alone_days  days they closed the shop alone (18-22h)
##  weekend_shifts      shifts on Saturday or Sunday
@export_enum("double_days", "night_weeks", "early_weeks", "closing_alone_days", "weekend_shifts") var stat: String = "double_days"
## It fires when the count reaches "At Least" within the last "Within Weeks" validated weeks.
@export_range(1, 50) var at_least: int = 3
@export_range(1, 12) var within_weeks: int = 4
## What happens: no_double_shift, no_closing_alone, weekends_off (restrictions) or night_owl, early_bird (perks).
@export_enum("no_double_shift", "no_closing_alone", "weekends_off", "night_owl", "early_bird") var effect: String = "no_double_shift"
## How long it lasts (0 = for good, like a perk).
@export_range(0, 50) var lasts_weeks: int = 8
## Weeks before it can fire again for the same person.
@export_range(0, 100) var cooldown_weeks: int = 12
## The story. {who} is replaced by the employee's name.
@export_multiline var story: String = ""


static func load_all(dir_path: String) -> Array[Trigger]:
	var out: Array[Trigger] = []
	var files := DirAccess.get_files_at(dir_path)
	files.sort()
	for f in files:
		var fname := f.trim_suffix(".remap")
		if not fname.ends_with(".tres"):
			continue
		var res := load(dir_path.path_join(fname))
		if res is Trigger:
			out.append(res as Trigger)
	return out
