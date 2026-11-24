@tool
class_name RuleShiftPerk
extends Rule
## A perk of one employee (night owl, early bird...): every shift of that type they work earns extra money.
## It is a soft rule: it never blocks the week, it just pays when you use the perk.

@export var who: String = "":
	set(v):
		who = v
		_refresh_name()
@export_enum("Morning", "Afternoon", "Evening") var row: int = 2:
	set(v):
		row = v
		_refresh_name()
@export var amount: int = 300:
	set(v):
		amount = v
		_refresh_name()


func default_soft() -> bool:
	return true


func _count(ctx: ScheduleContext) -> int:
	var n := 0
	for s in ctx.shifts:
		if s["name"] == who and s["row"] == row:
			n += 1
	return n


func check(ctx: ScheduleContext, out: Array[String]) -> void:
	if _count(ctx) == 0:
		out.append("%s has no %s shift this week" % [who, ScheduleInfo.SHIFTS[row].to_lower()])


func bonus_money(ctx: ScheduleContext) -> int:
	return _count(ctx) * amount


func _trait_name() -> String:
	return ["an early bird", "an afternoon person", "a night owl"][row]


func auto_text() -> String:
	return "%s is %s: each %s shift earns +%d$" % [who, _trait_name(), ScheduleInfo.SHIFTS[row].to_lower(), amount]


func soft_tip() -> String:
	return "Perk: every %s shift %s works earns an extra %d$. It is optional." % [ScheduleInfo.SHIFTS[row].to_lower(), who, amount]


func names() -> PackedStringArray:
	return PackedStringArray([who])
