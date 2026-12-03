extends Node
## Native file picker and commands. The worker alone validates and installs packs.
const AccueilPages = preload("res://ui/immersive08/accueil_pages.gd")
var app: Control
var scope := "creation"
var creation_mode := "auto"
var return_route := "Création"
var source_path := ""
var inspected_mode := ""
var picker: FileDialog

func _ready() -> void:
	picker = FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.zip ; Fichier personnalisé Rugby Legacy 27"])
	picker.file_selected.connect(inspect)
	add_child(picker)

func mode(target_scope: String = "") -> String:
	var effective_scope := scope if target_scope.is_empty() else target_scope
	var meta: Dictionary = app.model.get("meta", {})
	if effective_scope == "career":
		return str(meta.get("edition", "world")) if meta.get("mode") == "world" else "common"
	# Mode unique Monde : le joueur crée toujours une carrière du Monde complet. Les autres éditions
	# ne servent qu'aux recettes, avec un moteur lancé en anciens modes (CD_MODES_HERITES=1).
	if creation_mode == "auto" and not meta.get("legacyModes", false): return "world-champ"
	if creation_mode in ["auto", "world-champ"] and not meta.get("champCatalogue", []).is_empty(): return "world-champ"
	if creation_mode in ["auto", "world-nationale", "world-champ"] and not meta.get("nationaleCatalogue", []).is_empty(): return "world-nationale"
	if creation_mode in ["auto", "world-japan", "world-nationale", "world-champ"] and not meta.get("japanCatalogue", []).is_empty(): return "world-japan"
	if creation_mode in ["auto", "world-pacific", "world-japan", "world-nationale", "world-champ"] and not meta.get("pacificCatalogue", []).is_empty(): return "world-pacific"
	return "world" if creation_mode in ["auto", "world", "world-pacific", "world-japan", "world-nationale", "world-champ"] and not meta.get("worldCatalogue", []).is_empty() else "common"

func creation_catalogue() -> Array:
	return _catalogue_for(mode("creation"))

func _catalogue_for(edition: String) -> Array:
	var key: String = {
		"world-champ": "champCatalogue", "world-nationale": "nationaleCatalogue",
		"world-japan": "japanCatalogue", "world-pacific": "pacificCatalogue",
		"world": "worldCatalogue",
	}.get(edition, "legacyCatalogue")
	return app.model.get("meta", {}).get(key, app.catalogue)

## Source unique du nombre de clubs affiché (accueil, packs, choix du club) : les clubs jouables.
## Le registre en compte davantage (clubs invités, non jouables) : ce total n'est jamais montré au joueur.
func playable_club_count(target_scope: String = "creation") -> int:
	var catalogue := _catalogue_for(mode(target_scope))
	if catalogue.is_empty(): return int(database(target_scope).get("clubCount", 0))
	return catalogue.filter(func(club: Dictionary): return club.get("playable", true)).size()

func competition(id: String, target_scope: String = "") -> Dictionary:
	var meta: Dictionary = app.model.get("meta", {})
	var effective := scope if target_scope.is_empty() else target_scope
	var identities: Dictionary = meta.get("competitionIdentities", {})
	if effective == "creation":
		identities = meta.get("creationCompetitions", {}).get(mode("creation"), {})
	return identities.get(id, {})

func database(target_scope: String = "") -> Dictionary:
	var meta: Dictionary = app.model.get("meta", {})
	if mode(target_scope) == "world-champ": return meta.get("champDatabase", {})
	if mode(target_scope) == "world-nationale": return meta.get("nationaleDatabase", {})
	if mode(target_scope) == "world-japan": return meta.get("japanDatabase", {})
	if mode(target_scope) == "world-pacific": return meta.get("pacificDatabase", {})
	if mode(target_scope) == "world": return meta.get("worldDatabase", {})
	if meta.has("legacyDatabase"): return meta.legacyDatabase
	if meta.get("mode") != "world": return meta.get("database", {})
	return {}

func _matches_edition(pack: Dictionary, target_scope: String = "") -> bool:
	var database_id := str(database(target_scope).get("id", ""))
	return not database_id.is_empty() and str(pack.get("databaseId", "")) == database_id

