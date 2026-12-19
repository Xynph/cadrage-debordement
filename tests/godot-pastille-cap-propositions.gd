extends SceneTree
## Harnais de capture (propositions, rien d'intégré) : « pastille de cap » sur l'Effectif et la fiche joueur, et « Ce qui a bougé »
## dans la carte « Précédemment » du Bureau. Le vrai écran Godot est dessiné par le jeu ; chaque variante est greffée dessus APRÈS coup
## (nœuds marqués « pc_greffe », retirés entre deux variantes). Les caps et les « bouge » sont fabriqués ici (le modèle n'en a pas encore
## dans une carrière neuve). Sortie : CD_PC_OUT (défaut E:/Cadrage-Debordement/captures/pastille-cap/). CD_PC_ETAPES : pastille,bureau.
const Flow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Ligne = preload("res://ui/immersive08/office_precedemment.gd")
const Fiche = preload("res://ui/conversation_fiche.gd")
const TAILLES := {"1080": Vector2i(1920, 1080), "1440": Vector2i(2560, 1440), "720": Vector2i(1280, 720)}
const TEXTES := "E:/Cadrage-Debordement/worktrees/pastille-cap-20261219/native/engine/precedemment-textes.json"
var app: Control
var sortie := "E:/Cadrage-Debordement/captures/pastille-cap/"
var bouge: Array = []

func _initialize() -> void: call_deferred("run")

func settle(frames := 10) -> void:
	if is_instance_valid(app):
		var limite := Time.get_ticks_msec() + 30000
		while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	for f in frames: await process_frame
	if is_instance_valid(app) and is_instance_valid(app.coach): app.coach.visible = false
	if is_instance_valid(app):
		for g: Node in app.find_children("GabiGuidage", "", true, false): (g as CanvasItem).visible = false

func capture(nom: String) -> void:
	DirAccess.make_dir_recursive_absolute(sortie)
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	if image != null: image.save_png("%s%s.png" % [sortie, nom])
	print("PC capture ", nom, " ", image.get_size() if image != null else "—")

func nettoyer(racine: Node) -> void:
	for n: Node in racine.find_children("*", "", true, false):
		if is_instance_valid(n) and n.has_meta("pc_greffe") and not n.is_queued_for_deletion():
			n.get_parent().remove_child(n)
			n.queue_free()

# ---------------------------------------------------------------------------------------------------------
# Petites pièces (unités de design : x density = pixels)
# ---------------------------------------------------------------------------------------------------------
func marquer(n: Control) -> Control:
	n.set_meta("pc_greffe", true)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.tooltip_text = ""
	return n

