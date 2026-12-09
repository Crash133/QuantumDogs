class_name RunProgressionState
extends RefCounted

enum Phase { ARCADE, TUTORIAL_1, TUTORIAL_2, SECOND_WEAPON }
enum Objective { LIGHT = 1, HEAVY = 2, DODGE = 4, REVOLVER = 8, EXECUTION = 16 }
const STARTER_IDS: Array[StringName] = [&"saber", &"mantis_blades"]
const LESSON_1_MASK := Objective.LIGHT | Objective.HEAVY | Objective.DODGE
const LESSON_2_MASK := Objective.REVOLVER | Objective.EXECUTION
const TUTORIAL_MASK := LESSON_1_MASK | LESSON_2_MASK

var phase: Phase = Phase.ARCADE
var starter_id: StringName = &""
var tutorial_objectives: int = 0
var restored_encounter: EncounterDefinition
var _prepared_arcade_encounter: Resource
var _prepared_arcade_depth: int = -1

var run_difficulty: StringName
var run_seed: int
var ascent_depth: int = 0
var band: StringName = &"Easy"
var acquired_melee_weapon_ids: Array[StringName] = []
var revolver_available := true
var deck := RunUpgradeDeck.new()
var encounter: Resource
var reward_resolved := false
var ended := false
var profile_stat_levels: Dictionary = {}
var _catalog: ProgressionCatalog
var _drafted_bands: Array[StringName] = []

static func begin_run(mode: StringName, seed: int, catalog: ProgressionCatalog, starter: StringName = &"", skip_tutorial: bool = false) -> RunProgressionState:
	if not ProgressionCatalog.MODES.has(mode) or not catalog.validate().is_empty(): return null
	if starter != &"" and (not STARTER_IDS.has(starter) or not catalog.melee_weapon_ids.has(starter)): return null
	if skip_tutorial and starter == &"": return null
	var run := RunProgressionState.new()
	run._catalog = catalog
	run.run_difficulty = mode
	run.run_seed = seed
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	run.starter_id = starter
	if starter != &"":
		run.phase = Phase.SECOND_WEAPON if skip_tutorial else Phase.TUTORIAL_1
	var weapon := starter if starter != &"" else catalog.melee_weapon_ids[rng.randi_range(0, 3)]
	run.acquired_melee_weapon_ids.append(weapon)
	run.deck.add_weapon(weapon, catalog)
	run.deck.add_weapon(catalog.revolver_id, catalog)
	return run

func is_tutorial() -> bool:
	return phase == Phase.TUTORIAL_1 or phase == Phase.TUTORIAL_2

func lesson_mask() -> int:
	match phase:
		Phase.TUTORIAL_1: return LESSON_1_MASK
		Phase.TUTORIAL_2: return LESSON_2_MASK
		_: return 0

func has_tutorial_proof() -> bool:
	return tutorial_objectives == TUTORIAL_MASK

func get_weapon_draft_band(catalog: ProgressionCatalog) -> StringName:
	var boundary := 0
	for candidate in ProgressionCatalog.BANDS:
		boundary += catalog.get_stage_count(candidate)
		if ascent_depth == boundary and not _drafted_bands.has(candidate): return candidate
	return &""

func get_weapon_draft_candidates() -> Array[StringName]:
	var result: Array[StringName] = []
	if ended or (phase != Phase.SECOND_WEAPON and get_weapon_draft_band(_catalog) == &""): return result
	for weapon in _catalog.melee_weapon_ids:
		if not acquired_melee_weapon_ids.has(weapon): result.append(weapon)
	return result

func apply_weapon_draft(weapon_id: StringName, catalog: ProgressionCatalog) -> bool:
	if not get_weapon_draft_candidates().has(weapon_id): return false
	_drafted_bands.append(ProgressionCatalog.BANDS[0] if phase == Phase.SECOND_WEAPON else get_weapon_draft_band(catalog))
	acquired_melee_weapon_ids.append(weapon_id)
	deck.add_weapon(weapon_id, catalog)
	return true

func make_next_stage_context(catalog: ProgressionCatalog) -> StageContext:
	if phase == Phase.SECOND_WEAPON:
		return null
	var context := StageContext.new()
	context.phase = phase
	context.run_seed = run_seed
	context.ascent_depth = 0 if is_tutorial() else ascent_depth + 1
	context.mode = run_difficulty
	context.band = band_at_depth(catalog, context.ascent_depth)
	context.difficulty_parameters = catalog.get_difficulty(run_difficulty, context.band, context.ascent_depth)
	context.arena_profile = catalog.arena_profiles[String(run_difficulty) + "/" + String(context.band)].duplicate(true)
	if restored_encounter != null:
		context.encounter = restored_encounter.duplicate(true)
	elif is_tutorial():
		var roster := EncounterDefinition.new()
		var entry := EncounterEntry.new()
		entry.enemy_id = &"common"
		entry.count = 1
		entry.spawn_tags = [&"ground"]
		roster.entries.append(entry)
		context.encounter = roster
	else:
		if _prepared_arcade_depth != context.ascent_depth:
			_prepared_arcade_encounter = catalog.get_arcade_encounter(run_difficulty, context.band, context.ascent_depth, run_seed)
			_prepared_arcade_depth = context.ascent_depth
		if _prepared_arcade_encounter != null:
			context.encounter = _prepared_arcade_encounter.duplicate(true)
	return context

