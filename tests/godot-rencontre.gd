extends SceneTree
## Page d'une rencontre (Compétitions > un match), maquette « Fiche d'avant-match » (07/12/2026).
## Vrai jeu, carrière Monde : notre prochain match (1re journée : rien n'est joué), puis un match réellement joué
## (score et statistiques mesurées), un résultat entre deux autres clubs et l'affiche suivante.
## Aux trois tailles : ni défilement ni texte coupé ; blasons, noms et lignes cliquables ; lecture seule.
## CD_RENCONTRE_CAPTURES=<dossier> : captures rencontre-<état>-<largeur>.png.
const Flow = preload("helpers/contextual_flow.gd")
const Competition = preload("res://ui/immersive08/competition_canvas.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_RENCONTRE_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 90000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.find_child(id, true, false) as Control
func texte(id: String) -> String:
	var n := found(id)
	return str(n.get("text")) if n != null else ""
func command(id: String, payload: Dictionary = {}) -> bool:
	var accepted: bool = app._command(id, payload)
	await wait_worker()
	check(accepted and app.bridge.last_response_ok, "Commande " + id + " · " + str(app.last_error))
	return accepted and app.bridge.last_response_ok

func taille(voulue: Vector2i) -> void:
	for essai in 3:
		root.size = voulue
		DisplayServer.window_set_size(voulue)
		await settle(6)
		if root.size == voulue: break
	app._render()
	await settle(10)

func coupes(racine: Node) -> Array:
	var sortie: Array = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty() or l.autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append(l.text)
	return sortie

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(20)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(captures)
	root.get_texture().get_image().save_png(captures.path_join("rencontre-%s-%d.png" % [nom, root.size.x]))

## La page et la fenêtre dépendent de l'écran d'où l'on vient : ici, toujours depuis Compétitions.
func lien(id: String) -> void:
	if app.route != "Classements" or app.management_ui.has("competition_page"):
		app.management_ui.erase("competition_page")
		app._navigate("Classements")
		await settle(10)
	check(Competition.open_target(app, "fixture", id), "Rencontre ouvrable · " + id)

## Match joué : la fenêtre de détail (#1704) se pose sur Compétitions, à la place de la page d'avant-match.
func ouvrir_jouee(id: String) -> bool:
	await lien(id)
	await settle(12)
	var ouverte := found("CompetitionFixtureDetails") != null and found("RencontreScore") != null
	check(ouverte and found("CompetitionRencontre") == null, "Match joué : fenêtre de détail · " + id)
	return ouverte

func tailles_fenetre(etat: String) -> void:
	for voulue: Vector2i in TAILLES:
		await taille(voulue)
		var ou := "%s %d" % [etat, voulue.x]
		for id: String in ["CompetitionFixtureDetails", "RencontreScore", "CompetitionPageBack"]:
			check(found(id) != null and found(id).is_visible_in_tree(), ou + " : présent " + id)
		# Victoire, nul ou défaite : seulement pour un match de notre club.
		check((found("CompetitionFixtureResult") != null) == (etat == "jouee"), ou + " : pastille de résultat")
		check(found("CompetitionFixturePrepare") == null, ou + " : absent CompetitionFixturePrepare")
		await capture(etat)

## Ouvre la page par le lien commun du jeu et attend la lecture moteur.
func ouvrir(id: String) -> bool:
	await lien(id)
	await settle(10)
	var until := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < until and (found("FixtureLists") == null or not found("FixtureLists").get_meta("charge", false)): await process_frame
	await settle(6)
	var charge := found("FixtureLists") != null and bool(found("FixtureLists").get_meta("charge", false))
	check(charge, "Lecture match_sheet reçue · " + id)
	check(not app.waiting, "La lecture n'occupe pas le jeu · " + id)
	return charge

## Contrôles communs puis captures aux trois tailles.
func tailles(etat: String, attendus: Array, absents: Array) -> void:
	for voulue: Vector2i in TAILLES:
		await taille(voulue)
		var ou := "%s %d" % [etat, voulue.x]
		for id: String in attendus: check(found(id) != null and found(id).is_visible_in_tree(), ou + " : présent " + id)
		for id: String in absents: check(found(id) == null, ou + " : absent " + id)
		check(app.body.get_combined_minimum_size().y <= app.body_scroll.size.y + 1.0, ou + " : sans défilement (%d > %d)" % [app.body.get_combined_minimum_size().y, app.body_scroll.size.y])
		var page := found("CompetitionRencontre")
		if page == null: continue
		var hote := page.get_parent()
		check(coupes(hote).is_empty(), ou + " : sans texte coupé (%s)" % str(coupes(hote)))
		var bas := float(root.size.y)
		for id: String in ["FixtureHeadToHead", "FixtureKeyPlayers", "FixtureStatistics"]:
			var panneau := found(id)
			if panneau == null: continue
			for enfant: Node in panneau.get_children():
				var c := enfant as Control
				if c == null or not c.is_visible_in_tree(): continue
				check(c.get_global_rect().end.y <= panneau.get_global_rect().end.y + 1.0, ou + " : " + id + " ne déborde pas (" + str(c.name) + ")")
			check(panneau.get_global_rect().end.y <= bas, ou + " : " + id + " visible en entier")
		await capture(etat)

## Résultat entre deux autres clubs (seules leurs rencontres jouées sont publiées au modèle).
func autre_rencontre() -> String:
	var nous: int = int(app.model.club.id)
	for resultat: Dictionary in app.model.get("history", []):
		if resultat.get("pair", []).any(func(id: Variant): return int(id) == nous): continue
		var id := str(resultat.get("fixtureId", ""))
		if not Competition.Socle._target_fixture(app, id).is_empty(): return id
	return ""

## Notre prochaine rencontre au calendrier (`model.next` n'a pas d'identifiant).
func prochaine() -> String:
	for f: Dictionary in app.model.get("calendar", []):
		if not f.get("played", false): return str(f.get("id", ""))
	return ""

func jouer_le_match() -> bool:
	if not await Flow.prepare_match_day(app, self, check): return false
	if not await command("auto_lineup"): return false
	var semaine: int = int(app.model.meta.week)
	if not await command("begin_match"): return false
	await Flow.skip_talk(app, self, "pre", check)
	if not await command("delegate"): return false
	if app.model.get("clubLife", {}).get("matchTalks", {}).get("scene") is Dictionary:
		await Flow.skip_talk(app, self, "post", check)
	elif app.model.get("live") is Dictionary and not await command("finish_round"): return false
	if not await Flow.settle_club_meetings(app, self, check): return false
	return await Flow.finish_match_week(app, self, check, semaine)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 60000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	if not await command("new_career", {"mode": "world-champ", "club": 29, "start": "veille"}): return fin()
	await Flow.settle_club_meetings(app, self, check)
	await wait_worker()
	app.coach.close()
	if app.coach.profile != null: app.coach.profile.data.enabled = false
	await taille(TAILLES[0])
	await taille(Vector2i(1920, 1080))

	var suivant := prochaine()
	check(not suivant.is_empty(), "Prochain match connu")
	var semaine: int = int(app.model.meta.week)
	var jour := str(app.model.meta.get("calendarToday", ""))
	if await ouvrir(suivant):
		await tailles("premiere-journee", ["CompetitionFixtureDetails", "FixtureClub_home", "FixtureClub_away", "CompetitionFixtureStatus", "CompetitionFixturePrepare", "FixtureOpponentFile", "FixtureStandings", "FixtureCalendar", "FixtureHeadToHead", "FixtureKeyPlayers", "FixturePlayer_0_0", "FixturePlayer_1_0", "CompetitionPageBack"], ["FixtureStatistics", "CompetitionFixtureResult"])
		check(found("FormEmpty_0") != null, "1re journée : cases de forme vides")
		var place := found("CompetitionPlace")
		var calendrier := found("CompetitionCalendarPreview")
		check(found("FixtureStandingsExtract") == null and calendrier.get_global_rect().position.y - place.get_global_rect().end.y < 40.0, "1re journée : pas de vide sous « Ta place »")
		check(found("FixtureWeather") != null and found("FixtureReferee") != null, "Veille du match : météo et arbitre annoncés")
		await taille(Vector2i(1920, 1080))
		for id: String in ["FixtureClub_home", "FixtureClub_away"]: check(found(id).get_meta("entity_kind", "") == "club", "Blason et nom ouvrent le club · " + id)
		check(found("FixturePlayerLink_0_0").get_meta("entity_kind", "") == "player", "Une ligne de joueur ouvre sa fiche")
		(found("FixtureClub_away") as Button).pressed.emit()
		await settle(12)
		check(found("CompetitionRencontre") == null, "Le nom adverse mène à une autre page")
	check(int(app.model.meta.week) == semaine and str(app.model.meta.get("calendarToday", "")) == jour, "Lecture seule : date inchangée")

	await taille(Vector2i(1920, 1080))
	app._navigate("Bureau")
	await settle()
	if not await jouer_le_match(): return fin()

	if await ouvrir_jouee(suivant):
		await tailles_fenetre("jouee")

	var jouee_ailleurs := autre_rencontre()
	check(not jouee_ailleurs.is_empty(), "Rencontre jouée entre deux autres clubs")
	if not jouee_ailleurs.is_empty() and await ouvrir_jouee(jouee_ailleurs):
		await tailles_fenetre("autres-jouee")

	await au_dela_de_la_premiere_journee()
	var apres := prochaine()
	if not apres.is_empty() and apres != suivant and await ouvrir(apres):
		await tailles("deuxieme-journee", ["FixtureHeadToHead", "FixtureKeyPlayers", "FixtureForm_home", "FixtureForm_away"], ["FixtureStatistics"])
	fin()

## Résultat d'un autre club au-delà de la 1re journée (sans libellé dans l'historique) : la pastille, le fil et
## l'en-tête disent la même journée, et l'en-tête la compétition du match, pas la dernière consultée.
func au_dela_de_la_premiere_journee() -> void:
	var nous: int = int(app.model.club.id)
	var resultat: Dictionary = {}
	for r: Dictionary in app.model.get("history", []):
		if int(r.get("competitionRound", 0)) < 1 or r.get("phase") != "league": continue
		if r.get("pair", []).any(func(id: Variant): return int(id) == nous): continue
		resultat = r
		break
	check(not resultat.is_empty(), "Résultat d'historique au-delà de la J1")
	if resultat.is_empty(): return
	var journee := int(resultat.competitionRound) + 1
	var competition := str(resultat.competitionId)
	var attendue: Dictionary = {}
	var autre := ""
	for division: Dictionary in app.model.get("leagues", []):
		if str(division.id) == competition: attendue = division
		else: autre = str(division.id)
	app.table_division = autre
	await taille(Vector2i(1920, 1080))
	if not await ouvrir_jouee(str(resultat.fixtureId)): return
	var phase := texte("RencontrePhase")
	check(str(journee) in phase, "Fenêtre : journée %d (%s)" % [journee, phase])
	var nom := texte("RencontreCompetition")
	check(not nom.is_empty() and not attendue.is_empty(), "Fenêtre : compétition du match (%s)" % nom)
	await tailles_fenetre("autres-j%d" % journee)

func fin() -> void:
	print("RENCONTRE %d controles, %d echec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
