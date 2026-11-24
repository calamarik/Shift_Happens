@tool
class_name Rule
extends Resource
## Base of every rule. Don't create a plain "Rule": pick one of the Rule... types
## (RuleUnavailable, RuleNeverTogether, RuleNotAlone, RuleNotAloneWith, RuleMinStaff,
## RuleShiftsPerWeek, RuleOneShiftPerDay).
##
## A rule is a .tres file in res://rules/. It only applies in the weeks ticked in the planner.

## Your own sentence, shown in the report (later on the post-it / notepad).
## Leave empty to get an automatic sentence.
@export_multiline var text: String = "":
	set(v):
		text = v
		_refresh_name()

## Optional little story shown in the "what happened" window the week this rule appears
## (e.g. "Sarah started evening classes, so no late shifts").
@export_multiline var story: String = ""


## An event is a one-off: it only applies in the weeks you tick for it (grandma's visit, a closed day...),
## each tick being a separate occurrence. It shows an "EVENT" tag in the game.
@export var is_event: bool = false


## Hard rules must be respected to validate the week. Soft rules never block: they give a bonus when met.
## Default = the rule type decides (staffing rules are soft); Hard / Soft force it for this rule file.
@export_enum("Default", "Hard", "Soft") var severity: int = 0


func is_soft() -> bool:
	return severity == 2 or (severity == 0 and default_soft())


func default_soft() -> bool:
	return false


## Money a soft rule earns by itself (perks). Added to the week's profit as "Perks".
func bonus_money(_ctx: ScheduleContext) -> int:
	return 0


## What the tooltip says about a soft rule.
func soft_tip() -> String:
	return "Soft rule: optional. It never blocks the week, but every slot where it is met earns a %d$ bonus." % Economy.BONUS_PER_SLOT


## Soft rules that give a bonus: Vector2i(slots where it is met, slots it covers). Overridden by the rule types.
func bonus_slots(_ctx: ScheduleContext) -> Vector2i:
	return Vector2i.ZERO


func _init() -> void:
	_refresh_name()


## Adds one line to `out` for each time this rule is broken. Overridden by each rule type.
func check(_ctx: ScheduleContext, _out: Array[String]) -> void:
	pass


## Automatic description, used when `text` is empty.
func auto_text() -> String:
	return ""


func label() -> String:
	return text if text != "" else auto_text()


## The Inspector shows a resource's name in lists, so keep it readable ("Sarah can't work Wed").
func _refresh_name() -> void:
	resource_name = label()


## "Who" / "With Who" become a dropdown of the employees (read from res://employees).
func _validate_property(property: Dictionary) -> void:
	if property.name == "who" or property.name == "with_who":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(ScheduleInfo.roster_names())


## Employees this rule mentions, so typos in names can be reported.
func names() -> PackedStringArray:
	return PackedStringArray()
