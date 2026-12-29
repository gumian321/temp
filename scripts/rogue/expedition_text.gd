class_name ExpeditionText
extends RefCounted

const ENGLISH := "en"
const CHINESE := "zh_CN"

## Resolve the message before inserting names, ranks or other run-specific values.
static func text(message: String) -> String:
	return TranslationServer.translate(message)

static func format_message(message: String, values: Array) -> String:
	if values.is_empty(): return text(message)
	var localized := values.map(func(value): return text(value) if value is String else value)
	return text(message) % localized
