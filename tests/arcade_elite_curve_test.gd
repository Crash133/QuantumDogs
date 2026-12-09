extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var catalog := IntegrationContent.make_catalog()
	_check(is_equal_approx(catalog.get_arcade_elite_chance(1), 0.03), "depth 1 elite chance is 3%")
	_check(is_equal_approx(catalog.get_arcade_elite_chance(2), 0.04), "depth 2 elite chance is 4%")
	_check(is_equal_approx(catalog.get_arcade_elite_chance(17), 0.19), "depth 17 elite chance is 19%")
	_check(is_equal_approx(catalog.get_arcade_elite_chance(18), 0.20), "depth 18 elite chance caps at 20%")
	_check(is_equal_approx(catalog.get_arcade_elite_chance(0), 0.0), "tutorial depth has no elites")
	_check(is_equal_approx(catalog.get_arcade_elite_chance(-1), 0.0), "negative depth has no elites")
	var legacy := catalog.get_encounter(&"Normal", &"Medium", 4, 117) as EncounterDefinition
	var arcade := catalog.get_arcade_encounter(&"Normal", &"Medium", 4, 117) as EncounterDefinition
	var arcade_again := catalog.get_arcade_encounter(&"Normal", &"Medium", 4, 117) as EncounterDefinition
	_check(legacy != null and _has_count(legacy, &"elite", 5), "legacy lookup retains its baked medium elite roster")
	_check(arcade != null and arcade.get_total_count() == legacy.get_total_count(), "arcade adjustment preserves authored total count")
	_check(arcade != null and _count(arcade, &"drone") == _count(legacy, &"drone"), "arcade adjustment preserves drone count")
	_check(arcade != null and arcade.entries.size() == arcade_again.entries.size() and _same_rows(arcade, arcade_again), "same seed and depth produce the same arcade roster")
	_check(arcade != null and _tags_preserved(legacy, arcade), "arcade adjustment preserves spawn tags")
	var special := EncounterDefinition.new()
	var special_entry := EncounterEntry.new()
	special_entry.enemy_id = &"elite"
	special_entry.count = 2
	special_entry.spawn_tags = [&"boss_gate"]
	special.entries.append(special_entry)
	catalog.encounters["Normal/Easy"] = [special]
	var authored := catalog.get_arcade_encounter(&"Normal", &"Easy", 18, 9) as EncounterDefinition
	_check(authored != null and _same_rows(special, authored), "unmarked authored special encounter remains unchanged")
	_test_tagged_multirow_curve()
	if failures.is_empty():
		print("PASS: arcade elite curve and catalog")
	quit(0 if failures.is_empty() else 1)

func _test_tagged_multirow_curve() -> void:
	var catalog := IntegrationContent.make_catalog()
	var multirow := EncounterDefinition.new()
	_append_entry(multirow, &"common", 3, [&"ground"])
	_append_entry(multirow, &"common", 4, [&"upper"])
	_append_entry(multirow, &"elite", 2, [&"ground"])
	_append_entry(multirow, &"drone", 1, [&"air"])
	_append_entry(multirow, &"guardian", 2, [&"portal"])
	catalog.encounters["Normal/Easy"] = [multirow]
	catalog.arcade_elite_curve_encounters = [multirow]
	var expected_ground := 5
	var expected_upper := 4
	catalog.arcade_elite_initial_chance = 0.0
	var zero := catalog.get_arcade_encounter(&"Normal", &"Easy", 1, 51) as EncounterDefinition
	_check(zero.get_total_count() == multirow.get_total_count(), "zero chance preserves complete marked roster total")
	_check(_tag_count(zero, &"common", [&"ground"]) == expected_ground, "zero chance retains ground common and baked elite slots in their tag group")
	_check(_tag_count(zero, &"common", [&"upper"]) == expected_upper, "zero chance retains upper common count and tags")
	_check(_tag_count(zero, &"elite", [&"ground"]) == 0, "zero chance normalizes baked elites to common")
	_check(_tag_count(zero, &"drone", [&"air"]) == 1 and _tag_count(zero, &"guardian", [&"portal"]) == 2, "zero chance preserves drones and special rows")
	catalog.arcade_elite_initial_chance = 1.0
	catalog.arcade_elite_max_chance = 1.0
	var full := catalog.get_arcade_encounter(&"Normal", &"Easy", 1, 51) as EncounterDefinition
	_check(full.get_total_count() == multirow.get_total_count(), "full chance preserves complete marked roster total")
	_check(_tag_count(full, &"common", [&"ground"]) == 0 and _tag_count(full, &"elite", [&"ground"]) == expected_ground, "full chance preserves ground group count and tags")
	_check(_tag_count(full, &"common", [&"upper"]) == 0 and _tag_count(full, &"elite", [&"upper"]) == expected_upper, "full chance preserves upper group count and tags")
	catalog.arcade_elite_initial_chance = 0.5
	catalog.arcade_elite_max_chance = 0.5
	var intermediate := catalog.get_arcade_encounter(&"Normal", &"Easy", 1, 99) as EncounterDefinition
	var intermediate_again := catalog.get_arcade_encounter(&"Normal", &"Easy", 1, 99) as EncounterDefinition
	_check(intermediate.get_total_count() == multirow.get_total_count(), "intermediate rolls preserve complete marked roster total")
	_check(_tag_total(intermediate, [&"ground"]) == expected_ground and _tag_total(intermediate, [&"upper"]) == expected_upper, "intermediate rolls preserve each original tag-group total")
	_check(_tag_total(intermediate, [&"air"]) == 1 and _tag_total(intermediate, [&"portal"]) == 2, "intermediate rolls preserve drones and special rows")
	_check(_same_rows(intermediate, intermediate_again), "intermediate row rolls remain deterministic")

func _count(encounter: EncounterDefinition, id: StringName) -> int:
	for entry in encounter.entries:
		if entry.enemy_id == id:
			return entry.count
	return 0

func _has_count(encounter: EncounterDefinition, id: StringName, expected: int) -> bool:
	return _count(encounter, id) == expected

func _append_entry(encounter: EncounterDefinition, id: StringName, count: int, tags: Array[StringName]) -> void:
	var entry := EncounterEntry.new()
	entry.enemy_id = id
	entry.count = count
	entry.spawn_tags = tags
	encounter.entries.append(entry)

func _tag_count(encounter: EncounterDefinition, id: StringName, tags: Array[StringName]) -> int:
	var total := 0
	for entry in encounter.entries:
		if entry.enemy_id == id and entry.spawn_tags == tags:
			total += entry.count
	return total

func _tag_total(encounter: EncounterDefinition, tags: Array[StringName]) -> int:
	var total := 0
	for entry in encounter.entries:
		if entry.spawn_tags == tags:
			total += entry.count
	return total

func _same_rows(a: EncounterDefinition, b: EncounterDefinition) -> bool:
	if a.entries.size() != b.entries.size():
		return false
	for i in range(a.entries.size()):
		var left := a.entries[i]
		var right := b.entries[i]
		if left.enemy_id != right.enemy_id or left.count != right.count or left.spawn_tags != right.spawn_tags:
			return false
	return true

func _tags_preserved(before: EncounterDefinition, after: EncounterDefinition) -> bool:
	for old_entry in before.entries:
		for new_entry in after.entries:
			if old_entry.enemy_id == new_entry.enemy_id and old_entry.spawn_tags != new_entry.spawn_tags:
				return false
	return true

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)
