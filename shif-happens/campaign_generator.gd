class_name CampaignGenerator
extends RefCounted
## Builds a random campaign: a small team that grows, rules that pile up and evolve, with a story for each change.
## Guarantees, week by week (checked by really simulating the game):
##   - the week can be solved (a schedule without any broken rule exists, found by a small solver)
##   - the schedule kept from last week is NOT enough: the player has to change something
## The result is a normal CampaignPlan, so you can open it in the planner and edit anything.
##
## How to tune it: the tables in _candidate() (which rules appear and when), the STORIES templates,
## and the constants below.

signal progress(week: int, total: int)

const SOLVER_STEPS := 700        # moves tried by the solver per attempt
const TRIES_PER_WEEK := 8        # new rules tried before giving up on a week
const START_TEAM := 2
const MAX_LANES := 4             # max people in the shop at the same time (cards side by side)
const NOT_YET := 1000000         # hire week of someone not hired yet

const STORIES := {
	"unavailable": [
		"{who} started a new side job and can't work {when}.",
		"{who} adopted a very needy cat and can't work {when}.",
		"{who} joined a pottery club that meets {when}.",
		"{who} signed up for evening classes and is not available {when}.",
		"{who} is training for a marathon and runs {when}. Don't ask.",
		"{who}'s grandma visits for tea {when} and cancelling is not an option.",
		"{who} plays in a band that rehearses {when}. Loudly.",
		"{who} is moving flat and will be busy {when}.",
		"{who} has a standing date at the quiz night and can't make it {when}.",
	],
	"not_alone": [
		"{who} is still learning the ropes and shouldn't be left alone in the shop.",
		"{who} sprained a wrist and needs a colleague to lift the heavy boxes.",
		"The insurance company insists {who} always has someone around after the... incident with the ladder.",
		"{who} keeps losing the keys. Someone else must be in the shop at all times.",
		"{who} talks to the plants when alone and the customers noticed.",
		"The boss caught {who} napping behind the counter. A colleague must always be present.",
		"{who} gets overwhelmed when the queue grows. A teammate has to be there.",
	],
	"close_alone": [
		"{who}'s street is very dark at night: no closing alone {when}.",
		"{who}'s last bus leaves right after closing. Someone must close with them {when}.",
		"The new alarm system is complicated and {who} keeps setting it off. Never close alone {when}.",
		"The boss found {who} asleep in the stockroom at closing time. No more closing alone {when}.",
		"Strange noises in the stockroom at night. {who} refuses to close alone {when}.",
	],
	"not_alone_with": [
		"{who} and {other} had a disagreement about the coffee machine. Don't leave them as a pair.",
		"Something happened between {who} and {other} at the staff party. Never just the two of them.",
		"{who} and {other} both want the same corner desk. Keep a third person around.",
		"{other} told {who} the ending of their favourite show. The silence is heavy: no duo shifts.",
		"{who} and {other} get into endless debates about pineapple on pizza. A third person must mediate.",
	],
	"never_together": [
		"{who} and {with} had a huge argument. They can't share a shift anymore.",
		"{who} and {with} keep gossiping instead of working. Keep them apart!",
		"{with} borrowed {who}'s lunch. Then ate it. They can't be in the shop together.",
		"{who} and {with} turned the staff room into a rivalry. Separate shifts only.",
		"{who} and {with} started a prank war. The boss has had enough.",
	],
	"min_staff": [
		"A new product launch! The shop needs at least {n} people {when}.",
		"A flyer went viral: expect crowds {when}. At least {n} people needed.",
		"A tour bus now stops in front of the shop {when}. Be at least {n}.",
		"The neighbouring shop closed {when}: all their customers come here. At least {n} people.",
		"A local influencer mentioned the shop. Be ready {when} with at least {n} people.",
	],
	"min_workers": [
		"The boss wants more friendly faces: at least {n} different workers {when}.",
		"A customer complained the shop felt empty. At least {n} different workers {when}.",
		"A new inspection rule: at least {n} different workers must show up {when}.",
		"The boss read a book about 'team spirit'. At least {n} different workers {when}.",
	],
	"one_shift": [
		"New union rule: nobody works two shifts in one day.",
		"After a worker fell asleep in the fridge, the boss bans double shifts.",
		"A health inspector frowned at the double shifts. Max one shift a day for everybody.",
	],
	"evolve_min_workers": [
		"Business is growing! Now at least {n} different workers {when}.",
		"The boss wants even more faces around: {n} different workers {when}.",
	],
	"evolve_min_staff": [
		"Even more customers {when}: the shop now needs at least {n} people.",
		"The crowds keep growing {when}. At least {n} people now.",
	],
	"evolve_unavailable": [
		"{who}'s schedule got even busier: now also unavailable {when}.",
		"{who} took on yet another commitment: unavailable {when}.",
	],
	"open_hours": [
		"Customers keep finding the doors locked! The shop must be open {when}.",
		"The boss signed a contract: the shop must be open {when}, no exceptions.",
	],
	"evolve_open": [
		"The boss wants longer opening hours: the shop must now be open {when}.",
		"Competitors stay open later. Now the shop must be open {when} too.",
		"A new neighbourhood association asks for more opening time: {when}.",
	],
	"closed_day": [
		"The shop is closed on {when}: the boss's cousin is getting married.",
		"Plumbing disaster! The shop is closed on {when}.",
		"Inventory day: the shop is closed on {when}.",
		"A mysterious flood in the stockroom: closed on {when}.",
		"The shop is closed on {when} for renovations (the paint is still wet).",
	],
	"min_open": [
		"Safety first: at least {n} people must be in the shop whenever it's open.",
		"The insurance wants {n} staff members present whenever the doors are open.",
		"After the great sandwich incident, the boss wants {n} people around at all times.",
	],
	"hire_open": [
		"The boss wants the shop open {when}. There aren't enough hands, so {new} is hired!",
		"New opening hours: {when}. {new} joins the team to cover them.",
	],
	"react_open_slot": [
		"Customers noticed the shop was empty {when}. They're asking you to open then!",
		"A neighbour knocked on the door {when} and nobody answered. People would come if you opened.",
		"People keep asking why the shop is shut {when}.",
	],
	"react_open_day": [
		"Nobody could shop {when} this week. Customers beg you to open that day!",
		"A tour group planned to visit {when}... and found an empty shop.",
	],
	"react_rush": [
		"The shop was packed {when} last week. Customers now expect at least {n} people there.",
		"Word got around: {when} is the busy time. At least {n} people would be welcome.",
	],
	"react_pair": [
		"{a} and {b} spent the whole week in the same shifts, chatting. The boss wants them apart.",
		"{a} and {b} are inseparable. A bit too much: no more shared shifts.",
	],
	"react_lonely": [
		"{who} was all alone in the shop {when} and got spooked. Never alone again!",
		"{who} started talking to the mannequins when alone {when}. Better keep them company.",
	],
	"hire_min_workers": [
		"Business is booming: at least {n} different workers {when}. The team is too small, so {new} is hired!",
		"The boss now wants {n} different workers {when}. Not enough people, so {new} joins the team.",
	],
	"hire_min_staff": [
		"A huge event is coming {when}: the shop needs {n} people on the floor. {new} is hired to help!",
		"The shop is now packed {when}: {n} people needed. Welcome to {new}, the new recruit!",
	],
}

