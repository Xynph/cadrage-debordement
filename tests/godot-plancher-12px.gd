extends SceneTree
## Plancher de 12 px RÉELS (après l'échelle de la coque) sur les écrans principaux, aux trois tailles (1280 × 720,
## 1920 × 1080, 2560 × 1440) : Bureau, Réception, Effectif (vue d'ensemble et Contrats), Vestiaire, Composition,
## Recrutement (Base, Plan d'effectif, Meilleur XV), Transferts, Négociation, Club, Staff, Finances, Calendrier,
## Classements, Sélections, avant-match. Tout texte visible (étiquette, bouton, champ, texte riche) sous 12 px réels
## fait échouer la suite : la liste dit l'écran, la taille, le nœud et le texte. Carrière Monde réelle, vrai moteur.
const Flow = preload("helpers/contextual_flow.gd")
const PLANCHER := 11.95
var app: Control
var echecs: Array[String] = []
var controles := 0
var sortie := OS.get_environment("CD_PLANCHER_CAPTURES")
var fonds: Array[Control] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame
	var until := Time.get_ticks_msec() + 60000
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	for frame in 3: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func close_gabi() -> void:
	var coach: Variant = app.get("coach")
	if not is_instance_valid(coach): return
	if coach.has_method("fermer_bulle"): coach.fermer_bulle()
	if coach.get("expanded") == true and coach.has_method("close"): coach.close()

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
	var total := 0
	var tailles: Array = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
	# Reprise rapide en local d'un défaut propre au plus petit écran.
	if OS.get_environment("CD_PLANCHER_PETIT") == "1": tailles = tailles.slice(0, 1)
	for taille: Vector2i in tailles:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await settle(8)
		await action_a_faire(taille)
		reception_pleine(taille)
		for ecran: String in ECRANS:
			total += await visiter(ecran, taille)
	print("PLANCHER 12 PX : ", ECRANS.size(), " écrans × 3 tailles, ", total, " textes sous 12 px réels")
	print("PLANCHER 12 PX : ", controles, " contrôles ; ", echecs.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)

const ECRANS := ["Bureau", "Réception", "Effectif", "Contrats", "Vestiaire", "Composition", "Recrutement Base", "Recrutement Plan",
	"Recrutement XV", "Transferts", "Négociation", "Club", "Staff", "Finances", "Calendrier", "Classements", "Sélections", "Avant-match", "Préparation", "Fiche joueur"]

func aller(ecran: String) -> bool:
	close_gabi()
	app.management_ui.roster.immersive_tab = 0
	app.management_ui.erase("recrutement_page")
	app.management_ui.market.immersive_tab = 0
	match ecran:
		"Contrats":
			app._navigate("Effectif"); await settle(3)
			app.management_ui.roster.immersive_tab = 2
			app._render(false)
		"Recrutement Base", "Recrutement Plan", "Recrutement XV":
			app._navigate("Recrutement"); await settle(3)
			var Onglets: Script = load("res://ui/immersive08/recrutement_onglets.gd")
			var onglet: int = {"Recrutement Base": Onglets.BASE, "Recrutement Plan": Onglets.PLAN, "Recrutement XV": Onglets.XV}[ecran]
			Onglets.aller(app, onglet, "")
		"Transferts":
			app._navigate("Recrutement"); await settle(3)
			load("res://ui/immersive08/transfert_kit.gd").ouvrir_liste(app, "tous")
		"Négociation":
			app._navigate("Recrutement"); await settle(3)
			var cible: Dictionary = {}
			for joueur: Variant in app.model.get("market", []):
				if joueur is Dictionary and bool(joueur.get("available", false)): cible = joueur; break
			if cible.is_empty(): return false
			app.SquadViews.contract(app, cible, true)
		"Fiche joueur":
			app._navigate("Effectif"); await settle(3)
			var effectif: Array = app.model.get("squad", [])
			if effectif.is_empty(): return false
			app.navigation_controller.open_entity({"kind": "player", "id": str(effectif[0].id)})
		"Avant-match": app._navigate("Match")
		"Sélections":
			if not app.model.get("international") is Dictionary: return false
			app._navigate("Sélections")
		_: app._navigate(ecran)
	await settle(8)
	close_gabi()
	await settle(2)
	return true

