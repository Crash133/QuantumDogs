extends RefCounted
## Runtime translations keep authored scenes and gameplay identifiers unchanged.

const PORTUGUESE = preload("res://Scripts/UI/portuguese_messages.gd")
static var _portuguese: Translation

class PortugueseTranslation extends Translation:
	# Labels retain their English source text. Translate formatted captions as
	# well as exact messages so changing language also updates an already-open HUD.
	var _templates: Array[Dictionary] = []
	var _words := RegEx.new()
	var _letters := RegEx.new()
	var _memo: Dictionary = {}

	func _init() -> void:
		_letters.compile("[A-Za-z]")
		var placeholder := RegEx.new()
		placeholder.compile("%[-+0 #]*[0-9]*(?:\\.[0-9]+)?[sdfi]")
		var phrases: Array[String] = []
		for key: String in PORTUGUESE.MESSAGES:
			var matches := placeholder.search_all(key)
			if not matches.is_empty():
				var source_parts: Array[String] = []
				var translated_parts: Array[String] = []
				var end := 0
				var literal_length := 0
				for hit: RegExMatch in matches:
					var literal := key.substr(end, hit.get_start() - end)
					source_parts.append(_escape(literal))
					source_parts.append("(.*?)")
					literal_length += literal.strip_edges().length()
					end = hit.get_end()
				source_parts.append(_escape(key.substr(end)))
				literal_length += key.substr(end).strip_edges().length()
				# Generic number/name formats must not capture arbitrary messages.
				if literal_length < 3: continue
				var translated := String(PORTUGUESE.MESSAGES[key])
				end = 0
				for hit: RegExMatch in placeholder.search_all(translated):
					translated_parts.append(translated.substr(end, hit.get_start() - end))
					end = hit.get_end()
				translated_parts.append(translated.substr(end))
				if translated_parts.size() != matches.size() + 1: continue
				var pattern := RegEx.new()
				if pattern.compile("(?s)^" + "".join(source_parts) + "$") == OK:
					_templates.append({"pattern": pattern, "parts": translated_parts})
			elif key.length() >= 3:
				phrases.append(key)
		phrases.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
		var alternatives := PackedStringArray()
		for phrase: String in phrases:
			var start := "(?<![A-Za-z0-9_])" if phrase.left(1).to_lower() >= "a" and phrase.left(1).to_lower() <= "z" else ""
			var finish := "(?![A-Za-z0-9_])" if phrase.right(1).to_lower() >= "a" and phrase.right(1).to_lower() <= "z" else ""
			alternatives.append(start + _escape(phrase) + finish)
		_words.compile("(?:" + "|".join(alternatives) + ")")

	func _get_message(src_message: StringName, _context: StringName) -> StringName:
		var source := String(src_message)
		if PORTUGUESE.MESSAGES.has(source): return StringName(PORTUGUESE.MESSAGES[source])
		if source.is_empty() or _letters.search(source) == null: return &""
		if _memo.has(source): return _memo[source]
		var translated := ""
		for entry: Dictionary in _templates:
			var captured: RegExMatch = entry.pattern.search(source)
			if captured == null: continue
			var parts: Array = entry.parts
			translated = parts[0]
			for index in range(1, captured.get_group_count() + 1):
				translated += _translate_parts(captured.get_string(index)) + String(parts[index])
			break
		if translated.is_empty(): translated = _translate_parts(source)
		var result := StringName(translated) if translated != source else &""
		if _memo.size() >= 512: _memo.clear()
		_memo[source] = result
		return result

	func _translate_parts(source: String) -> String:
		var result := ""
		var end := 0
		for hit: RegExMatch in _words.search_all(source):
			result += source.substr(end, hit.get_start() - end) + String(PORTUGUESE.MESSAGES[hit.get_string()])
			end = hit.get_end()
		return result + source.substr(end)

	static func _escape(value: String) -> String:
		var result := value.replace("\\", "\\\\")
		for character in [".", "^", "$", "*", "+", "?", "(", ")", "[", "]", "{", "}", "|"]:
			result = result.replace(character, "\\" + character)
		return result

static func apply_locale(language: String) -> void:
	if _portuguese == null:
		_portuguese = PortugueseTranslation.new()
		_portuguese.locale = "pt_BR"
		TranslationServer.add_translation(_portuguese)
	var selected := "pt_BR" if language == "pt_BR" else "en"
	if TranslationServer.get_locale() != selected:
		TranslationServer.set_locale(selected)