const EVENT_STORIES := {
	"unavailable": [
		"{who}'s grandma is visiting this week: {who} can't work {when}.",
		"{who} has a dentist appointment {when}.",
		"{who} is stuck in a train strike {when}.",
		"{who} has been invited to a wedding {when}.",
	],
	"closed_day": [
		"Plumbing disaster! The shop is closed on {when} this week.",
		"A power cut forces the shop to close on {when}.",
		"A street parade blocks the shop on {when}.",
	],
	"min_staff": [
		"A tour bus is expected {when} this week: at least {n} people needed for the bonus.",
		"A food truck festival next door: be at least {n} people {when} for extra customers.",
	],
}

var rng := RandomNumberGenerator.new()
var _events_now: Array[Rule] = []   # one-off events of the week being built
var shifts_per_week := 5
var contracts := {}          # employee name -> shifts per week (from the employee files)
var used_seed := 0           # the seed of the last campaign (so a good one can be replayed)


## Generates `weeks` weeks. `team` = the Employee resources to choose from (their hire weeks are set here).
## Hiring is driven by the story: a newcomer arrives the week a new SHOP rule can't be satisfied
## by the current team but can be with one more person.
## Returns {"entries": Array[PlanEntry]} (the employees are modified in place).
func generate(tree: SceneTree, team: Array, weeks: int, seed_value: int = 0) -> Dictionary:
	if seed_value == 0:
		rng.randomize()
		rng.seed = rng.randi() % 1000000 + 1
	else:
		rng.seed = seed_value
	used_seed = int(rng.seed)
	var pool := team.duplicate()
	contracts = {}
	for e0 in pool:
		contracts[e0.employee_name] = e0.shifts_per_week
	for i in range(pool.size() - 1, 0, -1):          # shuffle
		var j := rng.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	for i in pool.size():
		pool[i].leave_week = 0
		pool[i].hire_week = 1 if i < START_TEAM else NOT_YET
	var pending: Array = pool.slice(START_TEAM)
	var earliest := _earliest_weeks(pending.size(), weeks)
	var hired := 0

	var entries: Array[PlanEntry] = []
	var current := {}            # PlanEntry -> version number now in force
	var schedule: Array = []     # shifts kept from last week
	var used := {}               # sentences already used
	for w in range(1, weeks + 1):
		progress.emit(w, weeks)
		await tree.process_frame
		var roster: Array = _roster(pool, w)
		_events_now = []
		var kept := _kept(schedule, roster)
		var added: Array[Rule] = []

		if w == 1:
			pass   # the first week has no rule: just learn the controls
		else:
			# a rule ends now and then, so the weeks don't only get harder
			if w >= 5 and w % 4 == 0:
				var old_rows: Array = entries.filter(func(en: PlanEntry) -> bool:
					return current.has(en) and current[en] > 0 and not (en.rule is RuleShiftsPerWeek or en.rule is RuleOpenHours or en.rule is RuleClosedDay))
				if old_rows.size() >= 4:
					current[_pick(old_rows)] = 0
			# 0) week 2: the opening hours (the shop should be open as much as possible, it grows over time)
			if w == 2 and _open_entry(entries) == null:
				for attempt in 3:
					var cand0 := _open_candidate()
					var sol0 := _solve(roster, _rules_with(entries, current, cand0), kept)
					if sol0.is_empty():
						continue
					_apply(entries, current, cand0)
					used[cand0["rule"].label()] = true
					added.append(cand0["rule"])
					kept = sol0
					break
			# 1) hiring: a shop rule the current team can't satisfy, but one more person can
			if hired < pending.size() and w >= earliest[hired]:
				var newbie: Employee = pending[hired]
				for attempt in TRIES_PER_WEEK:
					var cand := _hire_candidate(roster.size(), newbie.employee_name, entries, current)
					var rule: Rule = cand["rule"]
					if used.has(rule.label()):
						continue
					var rules_now := _rules_with(entries, current, cand)
					var roster2 := roster.duplicate()
					roster2.append(newbie.employee_name)
					var sol := _solve(roster2, rules_now, kept)
					if sol.is_empty():
						continue
					if not _solve(roster, rules_now, kept, SOLVER_STEPS * 2).is_empty():
						continue   # the current team could do it: no need to hire
					_apply(entries, current, cand)
					used[rule.label()] = true
					added.append(rule)
					newbie.hire_week = w
					hired += 1
					roster = roster2
					kept = sol
					break
			# 2) ordinary new rules; if nobody was hired, the kept schedule must break
			var wanted := (0 if not added.is_empty() else 1) + (1 if (w > weeks * 0.5 and rng.randf() < 0.3) else 0)
			for k in wanted:
				var done := false
				for attempt in TRIES_PER_WEEK:
					var cand2 := _make_candidate(entries, current, roster, w, weeks)
					if cand2.is_empty():
						continue
					var rule2: Rule = cand2["rule"]
					if used.has(rule2.label()):
						continue
					var rules_now2 := _rules_with(entries, current, cand2)
					if added.is_empty() and _count(kept, roster, rules_now2) == 0:
						continue   # the kept schedule still works: nothing to change, try another rule
					var sol2 := _solve(roster, rules_now2, kept)
					if sol2.is_empty():
						continue
					_apply(entries, current, cand2)
					used[rule2.label()] = true
					added.append(rule2)
					kept = sol2
					done = true
					break
				if not done:
					break
		# a one-off event now and then (only this week), if the week can still be solved
		if w >= 3 and rng.randf() < 0.3:
			var ev := _make_event(roster, entries, current)
			if ev != null:
				_events_now = [ev]
				if _solve(roster, _rules_with(entries, current, {}), kept).is_empty():
					_events_now = []
				else:
					var ev_entry := PlanEntry.new()
					ev_entry.rule = ev
					ev_entry.set_flag(w, 1)
					entries.append(ev_entry)
		# the schedule of this week (kept for the next one)
		var sol3 := _solve(roster, _rules_with(entries, current, {}), kept)
		schedule = sol3 if not sol3.is_empty() else kept
		for e2 in entries:
			if current.has(e2):
				e2.set_flag(w, current[e2])
	for e3 in pool:          # never needed: joins after the campaign ends
		if e3.hire_week == NOT_YET:
			e3.hire_week = weeks + 1
	return {"entries": entries}


