extends SceneTree
## Effectif › Prêts (maquette B, 08/12/2026) : onglet, clubs d'accueil, glisser-déposer, suivi et rappel d'un prêté.
## CD_PRETS_CAPTURES=<dossier> (+ CD_PRETS_TAILLE=LxH) : prets-<ecran>-<L>.png.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Prets = preload("res://ui/immersive08/prets_page.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_PRETS_CAPTURES")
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
	if image != null: image.save_png(captures.path_join("prets-%s-%d.png" % [nom, taille.x]))

func bouge(point: Vector2, avant: Vector2, bouton: bool) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point; move.global_position = point; move.relative = point - avant
	if bouton: move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)
	await process_frame
	await process_frame

func appui(point: Vector2, enfonce: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT; event.pressed = enfonce; event.position = point; event.global_position = point
	root.push_input(event, true)
	await process_frame
	await process_frame

## Glisse de `de` vers `vers` ; `milieu` : capture pendant que la carte survole la cible.
func glisser(de: Vector2, vers: Vector2, milieu: String = "", cible_survolee: Control = null) -> void:
	await bouge(de, de, false)
	await appui(de, true)
	var avant := de
	for k in range(1, 9):
		var point := de.lerp(vers, k / 8.0)
		await bouge(point, avant, true)
		avant = point
	await settle(6)
	check(root.gui_is_dragging(), "Le joueur est tenu")
	if cible_survolee != null: check(bool(cible_survolee.get_meta("depot", false)), "La ligne survolée propose « Lâcher ici »")
	if not milieu.is_empty(): await capture(milieu)
	await appui(vers, false)
	await settle(6)

## Rien ne dépasse de la page ni ne se recouvre entre les deux panneaux.
func tient(quand: String) -> void:
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
	for id: String in ["PretsListe", "PretsClubs", "PretsQuota", "PretsDates", "RosterTab6"]:
		var c := found(id)
		check(c != null and ecran.grow(2).encloses(c.get_global_rect()), "%s : %s à l'écran" % [quand, id])
	var liste := found("PretsListe")
	var clubs := found("PretsClubs")
	if liste != null and clubs != null:
		check(liste.get_global_rect().end.x <= clubs.get_global_rect().position.x, quand + " : les deux panneaux ne se recouvrent pas")
		for rangee: Node in clubs.find_children("PretsClub_*", "", true, false):
			check(clubs.get_global_rect().encloses((rangee as Control).get_global_rect()), "%s : %s dans son panneau" % [quand, rangee.name])
	# Les filtres ne se recouvrent pas (petites fenêtres : police au plancher).
	for groupe: Array in [["PretsListeHors", "PretsListeTous"], ["PretsClubsInteresses", "PretsClubsTous", "PretsDivision_toutes", "PretsDivision_elite", "PretsDivision_accession", "PretsDivision_nationale"]]:
		for i in groupe.size():
			for j in range(i + 1, groupe.size()):
				var a := found(groupe[i])
				var b := found(groupe[j])
				check(a != null and b != null and not a.get_global_rect().intersects(b.get_global_rect()), "%s : %s et %s sans recouvrement" % [quand, groupe[i], groupe[j]])

func onglet() -> void:
	await appliquer_taille()
	app._clear_dialogs()
	app._navigate("Effectif")
	await settle(12)
	await click_id("RosterTab6")
	await wait_worker()
	await settle(30)

func club_ouvert(feuille: Dictionary, joueur: String) -> Control:
	for rangee: Node in found("PretsClubs").find_children("PretsClub_*", "", true, false):
		var id := str(rangee.name).trim_prefix("PretsClub_")
		if feuille.reponses.get(joueur, {}).get(id, {}).get("blocage", "x") == null: return rangee as Control
	return null

func run() -> void:
	var voulu := OS.get_environment("CD_PRETS_TAILLE")
	if voulu.contains("x"): taille = Vector2i(int(voulu.get_slice("x", 0)), int(voulu.get_slice("x", 1)))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await appliquer_taille()
	var export := OS.get_environment("CD_PRETS_EXPORT")
	check(not export.is_empty() and app._command("import", {"text": FileAccess.get_file_as_string(export)}), "Carrière de test importée")
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	app.coach.close()
	var parti := OS.get_environment("CD_PRETS_PARTI")
	if not captures.is_empty():
		await onglet()
		await create_timer(2.5).timeout
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await onglet()
	var feuille: Dictionary = Prets.lue(app)
	check(not feuille.is_empty(), "Clubs d'accueil lus")
	check(found("PretsBadge") != null, "Pastille de l'onglet : un prêt en cours")
	var ariane := found("ImmersiveCrumb2") as Button
	check(ariane != null and ariane.text == "Prêts", "Fil d'Ariane : « Prêts »")
	tient("Écran")
	var prete: Array = feuille.get("prets", [])
	check(prete.size() == 1 and str(prete[0].joueur) == parti, "Le prêté est suivi")
	check(prete.size() == 1 and found("PretsPrete_" + str(prete[0].id)) != null, "Il apparaît chez son club d'accueil")
	await capture("ecran")
	# Un joueur hors des 23 que le club accepte et qui accepte (jamais un temps « doublure » après 23 ans).
	var cible: Control = null
	var joueur := ""
	for p: Dictionary in feuille.joueurs:
		if not bool(p.ok) or int(p.age) > 23 or found("PretsJoueur_" + str(p.id).validate_node_name()) == null: continue
		await click_id("PretsJoueur_" + str(p.id).validate_node_name())
		cible = club_ouvert(feuille, str(p.id))
		if cible != null:
			joueur = str(p.id)
			break
	check(cible != null, "Un joueur affiché et un club qui le prend")
	if cible != null:
		print("INFO glisser ", joueur, " vers ", cible.name)
		var source := found("PretsJoueur_" + joueur.validate_node_name())
		var effectif: int = app.model.squad.size()
		# Lâché hors d'un club : rien ne part.
		await glisser(source.get_global_rect().get_center(), source.get_global_rect().get_center() + Vector2(0, 60))
		await wait_worker()
		check(app.model.squad.size() == effectif, "Lâcher à côté ne prête personne")
		source = found("PretsJoueur_" + joueur.validate_node_name())
		cible = found(str(cible.name))
		var r := cible.get_global_rect()
		await glisser(source.get_global_rect().get_center(), r.position + Vector2(r.size.x * .55, r.size.y * .5), "glisser", cible)
		await wait_worker()
		await settle(10)
		await wait_worker()
		await settle(20)
		check(app.model.squad.size() == effectif - 1, "Le joueur déposé est parti, sans confirmation (%d -> %d)" % [effectif, app.model.squad.size()])
		check(Prets.en_cours(app.model) == 2, "Deux prêts en cours")
		check(found("PretsJoueur_" + joueur.validate_node_name()) == null, "Il n'est plus à prêter")
		feuille = Prets.lue(app)
		check(feuille.get("prets", []).size() == 2, "Suivi à jour")
		tient("Après le prêt")
		await capture("apres")
	if prete.size() == 1:
		var id := str(prete[0].id)
		if found("PretsPrete_" + id) != null:
			# Un clic sur le prêté ouvre sa fiche complète (plus de petite fenêtre), avec ses vraies données.
			await click_id("PretsPrete_" + id)
			await settle(20)
			var page := found("ImmersivePlayerFull")
			check(page != null and str(page.get_meta("fiche_source", "")) == "pret", "La fiche du prêté s'ouvre")
			check(found("PlayerPretCard") != null and found("PretsFenetre") == null, "Carte du prêt dans la fiche, plus de petite fenêtre")
			check(found("PlayerDetailedAttributes") != null, "Qualités, niveau et postes comme les autres joueurs")
			check(found("FicheSuivi") == null, "Pas de « Suivre » sur un de nos joueurs")
			check(found("PlayerCoachNote") == null and found("FullPlayerCompare") == null, "Aucune action d'effectif pour un absent")
			var nom := str(prete[0].nom)
			check(str((found("ProfilePlayerName") as Label).text).to_lower() == nom.to_lower(), "Le nom est celui du prêté")
			var carte := found("PlayerPretCard")
			check(carte != null and Rect2(Vector2.ZERO, Vector2(root.size)).encloses(carte.get_global_rect()) or carte.get_global_rect().position.y < root.size.y, "La carte du prêt commence à l'écran")
			await capture("fiche")
			# Autant d'onglets utiles que pour un joueur du club : Performances et Contrat, avec les vraies données.
			check(found("PlayerOriginFact") != null and found("PlayerAgeFact") != null, "Identité du prêté : pays et âge sous le nom")
			var visage_fiche := str(load("res://ui/immersive08/fiche_page.gd").actuelle(app).get("joueur", {}).get("appearanceId", ""))
			var connu: Dictionary = (prete[0].get("fiche", {}) as Dictionary)
			check(bool((connu.get("knowledge", {}) as Dictionary).get("owned", false)), "Le prêté reste connu comme le nôtre (Niveau et potentiel du club)")
			var potentiel_pret := str(connu.get("potentialRange", ""))
			print("INFO visage fiche du prêté ", visage_fiche, " · feuille ", str(prete[0].get("fiche", {}).get("appearanceId", "")))
			check(found("FullPlayerTab2") != null and found("FullPlayerTab3") != null, "Onglets Performances et Contrat")
			await click_id("FullPlayerTab3")
			await settle(15)
			check(found("PlayerPretContrat") != null and found("PretsContratLigne1") != null, "Onglet Contrat du prêté")
			await capture("contrat")
			await click_id("FullPlayerTab2")
			await settle(15)
			check(found("PlayerPretChez") != null and found("PlayerPretSaison") != null and found("PretsMatchs") != null, "Onglet Performances du prêté")
			await capture("performances")
			await click_id("FullPlayerTab0")
			await settle(10)
			# Échap revient aux prêts, d'où l'on vient.
			await touche(KEY_ESCAPE)
			await settle(15)
			check(found("PretsListe") != null and found("ImmersivePlayerFull") == null, "Échap ramène aux prêts")
			await click_id("PretsPrete_" + id)
			await settle(20)
			check(found("PlayerBackToSquad") != null, "Bouton Retour sur la fiche")
			await click_id("PlayerBackToSquad")
			await settle(15)
			check(found("PretsListe") != null, "Retour ramène aux prêts")
			await click_id("PretsPrete_" + id)
			await settle(20)
			var rappel := found("PretsRappeler")
			if bool(prete[0].rappelable):
				check(rappel != null, "Bouton de rappel quand la clause existe")
				var avant: int = app.model.squad.size()
				await click_id("PretsRappeler")
				await wait_worker()
				await settle(20)
				await wait_worker()
				check(app.model.squad.size() == avant + 1, "Rappelé en un clic")
				var rappele_face: Dictionary = {}
				for p: Variant in app.model.squad:
					if str(p.id) == str(prete[0].joueur): rappele_face = p
				print("INFO visage effectif ", str(rappele_face.get("appearanceId", "")))
				check(str(rappele_face.get("appearanceId", "")) == visage_fiche, "Même visage sur la fiche du prêté et sur celle de l'effectif")
				check(potentiel_pret.is_empty() or potentiel_pret == str(rappele_face.get("potentialRange", "")), "Même potentiel prêté et rappelé (%s / %s)" % [potentiel_pret, str(rappele_face.get("potentialRange", ""))])
				# Rappelé : « Le renvoyer là-bas » sur sa fiche d'effectif quand le prêt le permet, et il repart en un clic.
				await settle(20)
				await wait_worker()
				await settle(20)
				var rappeles: Array = Prets.lue(app).get("prets", [])
				if rappeles.any(func(x: Dictionary) -> bool: return bool(x.get("renvoyable", false))):
					check(found("FicheRenvoyer") != null, "« Le renvoyer là-bas » sur la fiche du rappelé")
					if found("FicheRenvoyer") != null:
						await click_id("FicheRenvoyer")
						await wait_worker()
						await settle(20)
						await wait_worker()
						check(app.model.squad.size() == avant, "Renvoyé en un clic")
			else:
				check(rappel == null and found("PretsSansRetour") != null, "Sans clause : pas de bouton, la raison en pastille")
				check(not str(prete[0].get("raison", "")).is_empty(), "La raison du refus de rappel vient du moteur")
	# Fiche d'un professionnel, « Disponibilité » → « Prêt » : mène ici, joueur choisi, au lieu d'un faux refus (saison jouée du 27/12/2026).
	var pros: Array = Prets.lue(app).get("joueurs", []).filter(func(p: Dictionary) -> bool: return bool(p.ok) and int(p.age) >= 24)
	check(not pros.is_empty(), "Un professionnel prêtable")
	if not pros.is_empty():
		var pro := str(pros[0].id)
		app.selected_player = pro
		app.set_meta("immersive08_full_player", true)
		app._render()
		await settle(20)
		var fiche_pro: Dictionary = {}
		for p: Dictionary in app.model.squad:
			if str(p.id) == pro: fiche_pro = p
		load("res://ui/negociation_agent.gd").ouvrir_disponibilite(found("ImmersivePlayerFull"), app, fiche_pro)
		await settle(20)
		check(found("NegoDispoChoix_pret") != null and found("NegoDispoBloque_pret") == null, "« Prêt » proposé pour un professionnel")
		await capture("disponibilite")
		await click_id("NegoDispoChoixLien_pret")
		await settle(20)
		await wait_worker()
		check(found("PretsListe") != null and str(app.management_ui.roster.pret_joueur) == pro, "« Prêt » ouvre Effectif › Prêts, joueur choisi (page %s, choisi %s, attendu %s)" % [str(found("PretsListe") != null), str(app.management_ui.roster.pret_joueur), pro])
	# Trois des nôtres dans le même club : tous cliquables, et ce club reste en première page pour chaque joueur.
	await onglet()
	var vue: Dictionary = Prets.lue(app)
	var suivis: Array = vue.get("prets", [])
	if suivis.is_empty():
		check(false, "Un prêt en cours pour le cas « trois chez eux »")
	else:
		var modele: Dictionary = suivis[0]
		for n in 2:
			var copie := modele.duplicate(true)
			copie.id = "copie-%d" % n
			suivis.append(copie)
		app._render(false)
		await settle(12)
		var ids: Array = [str(modele.id), "copie-0", "copie-1"]
		var vus := 0
		for id: String in ids:
			var b := found("PretsPrete_" + id)
			if b != null and Rect2(Vector2.ZERO, Vector2(root.size)).encloses(b.get_global_rect()): vus += 1
		check(vus == 3, "Trois prêtés du même club à l'écran (%d)" % vus)
		await capture("trois")
		var absents := 0
		var essayes := 0
		for p: Dictionary in vue.joueurs:
			if essayes >= 8 or found("PretsJoueur_" + str(p.id).validate_node_name()) == null: continue
			essayes += 1
			await click_id("PretsJoueur_" + str(p.id).validate_node_name())
			if found("PretsPrete_" + str(modele.id)) == null: absents += 1
		check(absents == 0, "Le suivi reste en première page quel que soit le joueur choisi (%d absences)" % absents)
	print("PRETS %d controles, %d echec" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
