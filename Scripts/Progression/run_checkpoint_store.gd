class_name RunCheckpointStore
extends RefCounted

## Active-run Continue checkpoint. It stores the run immediately before its
## target level and that level's starting Style Points balance.

const SCHEMA_VERSION := 2
var path := "user://run_checkpoint.cfg"
var last_error: Error = OK

func save_next_level(run: RunProgressionState, next: StageContext, profile: PersistentProfile) -> Error:
	if run == null or next == null or profile == null or run.ended:
		return _fail(ERR_INVALID_DATA)
	if run._catalog == null or run._catalog.checkpoint_compatibility_id == &"":
		return _fail(ERR_INVALID_DATA)
	if not is_finite(profile.style_points) or profile.style_points < 0.0:
		return _fail(ERR_INVALID_DATA)
	if not run.matches_next_stage(next) or next.encounter == null or next.arena_profile == null:
		return _fail(ERR_INVALID_DATA)
	return _save_snapshot(run, profile, next)

func save_pending_second_weapon(run: RunProgressionState, profile: PersistentProfile) -> Error:
	if run == null or run.ended or run.phase != RunProgressionState.Phase.SECOND_WEAPON or profile == null or (not profile.tutorial_completed and not run.has_tutorial_proof()):
		return _fail(ERR_INVALID_DATA)
	return _save_snapshot(run, profile)

func _save_snapshot(run: RunProgressionState, profile: PersistentProfile, next: StageContext = null) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("checkpoint", "schema_version", SCHEMA_VERSION)
	cfg.set_value("checkpoint", "catalog_compatibility_id", run._catalog.checkpoint_compatibility_id)
	cfg.set_value("checkpoint", "run", run.to_checkpoint())
	cfg.set_value("checkpoint", "target_depth", next.ascent_depth if next != null else 0)
	if next != null:
		cfg.set_value("checkpoint", "target_manifest", next.manifest_rows())
	cfg.set_value("checkpoint", "profile_style_points", profile.style_points)
	cfg.set_value("checkpoint", "profile_stat_levels", profile.get_stat_levels())
	cfg.set_value("checkpoint", "reward_pending", next == null)
	cfg.set_value("checkpoint", "invalidated", false)
	return _save_config(cfg)

func save_tutorial_objectives(run: RunProgressionState, mask: int) -> Error:
	var cfg := ConfigFile.new()
	last_error = cfg.load(path)
	if last_error != OK:
		return last_error
	var data = cfg.get_value("checkpoint", "run", null)
	if (
		cfg.get_value("checkpoint", "schema_version", 0) != SCHEMA_VERSION or not data is Dictionary
		or data.get("phase") != run.phase or data.get("seed") != run.run_seed
		or data.get("tutorial_objectives") != run.tutorial_objectives or cfg.get_value("checkpoint", "invalidated", false)
	):
		return _fail(ERR_INVALID_DATA)
	data["tutorial_objectives"] = mask
	cfg.set_value("checkpoint", "run", data)
	return _save_config(cfg)

## Transitional bootstrap seam: the integrated controller currently calls this
## after activation. Snapshot its build as the pre-stage payload for that level.
func save_checkpoint(run: RunProgressionState, profile: PersistentProfile) -> Error:
	if run == null or run._catalog == null or run.ascent_depth < 1:
		return _fail(ERR_INVALID_DATA)
	var data := run.to_checkpoint()
	data.ascent_depth = run.ascent_depth - 1
	var before_stage := RunProgressionState.from_checkpoint(data, run._catalog)
	if before_stage == null:
		return _fail(ERR_INVALID_DATA)
	return save_next_level(before_stage, before_stage.make_next_stage_context(run._catalog), profile)

func has_checkpoint() -> bool:
	return FileAccess.file_exists(path)

func has_valid_checkpoint(catalog: ProgressionCatalog) -> bool:
	return not load_checkpoint(catalog).is_empty()