func visiter(ecran: String, taille: Vector2i) -> int:
	if not await aller(ecran): return 0
	var etiquette := "%s %dx%d" % [ecran, taille.x, taille.y]
	var petits: Array[String] = []
	var presents := 0
	for n: Node in app.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0 or c.size.y < 1.0: continue
		var texte := ""
		var corps := 0
		if c is Label or c is Button:
			texte = str(c.get("text"))
			corps = c.get_theme_font_size("font_size")
		elif c is LineEdit:
			texte = str(c.get("text")) + str(c.get("placeholder_text"))
			corps = c.get_theme_font_size("font_size")
		elif c is RichTextLabel:
			texte = (c as RichTextLabel).get_parsed_text()
			corps = c.get_theme_font_size("normal_font_size")
		if texte.strip_edges().is_empty(): continue
		presents += 1
		var reel := float(corps) * absf(c.get_global_transform_with_canvas().get_scale().y)
		if reel < PLANCHER: petits.append("%s « %s » %.1f px" % [nom_lisible(c), texte.strip_edges().left(34), reel])
	if not sortie.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(sortie.path_join("%s-%dx%d.png" % [ecran.to_lower().replace(" ", "-").replace("é", "e").replace("è", "e"), taille.x, taille.y]))
	check(presents > 5, "%s : l'écran affiche du texte (%d)" % [etiquette, presents])
	petits = unique(petits)
	for ligne: String in petits: print("PLANCHER ", etiquette, " : ", ligne)
	check(petits.is_empty(), "%s : aucun texte sous 12 px réels (%d) %s" % [etiquette, petits.size(), str(petits.slice(0, 6))])
	if taille == Vector2i(1280, 720):
		rognes_et_chevauches(ecran, etiquette)
		if ecran == "Fiche joueur": sans_bulle(etiquette)
	return petits.size()

# Fins de ligne tolérées : pastille du numéro posée exprès au coin du rond de note ; bulle de Gabi posée par-dessus le Bureau.
const DEJA_LA := ["se touchent « ▶ » et « Meneur »"]
const DEJA_LA_FINS := ["pastille NoteHorsPoste", "et « ALLONS-Y »", "et « PLUS TARD »"]

## Champ de saisie, menu ou bouton à icône : le texte (ou l'indication) tient entre ses marges, icônes déduites.
func champs_coupes(fautes: Array[String]) -> void:
	for n: Node in app.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not peint(c) or not (c is LineEdit or c is Button): continue
		var texte := ""
		var dispo := c.size.x
		var style := c.get_theme_stylebox("normal")
		if style != null: dispo -= style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT)
		if c is LineEdit:
			var champ := c as LineEdit
			texte = champ.text if not champ.text.is_empty() else champ.placeholder_text
			if champ.clear_button_enabled and not champ.text.is_empty(): dispo -= champ.get_theme_icon("clear").get_width()
		else:
			var b := c as Button
			if b.autowrap_mode != TextServer.AUTOWRAP_OFF or "\n" in b.text or (b.icon == null and not b is OptionButton and not b.clip_text): continue
			texte = b.text
			var separation := b.get_theme_constant("h_separation")
			if b is OptionButton: dispo -= b.get_theme_icon("arrow").get_width() + separation
			if b.icon != null:
				var large := b.icon.get_width()
				var maximum := b.get_theme_constant("icon_max_width")
				if maximum > 0: large = mini(large, maximum)
				dispo -= large + separation
		if texte.strip_edges().is_empty(): continue
		var voulu := c.get_theme_font("font").get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
		if voulu > dispo + 1.0: fautes.append("champ ou menu coupé « %s » (%.0f pour %.0f)" % [texte.left(34), voulu, dispo])

## Pastilles (petit fond portant un mot) et petites icônes : rien d'étranger ne passe dessus.
func pastilles_recouvertes(textes: Array[Dictionary], fautes: Array[String]) -> void:
	var pastilles: Array[Control] = []
	var icones: Array[Control] = []
	for n: Node in app.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not peint(c): continue
		var zone: Rect2 = c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
		if not a_l_ecran(c, zone.get_center()): continue
		if c is Panel and zone.size.y >= 10.0 and zone.size.y <= 24.0 and zone.size.x <= 260.0 and c.get_children().any(func(f: Node): return f is Label and not (f as Label).text.is_empty()): pastilles.append(c)
		elif c is TextureRect and zone.size.x <= 24.0 and zone.size.y <= 24.0 and zone.size.x >= 6.0: icones.append(c)
	for pastille: Control in pastilles:
		var zone: Rect2 = pastille.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, pastille.size)
		for e: Dictionary in textes:
			var c: Control = e.noeud
			if c != pastille and not pastille.is_ancestor_of(c) and not c.is_ancestor_of(pastille) and zone.grow(-.5).intersects(e.rect):
				fautes.append("« %s » sur la pastille %s" % [e.texte, nom_lisible(pastille)])
		for icone: Control in icones:
			if not pastille.is_ancestor_of(icone) and zone.grow(-.5).intersects(icone.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, icone.size)):
				fautes.append("icône %s sur la pastille %s" % [nom_lisible(icone), nom_lisible(pastille)])
	for icone: Control in icones:
		var zone: Rect2 = icone.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, icone.size)
		for e: Dictionary in textes:
			var c: Control = e.noeud
			if not c.is_ancestor_of(icone) and not icone.is_ancestor_of(c) and zone.grow(-1.5).intersects(e.rect):
				fautes.append("icône %s sur « %s »" % [nom_lisible(icone), e.texte])

