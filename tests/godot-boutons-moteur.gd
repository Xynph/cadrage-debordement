extends SceneTree
## Boutons des commandes du moteur : rôle du joueur, liste et offres de prêt, jeune rendu au centre, joueur qui veut partir.
## CD_BOUTONS_CAPTURES=<dossier> (+ CD_BOUTONS_TAILLE=LxH) : boutons-<ecran>-<L>.png.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Prets = preload("res://ui/immersive08/prets_page.gd")
const FicheRoles = preload("res://ui/immersive08/fiche_roles.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_BOUTONS_CAPTURES")
var taille := Vector2i(1920, 1080)

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func touche(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	await settle()
func found(id: String) -> Control: return app.find_child(id, true, false) as Control
func click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new(); move.position = point; move.global_position = point
	Input.parse_input_event(move); await process_frame
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new(); event.button_index = MOUSE_BUTTON_LEFT; event.pressed = down; event.position = point; event.global_position = point
		Input.parse_input_event(event); await process_frame
	await settle()
func click_id(id: String) -> bool:
	var control := found(id)
	check(control != null and control.is_visible_in_tree(), "Présent et visible · " + id)
	if control == null: return false
	await click(control.get_global_rect().get_center())
	return true

func appliquer_taille() -> void:
	# Sans écran (CI) : fenêtre de la même taille, sinon les clics et le glisser tombent hors de la page.
	if captures.is_empty():
		if root.size != taille:
			root.size = taille
			await settle(8)
		return
	if Vector2i(root.get_texture().get_size()) == taille: return
	root.mode = Window.MODE_WINDOWED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.borderless = true
	root.size = taille
	DisplayServer.window_set_size(taille)
	await create_timer(0.5).timeout

func capture(nom: String) -> void:
	if captures.is_empty(): return
	await appliquer_taille()
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(20)
	await create_timer(1.0).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("boutons-%s-%d.png" % [nom, taille.x]))

func ouvrir_fiche(id: String) -> Control:
	app._clear_dialogs()
	app.navigation_controller.open_entity({"kind": "player", "id": id})
	await settle(25)
	await wait_worker()
	await settle(15)
	return found("ImmersivePlayerFull")

func joueur(id: String) -> Dictionary:
	for p: Variant in app.model.get("squad", []):
		if str(p.get("id", "")) == id: return p
	return {}

func prets() -> void:
	app._clear_dialogs()
	app._navigate("Effectif")
	await settle(12)
	await click_id("RosterTab6")
	await wait_worker()
	await settle(30)

## 12 px réels au moins, dans l'écran, sans recouvrir les voisins.
func lisible(id: String, voisins: Array = []) -> void:
	var b := found(id) as Button
	check(b != null, "Présent · " + id)
	if b == null: return
	check(b.get_theme_font_size("font_size") >= 12, id + " : texte de 12 px au moins")
	check(Rect2(Vector2.ZERO, Vector2(root.size)).grow(2).encloses(b.get_global_rect()), id + " à l'écran")
	check(b.tooltip_text.is_empty(), id + " : pas de bulle")
	for v: String in voisins:
		var autre := found(v)
		check(autre == null or not autre.get_global_rect().intersects(b.get_global_rect()), "%s et %s sans recouvrement %s %s" % [id, v, b.get_global_rect(), autre.get_global_rect() if autre != null else ""])