func glyphe(parent: Control, r: Rect2, texte: String, taille: int, couleur: Color, poids := 800) -> Label:
	var l := D.text(parent, r.position.x, r.position.y + r.size.y, texte, taille, couleur, poids, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	l.position = r.position * C.density
	l.size = r.size * C.density
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	marquer(l)
	return l

func disque(parent: Control, r: Rect2, joueur: Dictionary) -> Control:
	var cote := r.size.x * C.density
	var d := Panel.new()
	var forme := StyleBoxFlat.new()
	forme.bg_color = Charte.PANNEAU_3
	forme.set_corner_radius_all(int(ceilf(cote / 2.0)))
	forme.anti_aliasing = true
	d.add_theme_stylebox_override("panel", forme)
	d.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	parent.add_child(d)
	d.position = r.position * C.density
	d.size = Vector2(cote, cote)
	marquer(d)
	if not joueur.is_empty():
		var image := G.portrait(int(joueur.get("portraitIndex", 0)), int(cote * 1.12), joueur)
		image.tooltip_text = ""
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.position = Vector2(cote * -0.06, cote * -0.02)
		image.size = Vector2(cote * 1.12, cote * 1.12)
		d.add_child(image)
	return d

func anneau(parent: Control, r: Rect2, couleur: Color, epaisseur: int) -> Panel:
	var p := Panel.new()
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = couleur
	s.set_border_width_all(epaisseur)
	s.set_corner_radius_all(int(ceilf(r.size.x * C.density / 2.0)))
	s.anti_aliasing = true
	p.add_theme_stylebox_override("panel", s)
	parent.add_child(p)
	p.position = r.position * C.density
	p.size = r.size * C.density
	marquer(p)
	return p

func fond(parent: Control, r: Rect2, couleur: Color, bord := Color.TRANSPARENT) -> Panel:
	var p := D.rect(parent, r, couleur, Charte.RAYON_PILULE, bord)
	marquer(p)
	return p

# ---------------------------------------------------------------------------------------------------------
# ÉLÉMENT 1 : pastille de cap, greffée sur la lettre actuelle (`rond` = la pastille de lettre du jeu)
# sens : 1 gain, -1 perte ; idx : indice de lettre ACTUELLE ; la précédente = idx - sens.
# ---------------------------------------------------------------------------------------------------------
func greffer(v: String, parent: Control, rond: Control, sens: int, idx: int) -> void:
	var d := C.density
	var x := rond.position.x / d
	var y := rond.position.y / d
	var cote := rond.size.x / d
	var k := cote / 32.0
	var ton := Charte.GAIN if sens > 0 else Charte.PERTE
	var signe := "▲" if sens > 0 else "▼"
	match v:
		"A":
			# Chevron nu collé à gauche de la lettre, plein corps de la pastille.
			glyphe(parent, Rect2(x - 19.0 * k, y + 2.0 * k, 18.0 * k, cote - 4.0 * k), signe, int(18 * k), ton, 900)
		"B":
			# « lettre précédente ▸ lettre actuelle » : petite pastille de lettre (même barème), flèche, puis la lettre du jeu.
			var p := 26.0 * k
			var xp := x - 20.0 * k - p - 4.0 * k
			Notation.pastille(parent, xp, y + cote / 2.0, idx - sens, p, "")
			var rp := parent.get_child(parent.get_child_count() - 1) as Control
			marquer(rp)
			for n: Node in rp.find_children("*", "Control", true, false): marquer(n as Control)
			rp.modulate = Color(1, 1, 1, 0.78)
			glyphe(parent, Rect2(xp + p + 1.0 * k, y + 2.0 * k, 17.0 * k, cote - 4.0 * k), "▸", int(17 * k), ton, 900)
		"C":
			# Liseré rond de la couleur d'état autour de la lettre actuelle + petit chevron posé sur le liseré, en haut à droite.
			anneau(parent, Rect2(x - 2.0 * k, y - 2.0 * k, cote + 4.0 * k, cote + 4.0 * k), ton, maxi(3, roundi(3.0 * k * maxf(d, 1.0))))
			var b := 19.0 * k
			fond(parent, Rect2(x + cote - b * 0.6, y - 2.5 * k, b, b), Charte.ENCRE, ton)
			glyphe(parent, Rect2(x + cote - b * 0.6, y - 2.5 * k, b, b), signe, int(13 * k), ton, 900)

func lettre_de(joueur: Dictionary) -> int:
	return int(Notation.resume(app.model, joueur, true).niveau)

func effectif_pastilles(nom_taille: String) -> void:
	app._navigate("Effectif")
	await settle(14)
	var page := app.find_child("CarnetSquad", true, false)
	var lignes: Array = page.rows.get_children().filter(func(n: Node): return n is Button and n.has_meta("player_id"))
	var etats := {1: 1, 3: -1, 5: 1, 8: -1}
	for v: String in ["A", "B", "C"]:
		nettoyer(page)
		for i: int in etats:
			if i >= lignes.size(): continue
			var ligne: Button = lignes[i]
			var rond := ligne.get_node_or_null("RosterLevel") as Control
			if rond == null: print("PC pas de RosterLevel ligne ", i); continue
			var joueur := Fiche.joueur(app.model, str(ligne.get_meta("player_id")))
			if joueur.is_empty(): print("PC joueur introuvable ", ligne.get_meta("player_id")); continue
			greffer(v, ligne, rond, etats[i], lettre_de(joueur))
		await settle(3)
		await capture("pastille-%s-%s" % [v, nom_taille])
	nettoyer(page)
	await settle(2)
	await capture("pastille-aucun-effectif-%s" % nom_taille)

func fiche_pastilles(nom_taille: String) -> void:
	var page := app.find_child("CarnetSquad", true, false)
	var lignes: Array = page.rows.get_children().filter(func(n: Node): return n is Button and n.has_meta("player_id"))
	var id := str(lignes[1].get_meta("player_id"))
	app.selected_player = id
	app.navigation_controller.open_entity({"kind": "player", "id": id, "section": ""})
	await settle(24)
	var rond := app.find_child("PlayerGlobalRating", true, false) as Control
	if rond == null:
		print("PC fiche : PlayerGlobalRating introuvable")
		return
	var joueur := Fiche.joueur(app.model, id)
	var idx := lettre_de(joueur)
	await capture("pastille-aucun-fiche-%s" % nom_taille)
	for v: String in ["A", "B", "C"]:
		for etat: Array in [["", 1], ["-recul", -1]]:
			nettoyer(app)
			greffer(v, rond.get_parent(), rond, int(etat[1]), idx)
			await settle(3)
			await capture("pastille-%s-fiche%s-%s" % [v, etat[0], nom_taille])
	nettoyer(app)

# ---------------------------------------------------------------------------------------------------------
# ÉLÉMENT 2 : « Ce qui a bougé »
# ---------------------------------------------------------------------------------------------------------
func preparer_bouge() -> void:
	var modeles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEXTES)).get("bouge", {})
	var squad: Array = app.model.get("squad", [])
	bouge = []
	var genres := ["progres", "recul", "blessure"]
	var pas := [2, 6, 11]
	for i in 3:
		var j: Dictionary = squad[mini(pas[i], squad.size() - 1)]
		var nom: String = str(Fiche.noms(str(j.get("name", "")))[1]).capitalize()
		bouge.append({"genre": genres[i], "id": str(j.id), "joueur": j, "texte": str(modeles.get(genres[i], "")).replace("{joueur}", nom)})
	var adversaire := "Stade Rochelais"
	for f: Variant in app.model.get("calendar", []):
		if f is Dictionary and f.get("away") is Dictionary and str(f.away.get("id", "")) != "102" and not str(f.away.get("name", "")).is_empty():
			adversaire = str(f.away.name)
			break
	var p: Dictionary = app.model.get("precedemment", {}) if app.model.get("precedemment") is Dictionary else {}
	p["titre"] = "Précédemment"
	p["dernier"] = {"issue": "victoire", "resultat": "Victoire", "adversaire": adversaire, "score": "27-14", "competition": "Championnat", "essaisTexte": "3 essais à 1", "date": str(app.model.meta.calendarToday)}
	p["modeles"] = {"courrier": {"un": "1 courrier à traiter", "plusieurs": "{n} courriers à traiter"}}
	app.model["precedemment"] = p

