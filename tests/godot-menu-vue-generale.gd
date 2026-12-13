extends SceneTree
# Menu de gauche (demande de Léo, 05/12/2026) : un clic sur une grande catégorie ouvre toujours sa vue générale
# (1er onglet), jamais le dernier consulté, même depuis la même catégorie. Rien ne reste de la visite précédente
# (onglet, sous-vue, fiche, filtre, recherche, défilement) sauf les TRIS du joueur. Un `_navigate` direct (lien ciblé)
# garde sa cible ; Précédent après un clic menu rend l'onglet quitté. Carrière Monde réelle, vrais clics sur le rail.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame
	var until := Time.get_ticks_msec() + 60000
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	for frame in 3: await process_frame

func wait_idle() -> void:
	var until := Time.get_ticks_msec() + 240000
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func nomme(id: String) -> Node:
	return app.find_child(id, true, false)

func press(id: String) -> void:
	var b := nomme(id) as BaseButton
	check(b != null and b.is_visible_in_tree() and not b.disabled, "Bouton « %s » visible et actif" % id)
	if b == null or b.disabled: return
	b.pressed.emit()
	await settle()

func close_gabi() -> void:
	var coach: Variant = app.get("coach")
	if not is_instance_valid(coach): return
	if coach.has_method("fermer_bulle"): coach.fermer_bulle()
	if coach.get("expanded") == true and coach.has_method("close"): coach.close()

# --- Une catégorie : [légende, route d'arrivée, légende d'une autre catégorie, pose, vérification] ---------------------------

func ui() -> Dictionary:
	return app.management_ui

func pose_effectif() -> void:
	ui().roster.merge({"search": "zz", "family": "Avants", "position": "Tous", "contract": "Tous", "scroll": 77, "immersive_tab": 2, "descending": true}, true)
	app.roster_filter = "Avants"
	ui().immersive_player_tab = 3
	ui().profile_scroll = 55
	app.set_meta("immersive08_full_player", true)

func verif_effectif(tag: String) -> void:
	var r: Dictionary = ui().roster
	check(str(r.search) == "" and str(r.family) == "Tous" and int(r.scroll) == 0 and int(r.get("immersive_tab", 0)) == 0, "Effectif %s : recherche, famille, défilement et onglet remis à zéro (%s)" % [tag, str(r)])
	check(bool(r.descending), "Effectif %s : sens du tri gardé" % tag)
	check(app.roster_filter == "Tous" and int(ui().get("immersive_player_tab", 0)) == 0 and int(ui().get("profile_scroll", 0)) == 0 and not bool(app.get_meta("immersive08_full_player", false)), "Effectif %s : fiche fermée, onglet de la fiche à 0" % tag)

func pose_tactique() -> void:
	ui().playbook_tab = 2
	ui().tactics_reading = {"mode": "player", "player_id": "x", "scroll": 9, "focus": ""}
	ui().immersive_training = {"tab": 1, "scroll": 30, "intensite_tri": "nom"}
	ui().candidates_reading = {"key": "age", "descending": true, "hors_feuille": true, "recherche": "ab"}

func verif_tactique(tag: String) -> void:
	check(int(ui().get("playbook_tab", 0)) == 0 and str(ui().get("tactics_reading", {}).get("player_id", "")) == "" and int(ui().get("tactics_reading", {}).get("scroll", 0)) == 0, "Tactique %s : onglet du plan de jeu et lecture remis à zéro" % tag)
	check(int(ui().immersive_training.get("tab", 0)) == 0 and int(ui().immersive_training.get("scroll", 0)) == 0, "Tactique %s : entraînement à son onglet 0" % tag)
	check(str(ui().immersive_training.get("intensite_tri", "")) == "nom", "Tactique %s : tri d'intensité gardé" % tag)
	var c: Dictionary = ui().candidates_reading
	check(str(c.recherche) == "" and not bool(c.hors_feuille) and str(c.key) == "age" and bool(c.descending), "Tactique %s : recherche et hors-feuille remis à zéro, tri gardé" % tag)

func pose_recrutement() -> void:
	ui().market.merge({"search": "qq", "position": "Tous", "followed": true, "scroll": 66, "immersive_tab": 2, "sort": "Poste", "descending": true}, true)
	ui().market_tab = 1

func verif_recrutement(tag: String) -> void:
	var r: Dictionary = ui().market
	check(str(r.search) == "" and not bool(r.followed) and int(r.scroll) == 0 and int(r.get("immersive_tab", 0)) == 0 and not ui().has("market_tab"), "Recrutement %s : recherche, filtre, défilement, onglet remis à zéro (%s)" % [tag, str(r)])
	check(bool(r.descending), "Recrutement %s : sens du tri gardé" % tag)

