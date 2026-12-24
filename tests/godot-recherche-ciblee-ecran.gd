extends SceneTree
## « Recherche ciblée » en fenêtre dessinée (maquette C choisie par Léo le 08/12/2026), carrière Monde, vrai jeu :
## terrain en ronds, échelles de lettres, curseurs (clic et tiré), vignettes des recruteurs avec visage, envoi.
const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_RECHERCHE_CAPTURES")
var taille := Vector2i(1920, 1080)

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 10) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 120000) -> void:
	await settle(2)
	var until := Time.get_ticks_msec() + limit_ms
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func fenetre() -> Control: return app.find_child("RechercheCibleeFenetre", true, false) as Control
func trouve(id: String) -> Control:
	var f := fenetre()
	return f.find_child(id, true, false) as Control if f != null else null
func presser(id: String) -> void:
	var b := trouve(id) as Button
	check(b != null and not b.disabled, "Bouton disponible · " + id)
	if b != null: b.pressed.emit()
	await settle()
func etat() -> Dictionary: return app.management_ui.recherche_ciblee
func appliquer_taille() -> void:
	root.mode = Window.MODE_WINDOWED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.borderless = true
	root.size = taille
	DisplayServer.window_set_size(taille)
	await create_timer(0.5).timeout
func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(30)
	await create_timer(1.5).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("%s-%d.png" % [nom, taille.x]))

func souris(point: Vector2, appuye: Variant = null) -> void:
	var ev: InputEventMouse
	if appuye == null:
		var m := InputEventMouseMotion.new()
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		m.relative = Vector2(4, 0)
		ev = m
	else:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = appuye
		ev = b
	ev.position = point
	ev.global_position = point
	# Sans fenêtre (CI), la souris poussée n'atteint pas la piste : l'événement lui est donné directement.
	if DisplayServer.get_name() == "headless":
		var piste := trouve("RechercheCurseur_indemnite") as Control
		ev.position = point - piste.get_global_rect().position
		piste.gui_input.emit(ev)
	else: root.push_input(ev, true)
	await settle(2)

## Tous les éléments cliquables tiennent dans le panneau.
func dans_le_panneau(nom: String) -> void:
	var panneau := trouve("RechercheCibleeFenetrePanneau")
	var cadre := panneau.get_global_rect().grow(1.0)
	var ecran := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0)
	check(ecran.encloses(panneau.get_global_rect()), "%s · panneau dans l'écran %s" % [nom, panneau.get_global_rect()])
	for b: Button in panneau.find_children("Recherche*", "Button", true, false):
		if str(b.name).begins_with("RecherchePisteOuvrir") or str(b.name).begins_with("RechercheDossier"): continue
		check(cadre.encloses(b.get_global_rect()), "%s · %s sort du panneau %s" % [nom, b.name, b.get_global_rect()])