## Le point n'est ni sorti d'une liste défilée ou d'un cadre qui coupe, ni caché sous un fond opaque peint après.
func a_l_ecran(c: Control, point: Vector2) -> bool:
	var a: Node = c.get_parent()
	while a is Control:
		var p := a as Control
		if (p.clip_contents or p is ScrollContainer) and not (p.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, p.size)).has_point(Vector2((p.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, p.size)).get_center().x, point.y)): return false
		a = a.get_parent()
	for f: Control in fonds:
		if f != c and not f.is_ancestor_of(c) and not c.is_ancestor_of(f) and f.is_greater_than(c) and (f.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, f.size)).has_point(point): return false
	return true

## Fonds opaques visibles (fenêtres, bandeaux fixes, bulles).
func relever_fonds() -> void:
	fonds.clear()
	for n: Node in app.find_children("*", "Control", true, false):
		var c := n as Control
		if not (c is Panel or c is PanelContainer) or not c.is_visible_in_tree() or not peint(c): continue
		var style := c.get_theme_stylebox("panel") as StyleBoxFlat
		if style != null and style.bg_color.a > .9 and c.size.y > 40.0: fonds.append(c)

## Libellés raccourcis de la fiche : aucune bulle au survol.
func sans_bulle(etiquette: String) -> void:
	var raccourcis := 0
	var bulles: Array[String] = []
	for n: Node in app.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or not l.has_meta("libelle_raccourci"): continue
		raccourcis += 1
		if not l.tooltip_text.is_empty(): bulles.append(l.text)
	check(raccourcis > 0, etiquette + " : au moins un libellé raccourci")
	check(bulles.is_empty(), "%s : aucune bulle sur les libellés raccourcis %s" % [etiquette, str(bulles)])

## Encre d'un texte d'une seule ligne (corps des lettres, sans les jambages), en pixels de la fenêtre ; {} sinon.
func encre(c: Control) -> Dictionary:
	var texte := ""
	var alignement := HORIZONTAL_ALIGNMENT_LEFT
	var coupe := false
	var marge := 0.0
	if c is Label:
		var l := c as Label
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF or "\n" in l.text: return {}
		texte = l.text
		alignement = l.horizontal_alignment
		coupe = l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING
	elif c is Button:
		var b := c as Button
		if b.autowrap_mode != TextServer.AUTOWRAP_OFF or "\n" in b.text or b.icon != null or b is OptionButton: return {}
		texte = b.text
		alignement = b.alignment
		coupe = b.clip_text or b.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING
		var boite := b.get_theme_stylebox("normal")
		if boite != null: marge = boite.get_margin(SIDE_LEFT)
	if texte.strip_edges().is_empty(): return {}
	var police: Font = c.get_theme_font("font")
	var corps: int = c.get_theme_font_size("font_size")
	var voulu := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	var large := minf(voulu, c.size.x) if coupe else voulu
	var x := marge
	if alignement == HORIZONTAL_ALIGNMENT_CENTER: x = (c.size.x - large) / 2.0
	elif alignement == HORIZONTAL_ALIGNMENT_RIGHT: x = c.size.x - large - marge
	var haut := police.get_height(corps)
	var y := 0.0
	if c is Button or (c as Label).vertical_alignment == VERTICAL_ALIGNMENT_CENTER: y = (c.size.y - haut) / 2.0
	elif (c as Label).vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM: y = c.size.y - haut
	var montant := police.get_ascent(corps)
	var rect: Rect2 = c.get_global_transform_with_canvas() * Rect2(x, y + montant * .3, large, montant * .65)
	return {"noeud": c, "texte": texte.strip_edges().left(34), "rect": rect, "points": voulu > c.size.x + 1.0 and coupe}

## Transparence cumulée et boîtes qui coupent : le texte réellement peint.
func peint(c: Control) -> bool:
	var n: Node = c
	var alpha := 1.0
	while n is CanvasItem:
		alpha *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	return alpha > .05

