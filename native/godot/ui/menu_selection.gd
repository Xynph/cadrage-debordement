extends RefCounted
## Menu de gauche du sélectionneur sans club (choix de Léo du 22/12/2026, menu 1 avec « Bureau » en premier) : à plat, une entrée par écran de la
## sélection ; Carrière reste en bas, comme au club. Ces entrées remplacent les onglets de l'écran Sélections.
const Sheet = preload("res://ui/national_sheet.gd")

## [libellé, écran, icône] : l'écran est une route, une section de Sélections, ou « fiche »
## (la sélection dirigée : XV, rencontres, classement).
const ENTREES := [["Bureau", "fiche", "home"], ["Réception", "Réception", "mail"], ["Convocations", "callups", "people"], ["Feuille de match", "sheet", "tactic"],
	["Calendrier", "Calendrier", "calendar"], ["Compétitions", "editions", "trophy"],
	["Sélections libres", "offers", "globe"]]
const ROUTES := ["Réception", "Calendrier"]

static func _iv() -> GDScript: return load("res://ui/international_view.gd")

static func actif(app: Control) -> bool: return _iv().nation_only(app.model)

## La feuille n'existe que pendant un rassemblement (même condition que la page elle-même).
static func feuille(app: Control) -> bool:
	return not _iv()._editable_fixture(app.model).is_empty() and not Sheet.slots(_iv().international_de(app.model)).is_empty()

static func entrees(app: Control) -> Array:
	# Ni club ni sélection (renvoyé par son conseil) : pas de Bureau, de convocations ni de feuille.
	if _iv().libre(app.model): return ENTREES.filter(func(e: Array): return not e[1] in ["fiche", "callups", "sheet"])
	var avec_feuille := feuille(app)
	return ENTREES.filter(func(e: Array): return e[1] != "sheet" or avec_feuille)

## Écran affiché, au sens des entrées ; vide pour la fiche d'une autre sélection et les écrans hors menu.
static func courant(app: Control) -> String:
	# Avant-match, direct et après-match : suite de la feuille.
	if app.route == "Match": return "sheet"
	if app.route != "Sélections": return str(app.route)
	var lue := str(app.management_ui.get("international", {}).get("navigation_id", ""))
	if not lue.is_empty(): return "fiche" if lue == str(_iv().international_de(app.model).get("nation", "")) else ""
	var section := str(app.management_ui.get("international_section", ""))
	if section in ["editions", "offers"] or (section == "sheet" and feuille(app)): return section
	return "offers" if _iv().libre(app.model) else "callups"

## Entrée affichée : [libellé, écran, icône], ou vide.
static func entree(app: Control) -> Array:
	var ecran := courant(app)
	for e: Array in entrees(app):
		if e[1] == ecran: return e
	return []

static func ouvrir(app: Control, ecran: String) -> void:
	if ecran in ROUTES or (ecran == "fiche" and _iv().libre(app.model)): app._navigate_menu(ecran if ecran in ROUTES else "Réception")
	elif ecran == "fiche": app.navigation_controller.open_entity({"kind": "nation", "id": str(_iv().international_de(app.model).get("nation", ""))})
	# « edition » vide : le menu rouvre la vue générale de Compétitions.
	else: app.navigation_controller.open_entity({"kind": "menu", "route": "Sélections", "section": ecran, "edition": {}})