func bureau() -> Control:
	app.management_ui.erase("fiche_joueur")
	Ligne.n_force = 3
	Ligne.armer(app, true, str(app.model.meta.calendarToday))
	app._navigate("Bureau")
	await settle(14)
	if is_instance_valid(app.coach):
		if app.coach.has_method("close") and app.coach.expanded: app.coach.close()
		app.coach.fermer_bulle()
	await settle(8)
	return app.find_child("OfficePrecedemment", true, false) as Control

func dump(n: Node, d: int, max_d: int) -> void:
	if d > max_d: return
	var s := "  ".repeat(d) + n.name + " <" + n.get_class() + ">"
	if n is Control: s += " " + str((n as Control).get_global_rect())
	if n is Label: s += " '" + (n as Label).text + "'"
	print("PCT ", s)
	for c in n.get_children(): dump(c, d + 1, max_d)

func texte_bouge(parent: Control, x: float, base_y: float, b: Dictionary, taille: int) -> float:
	# Retourne la largeur posée du « signe + texte » (signe de la couleur d'état, jamais seul : le texte dit « cap », « recule », « blessé »).
	var ton := Charte.GAIN
	var signe := "▲"
	if b.genre == "recul": ton = Charte.PERTE; signe = "▼"
	if b.genre == "blessure": ton = Charte.PERTE; signe = "✚"
	var lt := D.text(parent, 0, 0, b.texte, taille, Charte.IVOIRE, 700)
	var w := lt.size.x / C.density
	lt.queue_free()
	return w

