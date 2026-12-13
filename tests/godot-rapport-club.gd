extends SceneTree
## Onglet « Rapport » de la fiche d'un club (maquette A « Terrain et bandes ») dans le vrai jeu, carrière Monde : fiche du
## prochain adversaire (actions, joueurs cliquables, rien qui chevauche ni ne défile), club qu'on n'affronte pas (pas de
## « Préparer le match »), états pauvres (aucun match, résultats seuls, saison chargée). Profil préparé par
## tests/godot-rapport-club.cjs ; CD_RAPPORT_CAPTURES : dossier des captures ; CD_RAPPORT_TAILLE : LxH.
const ClubSheet = preload("res://ui/immersive08/club_sheet_canvas.gd")
var app: Control
var sortie := OS.get_environment("CD_RAPPORT_CAPTURES")
var echecs: Array[String] = []
var controles := 0
var mesures: Dictionary = {}

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 6) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	await poser(2)
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(12)

func capture(nom: String) -> void:
	await poser(20)
	if DisplayServer.get_name() == "headless" or sortie.is_empty(): return
	var taille := "%d" % root.size.x
	verifier(root.get_texture().get_image().save_png(sortie.path_join("%s-%s.png" % [nom, taille])) == OK, "capture " + nom)

func fiche() -> Control:
	return app.find_child("FicheClub", true, false) as Control

## Textes visibles (Label, Button) de la page : aucun ne doit en chevaucher un autre ni déborder de l'écran.
func chevauchements(page: Control, onglet: String) -> void:
	var zones: Array = []
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
	for n: Node in page.find_children("*", "", true, false):
		var c := n as Control
		if c == null or not c.is_visible_in_tree(): continue
		var texte := ""
		if c is Label: texte = (c as Label).text
		elif c is Button: texte = (c as Button).text
		if texte.strip_edges().is_empty(): continue
		# Zone réellement occupée par le texte (police et taille du contrôle).
		var police: Font = c.get_theme_font("font")
		var corps: int = c.get_theme_font_size("font_size")
		var largeur := minf(police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x, c.size.x)
		var replie := c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF
		var hauteur := minf(police.get_height(corps), c.size.y) if not replie else c.size.y
		var gauche := 0.0
		var align: int = (c as Label).horizontal_alignment if c is Label else (c as Button).alignment
		if align == HORIZONTAL_ALIGNMENT_RIGHT: gauche = c.size.x - largeur
		elif align == HORIZONTAL_ALIGNMENT_CENTER: gauche = (c.size.x - largeur) / 2.0
		var haut := (c.size.y - hauteur) / 2.0
		if not replie:
			# Bande du texte : le cadratin (taille du corps) posé sur la ligne de base, sans la réserve haute de la police
			# (Anton garde ~0,3 em au-dessus des capitales) : un grand titre et la ligne posée juste dessous ne se touchent pas.
			var base := haut + police.get_ascent(corps)
			haut = maxf(0.0, base - 0.8 * corps)
			hauteur = minf(float(corps), c.size.y - haut)
		var t := c.get_global_transform_with_canvas()
		var zone := Rect2(t * Vector2(gauche, haut), (t.basis_xform(Vector2(largeur, hauteur))))
		# Lignes d'un tableau dans un défilement : seules les lignes visibles comptent.
		var defilement := c.get_parent()
		var masque := Rect2()
		while defilement != null and defilement != page:
			if defilement is ScrollContainer: masque = (defilement as Control).get_global_rect(); break
			defilement = defilement.get_parent()
		if masque.size != Vector2.ZERO and not masque.encloses(zone.grow(-1)): continue
		verifier(ecran.grow(1).encloses(zone), "%s : texte hors écran « %s »" % [onglet, texte.left(40)])
		zones.append([zone.grow(-1.5), texte, c])
	for i in zones.size():
		for k in range(i + 1, zones.size()):
			if zones[i][2].is_ancestor_of(zones[k][2]) or zones[k][2].is_ancestor_of(zones[i][2]): continue
			if (zones[i][0] as Rect2).intersects(zones[k][0]):
				verifier(false, "%s : chevauchement « %s » / « %s »" % [onglet, str(zones[i][1]).left(40), str(zones[k][1]).left(40)])
	mesures[onglet + "_textes"] = zones.size()

func ouvrir(id: int) -> Control:
	app.management_ui.club_sheet = {"id":id, "tab":4, "sort":"fam", "descending":false}
	app.navigation_controller.open_entity({"kind":"club", "id":str(id)})
	app.management_ui.club_sheet.tab = 4
	await poser(4)
	await attendre_moteur()
	if fiche() != null and fiche().find_child("RapportAdverseXV", true, false) == null:
		app._render(false)
		await poser(12)
	return fiche()

func present(page: Control, nom: String) -> Node:
	return page.find_child(nom, true, false) if page else null