func pose_club() -> void:
	ui().immersive08_club_tab = "history"
	ui().club_tab = 1
	ui().immersive08_support_tab = "staff"
	ui().staff = {"scroll": 40, "navigation_id": ""}

func verif_club(tag: String) -> void:
	check(not ui().has("immersive08_club_tab") and not ui().has("club_tab") and not ui().has("immersive08_support_tab") and not ui().has("staff"), "Club %s : onglets et défilement du staff remis à zéro" % tag)

func pose_finances() -> void:
	ui().immersive08_finance_tab = "wages"
	ui().immersive08_finance_page_wages = 2
	ui().immersive08_finance_ledger_selection = "x"
	ui().immersive08_finance_wages_due = true
	ui().finance_wage_scroll = 40
	ui().finance_wage_sort = {"key": "name", "descending": true}

func verif_finances(tag: String) -> void:
	check(str(ui().get("immersive08_finance_tab", "summary")) == "summary" and not ui().has("immersive08_finance_page_wages") and not ui().has("immersive08_finance_ledger_selection") and not bool(ui().get("immersive08_finance_wages_due", false)) and int(ui().get("finance_wage_scroll", 0)) == 0, "Finances %s : onglet, page, sélection, filtre et défilement remis à zéro" % tag)
	check(str(ui().get("finance_wage_sort", {}).get("key", "")) == "name" and bool(ui().finance_wage_sort.descending), "Finances %s : tri des salaires gardé" % tag)

func pose_competitions() -> void:
	if not ui().get("competition") is Dictionary: ui().competition = {}
	ui().competition.merge({"tab": "revue", "calendar_filter": "x"}, true)
	ui().standings_sort = {"key": "name", "desc": true}
	ui().standings_pool_elite = {"page": 3}
	ui().revue = {"vue": "journal", "page": 2, "filtre": "x", "recherche": "zz"}
	for l: Dictionary in app.model.get("leagues", []):
		if str(l.id) != str(app.model.meta.get("leagueId", "")):
			app.table_division = str(l.id)
			break

func verif_competitions(tag: String) -> void:
	check(str(ui().competition.get("tab", "league")) == "league" and not ui().competition.has("calendar_filter"), "Compétitions %s : onglet de la vue par défaut, filtre du calendrier effacé" % tag)
	check(not ui().has("revue") and not ui().has("standings_pool_elite"), "Compétitions %s : revue et pages remises à zéro" % tag)
	check(app.table_division == str(app.model.meta.get("leagueId", app.table_division)), "Compétitions %s : division du club (%s)" % [tag, app.table_division])
	check(str(ui().standings_sort.key) == "name" and bool(ui().standings_sort.desc), "Compétitions %s : tri du classement gardé" % tag)

func pose_formation() -> void:
	ui().immersive_academy = {"club": app.model.get("club", {}).get("id"), "tab": 2, "group": "u18", "table_sort": "note", "table_descending": true, "table_scroll": 50}
	ui().immersive_centre = {"tab": "x", "scroll": {"a": 5}}
	ui().academy_follow_up = {"mode": "autre"}

func verif_formation(tag: String) -> void:
	var a: Dictionary = ui().immersive_academy
	check(int(a.get("tab", 0)) == 0 and not a.has("group") and int(a.get("table_scroll", 0)) == 0, "Formation %s : onglet, groupe et défilement remis à zéro" % tag)
	check(str(a.get("table_sort", "")) == "note" and bool(a.get("table_descending", false)), "Formation %s : tri du tableau gardé" % tag)
	check(not ui().has("immersive_centre") and not ui().has("academy_follow_up"), "Formation %s : Centre et suivi remis à zéro" % tag)

func pose_selections() -> void:
	ui().international_section = "editions"
	ui().international_editions = {"year": 2000, "edition": "x", "mode": 1}
	ui().international_cible = "x"
	ui().selections_liste = {"tri": "nom", "asc": false}

func verif_selections(tag: String) -> void:
	check(str(ui().get("international_section", "")) == "" and str(ui().get("international_editions", {}).get("edition", "")) == "" and int(ui().get("international_editions", {}).get("mode", 0)) == 0 and str(ui().get("international_cible", "")) == "", "Sélections %s : 1er onglet, éditions et cible remis à zéro" % tag)
	check(str(ui().selections_liste.get("tri", "")) == "nom" and not bool(ui().selections_liste.get("asc", true)), "Sélections %s : tri de la liste gardé" % tag)

func pose_reception() -> void:
	ui().reception.merge({"folder": 1, "category": "Staff", "scroll": 88, "oldest_first": true, "activity_filter": "unread"}, true)