## À 1280 × 720 : aucun texte hors de sa boîte (fenêtre, ancêtre qui coupe, tuile du bandeau), aucun texte qui en touche
## un autre, aucun texte sur une jauge voisine.
func rognes_et_chevauches(ecran: String, etiquette: String) -> void:
	relever_fonds()
	var textes: Array[Dictionary] = []
	for n: Node in app.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0 or not (c is Label or c is Button) or not peint(c): continue
		var e := encre(c)
		if not e.is_empty() and a_l_ecran(c, (e.rect as Rect2).get_center()) and Rect2(Vector2.ZERO, Vector2(1280, 720)).intersects(e.rect): textes.append(e)
	var fautes: Array[String] = []
	var points: Array[String] = []
	for e: Dictionary in textes:
		var c: Control = e.noeud
		var r: Rect2 = e.rect
		if e.points: points.append("points de suspension « %s »" % e.texte)
		var cadre := Rect2(0, 0, 1280, 720)
		var a: Node = c.get_parent()
		var hors := false
		while a is Control:
			var p := a as Control
			var defile := p is ScrollContainer and (p as ScrollContainer).horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
			if defile: break
			if p.clip_contents or p is ScrollContainer or p.name == "RosterTuilesTotaux":
				var zone: Rect2 = p.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, p.size)
				if r.get_center().y < zone.position.y or r.get_center().y > zone.end.y: hors = true
				else: cadre = cadre.intersection(Rect2(zone.position.x, cadre.position.y, zone.size.x, cadre.size.y))
			a = a.get_parent()
		if not hors and (r.position.x < cadre.position.x - 1.0 or r.end.x > cadre.end.x + 1.0):
			fautes.append("rogné « %s » (%.0f–%.0f hors de %.0f–%.0f)" % [e.texte, r.position.x, r.end.x, cadre.position.x, cadre.end.x])
		for f: Node in c.get_parent().get_children():
			var jauge := f as Panel
			if jauge == null or jauge == c or not jauge.is_visible_in_tree(): continue
			var zone: Rect2 = jauge.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, jauge.size)
			# Un rail de jauge est court ; les lignes du terrain traversent tout le panneau.
			if zone.size.y <= 8.0 and zone.size.x >= 30.0 and zone.size.x <= 300.0 and r.grow_individual(2, 0, 2, 0).intersects(zone):
				fautes.append("sur une jauge « %s »" % e.texte)
	for i in textes.size():
		for j in range(i + 1, textes.size()):
			var x: Dictionary = textes[i]
			var y: Dictionary = textes[j]
			var cx: Control = x.noeud
			var cy: Control = y.noeud
			if cx.is_ancestor_of(cy) or cy.is_ancestor_of(cx): continue
			# Ombre ou doublure : le même texte au même endroit.
			if x.texte == y.texte and (x.rect as Rect2).position.distance_to((y.rect as Rect2).position) < 4.0: continue
			if (x.rect as Rect2).grow_individual(1.5, 0, 1.5, 0).intersects(y.rect):
				fautes.append("se touchent « %s » et « %s »" % [x.texte, y.texte])
	champs_coupes(fautes)
	pastilles_recouvertes(textes, fautes)
	for ligne: String in unique(points): fautes.append(ligne)
	fautes = fautes.filter(func(f: String): return not DEJA_LA_FINS.any(func(d: String): return f.ends_with(d)))
	fautes = unique(fautes)
	# Déjà ainsi avant le plancher de 12 px : signalé, non bloquant.
	for ancien: String in DEJA_LA:
		if fautes.has(ancien):
			print("PLANCHER-DEJA-LA ", etiquette, " : ", ancien)
			fautes.erase(ancien)
	for ligne: String in fautes: print("PLANCHER-ROGNE ", etiquette, " : ", ligne)
	check(fautes.is_empty(), "%s : ni texte rogné ni textes qui se touchent (%d) %s" % [etiquette, fautes.size(), str(fautes.slice(0, 6))])

func unique(liste: Array[String]) -> Array[String]:
	var vu := {}
	var sortie: Array[String] = []
	for ligne: String in liste:
		if not vu.has(ligne): vu[ligne] = true; sortie.append(ligne)
	return sortie

## Nom du nœud, précédé de celui de son parent quand Godot l'a nommé automatiquement (« @Label@123 »).
func nom_lisible(c: Control) -> String:
	var nom := str(c.name)
	var parent := c.get_parent()
	var pas := 0
	while nom.begins_with("@") and parent != null and pas < 6:
		nom = str(parent.name) + "/" + nom
		parent = parent.get_parent()
		pas += 1
	return nom

