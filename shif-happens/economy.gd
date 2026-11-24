class_name Economy
extends RefCounted
## The money of a week. All the numbers are here so they are easy to change.
##   income  = INCOME_PER_SLOT for every 4h slot where the shop is open, + EXTRA_PERSON_INCOME per extra person (max 3 people)
##   rent    = RENT, paid every week
##   days    = DAY_BONUS for every day the shop opens at least once (so opening more days pays more than long days)
##   bonus   = BONUS_PER_SLOT for every slot where a soft staffing rule (e.g. "3 people Friday afternoon") is met
##   wages   = the wage of each shift worked (Employee > Wage Per Shift)

const INCOME_PER_SLOT := 300          # an open slot with one person
const EXTRA_PERSON_INCOME := 150      # each additional person in the slot (customers served faster), up to 3 people
const RENT := 3000                    # fixed cost every week
const DAY_BONUS := 1000
const BONUS_PER_SLOT := 500
const DEFAULT_WAGE := 500


static func report(ctx: ScheduleContext, rules: Array[Rule], wages: Dictionary) -> Dictionary:
	var open_slots := 0
	var open_days := 0
	var slot_income := 0
	for d in ctx.present.size():
		if ctx.is_closed(d):
			continue
		var day_open := false
		for p in ctx.present[d].size():
			var n: int = ctx.present[d][p].size()
			if n > 0:
				open_slots += 1
				slot_income += INCOME_PER_SLOT + EXTRA_PERSON_INCOME * (mini(n, 3) - 1)
				day_open = true
		if day_open:
			open_days += 1
	var done := 0
	var total := 0
	for r in rules:
		if r.is_soft():
			var b := r.bonus_slots(ctx)
			done += b.x
			total += b.y
	var perks := 0
	for r in rules:
		perks += r.bonus_money(ctx)
	var wage_total := 0
	for s in ctx.shifts:
		wage_total += int(wages.get(s["name"], DEFAULT_WAGE))
	var income := slot_income + open_days * DAY_BONUS
	var bonus := done * BONUS_PER_SLOT
	return {
		"open_slots": open_slots, "open_days": open_days,
		"slot_income": slot_income, "day_income": open_days * DAY_BONUS, "income": income,
		"bonus_done": done, "bonus_total": total, "bonus": bonus,
		"shifts": ctx.shifts.size(), "wages": wage_total,
		"perks": perks,
		"rent": RENT,
		"profit": income + bonus + perks - wage_total - RENT,
	}
