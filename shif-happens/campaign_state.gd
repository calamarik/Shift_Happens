class_name CampaignState
extends RefCounted
## Where we are in the campaign: current week, the team of that week and the rules that apply.
## A rule is active when the plan ticks it for this week AND everyone it mentions is on the team.
## After the last planned week the player can switch to ENDLESS mode: the rules of each new week
## then come from `endless_rules`, which the CampaignGenerator (see main.gd) fills in every week.

var plan: CampaignPlan
var employees: Array[Employee] = []
var week := 1
var roster: Array[String] = []         # names of the employees on the team this week
var active_rules: Array[Rule] = []     # rules applying this week
var new_rules: Array[Rule] = []        # active this week but not last week
var removed_rules: Array[Rule] = []    # active last week but not any more
var endless := false                   # after the last planned week: rules come from endless_rules
var trigger_rules: Array[Rule] = []    # rules caused by the player's habits (see trigger_engine.gd), set by main every week
var endless_rules: Array[Rule] = []    # the rules of the current week in endless mode (set by the director)


func _init(p_plan: CampaignPlan, p_employees: Array[Employee]) -> void:
	plan = p_plan
	employees = p_employees
	if plan == null:
		push_warning("No campaign plan found, so no rules will apply.")
	_refresh()


func has_next() -> bool:
	return endless or (plan != null and week < plan.week_count)


## Moves to the next week. Returns false on the last planned week.
func advance() -> bool:
	if not has_next():
		return false
	week += 1
	_refresh()
	return true


## Switch to endless mode: this week's rules are the starting point (events don't carry over).
func start_endless() -> void:
	endless = true
	endless_rules = []
	for r in active_rules:
		if not r.is_event and not trigger_rules.has(r):
			endless_rules.append(r)


func _refresh() -> void:
	roster = []
	for e in employees:
		if e.is_on_team(week):
			roster.append(e.employee_name)
	var previous := active_rules
	active_rules = []
	if endless:
		for er in endless_rules:
			if not _mentions_absent(er) and not er is RuleShiftsPerWeek:
				active_rules.append(er)
	elif plan != null:
		for entry in plan.entries:
			var r: Rule = entry.rule_for_week(week) if entry != null else null
			if r == null or r is RuleShiftsPerWeek or _mentions_absent(r) or active_rules.has(r):
				continue   # (the contract is built in, no longer a rule)
			active_rules.append(r)
	for tr in trigger_rules:
		if not _mentions_absent(tr) and not active_rules.has(tr):
			active_rules.append(tr)
	removed_rules = []
	for old in previous:
		if not active_rules.has(old):
			removed_rules.append(old)
	new_rules = []
	for a in active_rules:
		if not previous.has(a):
			new_rules.append(a)


func _mentions_absent(rule: Rule) -> bool:
	for n in rule.names():
		if n != "" and not roster.has(n):
			return true
	return false
