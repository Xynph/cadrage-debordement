extends SceneTree
## Jauges de la barre haute dans le vrai jeu (profils préparés par tests/godot-jauges-reglement.cjs).
const Jauges = preload("res://ui/immersive08/jauges_reglement.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var sortie := OS.get_environment("CD_JAUGES_OUTPUT")
var capturer := OS.get_environment("CD_JAUGES_CAPTURE") == "1"
var echecs := 0
var controles := 0

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs += 1
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	await poser(2)
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	await poser(12)

func nomme(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control

func texte(parent: Node, nom: String) -> String:
	if parent == null: return "<absent>"
	var n := parent.find_child(nom, true, false)
	if n is Panel: n = n.find_child("Texte", true, false)
	return (n as Label).text if n is Label else "<absent>"

func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	app._render(false)
	await poser(14)

func capture(nom: String) -> void:
	if DisplayServer.get_name() == "headless" or not capturer: return
	await poser(20)
	verifier(root.get_texture().get_image().save_png(sortie.path_join("%s-%d.png" % [nom, root.size.x])) == OK, "capture " + nom)

func reel(c: Control) -> Rect2:
	return Rect2(c.get_global_position(), c.size * c.get_global_transform().get_scale())

## Aucun élément de la barre n'en chevauche un autre ni ne sort ; les textes des jauges tiennent dans leur jauge.
func barre_propre(cas: String) -> void:
	var barre := nomme("ImmersiveTopbar")
	var zones: Array = []
	for enfant: Node in barre.get_children():
		var c := enfant as Control
		if c == null or not c.is_visible_in_tree() or c is ColorRect: continue
		if c is Label and (c as Label).text == "/": continue
		var r := reel(c)
		if r.size.x < 2: continue
		verifier(r.position.x >= -1 and r.end.x <= root.size.x + 1 and r.position.y >= -1 and r.end.y <= reel(barre).end.y + 1, "%s : %s dans la barre (%s)" % [cas, c.name, r])
		for autre: Array in zones:
			var coupe: Rect2 = r.intersection(autre[1])
			verifier(coupe.size.x <= 1.0 or coupe.size.y <= 1.0, "%s : %s chevauche %s" % [cas, c.name, autre[0]])
		zones.append([str(c.name), r])
	var jauges := nomme(Jauges.NOEUD)
	if jauges == null: return
	for bouton: Node in jauges.get_children():
		var cadre := reel(bouton as Control).grow(1.0)
		var textes: Array = []
		for n: Node in bouton.find_children("*", "Label", true, false):
			var l := n as Label
			var police := l.get_theme_font("font")
			var corps := l.get_theme_font_size("font_size")
			var large := police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
			var r := Rect2(l.get_global_position(), Vector2(large, l.size.y) * l.get_global_transform().get_scale())
			verifier(r.position.x >= cadre.position.x and r.end.x <= cadre.end.x, "%s : « %s » tient dans %s" % [cas, l.text, bouton.name])
			verifier(corps * l.get_global_transform().get_scale().y >= 11.5, "%s : « %s » lisible" % [cas, l.text])
			for autre: Rect2 in textes: verifier(r.intersection(autre).size.x <= 1.0, "%s : « %s » chevauche son voisin" % [cas, l.text])
			textes.append(r)

## Dans la fenêtre : tout dans l'écran, aucun texte qui déborde du panneau ou en chevauche un autre.
func fenetre_propre(cas: String) -> void:
	var panneau := nomme("GaugeWindowPanneau")
	if panneau == null: return
	var cadre := reel(panneau).grow(1.0)
	verifier(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(reel(panneau)), "%s : fenêtre dans l'écran (%s)" % [cas, reel(panneau)])
	var textes: Array = []
	for n: Node in panneau.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree(): continue
		var large := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		var echelle := l.get_global_transform().get_scale()
		var x := l.get_global_position().x
		if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: x += (l.size.x - large) / 2.0 * echelle.x
		var r := Rect2(Vector2(x, l.get_global_position().y + l.size.y * .2 * echelle.y), Vector2(large, l.size.y * .6) * echelle)
		verifier(cadre.encloses(r), "%s : « %s » dans la fenêtre" % [cas, l.text])
		for autre: Array in textes:
			var coupe: Rect2 = r.intersection(autre[1])
			verifier(coupe.size.x <= 1.0 or coupe.size.y <= 1.0, "%s : « %s » chevauche « %s »" % [cas, l.text, autre[0]])
		textes.append([l.text, r])

func ouvrir_jauge(nom: String) -> Control:
	var bouton := nomme(nom) as Button
	verifier(bouton != null, "jauge " + nom)
	if bouton == null: return null
	bouton.pressed.emit()
	await poser(6)
	return nomme("GaugeWindowPanneau")

## La bulle de Gabi (carrière neuve) prend Échap avant tout le monde : on la referme d'abord.
func taire_gabi() -> void:
	if not is_instance_valid(app.coach): return
	if app.coach.expanded: app.coach.close()
	app.coach.fermer_bulle()
	await poser(2)

func fermer() -> void:
	await taire_gabi()
	var titre := texte(nomme("GaugeWindowPanneau"), "GaugeWindowTitre")
	for appui: bool in [true, false]:
		var echap := InputEventKey.new()
		echap.keycode = KEY_ESCAPE
		echap.pressed = appui
		Input.parse_input_event(echap)
		await poser(6)
	verifier(nomme("GaugeWindow") == null, "Échap ferme la fenêtre « %s » à %d" % [titre, root.size.x])

func executer() -> void:
	create_timer(480.0).timeout.connect(func():
		printerr("FAIL: délai dépassé")
		quit(1))
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await attendre_moteur()
	if app.timer: app.timer.stop()
	if OS.get_environment("CD_JAUGES_SCENARIO") == "sans": await sans_regle()
	else: await avec_regles()
	print("JAUGES %d contrôles, %d échec(s)" % [controles, echecs])
	app.queue_free()
	await poser(4)
	quit(1 if echecs > 0 else 0)

func sans_regle() -> void:
	for t: Vector2i in TAILLES:
		await taille(t)
		for page: String in ["Effectif", "Composition"]:
			app._navigate(page)
			await poser(14)
			var cas := "sans règle %s %d" % [page, t.x]
			verifier(nomme(Jauges.NOEUD) == null, cas + " : aucune jauge")
			var champ := nomme("ImmersiveSearch") as LineEdit
			verifier(champ != null and not champ.has_meta("repliee") and not champ.placeholder_text.is_empty(), cas + " : champ de recherche inchangé")
			barre_propre(cas)

func avec_regles() -> void:
	var vue: Dictionary = app.model.get("clubLife", {}).get("jauges", {})
	verifier(vue.get("seasons", []).size() == 3 and vue.get("quota") is Dictionary, "données des jauges")
	var quota: Dictionary = vue.quota
	var maintenant: Dictionary = vue.seasons[0]
	for t: Vector2i in TAILLES:
		await taille(t)
		var cas := "%d" % t.x
		app._navigate("Effectif")
		await poser(14)
		var masse := nomme("ImmersiveGaugeWage")
		var jiff := nomme("ImmersiveGaugeQuota")
		verifier(masse != null and jiff != null, cas + " : deux jauges")
		verifier(texte(masse, "JaugeValeur") == Jauges.millions(maintenant.wageBill), cas + " : masse " + texte(masse, "JaugeValeur"))
		verifier(texte(masse, "JaugeUnite") == "/ %s M€" % Jauges.millions(maintenant.cap), cas + " : plafond " + texte(masse, "JaugeUnite"))
		verifier(texte(jiff, "JaugeValeur") == Jauges.moyenne(quota.average), cas + " : moyenne " + texte(jiff, "JaugeValeur"))
		verifier(texte(jiff, "JaugeUnite") == "/ %d" % int(quota.target) and jiff.find_child("JaugeApres", true, false) == null, cas + " : exigé, sans « après » hors Composition")
		barre_propre(cas + " Effectif")
		await capture("barre")
		# Loupe : le champ replié se déplie avec Ctrl K, puis se replie.
		var champ := nomme("ImmersiveSearch") as LineEdit
		var replie := reel(champ).size.x
		verifier(bool(champ.get_meta("repliee", false)) and replie < reel(jiff).size.x * .6, cas + " : recherche en loupe (%.0f px)" % replie)
		await taire_gabi()
		verifier(app.navigation_controller.focus_search(), cas + " : Ctrl K")
		await poser(4)
		verifier(champ.has_focus() and reel(champ).size.x > replie * 4 and not champ.placeholder_text.is_empty(), cas + " : champ déplié au focus")
		verifier(reel(champ).position.x <= reel(nomme("ImmersiveGaugeWage")).position.x + 1.0, cas + " : le champ déplié couvre les jauges")
		await capture("recherche")
		champ.release_focus()
		await poser(4)
		verifier(reel(champ).size.x <= replie + 1.0, cas + " : champ replié")
		# Fenêtre des trois saisons.
		var panneau := await ouvrir_jauge("ImmersiveGaugeWage")
		verifier(texte(panneau, "GaugeWindowTitre") == "MASSE SALARIALE · JOUEURS", cas + " : titre masse")
		for i in 3:
			var ligne := panneau.find_child("GaugeSeason%d" % i, true, false) if panneau != null else null
			var saison: Dictionary = vue.seasons[i]
			verifier(texte(ligne, "GaugeSeasonName") == Jauges.saison_courte(saison.season), cas + " : saison %d" % i)
			verifier(texte(ligne, "GaugeSeasonWage") == Jauges.millions(saison.wageBill), cas + " : masse saison %d" % i)
			verifier(texte(ligne, "GaugeSeasonQuota") == str(int(saison.qualified)), cas + " : JIFF saison %d" % i)
		fenetre_propre(cas + " masse")
		await capture("fenetre-masse")
		await fermer()
		panneau = await ouvrir_jauge("ImmersiveGaugeQuota")
		verifier(texte(panneau, "GaugeWindowTitre") == str(quota.label), cas + " : titre JIFF")
		fenetre_propre(cas + " JIFF")
		await fermer()
		# Composition : « avant › après ce match » et « AVEC CE XV ».
		app.management_ui.tactique_onglet = 0
		app._navigate("Composition")
		await poser(20)
		quota = app.model.clubLife.jauges.quota
		jiff = nomme("ImmersiveGaugeQuota")
		if bool(quota.nextIsLeague):
			verifier(texte(jiff, "JaugeApres") == Jauges.moyenne(quota.averageAfter), cas + " : après ce match " + texte(jiff, "JaugeApres"))
		else:
			verifier(jiff.find_child("JaugeApres", true, false) == null, cas + " : match hors championnat, pas d'« après »")
		barre_propre(cas + " Composition")
		await capture("composition")
		panneau = await ouvrir_jauge("ImmersiveGaugeQuota")
		verifier(texte(panneau, "GaugeWindowTitre") == "AVEC CE XV", cas + " : titre Composition")
		verifier(texte(panneau, "GaugeSheet") == "%d %s / 23" % [int(quota.effective), str(quota.label)], cas + " : nombre sur la feuille " + texte(panneau, "GaugeSheet"))
		fenetre_propre(cas + " XV")
		await capture("composition-fenetre")
		await fermer()
		# Après signature (point d'entrée des écrans de contrat) : immédiate puis différée.
		app._navigate("Effectif")
		await poser(14)
		Jauges.apres_signature(app, 6200.0, 2, true)
		await poser(4)
		masse = nomme("ImmersiveGaugeWage")
		verifier(texte(masse, "JaugeApres") == Jauges.millions(maintenant.wageBill + 6200.0 * 52.0, 2 if Jauges.millions(maintenant.wageBill) == Jauges.millions(maintenant.wageBill + 6200.0 * 52.0) else 1), cas + " : après signature " + texte(masse, "JaugeApres"))
		barre_propre(cas + " signature")
		panneau = await ouvrir_jauge("ImmersiveGaugeWage")
		verifier(texte(panneau, "GaugeWindowTitre") == "APRÈS SIGNATURE", cas + " : titre signature")
		verifier(texte(panneau, "GaugeSignatureWage") == "+0,32 M€" and texte(panneau, "GaugeSignatureQuota") == "JIFF ✓", cas + " : pastilles signature")
		for i in 3:
			var ligne := panneau.find_child("GaugeSeason%d" % i, true, false)
			var saison: Dictionary = vue.seasons[i]
			verifier(texte(ligne, "GaugeSeasonQuota") == str(int(saison.qualified) + (1 if i < 2 else 0)), cas + " : +1 JIFF saison %d" % i)
		fenetre_propre(cas + " signature")
		await capture("signature")
		await fermer()
		Jauges.apres_signature(app, 6200.0, 1, false, true)
		panneau = await ouvrir_jauge("ImmersiveGaugeWage")
		verifier(texte(panneau.find_child("GaugeSeason0", true, false), "GaugeSeasonUnit") == "M€" and texte(panneau.find_child("GaugeSeason1", true, false), "GaugeSeasonUnit") == "+0,32", cas + " : arrivée différée")
		verifier(texte(panneau, "GaugeSignatureQuota") == "Non JIFF", cas + " : non JIFF")
		barre_propre(cas + " différée")
		await fermer()
		# Prolongation : sur la saison déjà sous contrat seul l'écart de salaire s'ajoute, et le joueur n'est pas recompté au JIFF.
		Jauges.apres_signature(app, 6200.0, 3, true, false, false, {"salaire": 4000, "saisons": 1})
		panneau = await ouvrir_jauge("ImmersiveGaugeWage")
		verifier(texte(panneau.find_child("GaugeSeason0", true, false), "GaugeSeasonUnit") == "+" + Jauges.millions(2200.0 * 52.0, 2), cas + " : prolongation, écart seul sur la saison en cours")
		verifier(texte(panneau.find_child("GaugeSeason1", true, false), "GaugeSeasonUnit") == "+" + Jauges.millions(6200.0 * 52.0, 2), cas + " : prolongation, salaire entier ensuite")
		verifier(texte(panneau, "GaugeSignatureWage") == "+" + Jauges.millions(2200.0 * 52.0, 2) + " M€", cas + " : prolongation, pastille de l'écart")
		verifier(texte(panneau.find_child("GaugeSeason0", true, false), "GaugeSeasonQuota") == str(int(vue.seasons[0].qualified)) and texte(panneau.find_child("GaugeSeason1", true, false), "GaugeSeasonQuota") == str(int(vue.seasons[1].qualified) + 1), cas + " : prolongation, JIFF non recompté")
		barre_propre(cas + " prolongation")
		await fermer()
		# Joker hors plafond : rien ajouté à la masse.
		Jauges.apres_signature(app, 6200.0, 1, true, false, false, {}, true)
		panneau = await ouvrir_jauge("ImmersiveGaugeWage")
		verifier(texte(panneau, "GaugeSignatureWage") == "+" + Jauges.millions(0.0, 2) + " M€", cas + " : joker hors plafond, rien à la masse")
		await fermer()
		Jauges.retirer(app)
		verifier(nomme("ImmersiveGaugeWage").find_child("JaugeApres", true, false) == null, cas + " : engagement retiré")
	# Prolongation d'un joueur de l'effectif : la barre montre « avant › après », et la rend à la fermeture de la discussion.
	app._navigate("Effectif")
	await poser(14)
	var sous_contrat: Array = app.model.get("squad", []).filter(func(p): return p.get("contractEnd") != null)
	verifier(not sous_contrat.is_empty(), "joueur sous contrat dans l'effectif")
	if not sous_contrat.is_empty():
		app.SquadViews.contract(app, sous_contrat[0], false)
		await poser(30)
		var offre := app.find_child("ContractOffer", true, false) as ConfirmationDialog
		verifier(offre != null and offre.visible, "prolongation : discussion ouverte")
		# Un rôle promis d'abord, quand le club en demande un : sans lui, la barre reste à l'état du club.
		for role in ["rotation", "titulaire", "espoir", "appoint"]:
			var carte := app.find_child("NegoRole_" + role, true, false) as Button
			if carte != null and carte.is_visible_in_tree():
				carte.pressed.emit()
				await poser(20)
				break
		var zone_prolongation := nomme("ImmersiveGaugeWage")
		verifier(zone_prolongation != null and zone_prolongation.find_child("JaugeApres", true, false) != null, "prolongation : « avant › après » dans la barre")
		if offre != null:
			offre.hide()
			offre.canceled.emit()
			offre.queue_free()
		await poser(20)
		verifier(nomme("ImmersiveGaugeWage") != null and nomme("ImmersiveGaugeWage").find_child("JaugeApres", true, false) == null, "prolongation fermée : barre rendue")
	# Rapport du recruteur : pastilles JIFF des points forts / faibles.
	# Le marché libre n'a aujourd'hui aucun JIFF : le second passage force le statut d'une piste (affichage seul).
	var pistes: Array = app.model.get("market", []).filter(func(p): return p.get("quota") is Dictionary and not bool(p.quota.ok))
	verifier(pistes.size() >= 2, "pistes avec statut au marché")
	for ok: bool in [false, true]:
		if pistes.size() < 2: break
		var piste := str(pistes[1 if ok else 0].id)
		for p: Dictionary in app.model.market:
			if str(p.id) == piste: p.quota.ok = ok
		Pages.ouvrir(app, "recruteur", {"player_id": piste})
		await attendre_moteur()
		var attendu := "JIFF" if ok else "Non JIFF"
		var vu := false
		for n: Node in app.root_content.find_children("*", "", true, false):
			if (n is Label or n is Button) and str(n.get("text")).begins_with(attendu) and (n as Control).is_visible_in_tree(): vu = true
		verifier(vu, "rapport du recruteur : pastille « %s »" % attendu)
		await capture("recruteur-jiff" if ok else "recruteur-non-jiff")
	# Premier contrat d'un jeune : aperçu dans la barre, retiré par « Annuler ».
	app.management_ui.erase("recrutement_page")
	app._navigate("Formation")
	await poser(20)
	var promouvoir := nomme("AcademyPromoteSelected") as Button
	if promouvoir != null and not promouvoir.disabled:
		promouvoir.pressed.emit()
		await poser(8)
		var annuler := nomme("AcademyPromoteConfirmAnnuler") as Button
		verifier(annuler != null and nomme("ImmersiveGaugeWage").find_child("JaugeApres", true, false) != null, "promotion d'un jeune : « avant › après »")
		barre_propre("promotion")
		await capture("promotion")
		if annuler != null: annuler.pressed.emit()
		await poser(8)
		verifier(nomme("ImmersiveGaugeWage").find_child("JaugeApres", true, false) == null, "promotion annulée : barre rendue")
	else:
		print("JAUGES promotion non proposée dans ce profil")