func run() -> void:
	var voulu := OS.get_environment("CD_BOUTONS_TAILLE")
	if voulu.contains("x"): taille = Vector2i(int(voulu.get_slice("x", 0)), int(voulu.get_slice("x", 1)))
	var cas: Dictionary = JSON.parse_string(OS.get_environment("CD_BOUTONS_CAS"))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await appliquer_taille()
	check(app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_BOUTONS_EXPORT"))}), "Carrière importée")
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	app.coach.close()
	await appliquer_taille()
	# --- Jeune appelé : rendu au centre (d'abord : la feuille le rendrait plus tard) ---
	check(bool(joueur(str(cas.jeune)).get("calledUp", false)), "Le jeune appelé est dans l'effectif")
	await ouvrir_fiche(str(cas.jeune))
	lisible("FicheRendreCentre", ["FicheSuivi"])
	await capture("jeune")
	await click_id("FicheRendreCentre")
	await wait_worker()
	await settle(20)
	check(joueur(str(cas.jeune)).is_empty(), "Le jeune est rendu au centre")
	check(found("ImmersivePlayerFull") == null and found("RosterTab6") != null, "Retour à la liste de l'effectif")
	# --- Rôle du joueur ---
	var cible := {}
	for p: Dictionary in app.model.squad:
		var nc: Variant = p.get("niveauCalcule")
		if nc is Dictionary and str(p.id) != str(cas.part) and not bool(p.get("calledUp", false)):
			cible = p
			break
	check(not cible.is_empty(), "Un joueur au Niveau connu")
	await ouvrir_fiche(str(cible.id))
	if found("PlayerRoleChoisi") == null:
		await click_id("FullPlayerTab0")
		await settle(15)
	var sien := str(cible.niveauCalcule.role)
	check(found("PlayerRole_" + sien) != null, "Son rôle est listé")
	check(found("PlayerRoleDonner") == null, "Son rôle actuel : rien à donner")
	var famille := str(FicheRoles.role(sien)[1])
	var autre := ""
	for r: Array in FicheRoles.roles_famille(famille):
		if r[0] != sien and found("PlayerRole_" + str(r[0])) != null: autre = str(r[0])
	await click_id("PlayerRole_" + autre)
	await settle(12)
	lisible("PlayerRoleDonner", ["PlayerLearnPosition", "PlayerRolePitch", "PlayerRoleChoisi"])
	await capture("role")
	await click_id("PlayerRoleDonner")
	await wait_worker()
	await settle(15)
	var apres := joueur(str(cible.id))
	check(str(apres.get("roleId", "")) == autre and str(apres.niveauCalcule.role) == autre, "Rôle enregistré et Niveau montré à ce rôle")
	check(is_equal_approx(float(apres.niveauCalcule.niveau), float(apres.niveauCalcule.roles[autre])), "Une seule note : celle du rôle")
	check(found("PlayerRoleDonner") == null, "Le bouton disparaît une fois le rôle donné")
	# --- Demande de départ ---
	var part := joueur(str(cas.part))
	check(str(part.get("tempsJeu", {}).get("depart", "")) == "demande", "Demande de départ projetée")
	check(not bool(part.renewal.available), "Pas de prolongation")
	await ouvrir_fiche(str(cas.part))
	await click_id("FullPlayerTab3")
	await settle(15)
	var humeur := found("TempsJeuHumeur")
	check(humeur != null and humeur.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains("VEUT PARTIR")), "Onglet Contrat : « Veut partir »")
	await capture("depart")
	# --- Prêts : liste et offres ---
	await prets()
	var nom := "PretsJoueur_" + str(cas.accepter).validate_node_name()
	check(found(nom) != null, "Un joueur qui a une offre est en première page")
	await click_id(nom)
	lisible("PretsLister", ["PretsClubsTous", "PretsClubsInteresses", "PretsDivision_toutes"])
	lisible("PretsAccepter", ["PretsRefuser"])
	lisible("PretsRefuser")
	await capture("offre")
	var effectif: int = app.model.squad.size()
	await click_id("PretsAccepter")
	await wait_worker()
	await settle(25)
	await wait_worker()
	check(app.model.squad.size() == effectif - 1 and joueur(str(cas.accepter)).is_empty(), "Offre acceptée : il part")
	await click_id("PretsJoueur_" + str(cas.refuser).validate_node_name())
	var avant: int = Prets.lue(app).get("offres", []).filter(func(o: Dictionary) -> bool: return str(o.joueur) == str(cas.refuser)).size()
	await click_id("PretsRefuser")
	await wait_worker()
	await settle(25)
	await wait_worker()
	check(Prets.lue(app).get("offres", []).filter(func(o: Dictionary) -> bool: return str(o.joueur) == str(cas.refuser)).size() == avant - 1, "Offre refusée : elle disparaît")
	await click_id("PretsJoueur_" + str(cas.refuser).validate_node_name())
	check(str(cas.refuser) in (Prets.lue(app).get("proposes", []) as Array), "Il est sur la liste")
	await click_id("PretsLister")
	await wait_worker()
	await settle(25)
	await wait_worker()
	check(not str(cas.refuser) in (Prets.lue(app).get("proposes", []) as Array), "Retiré de la liste en un clic")
	await capture("liste")
	print("BOUTONS %d controles, %d echec" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
