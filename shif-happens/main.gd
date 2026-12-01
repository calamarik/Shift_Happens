extends Node2D
## Shift Happens - prototype step 5: everything is a real node in main.tscn.
##
## The layout is READ FROM THE SCENE: move or resize the nodes in the editor and the logic follows.
##   - Board                  = origin of the grid
##   - Board/Cells/Cell_0_0   = top-left cell; its size is the column width, Cell_1_0 gives the
##                              distance to the next column (so a gap between days is just empty space),
##                              Cell_0_1 gives the row height
##   - Tray/Tray_<name>       = one ShiftCard stack per employee
## Each day = 4 periods of 4h. A shift = 2 consecutive periods, so 3 shifts per day:
##   Morning (periods 0-1) 06-14h, Afternoon (1-2) 10-18h, Evening (2-3) 14-22h.
## Each day column has `max_lanes` lanes; shifts that overlap in time can't share a lane.
##
## Game resolution is 960x540 (shown at 2x). Pixels are chunky on purpose.

const SHIFT_CARD := preload("res://shift_card.tscn")
const CHECK_UI := preload("res://check_ui.tscn")
const WEEK_HUD := preload("res://week_hud.tscn")
const EVENT_UI := preload("res://event_ui.tscn")
const DEFAULT_PLAN := "res://plan/campaign_plan.tres"
const EMPLOYEES_DIR := "res://employees"
const TRAY_STEP := 30.0   # distance between two tray cards
const COLS := 7
const ROWS := 4
const SHIFT_NAMES := ["Morning", "Afternoon", "Evening"]
const TEXT_COLOR := Color("5b4a6b")

@export var shifts_per_week := 5      # fallback contract (each Employee file has its own Shifts Per Week)
@export var max_lanes := 4            # max cards side by side in one day
@export var pad := Vector2(2, 2)      # space between a card and its shift's border
@export var lane_line_color := Color("a894d6")   # dotted separators between lanes in each day
@export var plan: CampaignPlan = null   # which rules apply on which week; empty = res://plan/campaign_plan.tres (edit it with planner.tscn)

@onready var board: Node2D = $Board
@onready var overlay: Node2D = $Overlay
@onready var tray_root: Node2D = $Tray
@onready var cards_root: Node2D = $Cards

var origin := Vector2.ZERO
var col_w := 84.0       # width of one day column
var col_pitch := 90.0   # distance from one day column to the next (width + gap)
var row_h := 40.0
var lane_w := 21.0
var card_size := Vector2(24, 100)

var state: CampaignState = null     # current week, team and active rules
var employees: Array[Employee] = []
var week_hud: WeekHUD = null        # week number, rules list, "Next week" button
var _finished := false              # the planned campaign is over (endless mode not started)
var director: CampaignGenerator = null   # makes the rules in endless mode
@export var use_triggers := true         # rules and perks that come from the player's habits (see triggers/)
var triggers: TriggerEngine = null
var _intro := false                 # the basics window is showing; the week's story comes after
var money := 0                      # total money, updated when a week is validated
var pending_profit := 0             # profit of the week being checked
var event_ui: EventUI = null        # "what happened" window at the start of a week
var check_ui: CheckUI = null        # "Check week" button + results popup
var tray: Array[ShiftCard] = []     # one stack per employee
var cards: Array[ShiftCard] = []    # all spawned shift cards (placed or being dragged)
var closed_days := 0                                   # days the shop is closed this week (bit mask)
var closed_hours: Array = [0, 0, 0, 0, 0, 0, 0]       # per day: hour blocks closed (bit mask)
var dragged: ShiftCard = null
var drag_offset := Vector2.ZERO
var hover := Vector3i(-1, -1, -1)   # (day, first period, lane); x == -1 -> not over the grid; z == -1 -> column full


