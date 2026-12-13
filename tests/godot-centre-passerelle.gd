extends SceneTree
## Centre de formation › Passerelle pro, « disposition 2 » (choix 35 de Léo, 07/12/2026), profil préparé par
## tests/godot-centre-passerelle.cjs (parcours déjà activés). À chaque taille : escalier et registre dans la fenêtre,
## quatre marches nommées, une ligne de registre par jeune pro (compteur de l'onglet compris), aucun texte coupé, textes
## d'au moins 11 px et commandes d'au moins 24 px ; un clic sur un visage choisit le jeune (étiquette dorée, ligne ouverte
## avec Fiche), un clic sur une marche filtre le registre. Captures en affichage graphique.
var app: Control
var sortie := OS.get_environment("CD_CENTRE_OUTPUT")
var echecs: Array[String] = []
var controles := 0
var mesures := {}

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 6) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func capturer(nom: String) -> void:
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		verifier(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "capture " + nom)

## Texte entier : la chaîne tient dans la largeur de son label (aucun « … »).
func coupes(noeud: Node) -> Array:
	var liste: Array = []
	for n: Node in noeud.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
		var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		if largeur > l.size.x + 0.5: liste.append("%s (%d > %d)" % [l.text.left(24), largeur, l.size.x])
	return liste

func plus_petits(noeud: Node) -> Dictionary:
	var texte := [INF, ""]
	var cible := [INF, ""]
	for n: Node in noeud.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
		var t := float(l.get_theme_font_size("font_size")) * l.get_global_transform().get_scale().y
		if t < texte[0]: texte = [t, l.text.left(30)]
	for n: Node in noeud.find_children("*", "BaseButton", true, false):
		var b := n as Control
		if not b.is_visible_in_tree(): continue
		var r := b.get_global_rect()
		var cote := minf(r.size.x, r.size.y)
		if cote < cible[0]: cible = [cote, str(b.name)]
	return {"texte": texte, "cible": cible}

func ouvrir_onglet() -> Control:
	app._navigate("Centre"); await poser(20)
	var b := app.find_child("CentreOnglet_Passerelle pro", true, false) as Button
	verifier(b != null, "onglet Passerelle pro")
	if b == null: return null
	b.pressed.emit(); await poser(12)
	var v := app.find_child("CentreVisuel", true, false) as Control
	verifier(v != null and str(v.get_meta("onglet", "")) == "Passerelle pro", "onglet Passerelle pro ouvert")
	return v

