extends SceneTree
## Captures et clics de la Cellule médicale et de Formation › Encadrement (scripts/captures-medical-encadrement.cjs).
const Flow = preload("../tests/helpers/contextual_flow.gd")
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
var app: Control
var sortie := OS.get_environment("CD_MEDENC_OUTPUT")
var prises := 0

func _initialize() -> void: call_deferred("run")

func dire(ok: bool, message: String) -> void:
	print("MEDENC-OK : " if ok else "MEDENC-ALERTE : ", message)

func discret(ok: bool, message: String) -> void:
	if not ok: dire(false, message)

func settle(n := 10) -> void:
	for i in n: await process_frame

func attendre() -> void:
	var fin := Time.get_ticks_msec() + 300000
	var calme := 0
	while calme < 6 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting or app.model.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	await settle(6)

func noeud(motif: String) -> Control:
	for n: Node in app.find_children(motif, "", true, false):
		if n is Control and (n as Control).is_visible_in_tree(): return n
	return null

func appuyer(motif: String) -> bool:
	var b := noeud(motif) as BaseButton
	dire(b != null and not b.disabled, "bouton " + motif)
	if b == null or b.disabled: return false
	b.pressed.emit()
	await settle()
	await attendre()
	return true

func gabi() -> void:
	if not is_instance_valid(app.coach): return
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	app.coach.close()
	if app.coach.get("profile") != null: app.coach.profile.data.enabled = false
	if app.coach.get("profile") != null: load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()

func relever(nom: String, racine: Control) -> void:
	for n: Node in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button) or str(c.get("text")).strip_edges().is_empty(): continue
		var reel := c.get_theme_font_size("font_size") * absf(c.get_global_transform_with_canvas().get_scale().y)
		if reel < 11.7: dire(false, "%s %s petit « %s » %.1f" % [nom, root.size, c.text, reel])
		var style := c.get_theme_stylebox("normal")
		var large := c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x + (style.get_minimum_size().x if c is Button else 0.0)
		if large > c.size.x + 1.5: print("MEDENC-COUPE [%s %s] %s « %s » %.0f > %.0f" % [nom, root.size, c.name, c.text, large, c.size.x])

func planche(nom: String, ouvrir: Callable, motif: String) -> void:
	for t: Vector2i in TAILLES:
		DisplayServer.window_set_size(t)
		root.size = t
		await settle(12)
		await ouvrir.call()
		await attendre()
		gabi()
		await settle(40)
		var page := noeud(motif)
		dire(page != null, "%s %s : page" % [nom, t])
		if page != null: relever(nom, page)
		for passe in 2: RenderingServer.force_draw(false)
		if root.get_texture().get_image().save_jpg(sortie.path_join("%s-%d.jpg" % [nom, t.y]), .92) == OK: prises += 1

func rivalites(onglet: int) -> Callable:
	return func():
		app._clear_dialogs()
		app.management_ui["rivalry"] = {"tab": onglet}
		app._navigate("Rivalités")

func archives() -> void:
	app._clear_dialogs()
	app.management_ui.erase("competition_archives")
	app.management_ui.erase("competition_page")
	app.management_ui.competition = {"tab": "league"}
	app._navigate("Classements")
	await settle()
	await appuyer("OpenArchives")

func revue() -> void:
	app._clear_dialogs()
	app.management_ui.erase("competition_page")
	app.management_ui.competition = {"tab": "revue"}
	app._navigate("Classements")

func revue_article() -> void:
	revue()
	await settle()
	await appuyer("RevueUne")

func serie(etat: String) -> void:
	for spec: Array in [["echos", 1], ["palmares", 2], ["carnet", 3]]: await planche("beau2-%s-%s" % [spec[0], etat], rivalites(spec[1]), "CarnetMonde")
	await planche("beau2-archives-" + etat, archives, "SeasonArchives")
	await planche("beau2-revue-" + etat, revue, "CarnetStandings")
	await planche("beau2-revue-article-" + etat, revue_article, "RevueArticle")
	revue()
	await settle()

func clics() -> void:
	await rivalites(1).call()
	await settle()
	await appuyer("RivalryAfficheOuvrir")
	dire(noeud("FenetreRencontrePage") != null, "affiche ouverte")
	load("res://ui/fenetre_rencontre.gd").retirer(app, "FenetreRencontrePage")
	await settle()
	await rivalites(1).call()
	await appuyer("RivalryFirstEchoLien0")
	dire(app.route == "Classements", "championnat depuis les premiers échos")
	await rivalites(2).call()
	await appuyer("RivalryTrophyLien_*")
	dire(app.route == "Classements", "championnat depuis un trophée")
	await rivalites(2).call()
	await appuyer("RivalryOpenSeasonArchives")
	dire(noeud("SeasonArchives") != null, "archives ouvertes")
	revue()
	await settle()
	await appuyer("RevueProgramme0")
	dire(app.route == "Fiche club", "programme, fiche du club " + app.route)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	RenderingServer.render_loop_enabled = false
	await Flow.settle_club_meetings(app, self, discret)
	await attendre()
	dire(not app.model.clubLife.clubWorld.events.is_empty(), "échos en saison")
	await serie("rempli")
	await rivalites(3).call()
	await settle()
	await appuyer("RivalryTerritoryLien_*")
	dire(app.management_ui.rivalry.get("tab") == 0 or app.route == "Classements", "duel depuis le carnet")
	# Saisons closes : données d'affichage seulement (vrais clubs de la carrière, aucun résultat simulé).
	var monde: Dictionary = app.model.clubLife.clubWorld
	var anciennes: Array = monde.archives
	for s in [1, 2]:
		var champions: Array = []
		for l: Dictionary in app.model.leagues:
			if l.get("rows", []).is_empty() == false: champions.append({"leagueId": l.id, "clubId": app.model.club.id if str(l.id) == str(app.model.meta.leagueId) and s == 2 else l.rows[s].id})
		anciennes.append({"season": s, "champions": champions})
		monde.years.push_front({"season": s, "matches": 900 + s, "rivalries": 2 + s, "mostIntense": "%d:%d" % [int(monde.pairs[s].a), int(monde.pairs[s].b)]})
	await planche("beau2-palmares-saisons", rivalites(2), "RivalryArchives")
	# Trois échos seulement.
	monde.events = monde.events.slice(0, 2)
	await planche("beau2-echos-debut", rivalites(1), "RivalryEchoes")
	await Flow.command_wait(app, self, discret, "new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await attendre()
	await Flow.settle_club_meetings(app, self, discret)
	await serie("attente")
	await clics()
	print("MEDENC : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)
