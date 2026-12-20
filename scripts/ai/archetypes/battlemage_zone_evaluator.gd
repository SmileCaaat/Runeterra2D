class_name BattlemageZoneEvaluator
extends AIArchetypeEvaluator


func short_horizon_weights(_ctx: HeroAIContext) -> Dictionary:
	return {
		&"position_value": 0.25,
		&"output_opportunity": 0.34,
		&"threat": 0.22,
		&"control_opportunity": 0.22,
		&"commitment_risk": 0.32,
		&"resource_cost": 0.22,
	}


func build_candidates(ctx: HeroAIContext, output: Array[HeroAIDecision]) -> void:
	if ctx.target == null:
		output.append(HeroAIDecision.make(&"hold", 10.0, "no target"))
		return
	# Holding is the fallback when attacks and safe movement are unavailable.
	var hold := HeroAIDecision.make(&"hold", 10.0, "battlemage casting zone")
	hold.target = ctx.target
	output.append(hold)
	var reach := ctx.attack_range if ctx.silenced else maxf(ctx.attack_range, ctx.cast_range)
	if ctx.target_distance > reach:
		var too_far := AIUtilityScore.remap01(ctx.target_distance, reach * 0.85, reach + 3.0)
		var approach := HeroAIDecision.make(&"approach", 15.0 + too_far * 75.0, "battlemage distance")
		approach.target = ctx.target
		output.append(approach)
		return
	if ctx.rooted or ctx.target_distance > ctx.preferred_distance:
		return
	# Give the first sidestep a chance. Against a pursuer who still closes
	# at our full movement speed, another straight retreat gains no space.
	if ctx.current_intent == &"retreat" and ctx.current_intent_age >= 2.0 * ctx.archetype.decision_interval \
			and ctx.target_closing_speed >= ctx.move_speed:
		return
	var destination := _retreat_destination(ctx)
	if destination.is_equal_approx(ctx.self_position):
		return
	var too_close := 1.0 - AIUtilityScore.remap01(ctx.target_distance, ctx.disengage_distance, ctx.preferred_distance)
	var retreat_score := 10.0 + too_close * 70.0
	retreat_score += AIUtilityScore.saturate(ctx.target_closing_speed / 4.0) * 15.0
	retreat_score += minf(ctx.recent_damage_ratio * 80.0, 20.0)
	var retreat := HeroAIDecision.make(&"retreat", retreat_score, "battlemage spacing")
	retreat.target = ctx.target
	retreat.destination = destination
	retreat.has_destination = true
	output.append(retreat)


## Compare one decision interval of movement. A wall can turn a backward step
## into a sidestep, but a corner must never turn it into a charge. Include
## secondary enemies so that a blocked flank loses to the open one.
func _retreat_destination(ctx: HeroAIContext) -> Vector3:
	var origin := Vector2(ctx.self_position.x, ctx.self_position.z)
	var threat := Vector2(ctx.target_position.x, ctx.target_position.z)
	var away := origin - threat
	var stride := ctx.move_speed * ctx.archetype.decision_interval
	if stride <= 0.0:
		return ctx.self_position
	var forward := away.normalized() if not away.is_zero_approx() else Vector2.RIGHT
	var best := origin
	var best_score := -INF
	for angle: float in [0.0, PI * 0.25, -PI * 0.25, PI * 0.5, -PI * 0.5]:
		var point := (origin + forward.rotated(angle) * stride).clamp(ctx.arena_min, ctx.arena_max)
		var travel := point - origin
		if travel.length_squared() < 0.0001 or travel.dot(away) < -0.0001:
			continue
		var distance := point.distance_to(threat)
		var clearance := distance
		for other: CharacterBody3D in ctx.enemies:
			var pos := other.global_position
			clearance = minf(clearance, point.distance_to(Vector2(pos.x, pos.z)))
		var score := clearance + distance * 0.5 + travel.length() * 0.25
		if score > best_score:
			best_score = score
			best = point
	return Vector3(best.x, ctx.self_position.y, best.y)