static func band_at_depth(catalog: ProgressionCatalog, depth: int) -> StringName:
	var easy := catalog.get_stage_count(&"Easy")
	var medium := easy + catalog.get_stage_count(&"Medium")
	return &"Easy" if depth <= easy else (&"Medium" if depth <= medium else &"Hard")

func matches_next_stage(context: StageContext) -> bool:
	return (
		not ended and phase != Phase.SECOND_WEAPON and context != null
		and context.phase == phase and context.run_seed == run_seed and context.mode == run_difficulty
		and context.ascent_depth == (0 if is_tutorial() else ascent_depth + 1)
		and _catalog != null and context.band == band_at_depth(_catalog, context.ascent_depth)
	)

func advance_stage(context: StageContext) -> bool:
	if not matches_next_stage(context) or context.encounter == null or context.arena_profile == null: return false
	ascent_depth = context.ascent_depth
	band = context.band
	encounter = context.encounter.duplicate(true)
	restored_encounter = null
	reward_resolved = false
	return true

func end_run_if_dead(revives: int) -> bool:
	if revives > 0 or ended: return false
	ended = true
	return true

## Level-start checkpoint (see RunCheckpointStore). Only valid between levels.
func to_checkpoint() -> Dictionary:
	return {"mode": run_difficulty, "seed": run_seed, "ascent_depth": ascent_depth, "band": band, "weapons": acquired_melee_weapon_ids.duplicate(), "revolver": revolver_available, "drafted_bands": _drafted_bands.duplicate(), "deck": deck.to_checkpoint(), "catalog_id": _catalog.checkpoint_compatibility_id if _catalog != null else &"", "phase": phase, "starter_id": starter_id, "tutorial_objectives": tutorial_objectives}

## Rebuilds the run positioned before its saved level (ascent_depth - 1) so
## make_next_stage_context() reproduces that level's context deterministically.
static func from_checkpoint(data: Dictionary, catalog: ProgressionCatalog) -> RunProgressionState:
	var depth = data.get("ascent_depth")
	var seed = data.get("seed")
	if not depth is int or depth < 0 or not seed is int: return null
	if StringName(data.get("catalog_id", "")) != catalog.checkpoint_compatibility_id or catalog.checkpoint_compatibility_id == &"": return null
	var run := begin_run(StringName(data.get("mode", "")), seed, catalog)
	var restored_deck := RunUpgradeDeck.from_checkpoint(data.get("deck", {}), catalog) if data.get("deck") is Dictionary else null
	if run == null or restored_deck == null: return null
	run.ascent_depth = depth
	var saved_phase = data.get("phase", Phase.ARCADE)
	var objectives = data.get("tutorial_objectives", 0)
	var starter = data.get("starter_id", &"")
	if not saved_phase is int or not Phase.values().has(saved_phase) or not objectives is int or objectives < 0 or (objectives & ~TUTORIAL_MASK) != 0 or not (starter is String or starter is StringName):
		return null
	run.phase = saved_phase
	run.starter_id = StringName(starter)
	run.tutorial_objectives = objectives
	if run.phase != Phase.ARCADE and (depth != 0 or not STARTER_IDS.has(run.starter_id)):
		return null
	if run.phase == Phase.TUTORIAL_1 and (objectives & LESSON_2_MASK) != 0:
		return null
	if run.phase == Phase.TUTORIAL_2 and (objectives & LESSON_1_MASK) != LESSON_1_MASK:
		return null
	if run.phase == Phase.SECOND_WEAPON and objectives != 0 and not run.has_tutorial_proof():
		return null
	run.band = StringName(data.get("band", "Easy"))
	run.revolver_available = bool(data.get("revolver", true))
	run.acquired_melee_weapon_ids.clear()
	for weapon in data.get("weapons", []):
		if not catalog.melee_weapon_ids.has(StringName(weapon)): return null
		run.acquired_melee_weapon_ids.append(StringName(weapon))
	if run.starter_id != &"" and not run.acquired_melee_weapon_ids.has(run.starter_id):
		return null
	run._drafted_bands.clear()
	for drafted in data.get("drafted_bands", []): run._drafted_bands.append(StringName(drafted))
	run.deck = restored_deck
	run.reward_resolved = true
	return run
