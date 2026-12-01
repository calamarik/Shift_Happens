HOW TO ADD A RULE (no code needed)

1. In Godot's FileSystem dock, right-click the folder "rules/employees" (or "rules/week").
2. Choose  Create New > Resource...
3. Search for the rule type (see below), pick it, press Create, and name the file.
4. Click the new file: the Inspector shows its settings. Fill them in. Save (Ctrl+S).
A rule file does nothing by itself: it only applies once the PLAN ticks it for a week (see PLANNER below).
The rules folders are just your library of rules.

Quickest way: right-click an existing rule > Duplicate, then change its settings.
To remove a rule: delete its file.

RULE TYPES
  RuleUnavailable    "Who" can't work on the ticked days / periods.
                     Tick ONLY what is forbidden.
  RuleNeverTogether  "Who" and "With Who" can't be in the shop at the same time.
  RuleNotAlone       "Who" can't be the only one in the shop.
  RuleNotAloneWith   "Who" can't be alone with anyone listed in "Others".
  RuleMinStaff       At least "Min People" in the shop during the ticked days / periods.
  RuleMinWorkersPerDay  At least "Min Workers" DIFFERENT employees have a shift on each ticked day.
  RuleShiftsPerWeek  Everyone works the shifts of THEIR CONTRACT (Employee file > Shifts Per Week;
                     part-timers work fewer). Count above 0 = everybody works exactly that many.
  RuleOneShiftPerDay Nobody works two shifts in one day.
  RuleOpenHours      The shop must be open (someone present) on the ticked days / periods.
  RuleClosedDay      The shop is closed on the ticked days: nobody works, other rules skip those days.
  RuleShopHours      The shop is only open the ticked hour blocks on the ticked days. The planner greys those closed hours out
                     (striped) and refuses cards there; opening-hours / min-staff rules skip them.
  Automatic closing: as soon as one RuleOpenHours ("must be open") rule is active, every hour none of them asks for
                     (other days included) is closed too: striped, no cards. With no such rule, everything is open.
  RuleMinWhenOpen    At least N people in the shop WHENEVER it is open (nobody alone, no forced opening).
  (Don't create a plain "Rule", it does nothing.)

SETTINGS
  Text    Your own sentence for the report. Leave empty for an automatic one.
  Who     A dropdown of the employees. "With Who" (RuleNeverTogether) works the same way.
  Others  (RuleNotAloneWith) a list of employee names.
          The dropdowns read the employee files, so there is no list to keep in sync.
  In lists (a week's New Rules) every rule shows its sentence, e.g. "Sarah can't work Wed",
  so you can see who it applies to without opening it.
  Days    Tick the days the rule applies to.
  Periods Tick the 4h blocks the rule applies to:
          06-10h, 10-14h, 14-18h, 18-22h.
          A shift covers 2 blocks: Morning = 06-14h, Afternoon = 10-18h, Evening = 14-22h.

NEW KIND OF RULE
  The scripts are in rules/types. Copy one of them, rename it, and change check().

PLANNER (which rules apply on which week)
  Open planner.tscn and press F6. One row per rule, one column per week. Everything is saved at
  once to res://plan/campaign_plan.tres. Works for hundreds of weeks (set "Weeks" at the top).
    Left-drag across cells   paint weeks on/off
    Shift + click            fill every week between the last clicked cell and this one
    Right-click              switch the rule on/off from this week to the LAST week
    Wheel / Shift + wheel    scroll up-down / sideways (names and week numbers stay pinned)
    Row buttons              move up, move down, remove from the plan (the rule file is kept)
  "+ Add rule" picks rule files from res://rules (several at once).
  The line under the week numbers is the number of active rules that week.

VERSIONS OF A RULE (one row, rule that changes over time)
  A row can hold several versions of a rule, e.g. "everyone works 10-18h" then, from week 4,
  "everyone works 10-22h". In the planner:
    "+" on a row     create a new version (opens the builder). It becomes the current brush.
    Click the name   switch the brush to the next version (each version has its own color).
    Paint / fill     paints the CURRENT version; painting a week replaces any other version there.
    "-" on a row     remove the current version (its weeks become off). The row keeps at least one.
  Only one version of a row is active in a given week.

EMPLOYEES AND HIRE WEEKS
  One file per person in res://employees/ (name, animal, card color, hire week, leave week).
  A rule only counts in weeks where everyone it mentions is on the team; in the planner those
  boxes are greyed out. Tray cards come from these files (a card already in main.tscn is reused).

NEW RULE BUILDER (planner: "+ New rule")
  Pick WHO (the shop or one employee), then WHAT, then the details (days, hours, number, people).
  The sentence under the form updates live. "Create rule" saves it as a file in rules/week or
  rules/employees (named after the sentence) and adds a row to the plan; then tick its weeks.
  The same sentence never creates a duplicate: the existing file is reused.
  New kinds of sentence: add a line to SHOP_ACTIONS / PERSON_ACTIONS / PARAMS in rule_builder.gd
  and a branch in _make().

STORY (the "what happened" window)
  Each rule has an optional "Story" (builder field, or the Inspector of the rule file). At the start
  of a week, a window shows the stories of the rules that just appeared. No story = no window.

CAMPAIGN GENERATOR (planner: "Generate campaign")
  Replaces the plan with a random campaign of the length set in "Weeks": 2 employees at the start,
  the others hired when a new shop rule is too much for the current team, new rules and stricter versions of old ones, each with a story.
  Every week is checked by simulation: it can be solved, and last week's schedule is not enough.
  "Seed" 0 = new campaign each time; type a number to replay one (the status shows the seed used).
  The employees' hire weeks are overwritten. Tweak the result in the planner as usual.
  Tuning: campaign_generator.gd (rule choices and timing, STORIES templates).

SAVING A CAMPAIGN (planner: "Save campaign..." / "Load campaign...")
  Saves the whole plan (rows, versions, stories, weeks) AND the employees' hire/leave weeks in ONE
  .tres file. Keep it in the "campaigns" folder or anywhere you like; Load puts it back as the
  current campaign (and rewrites the employee files' hire weeks). The planner also autosaves to
  plan/campaign_plan.tres, which is what the game plays.

MONEY AND SOFT RULES
  Each open 4h slot earns 300$ (+150$ per extra person, up to 3 people), and each day the shop opens at least once earns 1000$ more
  (opening on more days beats long days). Each shift costs the employee's Wage Per Shift (500$), and the shop pays a RENT of 3000$ every week.
  Staffing rules (RuleMinStaff: "3 people Friday afternoon") are SOFT: they never block "Validate", but
  every slot where they are met adds a 500$ bonus. Other rules are HARD (they block Validate).
  Any rule file has a "Severity" setting (Default / Hard / Soft) to override this.
  All the numbers are constants at the top of economy.gd.

EVENTS (one-off rules)
  Tick "Event" on a rule (builder checkbox or the Inspector's Is Event). It then applies only in the
  weeks you tick, each tick being a separate occurrence: in the planner an event row is painted one
  week per click (orange cells, no ranges), and the game shows an EVENT tag on the rule.
  The generator adds a few events (visits, a closed day, a rush) on its own.

ENDLESS MODE
  After the last planned week, the end window offers "Keep going (endless)". From then on every
  week the game invents rules from the schedule you just validated: empty slots (customers ask to
  open then, optional bonus), a crowded slot (staffing bonus), colleagues sharing many slots (kept
  apart), someone alone (never alone again), plus random rules and one-week events. Old rules end
  now and then, and hard rules always keep the week solvable. Code: endless_week() in campaign_generator.gd.

STORIES: click a rule in the game's rule list to read the story behind it. When several rules appear in
  one week, their stories are shown one page at a time.

TRIGGERS (rules that come from the player's habits)
  The game remembers how each employee was scheduled in the last weeks. A trigger file in res://triggers
  says "when THIS adds up (stat, at least N within M weeks), THIS happens": a restriction (no double
  shifts, no closing alone, weekends off) or a perk (night owl, early bird: a bonus per matching shift).
  Each has a story with {who}. Edit them in the Inspector, or duplicate a file to make your own.
  Main has a "Use Triggers" setting to turn the system off.
CONTRACTS
  "Everyone works their contract" is no longer a rule: Validate stays disabled until every employee has
  placed all the shifts of their contract (Employee > Shifts Per Week).

TEAM OF A GENERATED CAMPAIGN
  "Generate campaign" and "Load campaign" keep the team (hire / leave weeks) inside the campaign file and
  no longer rewrite the employee files. The game applies that team in memory ("Team From Plan" in
  campaign_plan.tres). Untick it to use the hire weeks of the employee files again (hand-made campaigns).
  In endless mode nobody joins by themselves: a hire needs a shop rule the team can't handle, and at
  least 6 weeks must pass between two hires.