func run() -> void:
	var voulu := OS.get_environment("CD_RECHERCHE_TAILLE").split("x")
	if voulu.size() == 2: taille = Vector2i(int(voulu[0]), int(voulu[1]))
	await appliquer_taille()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	await wait_worker()
	await appliquer_taille()
	check(app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_RECHERCHE_EXPORT_LU"))}), "Carrière importée")
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	app.coach.close()
	# Le Recrutement s'ouvre sur la Base des joueurs : la fenêtre ciblée s'ouvre depuis le tableau.
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(20)
	var ouvrir := app.find_child("RechercheCibleeOuvrir", true, false) as Button
	check(ouvrir != null, "Entrée Recherche ciblée au Recrutement")
	ouvrir.pressed.emit()
	await settle(20)
	await presser("RecherchePosteChoisir_8")
	check(int(etat().poste) == 8 and (trouve("RechercheProfil") != null), "Centre choisi sur le terrain, profil en tête")
	await presser("RechercheCritere_note_lChoisir_0")
	check(int(etat().note_l) == -1, "Échelle de note : tout niveau")
	var connus: int = app.model.clubLife.rechercheCiblee.connus.size()
	var lignes: int = fenetre().find_children("RecherchePiste_*", "Panel", true, false).filter(func(n: Node): return not n.is_queued_for_deletion()).size()
	print("RECHERCHE connus=%d lignes=%d" % [connus, lignes])
	check(lignes > 0, "Joueurs observés listés")
	await presser("RechercheRoleChoisir_1")
	check(not str(etat().role).is_empty(), "Rôle choisi")
	dans_le_panneau("Ouverture")
	# Les lettres sont au milieu de leur rond, la valeur du curseur au bout de sa piste.
	for i in 11:
		var lettre := trouve("RecherchePosteNous_%d" % i) as Control
		if lettre != null: check(absf(lettre.get_global_rect().get_center().x - (trouve("RecherchePoste_%d" % i) as Control).get_global_rect().get_center().x) < 2.0, "Lettre centrée dans le poste %d" % i)
	var valeur := (trouve("RechercheValeur_indemnite") as Control).get_global_rect().end.x
	check(absf(valeur - (trouve("RechercheCurseur_indemnite") as Control).get_global_rect().end.x) < 2.0, "Valeur de l'indemnité au bout de la piste")
	await capture("recherche")
	await presser("RechercheCritere_note_lChoisir_3")
	check(int(etat().note_l) == 10 and not bool(trouve("RechercheCritere_note_l_2").get_meta("couvert")) and bool(trouve("RechercheCritere_note_l_4").get_meta("couvert")), "Échelle : au moins B, marches du dessous éteintes")
	await presser("RechercheCritere_pot_lChoisir_2")
	check(int(etat().pot_l) == 7, "Échelle de potentiel")
	await presser("RechercheCritere_ageChoisir_2")
	check(int(etat().age) == 2 and bool((trouve("RechercheCritere_ageChoisir_2") as Button).get_meta("retenu")), "Curseur d'âge : 21-26")
	await presser("RechercheCritere_indemniteChoisir_1")
	check(int(etat().indemnite) == 1, "Curseur d'indemnité : 100 k€")
	var piste := trouve("RechercheCurseur_indemnite")
	var r := piste.get_global_rect()
	await souris(Vector2(r.position.x + r.size.x * .26, r.get_center().y), true)
	await souris(Vector2(r.position.x + r.size.x * .6, r.get_center().y))
	await souris(Vector2(r.end.x - 4, r.get_center().y))
	await souris(Vector2(r.end.x - 4, r.get_center().y), false)
	await settle(10)
	check(int(etat().indemnite) == 4, "Curseur tiré jusqu'au bout : sans limite (%d)" % int(etat().indemnite))
	var gens: int = app.model.clubLife.rechercheCiblee.recruteurs.size()
	check(trouve("RechercheVisage_0") != null, "Recruteur en vignette avec visage")
	if gens > 1:
		await presser("RechercheRecruteurChoisir_1")
		check((etat().recruteurs as Array).size() == 2, "Deux recruteurs affectés")
	await presser("RecherchePrioriteChoisir_continue")
	check(str(etat().priorite) == "continue", "Priorité continue")
	await presser("RechercheLancer")
	await wait_worker()
	await settle(20)
	check(app.bridge.last_response_ok and fenetre() != null, "Mission envoyée, fenêtre restée ouverte")
	check(trouve("RechercheEnCours_0") != null and (trouve("RechercheLancer") as Button).disabled, "Recruteur en mission, envoi désarmé")
	dans_le_panneau("Après l'envoi")
	await capture("recherche-envoyee")
	await presser("RechercheRapports")
	check(fenetre() == null or fenetre().is_queued_for_deletion(), "Lien Rapports : la fenêtre se ferme")
	check(int(app.management_ui.market.get("immersive_tab", 0)) == 3, "Onglet des rapports ouvert")

	# Un joueur observé sous contrat ailleurs ouvre son dossier (il ne se passait rien).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(20)
	(app.find_child("RechercheCibleeOuvrir", true, false) as Button).pressed.emit()
	await settle(20)
	for cle in ["note_l", "pot_l"]: etat()[cle] = -1
	etat().age = 0
	etat().indemnite = 4
	await presser("RecherchePosteChoisir_8")
	await presser("RechercheDossier_0")
	await settle(30)
	var pages: Script = load("res://ui/immersive08/recruitment_pages.gd")
	check(pages.actuelle(app) == "dossier" or app.route == "Effectif", "« Dossier » ouvre le joueur (%s)" % pages.actuelle(app))
	print("RECHERCHE ECRAN %d controles, %d echec(s)" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(1 if not failures.is_empty() else 0)