func _ready() -> void:
	_read_layout()
	overlay.draw.connect(_draw_overlay)
	overlay.queue_redraw()
	for child in tray_root.get_children():
		var t := child as ShiftCard
		if t == null:
			continue
		t.is_tray = true
		t.card_size = card_size
		t.remaining = shifts_per_week
		tray.append(t)

	# The week HUD replaces the old help text in the tray area.
	var help := get_node_or_null("Tray/Help")
	if help != null:
		help.visible = false
	if plan == null:
		plan = load(DEFAULT_PLAN)
	employees = Employee.load_all(EMPLOYEES_DIR)
	if plan != null and plan.team_from_plan:   # a generated / loaded campaign brings its own team (the files stay untouched)
		for e in employees:
			if plan.hires.has(e.employee_name):
				e.hire_week = plan.hires[e.employee_name].x
				e.leave_week = plan.hires[e.employee_name].y
	state = CampaignState.new(plan, employees)
	triggers = TriggerEngine.new(Trigger.load_all("res://triggers"))
	_setup_tray_from_employees()
	week_hud = get_node_or_null("WeekHUD") as WeekHUD
	if week_hud == null:
		week_hud = WEEK_HUD.instantiate()
		add_child(week_hud)
	week_hud.next_week_requested.connect(_on_check_requested)   # Next week = check first, then Validate
	week_hud.clear_requested.connect(_on_clear_requested)
	week_hud.rule_clicked.connect(_on_rule_clicked)
	_refresh_hud()

	# Use a CheckUI you placed in main.tscn, otherwise add one (it must be drawn on top of everything).
	check_ui = get_node_or_null("CheckUI") as CheckUI
	if check_ui == null:
		check_ui = CHECK_UI.instantiate()
		add_child(check_ui)
	check_ui.check_requested.connect(_on_check_requested)
	check_ui.validated.connect(_on_validated)

	event_ui = EVENT_UI.instantiate()   # last child = drawn on top
	add_child(event_ui)
	event_ui.closed.connect(_on_event_closed)
	event_ui.continued.connect(_start_endless)
	_intro = true
	event_ui.show_basics()   # the game basics first, then the story of week 1


## One tray stack per employee file. Cards already in main.tscn are reused (matched by name);
## an employee without a card gets a new one at the end of the tray.
func _setup_tray_from_employees() -> void:
	var by_name := {}
	for t in tray:
		by_name[t.employee_name] = t
	for e in employees:
		var t: ShiftCard = by_name.get(e.employee_name)
		if t != null:
			t.species = e.species
			t.color = e.color
			continue
		t = SHIFT_CARD.instantiate()
		t.is_tray = true
		t.card_size = card_size
		t.employee_name = e.employee_name
		t.species = e.species
		t.color = e.color
		t.position = Vector2(tray.size() * TRAY_STEP, 0)
		tray_root.add_child(t)
		tray.append(t)
	for tc in tray:
		tc.remaining = _contract(tc.employee_name)
	_apply_roster()


## Only the employees on this week's team are shown; the placed cards of anyone who left are removed.
func _apply_roster() -> void:
	for t in tray:
		t.visible = state.roster.has(t.employee_name)
		if not t.visible:
			push_warning("No team member named %s (tray card hidden)" % t.employee_name)
	for c in cards.duplicate():
		if not state.roster.has(c.employee_name):
			cards.erase(c)
			c.queue_free()


func _refresh_hud() -> void:
	closed_days = ScheduleContext.closed_mask(state.active_rules)
	closed_hours = ScheduleContext.closed_hours_of(state.active_rules)
	overlay.queue_redraw()
	week_hud.show_week(state.week, "Money %d$" % money, state.active_rules, state.new_rules, state.has_next())
	_refresh_status()


## Start the next week: its rules are added and the schedule is KEPT as it is.
func _on_next_week() -> void:
	if dragged != null or not state.advance():
		return
	_apply_roster()
	_refresh_hud()
	event_ui.show_week(state.week, state.new_rules, state.removed_rules)


## "Clear schedule" (after the player confirmed): every placed card goes back to the team.
## Shifts per week of an employee (from their file).
func _contract(who: String) -> int:
	for e in employees:
		if e.employee_name == who:
			return e.shifts_per_week
	return shifts_per_week


func _wages() -> Dictionary:
	var d := {}
	for e in employees:
		d[e.employee_name] = e.wage_per_shift
	return d


## The player validated the week: the profit is banked, then the next week starts.
func _on_validated() -> void:
	money += pending_profit
	if use_triggers:   # remember how the week was planned; habits can create rules and perks
		triggers.record_week(_collect_shifts(), state.roster)
		state.trigger_rules = triggers.rules_for(state.week + 1, state.roster)
	if state.has_next():
		if state.endless:
			_make_endless_rules()
		_on_next_week()
	else:
		_finished = true
		_show_end()


func _show_end() -> void:
	event_ui.show_text("Campaign complete!", "You finished week %d.\n\nMoney: %d$\n\nKeep going? In endless mode the game keeps inventing new rules from how you planned the previous weeks." % [state.week, money], true)


## Endless mode: the rules of the next week, made from the rules now and the schedule just validated.
func _make_endless_rules() -> void:
	var res := director.endless_week(state.week + 1, state.endless_rules, _collect_shifts())
	state.endless_rules = res["rules"]