## Bouton rouge « ACTION À FAIRE » avec deux actions : la pastille du nombre ne recouvre aucune lettre du libellé, et le
## libellé comme la pastille restent à 12 px réels au moins.
func action_a_faire(taille: Vector2i) -> void:
	var file: Array = []
	for index in 2: file.append({"id": "club-meeting:test:%d" % index, "kind": "board", "reason": "x", "completed": false})
	var avant: Variant = app.model.clubLife.clubMeetings.get("queue", [])
	app.model.clubLife.clubMeetings.scene = null
	app.model.clubLife.clubMeetings.queue = file
	for meta: String in ["barre_avance", "barre_avance_fin"]:
		if app.has_meta(meta): app.remove_meta(meta)
	app._navigate("Bureau")
	app._update_live_bar()
	await settle(8)
	close_gabi()
	await settle(2)
	var etiquette := "Action à faire %dx%d" % [taille.x, taille.y]
	var bouton := app.find_child("ImmersiveContinue", true, false) as Button
	var libelle := bouton.get_node_or_null("ContinueLabel") as Label if bouton != null else null
	var compte := bouton.get_node_or_null("ContinueCount") as Control if bouton != null else null
	var chiffre := compte.get_node_or_null("ContinueCountText") as Label if compte != null else null
	check(libelle != null and compte != null and chiffre != null, etiquette + " : libellé et pastille présents (route %s, bouton %s, texte %s)" % [app.route, str(bouton), libelle.text if libelle != null else "?"])
	if libelle != null and compte != null and chiffre != null:
		var echelle := absf(libelle.get_global_transform_with_canvas().get_scale().x)
		var police: Font = libelle.get_theme_font("font")
		var corps := libelle.get_theme_font_size("font_size")
		var largeur := police.get_string_size(libelle.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x * echelle
		var texte := Rect2(libelle.get_global_rect().position.x, libelle.get_global_rect().position.y, largeur, libelle.get_global_rect().size.y)
		check(not texte.intersects(compte.get_global_rect().grow(-1.0)), "%s : la pastille ne recouvre pas le libellé (texte %s, pastille %s)" % [etiquette, str(texte), str(compte.get_global_rect())])
		var indice := bouton.get_node_or_null("ContinueHint") as Label
		if indice != null: check(not compte.get_global_rect().intersects(indice.get_global_rect().grow(-1.0)), "%s : la pastille ne recouvre pas « Espace »" % etiquette)
		for n: Control in [libelle, chiffre]:
			var reel := float((n as Label).get_theme_font_size("font_size")) * absf(n.get_global_transform_with_canvas().get_scale().y)
			check(reel >= PLANCHER, "%s : « %s » à %.1f px réels" % [etiquette, (n as Label).text, reel])
	if not sortie.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(sortie.path_join("action-a-faire-%dx%d.png" % [taille.x, taille.y]))
	app.model.clubLife.clubMeetings.queue = avant
	app._update_live_bar()
	await settle(3)

## Réception pleine (jusqu'aux douze services, En attente, Favoris, Archives) : toutes les pastilles tiennent sur une seule rangée.
func reception_pleine(taille: Vector2i) -> void:
	var Liste: Script = load("res://ui/immersive08/reception_liste.gd")
	var Canvas: Script = load("res://ui/immersive08/reception_canvas.gd")
	var filtres: Array = [["À décider 12", "", 0, "", "", Color.WHITE, "", false, ""], ["À savoir 14", "", 0, "", "", Color.WHITE, "", false, ""], ["Non lus 26", "", 0, "", "", Color.WHITE, "mail", false, ""]]
	# 1920 × 1080 et plus : les douze services à la fois ; en 1280 × 720 (texte de 13 px sur une page de 1124 px), huit à la fois.
	var services: Array = Canvas.SERVICES if taille.x >= 1920 else Canvas.SERVICES.slice(0, 8)
	for service: String in services: filtres.append(["%s 12" % service, "", 0, "", "", Color.WHITE, "home", false, ""])
	filtres.append(["En attente 3", "", 0, "", "", Color.WHITE, "", false, ""])
	filtres.append(["Favoris 4", "", 0, "", "", Color.WHITE, "star", false, ""])
	filtres.append(["Archives 120", "", 0, "", "", Color.WHITE, "", false, ""])
	var niveau: int = Liste._niveau_compact(filtres)
	var largeur: float = Liste.largeur_rangee(filtres, niveau)
	check(largeur <= Canvas.PAGE.x - 16.0, "Réception pleine %dx%d : %d pastilles sur une seule rangée (%.0f / %.0f, niveau %d)" % [taille.x, taille.y, filtres.size(), largeur, Canvas.PAGE.x - 16.0, niveau])