# ------------------------------------------------------------------ team
func _roster(pool: Array, week: int) -> Array:
	var out: Array = []
	for e in pool:
		if e.hire_week <= week:
			out.append(e.employee_name)
	return out


## Earliest week of each hire, spread over the campaign (the story decides the exact week).
func _earliest_weeks(extra: int, weeks: int) -> Array:
	var out: Array = []
	var last := 1
	for k in extra:
		var wk := 1 + roundi(weeks * float(k + 1) / float(extra + 1)) - 1
		wk = maxi(maxi(wk, last + 1), 2)
		out.append(wk)
		last = wk
	return out


# ------------------------------------------------------------------ rule bookkeeping
func _add_entry(entries: Array[PlanEntry], current: Dictionary, rule: Rule) -> void:
	var e := PlanEntry.new()
	e.rule = rule
	entries.append(e)
	current[e] = 1


## cand = {"rule": Rule, "entry": PlanEntry or null (new row)}.
func _apply(entries: Array[PlanEntry], current: Dictionary, cand: Dictionary) -> void:
	var entry: PlanEntry = cand.get("entry")
	if entry == null:
		_add_entry(entries, current, cand["rule"])
	else:
		current[entry] = entry.add_variant(cand["rule"])


## The rules in force, with the candidate included (an evolving row uses its new version).
func _rules_with(entries: Array[PlanEntry], current: Dictionary, cand: Dictionary) -> Array[Rule]:
	var out: Array[Rule] = []
	var replaced: PlanEntry = cand.get("entry") if not cand.is_empty() else null
	for e in entries:
		if e != replaced and current.has(e) and current[e] > 0:     # (events are not in `current`: they only live one week)
			out.append(e.rule_at(current[e]))
	if not cand.is_empty():
		out.append(cand["rule"])
	out.append_array(_events_now)
	return out