## Returns {run, target_depth, profile_style_points, reward_pending}, or {}.
## Invalid and older checkpoints are read-only failures.
func load_checkpoint(catalog: ProgressionCatalog) -> Dictionary:
	if catalog == null or catalog.checkpoint_compatibility_id == &"":
		last_error = ERR_INVALID_DATA
		return {}
	var cfg := ConfigFile.new()
	last_error = cfg.load(path)
	if last_error != OK: return {}
	if cfg.get_value("checkpoint", "schema_version", 0) != SCHEMA_VERSION:
		last_error = ERR_INVALID_DATA
		return {}
	if cfg.get_value("checkpoint", "invalidated", false) != false:
		last_error = ERR_INVALID_DATA
		return {}
	if StringName(cfg.get_value("checkpoint", "catalog_compatibility_id", "")) != catalog.checkpoint_compatibility_id:
		last_error = ERR_INVALID_DATA
		return {}
	var points = cfg.get_value("checkpoint", "profile_style_points", null)
	var target_depth = cfg.get_value("checkpoint", "target_depth", null)
	var reward_pending = cfg.get_value("checkpoint", "reward_pending", null)
	var stat_levels = cfg.get_value("checkpoint", "profile_stat_levels", null)
	var data = cfg.get_value("checkpoint", "run", null)
	var run := RunProgressionState.from_checkpoint(data, catalog) if data is Dictionary else null
	if run == null or not (points is float or points is int) or not is_finite(float(points)) or points < 0.0 or not target_depth is int or target_depth != (run.ascent_depth + 1 if run.phase == RunProgressionState.Phase.ARCADE else 0) or not reward_pending is bool or not stat_levels is Dictionary:
		last_error = ERR_INVALID_DATA
		return {}
	for id in stat_levels:
		var stat := catalog.get_stat(StringName(id))
		if stat == null or not stat_levels[id] is int or stat_levels[id] < 0 or stat_levels[id] > stat.max_level:
			last_error = ERR_INVALID_DATA
			return {}
	if run.phase != RunProgressionState.Phase.SECOND_WEAPON:
		if cfg.has_section_key("checkpoint", "target_manifest"):
			var manifest = cfg.get_value("checkpoint", "target_manifest")
			run.restored_encounter = StageContext.encounter_from_rows(manifest) if manifest is Array else null
			if run.restored_encounter == null:
				last_error = ERR_INVALID_DATA
				return {}
		elif not data.has("phase"):
			var target_band := RunProgressionState.band_at_depth(catalog, target_depth)
			run.restored_encounter = catalog.get_encounter(run.run_difficulty, target_band, target_depth, run.run_seed) as EncounterDefinition
		var target := run.make_next_stage_context(catalog)
		if target.ascent_depth != target_depth or target.arena_profile == null or target.encounter == null:
			last_error = ERR_INVALID_DATA
			return {}
	last_error = OK
	return {"run": run, "target_depth": target_depth, "profile_style_points": float(points), "profile_stat_levels": stat_levels.duplicate(true), "reward_pending": reward_pending}

## Atomically mark the old level-start checkpoint before accepting reward purchases.
func mark_reward_pending() -> Error:
	var cfg := ConfigFile.new()
	last_error = cfg.load(path)
	if last_error != OK: return last_error
	if cfg.get_value("checkpoint", "schema_version", 0) != SCHEMA_VERSION:
		return _fail(ERR_INVALID_DATA)
	cfg.set_value("checkpoint", "reward_pending", true)
	return _save_config(cfg)

## Persist invalidation before attempting removal. If removal fails, the file
## remains present but can no longer be accepted as an active checkpoint.
func invalidate_checkpoint() -> Error:
	if not has_checkpoint():
		last_error = OK
		return OK
	var cfg := ConfigFile.new()
	last_error = cfg.load(path)
	if last_error != OK: return last_error
	if cfg.get_value("checkpoint", "schema_version", 0) != SCHEMA_VERSION:
		return clear()
	cfg.set_value("checkpoint", "invalidated", true)
	var mark_error := _save_config(cfg)
	if mark_error != OK: return mark_error
	return clear()

## Give up forfeits the wallet while retaining the existing Continue checkpoint.
func forfeit_currency() -> Error:
	if not has_checkpoint():
		last_error = OK
		return OK
	var cfg := ConfigFile.new()
	last_error = cfg.load(path)
	if last_error != OK:
		return last_error
	cfg.set_value("checkpoint", "profile_style_points", 0.0)
	return _save_config(cfg)

## Restore the active level's currency, and restore stat levels only when an
## unresolved reward purchase would otherwise become permanent.
func reconcile_profile(store: ProfileStore, catalog: ProgressionCatalog) -> Error:
	if store == null or catalog == null:
		return _fail(ERR_INVALID_PARAMETER)
	var checkpoint := load_checkpoint(catalog)
	if checkpoint.is_empty():
		if not has_checkpoint():
			last_error = OK
			return OK
		return last_error
	var profile := store.load_profile(catalog)
	if FileAccess.file_exists(store.path) and store.last_error != OK:
		return _fail(store.last_error)
	profile.style_points = checkpoint.profile_style_points
	if checkpoint.run.has_tutorial_proof():
		profile.tutorial_completed = true
	if checkpoint.reward_pending:
		profile.stat_levels.clear()
		for id in checkpoint.profile_stat_levels:
			profile.stat_levels[StringName(id)] = int(checkpoint.profile_stat_levels[id])
	last_error = store.save_profile(profile)
	return last_error

## Roll back only the level-start currency; permanent stat levels are current.
func restore_currency(profile: PersistentProfile, checkpoint: Dictionary) -> Error:
	if profile == null or checkpoint.is_empty() or not checkpoint.get("run") is RunProgressionState or not checkpoint.get("target_depth") is int or not checkpoint.get("profile_style_points") is float or not is_finite(checkpoint.profile_style_points) or checkpoint.profile_style_points < 0.0:
		return _fail(ERR_INVALID_DATA)
	profile.style_points = checkpoint.profile_style_points
	last_error = OK
	return OK

func clear() -> Error:
	if not has_checkpoint(): return OK
	last_error = DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return last_error

func clear_all() -> Error:
	for owned_path: String in [path + ".tmp", path]:
		var absolute := ProjectSettings.globalize_path(owned_path)
		if DirAccess.dir_exists_absolute(absolute):
			return _fail(ERR_FILE_BAD_PATH)
		if FileAccess.file_exists(absolute):
			var error := DirAccess.remove_absolute(absolute)
			if error != OK:
				return _fail(error)
	return _fail(OK)

func _fail(error: Error) -> Error:
	last_error = error
	return error

func _save_config(cfg: ConfigFile) -> Error:
	last_error = cfg.save(path + ".tmp")
	if last_error != OK: return last_error
	last_error = DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))
	return last_error