func _start_endless() -> void:
	_finished = false
	state.start_endless()
	director = CampaignGenerator.new()
	director.setup_endless(employees, state.week)
	_make_endless_rules()
	_on_next_week()


func _contracts() -> Dictionary:
	var d := {}
	for e in employees:
		d[e.employee_name] = e.shifts_per_week
	return d


## Click on a rule of the list: the story behind it.
func _on_rule_clicked(rule: Rule) -> void:
	if event_ui.is_open():
		return
	var story := rule.story.strip_edges()
	if story == "":
		story = "No story for this one: it's simply how the shop works."
	var kind := "Soft rule: optional, it earns a bonus when met." if rule.is_soft() else "Hard rule: it must be respected to validate the week."
	if rule.is_event:
		kind += " It is an event: it only lasts this week."
	event_ui.show_text("Why this rule?", "%s\n\n[color=#9d7bf2]%s[/color]\n%s" % [story, rule.label(), kind], false, true)


func _on_event_closed() -> void:
	if _intro:
		_intro = false
		event_ui.show_week(state.week, state.new_rules, state.removed_rules)


func _collect_shifts() -> Array:
	var shifts: Array = []
	for c in cards:
		if c.slot.x >= 0:
			shifts.append({"name": c.employee_name, "day": c.slot.x, "row": c.slot.y})
	return shifts


## Live ticks in the rules list.
func _refresh_status() -> void:
	if week_hud == null or state == null:
		return
	week_hud.set_status(RuleChecker.statuses(_collect_shifts(), state.roster, shifts_per_week, state.active_rules, _contracts()))


func _on_clear_requested() -> void:
	if dragged != null:
		return
	for c in cards:
		c.queue_free()
	cards.clear()
	for t in tray:
		t.remaining = _contract(t.employee_name)
	hover = Vector3i(-1, -1, -1)
	overlay.queue_redraw()
	_refresh_status()


## Collect the placed cards and check them against this week's active rules (see rule_checker.gd).
func _on_check_requested() -> void:
	if _finished:
		_show_end()
		return
	var shifts := _collect_shifts()
	var roster: Array = state.roster
	var result := RuleChecker.check(shifts, roster, shifts_per_week, state.active_rules, _contracts())
	var report := Economy.report(result["ctx"], state.active_rules, _wages())
	pending_profit = report["profit"]
	check_ui.show_result(result["problems"], result["warnings"], result["soft"], report, money)


## Grid geometry comes from the cell nodes, so the scene is the single source of truth.
func _read_layout() -> void:
	var c00: Control = board.get_node("Cells/Cell_0_0")
	var c10: Control = board.get_node("Cells/Cell_1_0")
	var c01: Control = board.get_node("Cells/Cell_0_1")
	origin = c00.global_position
	col_pitch = c10.global_position.x - origin.x
	col_w = c00.size.x if c00.size.x > 0.0 else col_pitch
	row_h = c01.global_position.y - origin.y
	lane_w = col_w / max_lanes
	card_size = Vector2(lane_w - pad.x * 2.0, row_h * 2.0 - pad.y * 2.0)


# ---------------------------------------------------------------- closed hours
func _period_closed(day: int, period: int) -> bool:
	return (closed_days >> day) & 1 == 1 or (int(closed_hours[day]) >> period) & 1 == 1


## A shift starting at `row` covers hour blocks row and row + 1: both must be open.
func _shift_closed(day: int, row: int) -> bool:
	return _period_closed(day, row) or _period_closed(day, row + 1)


## Grey block with diagonal stripes.
func _draw_closed(o: Node2D, r: Rect2) -> void:
	o.draw_rect(r, Color(0.35, 0.3, 0.42, 0.55))
	var step := 6.0
	var h := r.size.y
	var k := 0.0
	while k < r.size.x + h:
		var ax := r.position.x + k          # line from (ax, top) down-left to (ax - h, bottom)
		var t0 := clampf((ax - r.end.x) / h, 0.0, 1.0)
		var t1 := clampf((ax - r.position.x) / h, 0.0, 1.0)
		if t1 > t0:
			o.draw_line(Vector2(ax - t0 * h, r.position.y + t0 * h), Vector2(ax - t1 * h, r.position.y + t1 * h), Color(0.15, 0.1, 0.22, 0.55), 1.0)
		k += step
	o.draw_rect(r, Color(0.15, 0.1, 0.22, 0.6), false, 1.0)