# ------------------------------------------------------------------ candidates
func _pick(a: Array):
	return a[rng.randi_range(0, a.size() - 1)]


func _rand_days(count: int) -> int:
	var m := 0
	while _bits(m) < count:
		m |= 1 << rng.randi_range(0, 6)
	return m


func _bits(m: int) -> int:
	var n := 0
	for i in 7:
		n += (m >> i) & 1
	return n


func _period_mask() -> int:
	return _pick([2, 4, 6, 8, 12, 3, 15])


func _fill(text: String, vars: Dictionary) -> String:
	for k in vars:
		text = text.replace("{%s}" % k, str(vars[k]))
	return text


func _story(kind: String, vars: Dictionary) -> String:
	return _fill(_pick(STORIES[kind]), vars)


func _when(days: int, periods: int) -> String:
	var t := ScheduleInfo.when_text(days, periods)
	return t if t != "" else "at all times"


func _closed_mask(entries: Array[PlanEntry], current: Dictionary) -> int:
	var m := 0
	for e in entries:
		if not current.has(e) or current[e] == 0:
			continue
		var r := e.rule_at(current[e])
		if r is RuleClosedDay:
			m |= r.days
	return m


func _days_phrase(days: int) -> String:
	return ScheduleInfo.days_phrase(days)


func _open_entry(entries: Array[PlanEntry]) -> PlanEntry:
	for e in entries:
		if e.rule is RuleOpenHours:
			return e
	return null


func _open_candidate() -> Dictionary:
	var r := RuleOpenHours.new()
	r.days = 31          # Mon-Fri
	r.periods = 6        # 10-18h
	r.story = _story("open_hours", {"when": _when(r.days, r.periods)})
	return {"rule": r, "entry": null}


## The opening hours with one more day or one more period (null when already open all the time).
func _expanded_open(old: RuleOpenHours) -> RuleOpenHours:
	var missing_days := []
	for d in 7:
		if not ScheduleInfo.bit(old.days, d):
			missing_days.append(d)
	var missing_periods := []
	for p in 4:
		if not ScheduleInfo.bit(old.periods, p):
			missing_periods.append(p)
	if missing_days.is_empty() and missing_periods.is_empty():
		return null
	var r := old.duplicate() as RuleOpenHours
	r.story = ""
	if not missing_periods.is_empty() and (missing_days.is_empty() or rng.randf() < 0.5):
		r.periods = old.periods | (1 << int(_pick(missing_periods)))
	else:
		r.days = old.days | (1 << int(_pick(missing_days)))
	return r


## A one-week event (grandma's visit, a closed day, a rush). null = nothing this time.
func _make_event(roster: Array, entries: Array[PlanEntry], current: Dictionary) -> Rule:
	var kind: String = _pick(["unavailable", "unavailable", "closed_day", "min_staff"])
	var rule: Rule
	match kind:
		"unavailable":
			var r := RuleUnavailable.new()
			r.who = _pick(roster)
			r.days = 1 << rng.randi_range(0, 6)
			r.periods = 15
			r.story = _fill(_pick(EVENT_STORIES["unavailable"]), {"who": r.who, "when": ScheduleInfo.days_phrase(r.days)})
			rule = r
		"closed_day":
			var day := rng.randi_range(0, 6)
			if ScheduleInfo.bit(_closed_mask(entries, current), day):
				return null
			var rc := RuleClosedDay.new()
			rc.days = 1 << day
			rc.story = _fill(_pick(EVENT_STORIES["closed_day"]), {"when": ScheduleInfo.day_text(rc.days)})
			rule = rc
		"min_staff":
			var rm := RuleMinStaff.new()
			rm.min_people = mini(mini(roster.size(), MAX_LANES), 3)
			rm.days = 1 << rng.randi_range(0, 6)
			rm.periods = _pick([2, 4, 6])
			rm.story = _fill(_pick(EVENT_STORIES["min_staff"]), {"n": rm.min_people, "when": _when(rm.days, rm.periods)})
			rule = rm
	rule.is_event = true
	return rule


