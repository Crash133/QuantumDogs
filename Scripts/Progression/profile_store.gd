class_name ProfileStore
extends RefCounted

const SCHEMA_VERSION := 1
var path := "user://progression_profile.cfg"
var last_error: Error = OK

func clear_all() -> Error:
	for owned_path: String in [path + ".tmp", path]:
		var absolute := ProjectSettings.globalize_path(owned_path)
		if DirAccess.dir_exists_absolute(absolute):
			last_error = ERR_FILE_BAD_PATH
			return last_error
		if FileAccess.file_exists(absolute):
			last_error = DirAccess.remove_absolute(absolute)
			if last_error != OK:
				return last_error
	last_error = OK
	return OK

func save_profile(profile: PersistentProfile) -> Error:
	if not is_finite(profile.style_points) or profile.style_points < 0: return ERR_INVALID_DATA
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "schema_version", SCHEMA_VERSION)
	cfg.set_value("profile", "style_points", profile.style_points)
	cfg.set_value("profile", "stat_levels", profile.get_stat_levels())
	cfg.set_value("profile", "tutorial_completed", profile.tutorial_completed)
	last_error = cfg.save(path + ".tmp")
	if last_error != OK: return last_error
	last_error = DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))
	return last_error

func load_profile(catalog: ProgressionCatalog) -> PersistentProfile:
	var profile := PersistentProfile.new()
	var cfg := ConfigFile.new()
	last_error = cfg.load(path)
	if last_error != OK: return profile
	# Only schema 1 exists; unknown/older versions are read-only defaults.
	if cfg.get_value("profile", "schema_version", 0) != SCHEMA_VERSION:
		last_error = ERR_INVALID_DATA
		return profile
	var points = cfg.get_value("profile", "style_points", null)
	var levels = cfg.get_value("profile", "stat_levels", null)
	var tutorial_completed = cfg.get_value("profile", "tutorial_completed", false)
	if not (points is float or points is int) or not is_finite(float(points)) or points < 0 or not levels is Dictionary or not tutorial_completed is bool:
		last_error = ERR_INVALID_DATA
		return profile
	for id in levels:
		if not (id is String or id is StringName):
			last_error = ERR_INVALID_DATA
			return profile
		var stat := catalog.get_stat(StringName(id))
		if stat == null or not levels[id] is int or levels[id] < 0 or levels[id] > stat.max_level:
			last_error = ERR_INVALID_DATA
			return profile
	profile.style_points = points
	profile.tutorial_completed = tutorial_completed
	for id in levels: profile.stat_levels[StringName(id)] = levels[id]
	return profile
