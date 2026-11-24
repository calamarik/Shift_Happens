extends Control
## Campaign planner: one row per rule, one column per week. Open planner.tscn and press F6.
## Left-drag = paint weeks, Shift+click = fill a range, Right-click = this week to the end,
## wheel = scroll (Shift+wheel = sideways). Greyed cells: someone in the rule isn't on the team that week.
## Every change is saved at once to res://plan/campaign_plan.tres.

const PLAN_PATH := "res://plan/campaign_plan.tres"
const RULES_DIR := "res://rules"
const EMPLOYEES_DIR := "res://employees"
const INK := Color("5b4a6b")

var plan: CampaignPlan
var employees := {}                 # employee name -> Employee
var _grid: PlannerGrid
var _hbar: HScrollBar
var _vbar: VScrollBar
var _status: Label
var _dialog: FileDialog
var _builder: RuleBuilder
var _variant_target: PlanEntry = null   # set while the builder creates a new version of a row
var _syncing := false
var _seed: SpinBox
var _confirm: ConfirmationDialog
var _generating := false
var _weeks: SpinBox
var _camp_dialog: FileDialog
var _saving_campaign := false


func _ready() -> void:
	# The game runs at 720x405; the planner wants a normal, bigger window.
	var win := get_window()
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	win.size = Vector2i(1280, 720)
	win.move_to_center()

	plan = load(PLAN_PATH) as CampaignPlan
	if plan == null:
		push_error("Can't load %s" % PLAN_PATH)
		return
	for e in Employee.load_all(EMPLOYEES_DIR):
		employees[e.employee_name] = e
	if plan.team_from_plan:
		_apply_plan_team()
	_build()
	_grid.setup(plan, employees)
	_sync_bars()


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", INK)
	return l


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("fff4e0")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	add_child(root)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	root.add_child(bar)
	bar.add_child(_label("Campaign planner"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	_status = _label("")
	bar.add_child(_status)
	bar.add_child(_label("Weeks:"))
	_weeks = SpinBox.new()
	_weeks.min_value = 1
	_weeks.max_value = 500
	_weeks.value = plan.week_count
	_weeks.value_changed.connect(_on_weeks_changed)
	bar.add_child(_weeks)
	var create := Button.new()
	create.text = "+ New rule"
	create.focus_mode = Control.FOCUS_NONE
	create.pressed.connect(func() -> void:
		_variant_target = null
		_builder.open(employees))
	bar.add_child(create)
	var add := Button.new()
	add.text = "+ Add existing rule"
	add.focus_mode = Control.FOCUS_NONE
	add.pressed.connect(func() -> void: _dialog.popup_centered(Vector2i(800, 500)))
	bar.add_child(add)
	bar.add_child(_label("Seed:"))
	_seed = SpinBox.new()
	_seed.min_value = 0
	_seed.max_value = 999999
	_seed.tooltip_text = "0 = a different campaign each time. Type a number to replay the same one."
	bar.add_child(_seed)
	var gen := Button.new()
	gen.text = "Generate campaign"
	gen.focus_mode = Control.FOCUS_NONE
	gen.pressed.connect(func() -> void: _confirm.popup_centered())
	bar.add_child(gen)
	var save_b := Button.new()
	save_b.text = "Save campaign..."
	save_b.focus_mode = Control.FOCUS_NONE
	save_b.pressed.connect(func() -> void: _open_campaign_dialog(true))
	bar.add_child(save_b)
	var load_b := Button.new()
	load_b.text = "Load campaign..."
	load_b.focus_mode = Control.FOCUS_NONE
	load_b.pressed.connect(func() -> void: _open_campaign_dialog(false))
	bar.add_child(load_b)

	var area := GridContainer.new()
	area.columns = 2
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.add_theme_constant_override("h_separation", 0)
	area.add_theme_constant_override("v_separation", 0)
	root.add_child(area)
	_grid = PlannerGrid.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.custom_minimum_size = Vector2(600, 300)
	area.add_child(_grid)
	_vbar = VScrollBar.new()
	_vbar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.add_child(_vbar)
	_hbar = HScrollBar.new()
	_hbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.add_child(_hbar)
	area.add_child(Control.new())

	root.add_child(_label("Left-drag: paint weeks | Shift+click: fill a range | Right-click: this week to the end | Wheel: scroll (Shift: sideways)"))

	_hbar.value_changed.connect(func(v: float) -> void:
		if not _syncing:
			_grid.set_scroll(v, _grid.scroll_y))
	_vbar.value_changed.connect(func(v: float) -> void:
		if not _syncing:
			_grid.set_scroll(_grid.scroll_x, v))
	_grid.scrolled.connect(_sync_bars)
	_grid.layout_changed.connect(_sync_bars)
	_grid.changed.connect(_save)
	_grid.variant_requested.connect(_on_variant_requested)

	_confirm = ConfirmationDialog.new()
	_confirm.dialog_text = "Replace ALL rows of the plan and the hire weeks of the employees with a new random campaign?"
	_confirm.confirmed.connect(_generate)
	add_child(_confirm)

	_camp_dialog = FileDialog.new()
	_camp_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_camp_dialog.filters = PackedStringArray(["*.tres ; Campaign files"])
	_camp_dialog.file_selected.connect(_on_campaign_file)
	add_child(_camp_dialog)

	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_RESOURCES
	_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_dialog.filters = PackedStringArray(["*.tres ; Rule files"])
	_dialog.title = "Pick one or more rule files"
	_dialog.current_dir = RULES_DIR
	_dialog.files_selected.connect(_on_files_selected)
	add_child(_dialog)
	_builder = RuleBuilder.new()
	_builder.rule_created.connect(_on_rule_created)
	add_child(_builder)


func _sync_bars() -> void:
	if _grid == null or _hbar == null:
		return
	_syncing = true
	_hbar.max_value = _grid.content_w()
	_hbar.page = _grid.view_w()
	_hbar.set_value_no_signal(_grid.scroll_x)
	_vbar.max_value = _grid.content_h()
	_vbar.page = _grid.view_h()
	_vbar.set_value_no_signal(_grid.scroll_y)
	_syncing = false


func _on_weeks_changed(v: float) -> void:
	plan.week_count = int(v)
	_save()
	_grid.refresh()


func _on_files_selected(paths: PackedStringArray) -> void:
	for p in paths:
		var rule := load(p) as Rule
		if rule == null or _in_plan(rule):
			continue
		var entry := PlanEntry.new()
		entry.rule = rule
		plan.entries.append(entry)
	_save()
	_grid.refresh()


func _in_plan(rule: Rule) -> bool:
	for e in plan.entries:
		if e != null and e.rules().has(rule):
			return true
	return false


func _save() -> void:
	_store_hires()
	var err := ResourceSaver.save(plan, PLAN_PATH)
	_status.text = "Saved" if err == OK else "SAVE FAILED (error %d)" % err


## A rule made with "+ New rule": saved as a file in the library (named after its sentence),
## then added to the plan with no weeks ticked yet. The same sentence reuses the existing file.
func _on_rule_created(rule: Rule) -> void:
	var folder := RULES_DIR + ("/employees" if rule.names().size() > 0 else "/week")
	var path := "%s/%s%s.tres" % [folder, _slug(rule.label()), "_event" if rule.is_event else ""]
	var final := rule
	if FileAccess.file_exists(path):
		final = load(path) as Rule
		if rule.story != "" and final.story != rule.story:   # keep the newest story typed for this sentence
			final.story = rule.story
			ResourceSaver.save(final, path)
	else:
		DirAccess.make_dir_recursive_absolute(folder)
		var err := ResourceSaver.save(rule, path)
		if err != OK:
			_status.text = "Can't save the rule (error %d)" % err
			return
		rule.take_over_path(path)
	if _variant_target != null:
		var target := _variant_target
		_variant_target = null
		if target.rules().has(final):
			_status.text = "This rule is already a version of that row"
			return
		var k := target.add_variant(final)
		_save()
		_grid.set_brush(target, k)
		_grid.refresh()
		_status.text = "Version %d added: paint its weeks" % k
		return
	if _in_plan(final):
		_status.text = "This rule is already in the plan"
		return
	var entry := PlanEntry.new()
	entry.rule = final
	plan.entries.append(entry)
	_save()
	_grid.refresh()
	_grid.set_scroll(_grid.scroll_x, INF)   # show the new row at the bottom
	_status.text = "Rule added: tick its weeks"


func _slug(text: String) -> String:
	var re := RegEx.new()
	re.compile("[^a-z0-9]+")
	return re.sub(text.to_lower(), "_", true).trim_prefix("_").trim_suffix("_").left(70)


## "+" on a row: create a new version of that row's rule (it replaces the older version in the weeks you paint).
func _on_variant_requested(entry: PlanEntry) -> void:
	_variant_target = entry
	var last := entry.rule_at(entry.variant_count())
	_builder.open(employees, "New version of: " + last.label(), "", last)


## "Generate campaign": random team growth + rules + stories (see campaign_generator.gd).
func _generate() -> void:
	if _generating:
		return
	_generating = true
	var gen := CampaignGenerator.new()
	gen.progress.connect(func(w: int, total: int) -> void: _status.text = "Generating week %d / %d..." % [w, total])
	var result: Dictionary = await gen.generate(get_tree(), employees.values(), plan.week_count, int(_seed.value))
	plan.entries.clear()
	for e in result["entries"]:
		plan.entries.append(e)
	plan.team_from_plan = true   # the generated team lives in the plan, the employee files stay untouched
	_save()
	_grid.refresh()
	_status.text = "Campaign generated (seed %d)" % gen.used_seed
	_generating = false


## Remember each employee's hire / leave week inside the plan (so a saved campaign carries its team).
## Puts the plan's team (hire / leave weeks) on the employees, in memory.
func _apply_plan_team() -> void:
	for n in plan.hires:
		if employees.has(n):
			var emp: Employee = employees[n]
			emp.hire_week = plan.hires[n].x
			emp.leave_week = plan.hires[n].y


func _store_hires() -> void:
	plan.hires = {}
	for n in employees:
		var e: Employee = employees[n]
		plan.hires[n] = Vector2i(e.hire_week, e.leave_week)


func _open_campaign_dialog(saving: bool) -> void:
	_saving_campaign = saving
	_camp_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
	_camp_dialog.title = "Save the campaign as..." if saving else "Load a campaign file"
	DirAccess.make_dir_recursive_absolute("res://campaigns")
	_camp_dialog.current_dir = ProjectSettings.globalize_path("res://campaigns")
	if saving:
		_camp_dialog.current_file = "my_campaign.tres"
	_camp_dialog.popup_centered(Vector2i(800, 500))


func _on_campaign_file(path: String) -> void:
	if _saving_campaign:
		_store_hires()
		if not path.ends_with(".tres"):
			path += ".tres"
		var err := ResourceSaver.save(plan, path)
		_status.text = "Campaign saved" if err == OK else "SAVE FAILED (error %d)" % err
		return
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as CampaignPlan
	if loaded == null:
		_status.text = "This file is not a campaign"
		return
	plan.week_count = loaded.week_count
	plan.entries.clear()
	for e in loaded.entries:
		plan.entries.append(e)
	for n in loaded.hires:
		if employees.has(n):
			var emp: Employee = employees[n]
			emp.hire_week = loaded.hires[n].x
			emp.leave_week = loaded.hires[n].y
	plan.team_from_plan = true
	_weeks.set_value_no_signal(plan.week_count)
	_save()
	_grid.refresh()
	_status.text = "Campaign loaded"