func installed(target_scope: String = "") -> Array:
	return app.model.get("packs", {}).get("installed", []).filter(func(pack: Dictionary): return _matches_edition(pack, target_scope))

func selected_id(target_scope: String = "") -> String:
	var effective_scope := scope if target_scope.is_empty() else target_scope
	var packs: Dictionary = app.model.get("packs", {})
	if effective_scope == "career": return str(packs.get("career", "base"))
	var key := str({"world-champ":"champPackCreation", "world-nationale":"nationalePackCreation", "world-japan":"japanPackCreation", "world-pacific":"pacificPackCreation", "world":"worldPackCreation"}.get(mode("creation"), "legacyPackCreation"))
	return str(app.model.get("meta", {}).get(key, packs.get("creation", "base")))

func preview(target_scope: String = "") -> Dictionary:
	var value: Variant = app.model.get("packs", {}).get("preview")
	if value is Dictionary and not source_path.is_empty() and inspected_mode == mode(target_scope) and _matches_edition(value, target_scope):
		return value
	return {}

func accueil_scope() -> String:
	if AccueilPages.depuis_creation(app): return "creation"
	if app.route != "Accueil" or AccueilPages.courante(app) != "parametres": return ""
	return "career" if app._has_career() else "creation"

func accueil_packs_visible() -> bool:
	if accueil_scope().is_empty() or not is_instance_valid(app.root_content): return false
	var packs := app.root_content.find_child("CarnetPacks", true, false) as Control
	return packs != null and packs.is_visible_in_tree()

func fermer_selecteur_accueil() -> void:
	if picker.visible and (AccueilPages.courante(app) == "parametres" or app.has_meta(AccueilPages.RETOUR_CREATION)): picker.hide()

func open(target_scope: String) -> void:
	if app.waiting:
		app._refuse_action("Une décision est en cours. Ouvre la personnalisation après sa réponse.")
		return
	scope = target_scope
	return_route = app.route
	if _match_running():
		app._command("pause", {"paused":true}, "Packs")
	else:
		app._navigate("Packs")

func _match_running() -> bool:
	var live: Dictionary = app._live()
	return not live.is_empty() and not live.get("paused", false) and not live.get("finished", false)

func choose_creation_file() -> void:
	if not app.waiting and _match_running():
		app._command("pause", {"paused": true})
		while app.waiting: await get_tree().process_frame
		if app.route != "Création" or _match_running(): return
	choose_file()

func choose_file() -> void:
	if app.waiting:
		app._refuse_action("Attends la fin de l’analyse en cours.")
		return
	picker.current_file = ""
	picker.popup_centered_ratio(0.7)

func inspect(path: String) -> void:
	if app.waiting:
		app._refuse_action("Une analyse est déjà en cours. Réessaie après sa réponse.")
		return
	var target_scope := accueil_scope()
	if app.route == "Création" and target_scope.is_empty():
		open("creation")
	if app.route != "Packs" and not accueil_packs_visible(): return
	source_path = path
	inspected_mode = mode(target_scope)
	app._command("pack_inspect", {"path":path,"mode":inspected_mode})

## Packs installés par le Steam Workshop (même format ZIP que l'import manuel, validés par le moteur via inspect).
## Toujours vide tant que Steamworks et le Workshop ne sont pas activés dans res://steam/steam.json.
func workshop_packs() -> Array:
	return preload("res://steam/steam_service.gd").workshop_packs()

func install(target_scope: String = "") -> void:
	var inspected := preview(target_scope)
	if inspected.is_empty(): return
	app._command("pack_install", {"path":source_path,"digest":inspected.get("digest", "")})

func select(id: String, target_scope: String = "") -> void:
	var effective_scope := scope if target_scope.is_empty() else target_scope
	app._command("pack_select", {"id":id,"scope":effective_scope,"mode":mode(effective_scope)})

func back() -> void:
	if app.waiting:
		app._refuse_action("L’opération n’est pas terminée. Attends sa réponse.")
		return
	app._navigate(return_route)
