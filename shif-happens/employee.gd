@tool
class_name Employee
extends Resource
## One employee = one file in res://employees/. It defines the tray card and when the person is on the team.
## Everyone is created up front; the hire week decides when they show up in the game.
## A rule that mentions someone only counts while that person is on the team.

@export var employee_name: String = ""
@export var species: String = "bunny"          # file name in assets/animals (without .png)
@export var color: Color = Color.WHITE         # tint of the card
@export_range(1, 60) var hire_week: int = 1    # first week on the team
@export_range(0, 60) var leave_week: int = 0   # last week on the team (0 = stays forever)
## Contract: how many shifts this person works each week (full time = 5, part time = fewer).
## It is also how many times their card can be dragged out of the tray.
@export_range(1, 14) var shifts_per_week: int = 5
## Money paid for each shift this person works.
@export_range(0, 5000) var wage_per_shift: int = 500
## Trainee program (not used yet): number of shifts to work accompanied before becoming a regular. 0 = regular.
@export_range(0, 50) var trainee_shifts: int = 0


func is_on_team(week: int) -> bool:
	return week >= hire_week and (leave_week == 0 or week <= leave_week)


## Every Employee file in `dir_path`, alphabetical by file name.
static func load_all(dir_path: String) -> Array[Employee]:
	var out: Array[Employee] = []
	var files := DirAccess.get_files_at(dir_path)
	files.sort()
	for f in files:
		var fname := f.trim_suffix(".remap")
		if not fname.ends_with(".tres"):
			continue
		var res := load(dir_path.path_join(fname))
		if res is Employee:
			out.append(res as Employee)
	return out