## A shop rule that is too much for `size` people but doable with one more.
func _hire_candidate(size: int, newcomer: String, entries: Array[PlanEntry], current: Dictionary) -> Dictionary:
	var oe := _open_entry(entries)
	if oe != null and rng.randf() < 0.4:
		var nr := _expanded_open(oe.rule_at(current[oe]))
		if nr != null:
			nr.story = _story("hire_open", {"when": _when(nr.days, nr.periods), "new": newcomer})
			return {"rule": nr, "entry": oe}
	if rng.randf() < 0.5 or size + 1 > MAX_LANES:
		var r := RuleMinWorkersPerDay.new()
		r.min_workers = mini(size + 1, 12)
		r.days = _rand_days(rng.randi_range(3, 4))
		r.story = _story("hire_min_workers", {"n": r.min_workers, "when": _days_phrase(r.days), "new": newcomer})
		return {"rule": r, "entry": null}
	var r2 := RuleMinStaff.new()
	r2.min_people = mini(size + 1, MAX_LANES)
	r2.days = _rand_days(rng.randi_range(1, 2))
	r2.periods = _pick([2, 4, 6])
	r2.story = _story("hire_min_staff", {"n": r2.min_people, "when": _when(r2.days, r2.periods), "new": newcomer})
	return {"rule": r2, "entry": null}


## A new rule (or a stricter version of an existing one) that fits the team and the moment. {} = none.
func _make_candidate(entries: Array[PlanEntry], current: Dictionary, roster: Array, week: int, weeks: int) -> Dictionary:
	var progress_ratio := float(week) / float(maxi(weeks, 1))
	if progress_ratio > 0.25 and rng.randf() < 0.3:
		var ev := _evolve(entries, current)
		if not ev.is_empty():
			return ev
	var kinds := ["min_staff", "min_workers", "unavailable"]
	if progress_ratio > 0.2 or roster.size() >= 3:
		kinds.append_array(["not_alone", "close_alone", "unavailable"])
	if progress_ratio > 0.3:
		kinds.append("one_shift")
	if roster.size() >= 3 and progress_ratio > 0.35:
		kinds.append_array(["never_together", "not_alone_with"])
	if progress_ratio > 0.2 and _bits(_closed_mask(entries, current)) < 2:
		kinds.append("closed_day")
	if progress_ratio > 0.25:
		kinds.append("min_open")
	var kind: String = _pick(kinds)
	var who: String = _pick(roster)
	var others: Array = roster.filter(func(n: String) -> bool: return n != who)
	var rule: Rule
	match kind:
		"min_staff":
			var r := RuleMinStaff.new()
			r.min_people = mini(mini(roster.size(), MAX_LANES), 2 if progress_ratio < 0.5 else _pick([2, 3]))
			r.days = _rand_days(rng.randi_range(1, 2))
			r.periods = _pick([2, 4, 6])
			r.story = _story(kind, {"n": r.min_people, "when": _when(r.days, r.periods)})
			rule = r
		"min_workers":
			var r2 := RuleMinWorkersPerDay.new()
			r2.min_workers = rng.randi_range(2, maxi(2, roster.size() - 1))
			r2.days = 127 if rng.randf() < 0.5 else _rand_days(rng.randi_range(3, 5))
			r2.story = _story(kind, {"n": r2.min_workers, "when": _days_phrase(r2.days)})
			rule = r2
		"unavailable":
			var r3 := RuleUnavailable.new()
			r3.who = who
			r3.days = _rand_days(rng.randi_range(1, 2))
			r3.periods = _period_mask()
			r3.story = _story(kind, {"who": who, "when": _when(r3.days, r3.periods)})
			rule = r3
		"not_alone":
			var r4 := RuleNotAlone.new()
			r4.who = who
			r4.days = 127
			r4.periods = 15
			r4.story = _story(kind, {"who": who})
			rule = r4
		"close_alone":
			var r5 := RuleNotAlone.new()
			r5.who = who
			r5.days = _rand_days(rng.randi_range(2, 4))
			r5.periods = 8
			r5.story = _story(kind, {"who": who, "when": ScheduleInfo.days_phrase(r5.days)})
			rule = r5
		"closed_day":
			var free_days := []
			for d in 7:
				if not ScheduleInfo.bit(_closed_mask(entries, current), d):
					free_days.append(d)
			var rc := RuleClosedDay.new()
			rc.days = 1 << int(_pick(free_days))
			rc.story = _story(kind, {"when": ScheduleInfo.day_text(rc.days)})
			rule = rc
		"min_open":
			var rm := RuleMinWhenOpen.new()
			rm.min_people = mini(2 if progress_ratio < 0.6 or roster.size() < 5 else 3, MAX_LANES)
			rm.story = _story(kind, {"n": rm.min_people})
			rule = rm
		"one_shift":
			var r6 := RuleOneShiftPerDay.new()
			r6.story = _story(kind, {})
			rule = r6
		"never_together":
			if others.is_empty():
				return {}
			var r7 := RuleNeverTogether.new()
			r7.who = who
			r7.with_who = _pick(others)
			r7.story = _story(kind, {"who": who, "with": r7.with_who})
			rule = r7
		"not_alone_with":
			if others.is_empty():
				return {}
			var r8 := RuleNotAloneWith.new()
			r8.who = who
			var picked: Array[String] = []
			picked.append(_pick(others))
			r8.others = picked
			r8.story = _story(kind, {"who": who, "other": picked[0]})
			rule = r8
	return {"rule": rule, "entry": null} if rule != null else {}


