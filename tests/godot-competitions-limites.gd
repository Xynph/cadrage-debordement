extends SceneTree
## Vrais écrans Compétitions sur les modèles Monde préparés par le worker du lanceur.
const C = preload("res://ui/immersive08/components.gd")
const Club = preload("res://ui/club_views.gd")
const Competition = preload("res://ui/immersive08/competition_canvas.gd")
const G = preload("res://ui/game_skin.gd")

class Application extends Control:
	var model: Dictionary
	var accent := Color("cc4d57")
	var management_ui: Dictionary
	var catalogue: Array = []
	var navigation_controller: Node
	var table_division: String
	var route := "Classements"
	func _render(_keep: bool = true) -> void: pass
	func _navigate(destination: String, _remember: bool = true, _force: bool = false) -> void: route = destination
	func primary_text() -> String: return "Continuer"
	func primary_action() -> void: pass
	func continue_name() -> String: return ""
	func _live() -> Dictionary: return {}
	func match_day_caption(caption: String) -> String: return caption

var echecs := 0
var controles := 0

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if ok: return
	echecs += 1
	printerr("FAIL: ", message)

func terminer() -> void:
	print("COMPETITIONS LIMITES : ", controles, " contrôles ; ", echecs, " échec(s)")
	quit(0 if echecs == 0 else 1)

func executer() -> void:
	var donnees: Variant = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_COMPETITIONS_LIMITES")))
	verifier(donnees is Dictionary, "Modèles Monde préparés par le moteur")
	if not donnees is Dictionary:
		terminer()
		return
	C.configure(1440.0, 2560.0)
	verifier_coupe(donnees.juillet, donnees.septembre)
	verifier_calendrier(donnees.juillet)
	verifier_archives(donnees.juillet)
	verifier_stats(donnees.proD2)
	terminer()

func construire(model: Dictionary, division: String, onglet: String = "league", archives: bool = false) -> Application:
	var app := Application.new()
	app.model = model
	app.table_division = division
	app.management_ui = {"competition": {"club_league": model.meta.leagueId, "tab": onglet}}
	if onglet == "calendar": app.route = "Calendrier"
	if archives: app.management_ui.competition_page = {"kind": "archives"}
	root.add_child(app)
	var canvas := Control.new()
	app.add_child(canvas)
	Competition.build(app, canvas)
	return app

func texte_affiche(parent: Node, texte: String) -> bool:
	if parent == null: return false
	return parent.find_children("*", "Label", true, false).any(func(label: Label): return label.text == texte)

func verifier_coupe(juillet: Dictionary, septembre: Dictionary) -> void:
	var app := construire(juillet, "champions")
	var ouverture := app.find_child("CompetitionOpeningStrip", true, false)
	verifier(texte_affiche(ouverture, "16/10/2026 · 19:30"), "Coup d’envoi de la coupe le 16 octobre à 19 h 30")
	app.free()
	app = construire(septembre, "champions")
	var lignes := app.find_children("StandingsRow_*", "Button", true, false)
	verifier(not lignes.is_empty() and lignes.all(func(ligne: Button):
		return ligne.accessibility_name.contains("pas encore classé") and not ligne.has_meta("zone_kind")),
		"Avant le premier match de poule, ses clubs n’ont ni rang ni zone malgré la reprise de l’élite")
	app.free()

func verifier_calendrier(juillet: Dictionary) -> void:
	var saison := juillet.duplicate(true)
	var rencontres: Array = saison.calendar.slice(0, 9)
	verifier(rencontres.size() == 9, "Au moins neuf rencontres pour borner l’aperçu à six")
	if rencontres.size() != 9: return
	saison.calendar = rencontres
	for i in 2:
		rencontres[i].played = true
		rencontres[i].score = [24, 12]
	var app := construire(saison, "elite", "league")
	var apercu := app.find_child("CompetitionCalendarPreview", true, false)
	var lignes: Array = apercu.find_children("CalendarFixture_*", "Button", true, false) if apercu != null else []
	var ids := lignes.map(func(ligne: Button): return ligne.get_meta("fixture_id"))
	var attendus := rencontres.slice(2, 8).map(func(fixture: Dictionary): return str(fixture.id))
	verifier(ids == attendus, "Seules les six prochaines rencontres figurent dans l’aperçu, dans l’ordre")
	app.free()
	for fixture: Dictionary in rencontres:
		fixture.played = true
		fixture.score = [24, 12]
	app = construire(saison, "elite", "league")
	apercu = app.find_child("CompetitionCalendarPreview", true, false)
	verifier(texte_affiche(apercu, "Aucun rendez-vous programmé.") and apercu.find_children("CalendarFixture_*", "Button", true, false).is_empty(),
		"Saison terminée : aperçu vide")
	app.free()
	app = construire(saison, "elite", "calendar")
	var calendrier := app.find_child("CalendarScroll", true, false)
	verifier(calendrier != null and calendrier.find_children("CalendarFixture_*", "Button", true, false).size() == rencontres.size(),
		"Les rencontres jouées restent dans le calendrier complet")
	app.free()

func verifier_archives(juillet: Dictionary) -> void:
	var saison := juillet.duplicate(true)
	saison.meta.season = 2
	var nationale: Dictionary = saison.leagues.filter(func(ligue: Dictionary): return ligue.id == "nationale")[0]
	var promu: Dictionary = nationale.rows[0]
	saison.archives = {"seasons": [{"season": 1, "movement": {"promoted": [saison.club.id]},
		"nationale": {"movement": {"nationaleBoundary": {"promoted": [promu.id]}}}}]}
	# Archives « La courbe des saisons » (08/12/2026) : les mouvements de la saison se lisent sous la division montrée.
	var app := construire(saison, "accession", "league", true)
	var carnet := app.find_child("SeasonArchives", true, false)
	verifier(texte_affiche(carnet, "Montée en %s · %s" % [Club.competition_name("accession", saison), G.club_name(promu)]),
		"La montée depuis la Nationale figure dans la saison archivée")
	app.free()

func verifier_stats(pro_d2: Dictionary) -> void:
	var app := construire(pro_d2, "elite", "stats")
	# Statistiques (07/12/2026) : club non engagé en élite → bandeau sans blason du club, chiffres de la ligue gardés.
	var bandeau := app.find_child("StatsBandeauClub", true, false)
	verifier(bandeau != null and bandeau.find_child("StatsBandeauNom", true, false) == null, "Le club de Pro D2 n’est pas engagé en élite")
	var points := app.find_child("StatsLigue_points", true, false) as Label
	verifier(points != null and points.text == "36", "Le bilan conserve les 36 points marqués en élite")
	app.free()