func bouge_A(card: Control, page: Control, ribbon_h: float) -> void:
	var d := C.density
	var h2 := 46.0
	# Le Bureau tient exactement dans l'écran : la seconde ligne coûte 46 u de hauteur. Ici « Premiers pas » est masqué (le bouton « Masquer »
	# du Bureau existe) pour que rien ne soit coupé ; l'écart est à reprendre à l'intégration.
	var premiers := page.get_node_or_null("GabiPremiersPasCarte") as Control
	if premiers != null and premiers.visible:
		var gain := card.position.y - premiers.position.y
		premiers.visible = false
		for n: Node in page.get_children():
			if n is Control and n != premiers and not n.has_meta("pc_greffe") and (n as Control).position.y >= card.position.y - 2.0:
				(n as Control).position.y -= gain
	var ancien_bas := card.position.y + card.size.y
	for n: Node in page.get_children():
		if n is Control and n != card and not n.has_meta("pc_greffe") and (n as Control).position.y >= ancien_bas - 2.0:
			(n as Control).position.y += h2 * d
	card.size.y += h2 * d
	var cy := ribbon_h + h2 / 2.0
	var filet := D.rect(card, Rect2(24, ribbon_h - 1, card.size.x / d - 48, 1), Charte.FILET)
	marquer(filet)
	var t := D.text(card, 28, cy + 6, "CE QUI A BOUGÉ", 17, Charte.IVOIRE_2, 800, 0)
	marquer(t)
	var x := 28.0 + t.size.x / d + 26.0
	for b: Dictionary in bouge:
		var x_debut := x
		disque(card, Rect2(x, cy - 15, 30, 30), b.joueur)
		x += 38.0
		var ton := Charte.GAIN if b.genre == "progres" else Charte.PERTE
		var signe := "▲" if b.genre == "progres" else ("▼" if b.genre == "recul" else "✚")
		marquer(D.text(card, x, cy + 7, signe, 17, ton, 900, 0))
		x += 24.0
		var tx := D.text(card, x, cy + 7, b.texte, 20, Charte.IVOIRE, 700, 0)
		marquer(tx)
		x += tx.size.x / d + 40.0
		lien_joueur(card, Rect2(x_debut - 4.0, cy - 22.0, x - x_debut - 32.0, 44.0), str(b.id))

func bouge_B(card: Control, ribbon_h: float) -> void:
	var d := C.density
	var x0 := 0.0
	for n: Node in card.get_children():
		if n is Label and n.name.begins_with("OfficePrecedemmentTexte"): x0 = maxf(x0, (n.position.x + n.size.x) / d)
	var x1 := card.size.x / d - 20.0
	var cour := card.get_node_or_null("OfficePrecedemmentCourriers") as Control
	if cour != null: x1 = cour.position.x / d - 20.0
	var x := x0 + 22.0
	var h := ribbon_h - 16.0
	var cy := ribbon_h / 2.0
	var posees := 0
	for b: Dictionary in bouge:
		var lt := texte_bouge(card, 0, 0, b, 18)
		var w := 8.0 + (h - 8.0) + 8.0 + 20.0 + lt + 14.0
		if x + w > x1: break
		fond(card, Rect2(x, cy - h / 2.0, w, h), Charte.PANNEAU_3)
		lien_joueur(card, Rect2(x, cy - h / 2.0, w, h), str(b.id))
		disque(card, Rect2(x + 4, cy - (h - 8.0) / 2.0, h - 8.0, h - 8.0), b.joueur)
		var ton := Charte.GAIN if b.genre == "progres" else Charte.PERTE
		var signe := "▲" if b.genre == "progres" else ("▼" if b.genre == "recul" else "✚")
		var xs := x + 4 + (h - 8.0) + 8.0
		glyphe(card, Rect2(xs, cy - h / 2.0, 18, h), signe, 16, ton, 900)
		var tx := D.text(card, xs + 20.0, cy + 6, b.texte, 18, Charte.IVOIRE, 700, 0)
		marquer(tx)
		x += w + 10.0
		posees += 1
	print("PC bouge B pastilles posées ", posees, " sur ", bouge.size(), " (zone ", x0, " → ", x1, ")")