## A stricter version of a rule already in force.
func _evolve(entries: Array[PlanEntry], current: Dictionary) -> Dictionary:
	var oe := _open_entry(entries)
	if oe != null and rng.randf() < 0.5:
		var nr := _expanded_open(oe.rule_at(current[oe]))
		if nr != null:
			nr.story = _story("evolve_open", {"when": _when(nr.days, nr.periods)})
			return {"rule": nr, "entry": oe}
	var order := entries.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = order[i]; order[i] = order[j]; order[j] = t
	for e in order:
		if not current.has(e) or current[e] == 0:
			continue
		var old: Rule = e.rule_at(current[e])
		var r: Rule = old.duplicate() as Rule
		r.story = ""
		if old is RuleMinWorkersPerDay and old.min_workers < 6:
			r.min_workers += 1
			r.story = _story("evolve_min_workers", {"n": r.min_workers, "when": _days_phrase(old.days)})
		elif old is RuleMinStaff and old.min_people < 4:
			r.min_people += 1
			r.story = _story("evolve_min_staff", {"n": r.min_people, "when": _when(old.days, old.periods)})
		elif old is RuleUnavailable and _bits(old.days) < 4:
			var d := rng.randi_range(0, 6)
			r.days = old.days | (1 << d)
			if r.days == old.days:
				continue
			r.story = _story("evolve_unavailable", {"who": old.who, "when": _when(r.days, r.periods)})
		else:
			continue
		return {"rule": r, "entry": e}
	return {}


# ------------------------------------------------------------------ solver
func _count(shifts: Array, roster: Array, rules: Array[Rule]) -> int:
	var ctx := ScheduleContext.new(shifts, roster, shifts_per_week)
	ctx.contracts = contracts
	ctx.apply_closures(rules)
	var out: Array[String] = []
	for r in rules:
		r.check(ctx, out)
	var n := out.size()
	for sh in shifts:                    # a shift can't sit on a closed hour (the game refuses the card there)
		if ctx.is_closed_at(sh["day"], sh["row"]) or ctx.is_closed_at(sh["day"], sh["row"] + 1):
			n += 1
	for d in 7:                          # no more people at once than the lanes of a day column
		for p in 4:
			if ctx.present[d][p].size() > MAX_LANES:
				n += 1
	return n


## Shifts of last week that still make sense (people who are on the team).
func _kept(schedule: Array, roster: Array) -> Array:
	return schedule.filter(func(s: Dictionary) -> bool: return roster.has(s["name"]))


func _free(shifts: Array, skip: int, who: String, day: int, row: int) -> bool:
	for i in shifts.size():
		if i != skip and shifts[i]["name"] == who and shifts[i]["day"] == day and absi(shifts[i]["row"] - row) < 2:
			return false
	return true


## Where a shift can be placed under these rules: (day, first row) with the shop open during both hour blocks.
func _open_shifts(rules: Array[Rule]) -> Array:
	var ctx := ScheduleContext.new([], [], shifts_per_week)
	ctx.apply_closures(rules)
	var out: Array = []
	for d in 7:
		for rw in 3:
			if not ctx.is_closed_at(d, rw) and not ctx.is_closed_at(d, rw + 1):
				out.append(Vector2i(d, rw))
	return out


