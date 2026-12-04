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

static func incomplete(meta: Dictionary) -> bool:
	var statut: Variant = meta.get("feuille")
	return statut is Dictionary and statut.get("complete", true) == false

static func infobulle(meta: Dictionary) -> String:
	var statut: Dictionary = meta.feuille
	return "Feuille %d/%d" % [int(statut.compte), int(statut.requis)]