func controler(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await poser(4)
	var cle := "%dx%d" % [taille.x, taille.y]
	app.management_ui.immersive_centre.erase("pro_choisi")
	app.management_ui.immersive_centre.erase("marche_pro")
	var v := await ouvrir_onglet()
	if v == null: return
	var fenetre := Rect2(Vector2.ZERO, Vector2(taille)).grow(1)
	var escalier := v.find_child("PasserelleEscalier", true, false) as Control
	var registre := v.find_child("PasserelleRegistre", true, false) as Control
	verifier(escalier != null and registre != null, cle + " : escalier et registre")
	if escalier == null or registre == null: return
	verifier(fenetre.encloses(escalier.get_global_rect()) and fenetre.encloses(registre.get_global_rect()), cle + " : page entière dans la fenêtre")
	verifier(escalier.get_global_rect().end.x <= registre.get_global_rect().position.x, cle + " : registre à droite de l'escalier")
	for k in ["T", "R", "B", "P"]: verifier(v.find_child("PasserelleMarcheNom_" + k, true, false) != null, cle + " : marche " + k)
	var donnees: Dictionary = app.model.clubLife.academyPathways
	var jeunes: Array = donnees.get("seniors", []).filter(func(s: Dictionary): return int(s.age) <= 23 or s.get("loanEligible", false))
	var lignes := registre.find_children("PasserelleLigne_*", "Button", true, false)
	verifier(jeunes.size() > 0 and lignes.size() == jeunes.size(), cle + " : une ligne par jeune pro (%d lignes, %d jeunes)" % [lignes.size(), jeunes.size()])
	var visages := escalier.find_children("PasserelleVisage_*", "Button", true, false)
	verifier(visages.size() == mini(jeunes.size(), visages.size()) and visages.size() > 0, cle + " : visages sur l'escalier")
	var onglet := app.find_child("CentreOnglet_Passerelle pro", true, false) as Button
	var attendu: int = jeunes.size() + donnees.get("loans", []).size()
	verifier(onglet != null and onglet.text.ends_with(" %d" % attendu), cle + " : compteur de l'onglet = jeunes pros + prêts")
	var c := coupes(escalier) + coupes(registre)
	verifier(c.is_empty(), cle + " : textes coupés " + str(c.slice(0, 8)))
	var p := plus_petits(v)
	verifier(p.texte[0] >= 11.0, "%s : texte de %s px « %s »" % [cle, snappedf(p.texte[0], .1), p.texte[1]])
	verifier(p.cible[0] >= 24.0, "%s : commande de %s px (%s)" % [cle, snappedf(p.cible[0], .1), p.cible[1]])
	mesures[cle] = {"jeunes": jeunes.size(), "texte": snappedf(p.texte[0], .1), "cible": snappedf(p.cible[0], .1)}
	await capturer("passerelle-" + cle)
	# Un clic sur un visage choisit le jeune : étiquette dorée sur l'escalier, ligne ouverte avec Fiche.
	if not visages.is_empty():
		var id := str(visages[0].name).trim_prefix("PasserelleVisage_")
		(visages[0] as Button).pressed.emit(); await poser(12)
		v = app.find_child("CentreVisuel", true, false) as Control
		verifier(v.find_child("PasserelleEtiquette", true, false) != null, cle + " : étiquette du jeune choisi")
		var ligne := v.find_child("PasserelleLigne_" + id, true, false) as Control
		verifier(ligne != null and ligne.find_child("PasserelleFiche", true, false) != null, cle + " : ligne ouverte avec Fiche")
		if ligne != null: ligne_ouverte(v, ligne, cle)
		# Jusqu'à 17 jeunes pros, le registre tient sans défiler, ligne ouverte comprise.
		var defile := v.find_child("PasserelleRegistreDefile", true, false) as ScrollContainer
		if defile != null and jeunes.size() <= 17:
			var barre := defile.get_v_scroll_bar()
			verifier(barre.max_value <= defile.size.y + 1.0, "%s : registre sans défilement (%d px de contenu pour %d px)" % [cle, barre.max_value, defile.size.y])
		c = coupes(v.find_child("PasserelleEscalier", true, false)) + coupes(v.find_child("PasserelleRegistre", true, false))
		verifier(c.is_empty(), cle + " : textes coupés (jeune choisi) " + str(c.slice(0, 8)))
		p = plus_petits(v)
		verifier(p.cible[0] >= 24.0, "%s : commande de %s px (%s), jeune choisi" % [cle, snappedf(p.cible[0], .1), p.cible[1]])
		await capturer("passerelle-" + cle + "-choisi")
	# Un clic sur une marche ne garde qu'elle dans le registre ; second clic : tout revient.
	var marche := v.find_child("PasserelleMarche_T", true, false) as Button
	verifier(marche != null, cle + " : marche Titulaire cliquable")
	if marche != null:
		marche.pressed.emit(); await poser(10)
		v = app.find_child("CentreVisuel", true, false) as Control
		verifier(v.find_child("PasserelleGroupe_T", true, false) != null and v.find_child("PasserelleGroupe_P", true, false) == null, cle + " : registre filtré sur Titulaire")
		(v.find_child("PasserelleMarche_T", true, false) as Button).pressed.emit(); await poser(10)
		v = app.find_child("CentreVisuel", true, false) as Control
		verifier(v.find_children("PasserelleGroupe_*", "", true, false).size() > 1, cle + " : filtre retiré")

## Ligne ouverte : visible dans le registre, boutons entiers dans la ligne, pastille du contrat jamais sous un bouton.
func ligne_ouverte(v: Control, ligne: Control, cle: String) -> void:
	var defile := v.find_child("PasserelleRegistreDefile", true, false) as Control
	var vue := defile.get_global_rect().grow(1) if defile != null else Rect2()
	verifier(vue.encloses(ligne.get_global_rect()), cle + " : ligne ouverte visible dans le registre")
	var cadre := ligne.get_global_rect().grow(0.5)
	var boutons: Array = []
	for id in ["PasserelleFiche", "PasserellePreter"]:
		var b := ligne.find_child(id, true, false) as Control
		if b == null: continue
		boutons.append(b)
		verifier(cadre.encloses(b.get_global_rect()), "%s : %s entier dans sa ligne (%s dans %s)" % [cle, id, b.get_global_rect(), cadre])
	var role := ligne.find_child("PasserelleRoleFond", true, false) as Control
	if role != null:
		for b: Control in boutons: verifier(not role.get_global_rect().intersects(b.get_global_rect()), cle + " : pastille du contrat sous " + str(b.name))

## Cas prêtable (1280 × 720) : des espoirs promus par la vraie commande deviennent prêtables ; un clic sur le visage
## d'un prêtable amène sa ligne à l'écran, avec « Prêter ».
func controler_pretable() -> void:
	root.size = Vector2i(1280, 720)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(Vector2i(1280, 720))
	await poser(4)
	for n in 4:
		var ap: Dictionary = app.model.clubLife.academyPathways
		var espoirs: Array = ap.get("players", [])
		if espoirs.is_empty() or not ap.get("promotionAvailable", false): break
		espoirs.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.age) > int(b.age))
		app._command("academy_promote", (ap.context as Dictionary).merged({"playerId": espoirs[0].id, "years": 1, "confirmed": true}))
		await attendre_moteur()
	var pretables: Array = app.model.clubLife.academyPathways.get("seniors", []).filter(func(s: Dictionary): return s.get("loanEligible", false))
	verifier(not pretables.is_empty(), "espoirs promus : au moins un prêtable")
	app.management_ui.immersive_centre.erase("pro_choisi")
	app.management_ui.immersive_centre.erase("marche_pro")
	var v := await ouvrir_onglet()
	if v == null or pretables.is_empty(): return
	var cible: Button = null
	for b: Node in v.find_children("PasserelleVisage_*", "Button", true, false):
		if str(b.get_meta("marche", "")) == "P": cible = b
	verifier(cible != null, "visage d'un prêtable sur la marche Prêtable")
	if cible == null: return
	var id := str(cible.name).trim_prefix("PasserelleVisage_")
	cible.pressed.emit(); await poser(14)
	v = app.find_child("CentreVisuel", true, false) as Control
	var ligne := v.find_child("PasserelleLigne_" + id, true, false) as Control
	verifier(ligne != null and ligne.find_child("PasserellePreter", true, false) != null, "prêtable choisi : ligne ouverte avec Prêter")
	if ligne != null: ligne_ouverte(v, ligne, "1280x720 prêtable")
	var c := coupes(v.find_child("PasserelleEscalier", true, false)) + coupes(v.find_child("PasserelleRegistre", true, false))
	verifier(c.is_empty(), "1280x720 prêtable : textes coupés " + str(c.slice(0, 8)))
	mesures["pretable"] = {"jeunes": app.model.clubLife.academyPathways.get("seniors", []).filter(func(s: Dictionary): return int(s.age) <= 23 or s.get("loanEligible", false)).size(), "pretables": pretables.size()}
	await capturer("passerelle-1280x720-pretable")

func executer() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	app._navigate("Centre"); await poser(12)
	await load("res://qa_runner.gd").settle_club_meetings(app, self, verifier)
	verifier(app.model.clubLife.academyPathways.get("active", false), "parcours activés")
	for taille in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]: await controler(taille)
	await controler_pretable()
	print("PASSERELLE ", JSON.stringify({"affichage": DisplayServer.get_name(), "controles": controles, "mesures": mesures, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
