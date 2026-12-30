extends SceneTree
## Négociation salariale « donnant-donnant » (profil préparé par tests/godot-nego-donnant.cjs, vrai moteur) : prolongation
## (jeton donné contre une baisse, question, signature, clauses sur le contrat), joueur libre (rupture) ; à 1280, 1920 et
## 2560 : blocs dans la fenêtre, aucun texte coupé, aucune commande l'une sur l'autre.
var app: Control
var sortie := OS.get_environment("CD_NEGO_DONNANT_OUTPUT")
var prolonge := OS.get_environment("CD_NEGO_DONNANT_PROLONGE")
var libre := OS.get_environment("CD_NEGO_DONNANT_LIBRE")
var echecs: Array[String] = []
var controles := 0

func _initialize() -> void:
	# Garde : une erreur de script interrompt le scénario sans fermer le jeu.
	create_timer(420.0).timeout.connect(func(): quit(2))
	call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty() or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(12)
	# Le clic suivant du scénario n'est pas la suite d'un double clic.
	await create_timer(0.7).timeout

func trouver(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control

func clic(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	await process_frame
	for appuye in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appuye
		root.push_input(e, true)
		await process_frame
	await poser(4)

func cliquer(nom: String) -> void:
	print("clic ", nom)
	var bouton := trouver(nom) as BaseButton
	verifier(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "commande disponible : " + nom)
	if bouton == null or bouton.disabled: return
	await clic(bouton.get_global_rect().get_center())

## Deux clics au même endroit sans laisser le moteur répondre : une seule décision, aucune fenêtre de refus.
func double_clic(nom: String) -> void:
	print("double clic ", nom)
	var bouton := trouver(nom) as BaseButton
	verifier(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "commande disponible : " + nom)
	if bouton == null or bouton.disabled: return
	var point := bouton.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	await process_frame
	for appuye in [true, false, true, false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appuye
		root.push_input(e, true)
	await attendre_moteur()
	verifier(not app.has_meta("refus_acquitte"), "double clic sur %s sans « Ta décision n'a pas été appliquée » : %s" % [nom, str(app.last_error)])
	if app.has_meta("refus_acquitte"): app.remove_meta("refus_acquitte")

func texte(nom: String) -> String:
	var l := trouver(nom) as Label
	return l.text if l != null else ""

const NegoB = preload("res://ui/immersive08/nego_donnant.gd")

func dossier(cle: String) -> Dictionary:
	return app.model.get("clubLife", {}).get("negoDonnant", {}).get("dossiers", {}).get(cle, {})

## La page tient dans la fenêtre, aucun texte coupé, aucune commande l'une sur l'autre.
func mise_en_page(taille: Vector2i, nom_capture: String) -> void:
	print("page ", nom_capture, " ", taille.x)
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await poser(6)
	app._render(false)
	await poser(30)
	var suffixe := " (%s à %d)" % [nom_capture, taille.x]
	var page := trouver("NegoDonnant")
	verifier(page != null, "négociation rendue" + suffixe)
	if page == null: return
	var ecran := Rect2(Vector2.ZERO, Vector2(taille)).grow(1.0)
	for bloc in ["NegoDonnantBandeau", "NegoDonnantVeut", "NegoDonnantBalance", "NegoDonnantEchanges"]:
		var c := trouver(bloc)
		verifier(c != null and ecran.encloses(c.get_global_rect()), "%s dans la fenêtre%s : %s" % [bloc, suffixe, str(c.get_global_rect()) if c != null else "absent"])
		if c == null: continue
		for enfant: Node in c.find_children("*", "Control", true, false):
			var e := enfant as Control
			if not e.is_visible_in_tree() or not (e is Button or e is Label or e is Panel) or e.name == "NegoDonnantFleau": continue
			verifier(c.get_global_rect().grow(2.0).encloses(e.get_global_rect()), "%s sort de %s%s : %s / %s" % [e.name, bloc, suffixe, str(e.get_global_rect()), str(c.get_global_rect())])
	for l: Label in page.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		verifier(l.size.x + 1.0 >= voulu, "texte entier%s : « %s » (%d / %d)" % [suffixe, l.text, int(l.size.x), int(voulu)])
	var boutons: Array = page.find_children("NegoDonnant*", "Button", true, false).filter(func(b: Control): return b.is_visible_in_tree())
	for i in boutons.size():
		for j in range(i + 1, boutons.size()):
			var a: Control = boutons[i]
			var b: Control = boutons[j]
			verifier(not a.get_global_rect().grow(-1.0).intersects(b.get_global_rect().grow(-1.0)), "commandes superposées%s : %s / %s" % [suffixe, a.name, b.name])
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		await poser(40)
		verifier(root.get_texture().get_image().save_png(sortie.path_join("%s-%dx%d.png" % [nom_capture, taille.x, taille.y])) == OK, "capture" + suffixe)

func trois_tailles(nom: String) -> void:
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await mise_en_page(taille, nom)

## Commande cliquable d'une pastille (Pieces.rendre_cliquable : « <id>Lien »).
func pastille(nom: String) -> void:
	await cliquer(nom + "Lien")

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await attendre_moteur()
	print("moteur prêt ", app.route)

	# Prolongation : depuis l'effectif, la négociation B remplace l'ancienne fenêtre.
	app._navigate("Effectif")
	await poser(20)
	var joueur: Dictionary = {}
	for p: Dictionary in app.model.squad:
		if str(p.id) == prolonge: joueur = p
	load("res://ui/squad_views_socle.gd").contract(app, joueur, false)
	await attendre_moteur()
	var cle := "renew:" + prolonge
	verifier(trouver("NegoDonnant") != null, "la négociation B s’ouvre")
	verifier(app.get_children().filter(func(n: Node): return n is ConfirmationDialog and str(n.name) == "ContractOffer").is_empty(), "plus de fenêtre d’offre")
	var texte_page := ""
	for l: Label in trouver("NegoDonnant").find_children("*", "Label", true, false): texte_page += l.text + "\n"
	verifier(not texte_page.contains("Pas sous") and not texte_page.to_lower().contains("minimum"), "aucun minimum affiché")
	await trois_tailles("prolongation-ouverture")
	# Un jeton donné contre une baisse de 100 €/sem.
	var jetons: Array = dossier(cle).get("jetons", [])
	var sujet := "primeMatch" if jetons.any(func(j: Dictionary): return str(j.sujet) == "primeMatch") else str(jetons[0].sujet)
	await pastille("NegoDonnantJeton_" + sujet)
	verifier(trouver("NegoDonnantDonne_" + sujet) != null, "jeton posé dans l’échange")
	await pastille("NegoDonnantPlus")
	verifier(trouver("NegoDonnantClubBaisse") != null, "baisse demandée")
	await cliquer("NegoDonnantProposer")
	await attendre_moteur()
	var d := dossier(cle)
	verifier(int(d.get("tour", 0)) == 1 and (d.get("echanges", []) as Array).size() >= 1, "un tour joué : " + str(d.get("tour", 0)))
	verifier(trouver("NegoDonnantIssue_0") != null, "réponse de l’agent affichée")
	# Une question sur une priorité inconnue.
	for s: Dictionary in d.get("souhaits", []):
		if trouver("NegoDonnantDemander_" + str(s.sujet) + "Lien") != null:
			await pastille("NegoDonnantDemander_" + str(s.sujet))
			await attendre_moteur()
			break
	await trois_tailles("prolongation-tour")
	# Baisse demandée sans rien donner : non, et l'agent dit ce qui ferait bouger le salaire.
	var demande: int = int(dossier(cle).accord.salaire)
	await pastille("NegoDonnantPlus500")
	await cliquer("NegoDonnantProposer")
	await attendre_moteur()
	var nu: Dictionary = (dossier(cle).get("echanges", []) as Array).back()
	verifier(str(nu.get("issue", "")) != "accepte" and int(dossier(cle).accord.salaire) == demande, "rien sans contrepartie : " + str(nu))
	verifier(str(nu.get("raison", "")) != "" and texte("NegoDonnantRaison_%d" % (mini(3, (dossier(cle).echanges as Array).size()) - 1)).contains(str(nu.raison)), "la piste de l'agent à l'écran : " + str(nu))
	await trois_tailles("prolongation-sans-contrepartie")
	await cliquer("NegoDonnantSigner")
	await attendre_moteur()
	d = dossier(cle)
	verifier(str(d.get("statut", "")) == "signe", "accord signé : " + str(d.get("statut", "")) + " " + str(app.last_error))
	verifier(trouver("NegoDonnantFin") != null and trouver("NegoDonnantProposer") == null, "page signée sans nouvel échange")
	var signe: Dictionary = {}
	for p: Dictionary in app.model.squad:
		if str(p.id) == prolonge: signe = p
	verifier(int(signe.get("salary", 0)) == int(d.accord.salaire), "salaire de l’accord au contrat")
	if int(d.accord.get("primeMatch", 0)) > 0: verifier(signe.get("avantagesContrat", {}).get("primeMatch") != null, "prime de match visible sur le contrat")
	await mise_en_page(Vector2i(1920, 1080), "prolongation-signee")
	await cliquer("NegoDonnantFermer")
	verifier(trouver("NegoDonnant") == null, "retour à l’effectif")

	# Joueur libre : approché depuis le Recrutement, la négociation B remplace le contrat avec l'agent ; rupture.
	app._navigate("Recrutement")
	await poser(20)
	load("res://ui/immersive08/transfert_kit.gd").approcher(app, libre)
	await attendre_moteur()
	verifier(trouver("NegoDonnant") != null, "joueur libre : négociation B")
	await trois_tailles("libre-ouverture")
	# Prime de match contre une grosse baisse : refus ou contre-proposition, avec la raison sur une seconde ligne.
	for n in 2:
		if trouver("NegoDonnantDonne_primeMatch") == null: await pastille("NegoDonnantJeton_primeMatch")
		if trouver("NegoDonnantClubBaisse") == null: await pastille("NegoDonnantPlus500")
		await cliquer("NegoDonnantProposer")
		await attendre_moteur()
	var libres: Array = dossier("recruit:" + libre).get("echanges", [])
	verifier(libres.size() == 2 and libres.all(func(e: Dictionary): return str(e.get("raison", "")) != ""), "refus expliqués : " + str(libres))
	verifier(texte("NegoDonnantRaison_1").contains(str(libres[-1].get("raison", "?"))), "raison à l’écran : " + texte("NegoDonnantRaison_1"))
	await trois_tailles("libre-raisons")
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		root.size = taille
		await poser(6)
		app._render(false)
		await poser(20)
		toutes_les_repliques(taille.x)
	await cliquer("NegoDonnantRompre")
	await attendre_moteur()
	verifier(str(dossier("recruit:" + libre).get("statut", "")) == "rompu", "rupture en un clic")
	await mise_en_page(Vector2i(1280, 720), "libre-rompu")
	var echap := InputEventKey.new()
	echap.keycode = KEY_ESCAPE
	echap.pressed = true
	root.push_input(echap, true)
	await poser(20)
	verifier(trouver("NegoDonnant") == null, "Échap referme la négociation")

	# Fiche, onglet Contrat : prix de vente réaliste à côté de la valeur affichée.
	for cas: Array in [[OS.get_environment("CD_NEGO_DONNANT_VENTE"), "Vente : "], [OS.get_environment("CD_NEGO_DONNANT_FINI"), "Invendable · contrat fini en juin "]]:
		app.selected_player = str(cas[0])
		app.management_ui["immersive_player_tab"] = 3
		app._navigate("Effectif")
		await poser(10)
		app.set_meta("immersive08_full_player", true)
		app._render()
		await poser(20)
		for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]: await fiche_vente(taille, str(cas[1]))
	finir()

## Chaque tournure de l'agent tient sur sa ligne, montants longs compris.
func toutes_les_repliques(largeur: int) -> void:
	var ligne := trouver("NegoDonnantRaison_1") as Label
	verifier(ligne != null, "ligne de la raison à %d" % largeur)
	if ligne == null: return
	var regles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../engine/nego-donnant.json")))
	var toutes: Dictionary = regles.primePesee.repliques.merged(regles.contrepartie.repliques)
	for genre: String in toutes:
		for modele: String in toutes[genre]:
			var t := "« " + modele.format({"role": "une place dans la rotation", "montant": "12 500 €", "matchs": "21", "age": "36", "hebdo": "1 250 €", "baisse": "12 500 €"}) + " »"
			var voulu := ligne.get_theme_font("font").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, ligne.get_theme_font_size("font_size")).x
			verifier(voulu <= ligne.size.x + 1.0 and not t.contains("{"), "réplique entière à %d : %s (%d / %d)" % [largeur, t, int(voulu), int(ligne.size.x)])

func fiche_vente(taille: Vector2i, debut: String) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await poser(6)
	app._render(false)
	await poser(30)
	var l := trouver("PlayerSaleRealPrice") as Label
	verifier(l != null and l.text.begins_with(debut), "prix de vente sur la fiche à %d : %s" % [taille.x, texte("PlayerSaleRealPrice")])
	if l == null: return
	var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
	verifier(voulu <= l.size.x + 1.0 and l.get_theme_font_size("font_size") >= 12, "prix de vente entier à %d : %d / %d" % [taille.x, int(voulu), int(l.size.x)])
	for nom in ["PlayerSaleStatus", "PlayerSaleToggle", "PlayerSaleOffers"]:
		var autre := trouver(nom)
		verifier(autre != null and not autre.get_global_rect().grow(-2.0).intersects(l.get_global_rect().grow(-2.0)), "%s et prix de vente sans chevauchement à %d" % [nom, taille.x])
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		await poser(40)
		verifier(root.get_texture().get_image().save_png(sortie.path_join("fiche-%s-%d.png" % ["vente" if debut.begins_with("Vente") else "fini", taille.x])) == OK, "capture de la fiche")

func finir() -> void:
	print("NEGO_DONNANT " + JSON.stringify({"controls": controles, "failures": echecs}))
	app._close(0 if echecs.is_empty() else 1)
