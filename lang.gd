extends Node
## The deck speaks two languages.
##
## Every line the suit reads is written in English in the code. `t()` hands back
## the same line, or its Spanish form from one of the tables below, so a second
## language is a table of translations and nothing else. The English line is the
## key, which means a missing entry simply shows English instead of breaking.
##
## Change the language with `set_locale("es")`. Everything that builds text says
## `Lang.t(...)`, and the screens that draw fixed labels listen to `changed`.

signal changed

const EN := "en"
const ES := "es"

## The tables, in look-up order. Each one is a script with a const `TEXT`
## dictionary of English line -> Spanish line.
const TABLES := [
	preload("res://lang_es_ui.gd"),
	preload("res://lang_es_lore.gd"),
	preload("res://lang_es_logs.gd"),
]

var locale := EN


func t(text: String) -> String:
	if locale == EN or text.is_empty():
		return text
	for table_script in TABLES:
		var table: Dictionary = table_script.TEXT
		if table.has(text):
			return String(table[text])
	return text


## Two codes only: anything that is not Spanish is English.
func set_locale(code: String) -> void:
	var wanted := ES if code == ES else EN
	if wanted == locale:
		return
	locale = wanted
	changed.emit()


func is_spanish() -> bool:
	return locale == ES
