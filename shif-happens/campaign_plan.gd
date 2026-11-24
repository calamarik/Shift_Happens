class_name CampaignPlan
extends Resource
## The whole campaign: every rule with the weeks where it applies.
## Edit it with planner.tscn (run it with F6). File: res://plan/campaign_plan.tres

@export_range(1, 500) var week_count: int = 12
@export var entries: Array[PlanEntry] = []
## Who is on the team and when: employee name -> Vector2i(hire week, leave week; 0 = never).
## Filled when the plan is saved, applied to the employee files when a campaign is loaded.
@export var hires := {}
## true = the team (hire / leave weeks) comes from `hires` above and overrides the employee files, in memory only.
## Set by "Generate campaign" and "Load campaign", so the files are never rewritten by a generated campaign.
## false = the hire weeks of the employee files are used (campaigns you author by hand).
@export var team_from_plan := false