## Local search: starts from the kept schedule and moves shifts around until no rule is broken.
## Returns the schedule, or [] if it didn't find one.
func _solve(roster: Array, rules: Array[Rule], start: Array, max_steps: int = SOLVER_STEPS) -> Array:
	var open := _open_shifts(rules)      # (day, row) places where a shift fits: shop open during both hour blocks
	if open.is_empty():
		return []
	var s: Array = start.duplicate(true)
	for name in roster:             # exactly the contract's number of shifts each
		var mine: Array = []
		for i in s.size():
			if s[i]["name"] == name:
				mine.append(i)
		var wanted: int = contracts.get(name, shifts_per_week)
		while mine.size() > wanted:
			var idx: int = mine.pop_back()
			s.remove_at(idx)
		while mine.size() < wanted:
			var spot: Vector2i = open[rng.randi_range(0, open.size() - 1)]
			var d := spot.x
			var rw := spot.y
			if _free(s, -1, name, d, rw):
				s.append({"name": name, "day": d, "row": rw})
				mine.append(s.size() - 1)
	var cur := _count(s, roster, rules)
	var steps := 0
	while cur > 0 and steps < max_steps:
		steps += 1
		var i := rng.randi_range(0, s.size() - 1)
		var old: Dictionary = s[i]
		var spot2: Vector2i = open[rng.randi_range(0, open.size() - 1)]
		var d2 := spot2.x
		var r2 := spot2.y
		if not _free(s, i, old["name"], d2, r2):
			continue
		s[i] = {"name": old["name"], "day": d2, "row": r2}
		var c := _count(s, roster, rules)
		if c <= cur:
			cur = c
		else:
			s[i] = old
	return s if cur == 0 else []


# ------------------------------------------------------------------ endless mode
var _pool: Array = []
var _endless_weeks := 0
var _last_hire := 0
const ENDLESS_HIRE_GAP := 6      # weeks between two hires in endless mode


## `week` = the week the planned campaign ended on. Nobody joins by themselves after it: whoever was due
## later (or never hired) waits until endless_week() decides the shop needs them.
func setup_endless(team: Array, week: int = 1) -> void:
	_pool = team
	_last_hire = week
	for emp in team:
		if emp.hire_week > week:
			emp.hire_week = NOT_YET
	contracts = {}
	for e in team:
		contracts[e.employee_name] = e.shifts_per_week
	rng.randomize()
	_endless_weeks = 0


func _hard(rules: Array[Rule]) -> Array[Rule]:
	var out: Array[Rule] = []
	for r in rules:
		if not r.is_soft():
			out.append(r)
	return out


func _is_core(rule: Rule) -> bool:
	return rule is RuleShiftsPerWeek or rule is RuleClosedDay or (rule is RuleOpenHours and not rule.is_soft())


