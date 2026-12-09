class_name StageContext
extends Resource

## Treat as an immutable request snapshot. Owners receive deep copies.
@export var run_seed: int
@export var ascent_depth: int
@export var mode: StringName
@export var band: StringName
@export var difficulty_parameters: Dictionary = {}
@export var arena_profile: Resource
@export var encounter: Resource
@export var phase: int = 0

func manifest_rows() -> Array:
	var rows: Array = []
	for entry in encounter.entries:
		rows.append({"enemy_id": entry.enemy_id, "count": entry.count, "spawn_tags": entry.spawn_tags.duplicate()})
	return rows

static func encounter_from_rows(rows: Array) -> EncounterDefinition:
	var definition := EncounterDefinition.new()
	var enemies := EnemyCatalog.new()
	var total := 0
	for row in rows:
		if not row is Dictionary or not row.get("count") is int or row.count < 1 or row.count > 100000 or not row.get("spawn_tags") is Array:
			return null
		var id = row.get("enemy_id")
		if not (id is String or id is StringName) or enemies.get_definition(StringName(id)) == null:
			return null
		var entry := EncounterEntry.new()
		entry.enemy_id = StringName(id)
		entry.count = row.count
		for tag in row.spawn_tags:
			if not (tag is String or tag is StringName) or StringName(tag) == &"":
				return null
			entry.spawn_tags.append(StringName(tag))
		definition.entries.append(entry)
		total += entry.count
	return definition if total > 0 and total <= 100000 else null