## Rien ne défile et tout panneau tient dans l'écran.
func tient(page: Control, etat: String) -> void:
	var parent := page.get_parent()
	while parent != null and parent != root:
		if parent is ScrollContainer:
			var barre := (parent as ScrollContainer).get_v_scroll_bar()
			verifier(not barre.visible or barre.max_value <= barre.page + 1.0, "%s : l'écran défile (%d > %d)" % [etat, barre.max_value, barre.page])
		parent = parent.get_parent()
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	for nom: String in ["RapportAdverseXV", "RapportAdverseZones", "RapportAdverseTemps", "ClubSheetTab0", "ClubSheetCalendar", "ClubSheetRecruit"]:
		var c := present(page, nom) as Control
		if c != null: verifier(ecran.encloses(c.get_global_rect()), "%s : %s hors écran %s" % [etat, nom, str(c.get_global_rect())])
	# Rangée d'actions : aucun bouton n'en recouvre un autre (onglets compris).
	var boutons: Array = []
	for nom: String in ["ClubSheetTab0", "ClubSheetTab1", "ClubSheetTab2", "ClubSheetTab3", "ClubSheetTab4", "ClubSheetPrepare", "ClubSheetFollow", "ClubSheetCalendar", "ClubSheetCompare", "ClubSheetRecruit"]:
		var b := present(page, nom) as Control
		if b != null: boutons.append(b)
	for i in boutons.size():
		for k in range(i + 1, boutons.size()):
			verifier(not boutons[i].get_global_rect().grow(-1).intersects(boutons[k].get_global_rect()), "%s : %s recouvre %s" % [etat, boutons[i].name, boutons[k].name])
	# Maillots : aucune plaque de nom sous un autre maillot.
	var cases: Array = []
	for numero in range(1, 16):
		var rond := present(page, "RapportAdverseRond%d" % numero) as Control
		if rond == null: continue
		var plaque := rond.get_global_rect()
		var nom := present(page, "RapportAdverseNom%d" % numero) as Control
		cases.append([plaque, numero])
		if nom != null: cases.append([nom.get_parent().get_global_rect(), numero])
	for i in cases.size():
		for k in range(i + 1, cases.size()):
			if cases[i][1] != cases[k][1]: verifier(not (cases[i][0] as Rect2).grow(-1).intersects(cases[k][0]), "%s : maillots %d et %d se recouvrent" % [etat, cases[i][1], cases[k][1]])

## Remplace les données de la fiche affichée (états pauvres) : même chemin que la réponse du moteur.
func injecter(base: Dictionary, changements: Dictionary) -> Control:
	var faux := base.duplicate(true)
	faux.merge(changements, true)
	app.model.clubSheet = faux
	app._render(false)
	await poser(14)
	return fiche()