## The rules of `week` (endless mode), from the rules of the week before and the schedule just validated.
## One rule that reacts to how the player planned, sometimes a second one, sometimes an event,
## and old rules end now and then. Hard rules always keep the week solvable. Returns {"rules", "added"}.
func endless_week(week: int, rules: Array[Rule], shifts: Array) -> Dictionary:
	_endless_weeks += 1
	var roster := _roster(_pool, week)
	var kept := _kept(shifts, roster)
	var entries: Array[PlanEntry] = []
	var current := {}
	for r in rules:
		if not r.is_event:             # events last one week
			_add_entry(entries, current, r)
	_events_now = []
	var added: Array[Rule] = []

	var live: Array = entries.filter(func(en: PlanEntry) -> bool: return current[en] > 0 and not _is_core(en.rule))
	if live.size() >= 7 or (_endless_weeks % 3 == 0 and live.size() >= 3):
		current[_pick(live)] = 0

	# a hire: only when a shop rule is too much for the team but fine with one more person, never too often
	var pending: Array = _pool.filter(func(emp: Employee) -> bool: return emp.hire_week > week)
	if not pending.is_empty() and week - _last_hire >= ENDLESS_HIRE_GAP:
		var newbie: Employee = pending[0]
		for attempt in 4:
			var hc := _hire_candidate(roster.size(), newbie.employee_name, entries, current)
			var hrule: Rule = hc["rule"]
			var rules_now := _rules_with(entries, current, hc)
			var roster2 := roster.duplicate()
			roster2.append(newbie.employee_name)
			if _solve(roster2, rules_now, kept).is_empty():
				continue
			if not _solve(roster, rules_now, kept, SOLVER_STEPS * 2).is_empty():
				continue
			_apply(entries, current, hc)
			added.append(hrule)
			newbie.hire_week = week
			_last_hire = week
			roster = roster2
			break

	var cands := _reactive_candidates(roster, kept, entries, current)
	for i in range(cands.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = cands[i]
		cands[i] = cands[j]
		cands[j] = t
	for _i in 4:
		var extra := _make_candidate(entries, current, roster, week, 20)
		if not extra.is_empty():
			cands.append(extra)
	var wanted := 1 + (1 if rng.randf() < 0.35 else 0)
	for cand in cands:
		if added.size() >= wanted:
			break
		_try_add(cand, entries, current, roster, kept, added)

	if rng.randf() < 0.3:
		var ev := _make_event(roster, entries, current)
		if ev != null:
			_events_now = [ev]
			if _solve(roster, _hard(_rules_with(entries, current, {})), kept).is_empty():
				_events_now = []
	return {"rules": _rules_with(entries, current, {}), "added": added}


func _try_add(cand: Dictionary, entries: Array[PlanEntry], current: Dictionary, roster: Array, kept: Array, added: Array[Rule]) -> bool:
	var rule: Rule = cand["rule"]
	var rules_now := _rules_with(entries, current, cand)
	for r in rules_now:                 # same sentence already in force
		if r != rule and r.label() == rule.label():
			return false
	if not rule.is_soft() and _solve(roster, _hard(rules_now), kept).is_empty():
		return false
	_apply(entries, current, cand)
	added.append(rule)
	return true


## Rules that answer what happened last week (empty slots, a crowded one, inseparable colleagues, someone alone).
func _reactive_candidates(roster: Array, kept: Array, entries: Array[PlanEntry], current: Dictionary) -> Array:
	var out: Array = []
	var rules_now := _rules_with(entries, current, {})
	var ctx := ScheduleContext.new(kept, roster, shifts_per_week)
	ctx.apply_closures(rules_now)

	# nobody in the shop: customers ask to open then (optional, with a bonus)
	var empty: Array[Vector2i] = []
	for d in 7:
		if ctx.is_closed(d):
			continue
		for p in 4:
			if ctx.present[d][p].is_empty():
				empty.append(Vector2i(d, p))
	if not empty.is_empty():
		var slot: Vector2i = _pick(empty)
		var covered := false
		for r in rules_now:
			if r is RuleOpenHours and ScheduleInfo.bit(r.days, slot.x) and ScheduleInfo.bit(r.periods, slot.y):
				covered = true
		if not covered:
			var ro := RuleOpenHours.new()
			ro.severity = 2
			ro.days = 1 << slot.x
			var whole_day := true
			for p in 4:
				if not ctx.present[slot.x][p].is_empty():
					whole_day = false
			if whole_day:
				ro.periods = 15
				ro.story = _story("react_open_day", {"when": ScheduleInfo.days_phrase(ro.days)})
			else:
				ro.periods = 1 << slot.y
				ro.story = _story("react_open_slot", {"when": _when(ro.days, ro.periods)})
			out.append({"rule": ro, "entry": null})

	# the busiest slot: customers expect one more person there (optional, with a bonus)
	var best := Vector2i(-1, -1)
	var best_n := 1
	for d in 7:
		if ctx.is_closed(d):
			continue
		for p in 4:
			if ctx.present[d][p].size() > best_n:
				best_n = ctx.present[d][p].size()
				best = Vector2i(d, p)
	if best.x >= 0 and best_n + 1 <= MAX_LANES:
		var rm := RuleMinStaff.new()
		rm.min_people = best_n + 1
		rm.days = 1 << best.x
		rm.periods = 1 << best.y
		rm.story = _story("react_rush", {"when": _when(rm.days, rm.periods), "n": rm.min_people})
		out.append({"rule": rm, "entry": null})

	# two people who share many slots: keep them apart
	var shared := {}
	for d in 7:
		for p in 4:
			var names: Array = ctx.present[d][p].keys()
			names.sort()
			for i in names.size():
				for j in range(i + 1, names.size()):
					var key := "%s|%s" % [names[i], names[j]]
					shared[key] = shared.get(key, 0) + 1
	var pair_key := ""
	var pair_n := 2
	for key in shared:
		if shared[key] > pair_n:
			pair_n = shared[key]
			pair_key = key
	if pair_key != "":
		var ab: PackedStringArray = pair_key.split("|")
		var rn := RuleNeverTogether.new()
		rn.who = ab[0]
		rn.with_who = ab[1]
		rn.story = _story("react_pair", {"a": ab[0], "b": ab[1]})
		out.append({"rule": rn, "entry": null})

	# someone alone in the shop: they don't want it again
	if roster.size() >= 3:
		var alone: Array = []
		for d in 7:
			for p in 4:
				if ctx.present[d][p].size() == 1:
					alone.append([ctx.present[d][p].keys()[0], d, p])
		if not alone.is_empty():
			var a: Array = _pick(alone)
			var rl := RuleNotAlone.new()
			rl.who = a[0]
			rl.days = 1 << int(a[1])
			rl.periods = 15
			rl.story = _story("react_lonely", {"who": a[0], "when": ScheduleInfo.days_phrase(rl.days)})
			out.append({"rule": rl, "entry": null})
	return out

