class_name PlanEntry
extends Resource
## One row of the campaign plan: a rule (and optionally newer VERSIONS of it) with the weeks where each applies.
## In a given week at most one version of the row is active, so painting a week with version 2
## replaces version 1 there. You normally edit this with the planner, not by hand.

@export var rule: Rule                      # version 1
@export var variants: Array[Rule] = []      # versions 2, 3, ...
## One byte per week: 0 = off, k = version k is active. Index 0 = week 1. Edit with the planner.
@export_storage var week_flags: PackedByteArray = PackedByteArray()
## Old format of the first planner version (a bit mask). Converted automatically when loaded.
@export_storage var weeks: int = 0:
	set(v):
		weeks = v
		if v != 0:
			for i in 62:
				if (v >> i) & 1 == 1:
					set_flag(i + 1, 1)
			weeks = 0


func variant_count() -> int:
	return 1 + variants.size()


## Version k (1-based), or null.
func rule_at(k: int) -> Rule:
	if k == 1:
		return rule
	if k >= 2 and k - 2 < variants.size():
		return variants[k - 2]
	return null


func rules() -> Array[Rule]:
	var out: Array[Rule] = [rule]
	out.append_array(variants)
	return out


func flag(week: int) -> int:
	return week_flags[week - 1] if week >= 1 and week <= week_flags.size() else 0


func set_flag(week: int, k: int) -> void:
	if week < 1:
		return
	if week > week_flags.size():
		if k == 0:
			return
		week_flags.resize(week)
	week_flags[week - 1] = k


func is_active(week: int) -> bool:
	return flag(week) > 0


## The rule that applies in this week (null = none).
func rule_for_week(week: int) -> Rule:
	return rule_at(flag(week))


## Adds a version and returns its number.
func add_variant(r: Rule) -> int:
	variants.append(r)
	return variant_count()


## Removes version k (its weeks become off, later versions are renumbered). Version 1 can only go
## if another version exists. Returns false when nothing was removed.
func remove_variant(k: int) -> bool:
	if k < 1 or k > variant_count() or variant_count() == 1:
		return false
	if k == 1:
		rule = variants.pop_front()
	else:
		variants.remove_at(k - 2)
	for i in week_flags.size():
		var v := week_flags[i]
		if v == k:
			week_flags[i] = 0
		elif v > k:
			week_flags[i] = v - 1
	return true
