extends RefCounted
## Réception, vue « À traiter » : quand plus rien n'attend de réponse, une coche verte et un mot (choix de Léo, 19/12/2026).
## Les courriers à savoir n'ont plus d'onglet (Léo, 22/12/2026 : beaucoup moins de catégories) : ils se lisent dans « Tous ».
const C = preload("res://ui/immersive08/components.gd")

static func a_traiter(state: Dictionary) -> bool:
	return str(state.get("activity_filter", "all")) == "todo" and str(state.get("recherche", "")).strip_edges().is_empty()

## Éléments à dessiner dans l'ordre : {"entry": ligne} ou {"vide": true} (plus rien à traiter).
static func plan(state: Dictionary, entries: Array) -> Array:
	if entries.is_empty() and a_traiter(state): return [{"vide": true}]
	return entries.map(func(entry: Dictionary): return {"entry": entry})

## Plus aucune décision  : une coche verte, rien d'autre.
static func vide(rows: Control) -> void:
	var boite := CenterContainer.new()
	boite.name = "InboxAucuneDecision"
	boite.custom_minimum_size = Vector2(0, C.px(260))
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var colonne := VBoxContainer.new()
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	colonne.add_theme_constant_override("separation", C.px(12))
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var coche := C.icon("check", C.px(120), C.Charte.VERT_CLAIR)
	coche.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	colonne.add_child(coche)
	var mot := C.label("Plus rien à traiter", 26, C.IVORY, true, 700)
	mot.name = "InboxAucuneDecisionMot"
	mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	colonne.add_child(mot)
	boite.add_child(colonne)
	rows.add_child(boite)