func bouge_C(card: Control, page: Control, ribbon_h: float) -> void:
	# Bloc titré dans la colonne de droite, façon blocs du Bureau (titre capitales condensées + lien) : le ruban se raccourcit devant lui,
	# la colonne de droite descend d'autant (l'Infirmerie, vide ici, cède la place).
	var d := C.density
	var colonne := page.get_node("OfficeFixture") as Control
	var larg := colonne.size.x / d
	var haut_dispo := (colonne.position.y - card.position.y) / d
	var pas := 40.0
	var haut := 52.0 + pas * bouge.size() + 6.0
	var delta := maxf(0.0, haut - haut_dispo + 8.0)
	for nom: String in ["OfficeFixture", "OfficeGroup"]:
		var n := page.get_node(nom) as Control
		n.position.y += delta * d
	var g := page.get_node("OfficeGroup") as Control
	g.size.y = maxf(60.0 * d, g.size.y - delta * d)
	var recul := (card.size.x - (colonne.position.x - card.position.x - 14.0 * d))
	for n: Node in card.get_children():
		if n is Control and (n as Control).position.x > card.size.x * 0.6: (n as Control).position.x -= recul
	card.size.x = colonne.position.x - card.position.x - 14.0 * d
	var bloc := Panel.new()
	bloc.add_theme_stylebox_override("panel", Charte.style_panneau(card.get_theme_stylebox("panel").bg_color, maxi(3, C.px(20)), 0))
	page.add_child(bloc)
	bloc.position = Vector2(colonne.position.x, card.position.y)
	bloc.size = Vector2(larg * d, (haut_dispo + delta) * d)
	marquer(bloc)
	bloc.name = "OfficeBouge"
	marquer(D.text(bloc, 20, 36, "CE QUI A BOUGÉ", 24, Charte.IVOIRE, 800, 0))
	marquer(D.text(bloc, larg - 18, 34, "Effectif →", 17, Charte.IVOIRE_2, 700, 110, HORIZONTAL_ALIGNMENT_RIGHT))
	marquer(D.rect(bloc, Rect2(20, 46, larg - 40, 1), Charte.FILET))
	var y := 52.0
	for b: Dictionary in bouge:
		disque(bloc, Rect2(20, y + 4, 30, 30), b.joueur)
		var ton := Charte.GAIN if b.genre == "progres" else Charte.PERTE
		var signe := "▲" if b.genre == "progres" else ("▼" if b.genre == "recul" else "✚")
		glyphe(bloc, Rect2(56, y, 18, 38), signe, 16, ton, 900)
		marquer(D.text(bloc, 78, y + 25, b.texte, 18, Charte.IVOIRE, 700, larg - 96))
		y += pas

func bureau_captures(nom_taille: String) -> void:
	var card := await bureau()
	if card == null:
		print("PC bureau : ruban absent")
		return
	var page := card.get_parent() as Control
	if nom_taille == "1080": dump(page, 0, 1)
	await capture("bouge-base-%s" % nom_taille)
	var d := C.density
	var ribbon_h := card.size.y / d
	for v: String in ["A", "B", "C"]:
		card = await bureau()
		page = card.get_parent() as Control
		match v:
			"A": bouge_A(card, page, ribbon_h)
			"B": bouge_B(card, ribbon_h)
			"C": bouge_C(card, page, ribbon_h)
		await settle(3)
		await capture("bouge-%s-%s" % [v, nom_taille])
		var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
		print("PC bureau ", v, " ", nom_taille, " défilement ", barre.max_value - barre.page)

# ---------------------------------------------------------------------------------------------------------
# V2 (verdict art-director du 19/12) : pilule pleine GAIN / PERTE avec la lettre atteinte, ≥ 18 px à 1080p
# ---------------------------------------------------------------------------------------------------------
const Fleches = preload("res://ui/fleches_progression.gd")
var tous_bouge: Array = []
var lien_essai: Button = null

func largeur_texte(texte: String, taille: int, poids := 800) -> float:
	return C.font(poids).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

## Pilule pleine « ▲ B+ » : fond GAIN (PERTE), encre sombre. h en unités (30 u = 22 px à 1080, 15 px à 720). Renvoie la largeur.
func pilule(parent: Control, x: float, cy: float, sens: int, idx: int, h := 30.0, taille := 18) -> float:
	var ton := Charte.GAIN if sens > 0 else Charte.PERTE
	var texte := ("▲ " if sens > 0 else "▼ ") + Notation.texte_lettre(idx)
	var w := largeur_texte(texte, taille) + 20.0
	fond(parent, Rect2(x, cy - h / 2.0, w, h), ton)
	glyphe(parent, Rect2(x, cy - h / 2.0, w, h), texte, taille, Charte.ENCRE, 800)
	return w

func fleche_existante(parent: Control, zone: Rect2, cran: int) -> void:
	var p := Fleches.pastille(parent, zone, cran, "")
	p.set_meta("pc_greffe", true)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE

func greffer_v2(v: String, ligne: Control, rond: Control, sens: int, idx: int, avec_fleche := true) -> void:
	var d := C.density
	var x := rond.position.x / d
	var cy := (rond.position.y + rond.size.y / 2.0) / d
	var hl := ligne.size.y / d
	if avec_fleche: fleche_existante(ligne, Rect2(x + 34.0, hl / 2.0 - 14.0, 44, 28), 2 if sens > 0 else -2)
	var ton := Charte.GAIN if sens > 0 else Charte.PERTE
	match v:
		"A":
			var texte := ("▲ " if sens > 0 else "▼ ") + Notation.texte_lettre(idx)
			var w := largeur_texte(texte, 18) + 20.0
			pilule(ligne, x - w - 5.0, cy, sens, idx)
		"B":
			marquer(D.rect(ligne, Rect2(0, 0, 6, hl), ton))
			var nom := ligne.get_node_or_null("RosterNom") as Label
			var xn := x - 200.0
			if nom != null:
				xn = nom.position.x / d + largeur_texte(nom.text, 20, 600) + 12.0 + 20.0 + 10.0
				for c: Node in ligne.get_children():
					if c.name.begins_with("CarteJoueurInfo_"): xn = ((c as Control).position.x + (c as Control).size.x) / d + 8.0
			pilule(ligne, xn, cy, sens, idx)

func effectif_v2(nom_taille: String) -> void:
	app._navigate("Effectif")
	await settle(14)
	var page := app.find_child("CarnetSquad", true, false)
	var etats := {1: 1, 3: -1, 5: 1, 8: -1}
	var fleches := {1: true, 3: true, 5: false, 8: false}
	for onglet: int in [0, 3]:
		if onglet == 3:
			var b := app.find_child("RosterTab3", true, false) as Button
			if b != null: b.pressed.emit()
			await settle(14)
			page = app.find_child("CarnetSquad", true, false)
			if nom_taille == "1080": dump(page, 0, 3)
		var lignes: Array = page.rows.get_children().filter(func(n: Node): return n is Button and n.has_meta("player_id"))
		for sc: Node in page.find_children("*", "ScrollContainer", true, false): (sc as ScrollContainer).scroll_vertical = 0
		await settle(3)
		print("PC lignes ", lignes.size(), " onglet ", onglet, " niveau_trouve ", lignes[1].get_node_or_null("RosterLevel") != null)
		if onglet == 3:
			for n: Node in lignes[1].get_children(): print("PCR ", n.name, " ", n.get_class())
		await capture("pastille-v2-aucun-%s-%s" % ["dev" if onglet == 3 else "vue", nom_taille])
		for v: String in ["A", "B", "C"]:
			nettoyer(page)
			entete_pose = false
			if v == "C" and onglet == 0:
				await settle(2)
				await capture("pastille-v2-C-vue-%s" % nom_taille)
				continue
			for i: int in etats:
				if i >= lignes.size(): continue
				var ligne: Button = lignes[i]
				var rond := ligne.get_node_or_null("RosterLevel") as Control
				var joueur := Fiche.joueur(app.model, str(ligne.get_meta("player_id")))
				if rond == null or joueur.is_empty(): continue
				if v == "C": colonne_evolution(ligne, rond, etats[i], lettre_de(joueur), fleches[i])
				else: greffer_v2(v, ligne, rond, etats[i], lettre_de(joueur), fleches[i])
			await settle(3)
			await capture("pastille-v2-%s-%s-%s" % [v, "dev" if onglet == 3 else "vue", nom_taille])
		nettoyer(page)
	# Retour à la vue d'ensemble pour la suite.
	var b0 := app.find_child("RosterTab0", true, false) as Button
	if b0 != null: b0.pressed.emit()
	await settle(10)
	# Nom des fichiers demandés : pastille-v2-X-<taille> = vue d'ensemble.
	var src := sortie
	for v: String in ["A", "B", "C"]:
		var a := "%spastille-v2-%s-vue-%s.png" % [src, v, nom_taille]
		var b := "%spastille-v2-%s-%s.png" % [src, v, nom_taille]
		if FileAccess.file_exists(a): DirAccess.copy_absolute(a, b)