func verif_reception(tag: String) -> void:
	var r: Dictionary = ui().reception
	check(int(r.folder) == 0 and str(r.category) == "Tous" and int(r.scroll) == 0 and str(r.activity_filter) == "all", "Réception %s : dossier, catégorie, défilement, filtre remis à zéro (%s)" % [tag, str(r)])
	check(bool(r.oldest_first), "Réception %s : ordre choisi gardé" % tag)

func pose_bureau() -> void:
	ui().profile_scroll = 31

func verif_bureau(tag: String) -> void:
	check(int(ui().get("profile_scroll", 0)) == 0, "Bureau %s : défilement à zéro" % tag)

func cas() -> Array:
	return [
		["Bureau", "Bureau", "Finances", pose_bureau, verif_bureau],
		["Réception", "Réception", "Bureau", pose_reception, verif_reception],
		["Effectif", "Effectif", "Bureau", pose_effectif, verif_effectif],
		["Tactique", "Composition", "Bureau", pose_tactique, verif_tactique],
		["Recrutement", "Recrutement", "Bureau", pose_recrutement, verif_recrutement],
		["Club", "Club", "Bureau", pose_club, verif_club],
		["Finances", "Finances", "Bureau", pose_finances, verif_finances],
		["Compétitions", "Classements", "Bureau", pose_competitions, verif_competitions],
		["Formation", "Formation", "Bureau", pose_formation, verif_formation],
		["Sélections", "Sélections", "Bureau", pose_selections, verif_selections],
	]

func parcourir() -> void:
	for c: Array in cas():
		if c[0] == "Sélections" and not app.model.get("international") is Dictionary: continue
		# Ailleurs : l'état d'une visite précédente reste en mémoire, puis le menu rouvre la vue générale.
		await press("Nav_" + c[2])
		c[3].call()
		close_gabi()
		await press("Nav_" + c[0])
		check(app.route == c[1], "Menu « %s » ouvre %s (%s)" % [c[0], c[1], app.route])
		c[4].call("depuis une autre catégorie")
		# Même catégorie : nouvelle visite posée, puis reclic.
		c[3].call()
		await press("Nav_" + c[0])
		check(app.route == c[1], "Menu « %s » depuis la même catégorie reste sur %s (%s)" % [c[0], c[1], app.route])
		c[4].call("depuis la même catégorie")

func liens_cibles() -> void:
	# Un lien ciblé (appel direct à `_navigate`) garde l'onglet posé.
	app._navigate("Bureau")
	await settle()
	ui().immersive08_finance_tab = "wages"
	app._navigate("Finances")
	await settle()
	check(str(ui().get("immersive08_finance_tab", "")) == "wages", "_navigate direct : l'onglet Finances est gardé")
	# Précédent après un clic menu : l'onglet quitté revient.
	await press("Nav_Club")
	check(app.route == "Club", "Menu Club depuis Finances")
	var retour := nomme("NavigationBack") as BaseButton
	check(retour != null and not retour.disabled, "Précédent disponible")
	if retour != null:
		retour.pressed.emit()
		await settle()
	check(app.route == "Finances" and str(ui().get("immersive08_finance_tab", "")) == "wages", "Précédent après un clic menu rend l'onglet quitté (%s, %s)" % [app.route, str(ui().get("immersive08_finance_tab", ""))])
	# Retour menu : vue générale, y compris depuis l'onglet gardé.
	await press("Nav_Finances")
	check(str(ui().get("immersive08_finance_tab", "summary")) == "summary", "Menu Finances depuis l'onglet Salaires : Synthèse")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	close_gabi()
	app._navigate("Bureau")
	await settle()
	await vrai_onglet()
	await parcourir()
	await liens_cibles()
	print("MENU VUE GENERALE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

## Vrai clic sur un onglet (Contrats de l'Effectif), puis menu : retour à la vue d'ensemble, depuis ailleurs et depuis Effectif.
func vrai_onglet() -> void:
	await press("Nav_Effectif")
	await press("RosterTab2")
	check(int(ui().roster.get("immersive_tab", 0)) == 2, "Clic réel sur l'onglet Contrats de l'Effectif")
	await press("Nav_Bureau")
	await press("Nav_Effectif")
	check(int(ui().roster.get("immersive_tab", 0)) == 0, "Menu Effectif depuis le Bureau : onglet 0 après un clic réel sur Contrats")
	await press("RosterTab2")
	await press("Nav_Effectif")
	check(app.route == "Effectif" and int(ui().roster.get("immersive_tab", 0)) == 0, "Menu Effectif depuis Effectif : onglet 0 après un clic réel sur Contrats")
