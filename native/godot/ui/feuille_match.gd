extends RefCounted

const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const MODES := ["manuel", "vides", "staff"]
const LIBELLES := {
	"manuel": "Je fais moi-même",
	"vides": "Le staff comble les blessés et postes vides",
	"staff": "Le staff fait la composition",
}

static func mode(app: Control) -> String:
	return str(app.model.get("meta", {}).get("feuilleMode", "historique"))

static func libelle(mode_feuille: String) -> String:
	return str(LIBELLES.get(mode_feuille, ""))

static func liste(app: Control, historique_staff: bool) -> OptionButton:
	var choix := OptionButton.new()
	choix.name = "FeuilleMode"
	choix.accessibility_name = "Feuille de match"
	choix.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	choix.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for valeur: String in MODES:
		choix.add_item(libelle(valeur))
		choix.set_item_metadata(choix.item_count - 1, valeur)
		choix.set_item_tooltip(choix.item_count - 1, libelle(valeur))
	var index := MODES.find(mode(app))
	choix.select(index if index >= 0 else (2 if historique_staff else 1))
	# Libellé complet au survol : la liste fermée peut être coupée (« … ») quand la place manque.
	choix.tooltip_text = libelle(MODES[choix.selected])
	choix.item_selected.connect(func(selection: int):
		choix.tooltip_text = libelle(MODES[selection])
		app._command("set_delegation", {"key": "feuille", "mode": MODES[selection]}))
	Kit.styler_liste(choix)
	return choix

## Feuille du jour : celle du club, ou, le jour du match de la sélection joué avec les écrans du club (meta.selectionDirect),
## celle de la sélection que le moteur recopie dans la cadence (international.feuille : mode, compte, complete).
static func statut(meta: Dictionary) -> Variant:
	if meta.get("selectionDirect") is Dictionary:
		var cadence: Variant = meta.get("calendarCadence")
		return cadence.get("feuille") if cadence is Dictionary else null
	return meta.get("feuille")

## Contrat moteur ↔ écrans (11/12/2026) : le jour du match de la sélection, la feuille de la cadence est celle de la
## sélection. Le moteur y laisse encore celle du club : on y recopie international.feuille à la réception du modèle.
static func accorder(model: Dictionary) -> void:
	var meta: Variant = model.get("meta")
	if not meta is Dictionary or not meta.get("selectionDirect") is Dictionary: return
	var feuille: Variant = model.get("international", {}).get("feuille") if model.get("international") is Dictionary else null
	if feuille is Dictionary and meta.get("calendarCadence") is Dictionary: meta.calendarCadence.feuille = feuille.duplicate()

static func incomplete(meta: Dictionary) -> bool:
	var feuille: Variant = statut(meta)
	return feuille is Dictionary and feuille.get("complete", true) == false

static func infobulle(meta: Dictionary) -> String:
	var feuille: Dictionary = statut(meta)
	return "Feuille %d/%d" % [int(feuille.get("compte", 0)), int(feuille.get("requis", 23))]
