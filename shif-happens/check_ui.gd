class_name CheckUI
extends Node2D
## The "Check week" button and the results popup.
## Open check_ui.tscn to restyle or move them. You can also drag check_ui.tscn into main.tscn
## (name it "CheckUI") to preview it in the viewport; if it isn't there, main.gd adds it at runtime.

signal check_requested
signal validated   # the player accepted the week (only possible with no broken rule)

@onready var button: Button = $CheckButton
@onready var panel: Control = $ResultPanel
@onready var title: Label = $ResultPanel/Box/Title
@onready var list: RichTextLabel = $ResultPanel/Box/List
@onready var report_box: VBoxContainer = $ResultPanel/Box/ReportBox
@onready var validate_button: Button = $ResultPanel/Box/ValidateButton
@onready var validate_bg: NinePatchRect = $ResultPanel/Box/ValidateBg
@onready var close_button: Button = $ResultPanel/Box/CloseButton


func _ready() -> void:
	panel.visible = false
	button.pressed.connect(func() -> void: check_requested.emit())
	validate_button.pressed.connect(func() -> void:
		panel.visible = false
		validated.emit())
	close_button.pressed.connect(func() -> void: panel.visible = false)


func is_open() -> bool:
	return panel.visible


## problems = hard rules broken (block Validate), soft = soft rules not met, report = Economy.report(), money = total before this week.
func show_result(problems: Array[String], warnings: Array[String] = [], soft: Array[String] = [], report: Dictionary = {}, money := 0) -> void:
	var n := problems.size()
	var lines := PackedStringArray()
	if n == 0:
		title.text = "Week ready!" if soft.is_empty() else "Week ready (missed bonuses)"
	else:
		title.text = "%d rule%s broken" % [n, "" if n == 1 else "s"]
		for p in problems:
			lines.append("- " + p)
	if not soft.is_empty():
		lines.append("")
		lines.append("Missed bonuses (not blocking):")
		for sline in soft:
			lines.append("~ " + sline)
	if not warnings.is_empty():
		lines.append("")
		lines.append("Setup warnings (a rule file needs fixing):")
		for w in warnings:
			lines.append("! " + w)
	_show_report(report, money)
	validate_button.disabled = n > 0
	validate_bg.modulate.a = 0.4 if n > 0 else 1.0
	list.text = "\n".join(lines)
	list.scroll_to_line(0)
	panel.visible = true


func _report_line(text: String, tip: String, bold := false) -> void:
	var l := Label.new()
	l.text = text
	l.tooltip_text = tip
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	l.add_theme_color_override("font_color", Color("3aa86b") if bold else Color("5b4a6b"))
	report_box.add_child(l)


## The week's money, one line each; hover a line to see what it means.
func _show_report(report: Dictionary, money: int) -> void:
	for ch in report_box.get_children():
		report_box.remove_child(ch)
		ch.queue_free()
	if report.is_empty():
		return
	_report_line("Week report (hover for details)", "Money earned and spent this week if you validate it.")
	_report_line("Open slots: %d = +%d$" % [report["open_slots"], report["slot_income"]],
		"A slot is a 4-hour block of a day. An open slot earns %d$ with one person, and %d$ more for each additional person (up to 3 people): more staff serve more customers." % [Economy.INCOME_PER_SLOT, Economy.EXTRA_PERSON_INCOME])
	_report_line("Open days: %d x %d$ = +%d$" % [report["open_days"], Economy.DAY_BONUS, report["day_income"]],
		"Each day the shop opens at least once earns an extra %d$. Opening on more days pays more than long days." % Economy.DAY_BONUS)
	if report["bonus_total"] > 0:
		_report_line("Staffing bonus: %d/%d slots = +%d$" % [report["bonus_done"], report["bonus_total"], report["bonus"]],
			"Soft rules (like \"3 people on Friday afternoon\") are optional. Every slot where one is met earns %d$." % Economy.BONUS_PER_SLOT)
	if report.get("perks", 0) > 0:
		_report_line("Perks: +%d$" % report["perks"], "Employees with a perk (night owl, early bird...) earn extra when they work the kind of shift they are good at.")
	_report_line("Wages: %d shifts = -%d$" % [report["shifts"], report["wages"]],
		"Every shift you schedule costs the employee's wage (Wage Per Shift in their file).")
	var p: int = report["profit"]
	_report_line("Rent: -%d$" % report["rent"], "The shop's fixed cost, paid every week whatever happens.")
	_report_line("Profit: %s%d$  (money %d$ -> %d$)" % ["+" if p >= 0 else "", p, money, money + p],
		"Income + bonuses - wages - rent. It is added to your money when you validate the week.", true)