func executer() -> void:
	create_timer(420.0).timeout.connect(func():
		echecs.append("délai dépassé")
		fin())
	var taille := OS.get_environment("CD_RAPPORT_TAILLE").split("x")
	root.size = Vector2i(int(taille[0]), int(taille[1])) if taille.size() == 2 else Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	var own := int(app.model.club.id)
	var suivant: Variant = app.model.get("next")
	verifier(suivant is Dictionary, "un prochain match")
	if not suivant is Dictionary:
		fin()
		return
	var adverse := int(suivant.home.id) if int(suivant.home.id) != own else int(suivant.away.id)
	var page := await ouvrir(adverse)
	verifier(page != null and present(page, "RapportAdverseXV") != null, "onglet Rapport du prochain adversaire")
	if page == null:
		fin()
		return
	var base: Dictionary = ClubSheet.cached(app, adverse).duplicate(true)
	var r: Dictionary = base.get("rapport", {})
	mesures.matchs = r.get("matches", 0)
	mesures.detailles = r.get("detailed", 0)
	mesures.essais = (r.get("essais", []) as Array).size()
	for nom: String in ["ClubSheetPrepare", "ClubSheetFollow", "ClubSheetCalendar", "ClubSheetCompare", "ClubSheetRecruit", "RapportAdverseZones", "RapportAdverseTemps"]:
		verifier(present(page, nom) != null, "présent : " + nom)
	verifier((present(page, "ClubSheetRecruit") as Button).text == "Recruter chez eux", "libellé « Recruter chez eux »")
	var noms := page.find_children("RapportAdverseNom*", "", true, false)
	var liens := noms.filter(func(n: Node): return n is BaseButton)
	verifier(noms.size() >= 10 and liens.size() == noms.size(), "joueurs du terrain cliquables (%d / %d)" % [liens.size(), noms.size()])
	chevauchements(page, "adversaire")
	tient(page, "adversaire")
	await capture("rapport")
	# Petit terrain : les autres compositions.
	for mode: String in ["dernier", "probable", "habituel"]:
		var pastille := present(page, "RapportAdverseXVModeLien_" + mode) as Button
		verifier(pastille != null, "composition " + mode)
		if pastille == null: continue
		pastille.pressed.emit()
		await poser(6)
		verifier(page.find_children("RapportAdverseMaillot*", "Button", true, false).size() == 15, mode + " : quinze maillots")
		tient(page, mode)
	# Un nom ouvre la fiche ou le dossier du joueur.
	if not liens.is_empty():
		var lien := page.find_child("RapportAdverseNom10", true, false) as BaseButton
		if lien == null: lien = page.find_children("RapportAdverseNom*", "BaseButton", true, false)[0]
		lien.pressed.emit()
		await poser(4)
		await attendre_moteur()
		var ouvert: bool = fiche() == null or not fiche().is_visible_in_tree() or app.route != ClubSheet.ROUTE
		verifier(ouvert or app.find_child("ClubSheetLoading", true, false) == null and app.route != ClubSheet.ROUTE, "un nom ouvre la fiche du joueur (route %s)" % app.route)
		mesures.route_joueur = app.route
		page = await ouvrir(adverse)
	# Préparer le match.
	var preparer := present(page, "ClubSheetPrepare") as Button
	if preparer:
		preparer.pressed.emit()
		await poser(4)
		await attendre_moteur()
		verifier(app.route == "Préparation", "« Préparer le match » ouvre la Préparation (route %s)" % app.route)
		page = await ouvrir(adverse)
	# États pauvres.
	var vides: Array = []
	for i in 15: vides.append([])
	var probable: Array = r.get("probable", [])
	var sans := {"matches":0, "detailed":0, "sheets":0, "essais":[], "maillots":vides, "dernier":null, "probable":probable}
	var table := {"points":0, "played":0, "form":[]}
	page = await injecter(base, {"rapport":sans, "table":table, "team":{"matches":0, "triesFor":0, "triesAgainst":0}})
	verifier(present(page, "RapportAdverseSansDetail") != null and (present(page, "RapportAdverseSansDetail") as Label).text == "Aucun match joué", "aucun match joué : pastille")
	verifier(present(page, "RapportAdverseXVModeLien_habituel") == null and present(page, "RapportAdverseXVModeLien_dernier") == null and present(page, "RapportAdverseXVModeLien_probable") != null, "aucun match joué : XV probable seul")
	verifier(page.find_children("RapportAdversePart*", "", true, false).is_empty(), "aucun match joué : aucun pourcentage")
	verifier(page.find_child("RapportAdverseXV", true, false).find_children("*", "Label", true, false).all(func(l: Node): return (l as Label).text != "TITULARISATIONS"), "aucun match joué : pas de légende de titularisations")
	chevauchements(page, "aucun-match")
	tient(page, "aucun-match")
	await capture("rapport-aucun-match")
	var loin := sans.duplicate()
	loin.matches = 4
	page = await injecter(base, {"rapport":loin, "team":{"matches":4, "triesFor":0, "triesAgainst":0}})
	verifier((present(page, "RapportAdverseSansDetail") as Label).text == "Résultats seuls", "résultats seuls : pastille")
	var pour := present(page, "RapportAdversePour").find_children("*", "Label", true, false).map(func(l: Node): return (l as Label).text)
	verifier(pour.has("—"), "résultats seuls : essais inconnus, pas de zéro (%s)" % str(pour))
	verifier(page.find_children("RapportAdverseTranche*", "Button", true, false).is_empty(), "résultats seuls : aucune tranche")
	chevauchements(page, "loin")
	tient(page, "loin")
	await capture("rapport-resultats-seuls")
	# Saison chargée : beaucoup d'essais, matchs en partie détaillés.
	var essais: Array = []
	for i in 130:
		essais.append({"minute":(i * 7) % 83, "for":i % 3 != 0, "origin":["j", "j", "b", "m"][i % 4], "depth":(i * 11) % 96, "opponent":own, "score":[20, 17]})
	var pleine := r.duplicate(true)
	pleine.merge({"matches":26, "detailed":24, "essais":essais}, true)
	page = await injecter(base, {"rapport":pleine})
	chevauchements(page, "charge")
	tient(page, "charge")
	await capture("rapport-saison-chargee")
	# Un club qu'on n'affronte pas : pas de bouton mort.
	var autre := -1
	for division: Dictionary in app.model.get("leagues", []):
		for club: Dictionary in division.get("rows", []):
			if autre < 0 and int(club.id) != own and int(club.id) != adverse: autre = int(club.id)
	page = await ouvrir(autre)
	verifier(page != null and present(page, "ClubSheetPrepare") == null, "autre club : pas de « Préparer le match »")
	tient(page, "autre")
	fin()

func fin() -> void:
	print("RAPPORT_CLUB ", JSON.stringify({"taille": str(root.size), "controles": controles, "failures": echecs, "mesures": mesures}))
	quit(0 if echecs.is_empty() else 1)