func colonne_evolution(ligne: Control, rond: Control, sens: int, idx: int, fleche: bool) -> void:
	# Colonne « Évolution » de l'onglet Développement : pilule dans une colonne libre à droite de la ligne (voir la capture pour l'emplacement).
	var d := C.density
	var hl := ligne.size.y / d
	var x := colonne_x
	pilule(ligne, x, hl / 2.0, sens, idx)
	if not entete_pose:
		entete_pose = true
		marquer(D.text(app.find_child("CarnetSquad", true, false), 1955.0, 396.0, "ÉVOLUTION", 15, Charte.IVOIRE_3, 700, 160))

var colonne_x := 1480.0
var entete_pose := false

func fiche_v2(nom_taille: String) -> void:
	var page := app.find_child("CarnetSquad", true, false)
	var lignes: Array = page.rows.get_children().filter(func(n: Node): return n is Button and n.has_meta("player_id"))
	var id := str(lignes[1].get_meta("player_id"))
	app.selected_player = id
	app.navigation_controller.open_entity({"kind": "player", "id": id, "section": ""})
	await settle(24)
	var rond := app.find_child("PlayerGlobalRating", true, false) as Control
	if rond == null: return
	var hero := rond.get_parent() as Control
	var idx := lettre_de(Fiche.joueur(app.model, id))
	var d := C.density
	var xr := rond.position.x / d
	for v: String in ["A", "B", "C"]:
		for etat: Array in [["", 1], ["-recul", -1]]:
			nettoyer(app)
			var sens: int = etat[1]
			fleche_existante(hero, Rect2(xr + 72.0, 20.0, 44, 28), 2 if sens > 0 else -2)
			if v == "B": marquer(D.rect(hero, Rect2(0, 0, 6, hero.size.y / d), Charte.GAIN if sens > 0 else Charte.PERTE))
			pilule(hero, xr + 124.0, 34.0, sens, idx, 34.0, 21)
			await settle(3)
			await capture("pastille-v2-%s-fiche%s-%s" % [v, etat[0], nom_taille])
	nettoyer(app)
	app._navigate("Effectif")
	await settle(10)

func lien_joueur(parent: Control, r: Rect2, id: String) -> void:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = ""
	b.set_meta("pc_greffe", true)
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	parent.add_child(b)
	b.position = r.position * C.density
	b.size = r.size * C.density
	b.pressed.connect(func(): app.selected_player = id; app.navigation_controller.open_entity({"kind": "player", "id": id, "section": ""}))
	if lien_essai == null: lien_essai = b

func bureau_v2(nom_taille: String) -> void:
	for v: String in ["A", "B"]:
		for n: int in [0, 1, 2, 3]:
			bouge = tous_bouge.slice(0, n)
			var card := await bureau()
			var page := card.get_parent() as Control
			var ribbon_h := card.size.y / C.density
			lien_essai = null
			if n > 0:
				if v == "A": bouge_A(card, page, ribbon_h)
				else: bouge_B(card, ribbon_h)
			await settle(3)
			await capture("bouge-v2-%s-n%d-%s" % [v, n, nom_taille])
			if n == 3:
				await capture("bouge-v2-%s-%s" % [v, nom_taille])
				if nom_taille == "1080" and lien_essai != null:
					lien_essai.pressed.emit()
					await settle(20)
					print("PC clic entrée -> route ", app.route, " joueur ", app.selected_player)
					app._navigate("Bureau")
					await settle(6)
	bouge = tous_bouge

func run() -> void:
	var etapes := OS.get_environment("CD_PC_ETAPES")
	if etapes.is_empty(): etapes = "pastille,bureau"
	if not OS.get_environment("CD_PC_OUT").is_empty(): sortie = OS.get_environment("CD_PC_OUT")
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	root.mode = Window.MODE_WINDOWED
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	var u2 := Time.get_ticks_msec() + 240000
	while app.waiting and Time.get_ticks_msec() < u2: await process_frame
	app.timer.stop()
	await settle()
	await Flow.settle_club_meetings(app, self, func(a, b): pass)
	if is_instance_valid(app.coach): app.coach.close()
	preparer_bouge()
	tous_bouge = bouge
	for nom: String in ["1080", "1440", "720"]:
		root.size = TAILLES[nom]
		await settle(12)
		if etapes.contains("pastille"):
			await effectif_pastilles(nom)
			await fiche_pastilles(nom)
		if etapes.contains("v2"):
			await effectif_v2(nom)
			await fiche_v2(nom)
			await bureau_v2(nom)
		if etapes.contains("bureau"):
			await bureau_captures(nom)
	app.bridge.stop()
	quit(0)