# ---------------------------------------------------------------- drawing
func _draw_overlay() -> void:
	var o := overlay
	var th := ThemeDB.get_project_theme()
	var font: Font = th.default_font if th != null and th.default_font != null else ThemeDB.fallback_font
	var font_size: int = th.default_font_size if th != null and th.default_font_size > 0 else 16

	# hours when the shop is closed (closed day / outside opening hours)
	for d in COLS:
		for p in ROWS:
			if _period_closed(d, p):
				_draw_closed(o, Rect2(origin.x + d * col_pitch, origin.y + p * row_h, col_w, row_h))

	# dotted lane separators inside every day (1px, pixel-aligned)
	var bottom := origin.y + ROWS * row_h - 3.0
	for d in COLS:
		for l in range(1, max_lanes):
			var x := floorf(origin.x + d * col_pitch + l * lane_w)
			var y := origin.y + 3.0
			while y < bottom:
				o.draw_rect(Rect2(x, y, 1, 2), lane_line_color)
				y += 4.0

	# snap preview while dragging
	if hover.x >= 0:
		var col_x := origin.x + hover.x * col_pitch
		var top_y := origin.y + hover.y * row_h
		var shift_rect := Rect2(col_x, top_y, col_w, row_h * 2.0)
		o.draw_rect(shift_rect, Color(1, 0.85, 0.3, 0.2))
		o.draw_string(font, Vector2(col_x, top_y + 13), SHIFT_NAMES[hover.y],
			HORIZONTAL_ALIGNMENT_CENTER, col_w, font_size, TEXT_COLOR)
		if hover.z >= 0:
			var lane_rect := Rect2(col_x + hover.z * lane_w, top_y, lane_w, row_h * 2.0)
			o.draw_rect(lane_rect, Color(0.45, 0.9, 0.65, 0.4))
			o.draw_rect(lane_rect, Color(0.25, 0.7, 0.5, 1.0), false, 1.0)
		else:
			o.draw_rect(shift_rect, Color(1, 0.4, 0.4, 0.3))
			o.draw_rect(shift_rect, Color(0.9, 0.25, 0.3, 1.0), false, 1.0)


# ---------------------------------------------------------------- helpers
func _card_origin(day: int, row: int, lane: int) -> Vector2:
	return origin + Vector2(day * col_pitch + lane * lane_w + pad.x, row * row_h + pad.y)


## True if another card already uses this lane on this day during any of the same periods.
func _lane_taken(day: int, row: int, lane: int, ignore: ShiftCard) -> bool:
	for c in cards:
		if c == ignore or c.slot.x != day or c.lane != lane:
			continue
		if c.slot.y < row + 2 and row < c.slot.y + 2:   # the two 2-period ranges overlap
			return true
	return false


## True if the same employee already has a card on this day overlapping these periods.
func _self_overlap(card: ShiftCard, day: int, row: int) -> bool:
	for c in cards:
		if c != card and c.employee_name == card.employee_name and c.slot.x == day \
				and c.slot.y < row + 2 and row < c.slot.y + 2:
			return true
	return false


## Dropped on a full shift: the two cards switch places (if both can sit in the other's spot).
func _try_swap(card: ShiftCard) -> bool:
	var center := card.position + card.card_size * 0.5
	var local := center - origin
	var day := clampi(roundi((local.x - col_w * 0.5) / col_pitch), 0, COLS - 1)
	var row := clampi(roundi((card.position.y - origin.y - pad.y) / row_h), 0, ROWS - 2)
	var x_in_col := clampf(local.x - day * col_pitch, 0.0, col_w - 0.01)
	var lane := clampi(int(x_in_col / lane_w), 0, max_lanes - 1)
	if _shift_closed(day, row):
		return false
	var victim: ShiftCard = null
	for c in cards:
		if c != card and c.slot.x == day and c.lane == lane and c.slot.y < row + 2 and row < c.slot.y + 2:
			victim = c
			break
	if victim == null or victim.employee_name == card.employee_name:
		return false
	var a_slot := card.slot
	var a_lane := card.lane
	var b_slot := victim.slot
	var b_lane := victim.lane
	card.lane = -1       # both leave their lane while we test the new places
	victim.lane = -1
	var ok := not _self_overlap(card, b_slot.x, b_slot.y) and not _self_overlap(victim, a_slot.x, a_slot.y) \
		and not _lane_taken(b_slot.x, b_slot.y, b_lane, card) and not _lane_taken(a_slot.x, a_slot.y, a_lane, victim)
	if not ok:
		card.lane = a_lane
		victim.lane = b_lane
		return false
	card.slot = b_slot
	card.lane = b_lane
	victim.slot = a_slot
	victim.lane = a_lane
	_snap_to(card, _card_origin(b_slot.x, b_slot.y, b_lane))
	_snap_to(victim, _card_origin(a_slot.x, a_slot.y, a_lane))
	return true


## Where would this card land? Returns (day, first period, lane).
## x == -1: outside the grid. z == -1: no free lane in that shift (column full).
func _resolve(card: ShiftCard) -> Vector3i:
	var center := card.position + card.card_size * 0.5
	var local := center - origin
	var grid_w := (COLS - 1) * col_pitch + col_w
	if local.x < 0 or local.y < 0 or local.x >= grid_w or local.y >= ROWS * row_h:
		return Vector3i(-1, -1, -1)
	# Nearest day column (a card dropped in the gap between two days goes to the closer one).
	var day := clampi(roundi((local.x - col_w * 0.5) / col_pitch), 0, COLS - 1)
	var row := clampi(roundi((card.position.y - origin.y - pad.y) / row_h), 0, ROWS - 2)
	if _shift_closed(day, row) or _self_overlap(card, day, row):
		return Vector3i(day, row, -1)   # shop closed then / one person can't be in two places at once
	# Preferred lane = the one under the card; if taken, nearest free lane.
	var x_in_col := clampf(local.x - day * col_pitch, 0.0, col_w - 0.01)
	var wanted := clampi(int(x_in_col / lane_w), 0, max_lanes - 1)
	for offset in max_lanes:
		for dir in [1, -1]:
			var l: int = wanted + offset * dir
			if l < 0 or l >= max_lanes:
				continue
			if not _lane_taken(day, row, l, card):
				return Vector3i(day, row, l)
	return Vector3i(day, row, -1)


func _snap_to(card: ShiftCard, target: Vector2) -> void:
	var tw := create_tween()
	tw.tween_property(card, "position", target.round(), 0.12).set_trans(Tween.TRANS_QUAD)


## Remove a spawned card: it flies back to its tray stack and the counter goes up.
func _send_back(card: ShiftCard) -> void:
	cards.erase(card)
	card.slot = Vector2i(-1, -1)
	card.lane = -1
	card.source.remaining += 1
	var tw := create_tween()
	tw.tween_property(card, "position", card.source.global_position, 0.12).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(card.queue_free)


# ---------------------------------------------------------------- input
func _input(event: InputEvent) -> void:
	if (check_ui != null and check_ui.is_open()) or (event_ui != null and event_ui.is_open()) or (week_hud != null and week_hud.is_confirm_open()):
		return   # a popup is open: ignore the schedule behind it
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_try_pick(event.position)
		elif dragged:
			_drop()
	elif event is InputEventMouseMotion and dragged:
		dragged.position = (event.position - drag_offset).round()
		hover = _resolve(dragged)
		overlay.queue_redraw()


func _try_pick(mouse: Vector2) -> void:
	# 1) a card already on the schedule (topmost first)
	for i in range(cards.size() - 1, -1, -1):
		var c := cards[i]
		if c.get_rect_global().has_point(mouse):
			dragged = c
			drag_offset = mouse - c.position
			cards_root.move_child(c, cards_root.get_child_count() - 1)  # draw on top
			return
	# 2) a tray stack that still has shifts left -> spawn a copy
	for t in tray:
		if t.visible and t.remaining > 0 and t.get_rect_global().has_point(mouse):
			var c: ShiftCard = SHIFT_CARD.instantiate()
			c.employee_name = t.employee_name
			c.species = t.species
			c.color = t.color
			c.card_size = t.card_size
			c.source = t
			c.position = t.global_position
			cards_root.add_child(c)
			cards.append(c)
			t.remaining -= 1
			dragged = c
			drag_offset = mouse - c.position
			return


func _drop() -> void:
	var target := _resolve(dragged)
	if target.x >= 0 and target.z >= 0:
		dragged.slot = Vector2i(target.x, target.y)
		dragged.lane = target.z
		_snap_to(dragged, _card_origin(target.x, target.y, target.z))
	elif target.x >= 0 and dragged.slot.x >= 0:
		# Shift is full (or the same person is already there): swap with the card underneath, if that works,
		# otherwise go back to where the card was before.
		if not _try_swap(dragged):
			_snap_to(dragged, _card_origin(dragged.slot.x, dragged.slot.y, dragged.lane))
	else:
		# Outside the grid (or full and never placed): back to the tray, counter +1.
		_send_back(dragged)
	dragged = null
	hover = Vector3i(-1, -1, -1)
	overlay.queue_redraw()
	_refresh_status()
