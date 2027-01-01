extends RefCounted
## Réception : courriers d'arrivée dans un club (étude du 02/01/2027, prototype). Une fiche visuelle à la place de la lettre :
## présentation du club (président), effectif (Gabi), vestiaire (capitaine), visite (intendant). Données : club_mail.arrivee
## (contrat dans docs/etude-arrivee-club.md) ; les visages viennent de l'effectif et du staff du modèle.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Note = preload("res://ui/notation_staff.gd")
const Gabi = preload("res://ui/immersive08/reception_lettre_haut.gd").PortraitGabi

const HAUTEUR := 776.0
const E := 16.0
## Place des quinze sur le terrain (part de la largeur et de la hauteur), nos avants en haut.
const PLACES := [Vector2(.26, .09), Vector2(.5, .075), Vector2(.74, .09), Vector2(.38, .235), Vector2(.62, .235), Vector2(.14, .29), Vector2(.86, .29), Vector2(.5, .375),
	Vector2(.32, .52), Vector2(.56, .575), Vector2(.13, .74), Vector2(.36, .715), Vector2(.66, .715), Vector2(.86, .74), Vector2(.5, .87)]

static func bloc_mail(app: Control, mail: Variant, largeur: float, sujet: String) -> Control:
	if not mail is Dictionary or not mail.get("arrivee") is Dictionary: return null
	var d: Dictionary = mail.arrivee
	var bloc := Control.new()
	var hauteur := 620.0 if str(mail.get("type", "")) == "arrivee_promesse" else HAUTEUR
	bloc.name = "InboxArrivee"
	bloc.custom_minimum_size = Vector2(C.px(largeur), C.px(hauteur))
	bloc.set_meta("hauteur_px", float(C.px(hauteur)))
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	match str(mail.get("type", "")):
		"arrivee_club": _club(app, bloc, d, largeur, sujet)
		"arrivee_visite": _visite(app, bloc, d, largeur, sujet)
		"arrivee_promesse": _promesse(app, bloc, d, largeur, sujet)
		_:
			if not load("res://ui/immersive08/reception_arrivee_groupe.gd").dessiner(app, bloc, str(mail.get("type", "")), d, largeur):
				bloc.free()
				return null
	return bloc

# --- Outils ------------------------------------------------------------------------------------------------------------

static func _titre(parent: Control, x: float, base: float, texte: String, taille: int, couleur: Color, largeur: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var police: Font = Charte.TITRE_FICHE
	while taille > 24 and police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density > largeur - 4.0: taille -= 2
	var l := D.text(parent, x, base, texte, taille, couleur, 800, largeur, align)
	l.add_theme_font_override("font", police)
	var px := l.get_theme_font_size("font_size")
	l.size = Vector2(C.px(largeur), police.get_height(px))
	l.position.y = C.px(base) - police.get_ascent(px)
	l.tooltip_text = ""
	return l

static func _petit(parent: Control, x: float, base: float, texte: String, couleur: Color = C.MUTED, taille := 18, largeur := 600.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	D.text(parent, x, base, texte, taille, couleur, 700, largeur, align).tooltip_text = ""

static func _carte(parent: Control, zone: Rect2, nom := "") -> Panel:
	var p := D.rect(parent, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not nom.is_empty(): p.name = nom
	return p

static func _phrase(parent: Control, zone: Rect2, texte: String, taille := 27) -> void:
	var l := C.wrap(texte, taille, C.IVORY)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	D.place(l, zone)

static func _joueur(app: Control, id: Variant) -> Dictionary:
	for liste: Array in [app.model.get("squad", []), app.model.clubLife.get("academyPathways", {}).get("players", [])]:
		for p: Dictionary in liste:
			if str(p.get("id", "")) == str(id): return p
	return {}

## Calque libre au-dessus d'une photo découpée : un visage rond ne se découpe pas dans un cadre déjà découpé.
static func _calque(bloc: Control, zone: Rect2) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.add_child(c)
	D.place(c, zone)
	return c

static func _milliers(v: Variant) -> String:
	var t := str(int(v))
	var out := ""
	while t.length() > 3:
		out = "\u202f" + t.right(3) + out
		t = t.left(-3)
	return t + out

## Visage rond cerclé ; `staff` : visage d'adulte de l'organigramme.
static func _visage(parent: Control, personne: Dictionary, zone: Rect2, anneau: Color, staff := false) -> void:
	D.rect(parent, zone.grow(4), anneau, Charte.RAYON_PILULE).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rond := D.rect(parent, zone, Charte.PANNEAU_3, ceili(zone.size.x / 2.0))
	rond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if personne.is_empty():
		var g := Gabi.new()
		g.framing = "visage"
		rond.add_child(g)
		D.place(g, Rect2(Vector2.ZERO, zone.size))
		return
	var p := personne.duplicate()
	if staff: p.portraitRole = "staff"
	var image: Control = G.portrait_lazy(int(p.get("portraitIndex", 0)), C.px(zone.size.x), p)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.tooltip_text = ""
	rond.add_child(image)
	D.place(image, Rect2(0, 0, zone.size.x, zone.size.y * 1.1))

static func _niveau(app: Control, parent: Control, p: Dictionary, cx: float, cy: float, taille: float) -> void:
	D.rect(parent, Rect2(cx - taille / 2.0 - 3, cy - taille / 2.0 - 3, taille + 6, taille + 6), Charte.PANNEAU, Charte.RAYON_PILULE).mouse_filter = Control.MOUSE_FILTER_IGNORE
	Note.pastille_centree(parent, cx, cy, Note.lettre_niveau(app.model, p, true), taille)

static func _famille(nom: String) -> String:
	var mots := nom.split(" ", false)
	return nom if mots.size() < 2 else " ".join(mots.slice(1)).capitalize()

static func _ordinal(n: int) -> String: return "1er" if n == 1 else "%de" % n

## Rang parmi `total` en cases : la nôtre pleine, le reste effacé.
static func _cases(parent: Control, zone: Rect2, rang: int, total: int, couleur: Color, cible := 0) -> void:
	var pas := (zone.size.x + 4.0) / total
	for i in range(1, total + 1):
		var haut := zone.size.y if i == rang else zone.size.y * .55
		var teinte := couleur if i == rang else Color(Charte.GAIN, .45) if i <= cible else Charte.FILET.lightened(.1)
		D.rect(parent, Rect2(zone.position.x + (i - 1) * pas, zone.get_center().y - haut / 2.0, pas - 4.0, haut), teinte, Charte.RAYON_PILULE)

static func _teinte(rang: int, total: int) -> Color:
	return Charte.GAIN if rang <= ceili(total / 3.0) else Charte.PERTE if rang > floori(total * 2.0 / 3.0) else Charte.INTENSIF

static func _photo_club(app: Control, parent: Control, zone: Rect2, genre := "stadium") -> Control:
	var cadre := D.rect(parent, zone, Charte.PANNEAU_3, Charte.RAYON_CARTE)
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vue := G.club_picture(app.model.club, genre, false)
	for n: Node in [vue] + vue.find_children("*", "Control", true, false):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(n as Control).tooltip_text = ""
	vue.custom_minimum_size = Vector2.ZERO
	cadre.add_child(vue)
	D.place(vue, Rect2(Vector2.ZERO, zone.size))
	return cadre

static func _photo(parent: Control, id: String, zone: Rect2) -> Control:
	var cadre := D.rect(parent, zone, Charte.PANNEAU_3, Charte.RAYON_CARTE)
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.photo(cadre, id, Rect2(Vector2.ZERO, zone.size), .4).tooltip_text = ""
	return cadre

static func _voile(parent: Control, zone: Rect2, debut: Color, fin: Color, vertical := true) -> void:
	var gr := Gradient.new()
	gr.set_color(0, debut)
	gr.set_color(1, fin)
	var t := GradientTexture2D.new()
	t.gradient = gr
	t.fill_from = Vector2.ZERO
	t.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	var image := TextureRect.new()
	image.texture = t
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)

# --- Le président présente le club ---------------------------------------------------------------------------------------

static func _club(app: Control, bloc: Control, d: Dictionary, w: float, _sujet: String) -> void:
	var h1 := 300.0
	var photo := _photo_club(app, bloc, Rect2(0, 0, w, h1))
	_voile(photo, Rect2(0, 0, w, h1), Color(Charte.PANNEAU, .15), Color(Charte.PANNEAU, .96))
	_voile(photo, Rect2(0, 0, w * .6, h1), Color(Charte.PANNEAU, .75), Color(Charte.PANNEAU, 0), false)
	var club: Dictionary = app.model.club
	var ecu := G.crest(club, C.px(170))
	ecu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ecu.tooltip_text = ""
	photo.add_child(ecu)
	D.place(ecu, Rect2(34, 104, 170, 170))
	_petit(photo, 232, 158, str(d.accroche).to_upper(), Charte.DORE, 21, w - 260)
	_titre(photo, 230, 228, str(club.name).to_upper(), 68, C.IVORY, w - 260)
	_petit(photo, 232, 270, "%s  ·  %s places  ·  fondé en %d" % [str(d.stade.nom), _milliers(d.stade.places), int(d.fonde)], C.IVORY, 24, w - 260)
	# Le président et son mot, puis ce qu'il attend.
	var y := h1 + E
	var h2 := 268.0
	var wg := floorf(w * .56)
	var mot := _carte(bloc, Rect2(0, y, wg, h2), "ArriveePresident")
	_visage(mot, {"id": str(d.president.id), "name": str(d.president.nom), "age": 61}, Rect2(26, 36, 200, 200), Charte.CONFIANCE, true)
	_titre(mot, 254, 66, str(d.president.nom), 38, C.IVORY, wg - 280)
	_petit(mot, 254, 98, "Président", C.MUTED, 21, wg - 280)
	_phrase(mot, Rect2(254, 112, wg - 280, h2 - 128), str(d.mot), 25)
	var x := wg + E
	var wd := w - x
	var att := _carte(bloc, Rect2(x, y, wd, h2), "ArriveeAttentes")
	_petit(att, 24, 38, "CETTE SAISON", C.MUTED, 18, 300)
	_titre(att, 24, 98, "%s ou mieux" % _ordinal(int(d.objectif.rang)), 46, C.IVORY, wd * .55)
	_petit(att, wd - 24, 38, "AUJOURD’HUI", C.MUTED, 18, 240, HORIZONTAL_ALIGNMENT_RIGHT)
	_titre(att, wd - 24, 98, _ordinal(int(d.rang)) if d.rang != null else "–", 46, Charte.GAIN if d.rang != null and int(d.rang) <= int(d.objectif.rang) else Charte.PERTE if d.rang != null else C.MUTED, wd * .45 - 24, HORIZONTAL_ALIGNMENT_RIGHT)
	_cases(att, Rect2(24, 116, wd - 48, 20), int(d.rang) if d.rang != null else 0, int(d.clubs), Charte.GAIN if d.rang != null and int(d.rang) <= int(d.objectif.rang) else Charte.PERTE, int(d.objectif.rang))
	D.line(att, Vector2(24, 158), Vector2(wd - 24, 158), Charte.FILET)
	_petit(att, 24, 192, "L’AMBITION DU CLUB", C.MUTED, 18, 400)
	_titre(att, 24, 246, "%s d’ici %d" % [str(d.cap.court), int(d.cap.annee)], 40, Charte.DORE, wd - 48)
	# Quatre repères.
	y += h2 + E
	var h3 := HAUTEUR - y
	var tuiles := [["PALMARÈS", str(d.palmares.texte), str(d.palmares.detail), "trophy", Charte.DORE], ["SUPPORTERS", _milliers(d.supporters.abonnes) + " abonnés", str(d.supporters.detail), "people", C.IVORY],
		["BUDGET TRANSFERTS", G.euros(d.transferts), str(d.proprietaire), "money", C.IVORY], ["CAISSE DU CLUB", str(d.sante.libelle), G.euros(d.sante.caisse), "shield", Charte.GAIN if str(d.sante.etiquette) == "solide" else Charte.INTENSIF]]
	var lt := (w - 3 * E) / 4.0
	for i in 4:
		var t := _carte(bloc, Rect2(i * (lt + E), y, lt, h3))
		_petit(t, 22, 42, str(tuiles[i][0]), C.MUTED, 18, lt - 40)
		_titre(t, 22, 106, str(tuiles[i][1]), 42, tuiles[i][4], lt - 40)
		_petit(t, 22, 148, str(tuiles[i][2]), C.MUTED, 21, lt - 40)

# --- Gabi et l'effectif --------------------------------------------------------------------------------------------------

static func _effectif(app: Control, bloc: Control, d: Dictionary, w: float, _sujet: String) -> void:
	var wt := 480.0
	var wg := w - wt - E
	var h1 := 152.0
	var mot := _carte(bloc, Rect2(0, 0, wg, h1), "ArriveeGabi")
	_visage(mot, {}, Rect2(22, 16, 120, 120), Charte.DORE)
	_titre(mot, 178, 50, "L’EFFECTIF EN UN COUP D’ŒIL", 34, C.IVORY, wg - 200)
	_phrase(mot, Rect2(178, 62, wg - 200, h1 - 74), str(d.mot), 24)
	# Nos lignes contre celles du championnat.
	var y := h1 + E
	var h2 := 352.0
	var lignes: Array = d.lignes
	var carte := _carte(bloc, Rect2(0, y, wg, h2), "ArriveeLignes")
	_petit(carte, 22, 34, "NOS LIGNES DANS LE CHAMPIONNAT", C.MUTED, 18, wg - 44)
	var pas := (h2 - 50.0) / lignes.size()
	for i in lignes.size():
		var l: Dictionary = lignes[i]
		var cy := 46.0 + pas * (i + .5)
		var teinte := _teinte(int(l.rang), int(l.clubs))
		D.text(carte, 22, cy + 9, str(l.nom), 25, C.IVORY, 700, 210).tooltip_text = ""
		_cases(carte, Rect2(236, cy - 11, wg - 236 - 130, 22), int(l.rang), int(l.clubs), teinte)
		_titre(carte, wg - 22, cy + 11, _ordinal(int(l.rang)), 31, teinte, 98, HORIZONTAL_ALIGNMENT_RIGHT)
	# Trois noms.
	y += h2 + E
	var h3 := HAUTEUR - y
	var lc := (wg - 2 * E) / 3.0
	for i in 3:
		var n: Dictionary = d.noms[i]
		var t := _carte(bloc, Rect2(i * (lc + E), y, lc, h3))
		_petit(t, 20, 36, str(n.titre).to_upper(), [Charte.DORE, Charte.REPOS, Charte.PERTE][i], 18, lc - 40)
		if n.get("joueur") == null:
			_titre(t, 20, 110, str(n.nom), 38, C.IVORY, lc - 40)
			_phrase(t, Rect2(20, 126, lc - 40, h3 - 140), str(n.detail), 21)
			continue
		var p := _joueur(app, n.joueur)
		_visage(t, p, Rect2(24, 54, 98, 98), [Charte.DORE, Charte.REPOS, Charte.PERTE][i])
		_niveau(app, t, p, 116, 138, 42)
		_petit(t, 152, 92, str(n.poste).replace("Deuxième", "2e").replace("Troisième", "3e"), C.IVORY, 20, lc - 162)
		_petit(t, 152, 122, "%d ans" % int(n.age), C.MUTED, 20, lc - 162)
		_titre(t, 20, 200, _famille(str(n.nom)), 34, C.IVORY, lc - 40)
		_petit(t, 20, h3 - 14, str(n.detail), C.MUTED, 19, lc - 40)
	_terrain(app, bloc, d.xv, Rect2(w - wt, 0, wt, HAUTEUR))

static func _terrain(app: Control, bloc: Control, xv: Array, zone: Rect2) -> void:
	var t: Control = D.rect(bloc, zone, Charte.PELOUSE, Charte.RAYON_CARTE)
	t.name = "ArriveeXv"
	t.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 5: D.rect(t, Rect2(0, (i * 2 + 1) * zone.size.y / 10.0, zone.size.x, zone.size.y / 10.0), Charte.PELOUSE_2)
	for part: float in [.44, .96]: D.line(t, Vector2(16, zone.size.y * part), Vector2(zone.size.x - 16, zone.size.y * part), Color(1, 1, 1, .16), 3)
	t = _calque(bloc, zone)
	for e: Dictionary in xv:
		var p := _joueur(app, e.joueur)
		if p.is_empty(): continue
		var c: Vector2 = PLACES[int(e.numero) - 1] * zone.size
		c.y += 4
		_visage(t, p, Rect2(c.x - 34, c.y - 34, 68, 68), Color(1, 1, 1, .5))
		_niveau(app, t, p, c.x + 32, c.y + 24, 34)
		var nom := _famille(str(p.name))
		var l := minf(R.largeur(nom, 18, 700) + 16.0, 150.0)
		D.rect(t, Rect2(c.x - l / 2.0, c.y + 40, l, 26), Color(Charte.PANNEAU, .78), Charte.RAYON_PILULE)
		_petit(t, c.x, c.y + 59, nom, C.IVORY, 18, l - 4, HORIZONTAL_ALIGNMENT_CENTER)

# --- Le capitaine et le vestiaire ----------------------------------------------------------------------------------------

static func _vestiaire(app: Control, bloc: Control, d: Dictionary, w: float, _sujet: String) -> void:
	var h1 := 290.0
	var photo: Control = _photo(bloc, "lockerroom", Rect2(0, 0, w, h1))
	_voile(photo, Rect2(0, 0, w, h1), Color(Charte.PANNEAU, .92), Color(Charte.PANNEAU, .25), false)
	photo = _calque(bloc, Rect2(0, 0, w, h1))
	var cap := _joueur(app, d.capitaine)
	_visage(photo, cap, Rect2(34, 34, 220, 220), Charte.DORE)
	_niveau(app, photo, cap, 236, 234, 62)
	_petit(photo, 290, 74, "CAPITAINE", Charte.DORE, 21, 400)
	_titre(photo, 290, 134, str(cap.name), 54, C.IVORY, w * .6)
	_phrase(photo, Rect2(290, 146, w * .58, 126), str(d.mot), 26)
	var y := h1 + E
	var wd := 360.0
	var wg := w - wd - E
	var h := HAUTEUR - y
	var hc := (h - E) / 2.0
	var rangs := [["CEUX QU’ON ÉCOUTE", d.cadres, Charte.DORE, "Les cadres"], ["CEUX QUI POUSSENT", d.relais, Charte.REPOS, ""]]
	for i in 2:
		var carte := _carte(bloc, Rect2(0, y + i * (hc + E), wg, hc))
		_petit(carte, 22, 36, str(rangs[i][0]), rangs[i][2], 18, 400)
		var liste: Array = rangs[i][1]
		var pas := (wg - 24.0) / 5.0
		for k in mini(5, liste.size()):
			var p := _joueur(app, liste[k].joueur)
			var cx := 12.0 + pas * (k + .5)
			_visage(carte, p, Rect2(cx - 54, 52, 108, 108), rangs[i][2] if str(liste[k].joueur) != str(d.capitaine) else C.IVORY)
			_niveau(app, carte, p, cx + 46, 146, 40)
			D.text(carte, cx, 192, _famille(str(p.name)), 23, C.IVORY, 700, pas - 8, HORIZONTAL_ALIGNMENT_CENTER).tooltip_text = ""
			_petit(carte, cx, 217, str(liste[k].detail), Charte.INTENSIF if liste[k].get("alerte", false) else C.MUTED, 18, pas - 8, HORIZONTAL_ALIGNMENT_CENTER)
	var x := wg + E
	var hm := 176.0
	var ht := (h - hm - 2 * E) / 2.0
	var moral := _carte(bloc, Rect2(x, y, wd, hm))
	_petit(moral, 22, 36, "MORAL DU GROUPE", C.MUTED, 18, wd - 44)
	_titre(moral, 22, 94, str(int(d.moral)), 46, Charte.MORAL, 100)
	D.bar(moral, Rect2(104, 70, wd - 128, 14), float(d.moral), Charte.MORAL)
	_phrase(moral, Rect2(22, 106, wd - 40, hm - 114), str(d.moralCause), 19)
	var mec := _carte(bloc, Rect2(x, y + hm + E, wd, ht))
	_petit(mec, 22, 32, "VEULENT PARTIR", C.MUTED, 18, wd - 44)
	_titre(mec, 22, 84, "Personne" if int(d.mecontents) == 0 else str(int(d.mecontents)), 46, Charte.GAIN if int(d.mecontents) == 0 else Charte.PERTE, wd - 44)
	_petit(mec, 22, 114, str(d.mecontentsDetail), C.MUTED, 20, wd - 44)
	var fin := _carte(bloc, Rect2(x, y + hm + ht + 2 * E, wd, ht))
	_petit(fin, 22, 32, "CADRES EN FIN DE CONTRAT", C.MUTED, 18, wd - 44)
	_titre(fin, 22, 84, "%d sur %d" % [int(d.cadresFin), (d.cadres as Array).size()], 46, Charte.INTENSIF if int(d.cadresFin) > 0 else Charte.GAIN, wd - 44)
	_petit(fin, 22, 114, str(d.cadresFinDetail), C.MUTED, 20, wd - 44)

# --- L'intendant fait visiter --------------------------------------------------------------------------------------------

static func _visite(app: Control, bloc: Control, d: Dictionary, w: float, _sujet: String) -> void:
	var wg := floorf(w * .6)
	var h1 := 470.0
	var stade := _photo_club(app, bloc, Rect2(0, 0, wg, h1))
	_voile(stade, Rect2(0, h1 * .45, wg, h1 * .55), Color(Charte.PANNEAU, 0), Color(Charte.PANNEAU, .95))
	_petit(stade, 26, h1 - 92, "LE STADE", Charte.DORE, 20, 300)
	_titre(stade, 26, h1 - 32, str(d.stade.nom), 50, C.IVORY, wg - 300)
	_petit(stade, wg - 26, h1 - 34, "%s places" % _milliers(d.stade.places), C.IVORY, 26, 260, HORIZONTAL_ALIGNMENT_RIGHT)
	var x := wg + E
	var wd := w - x
	var ville := _photo_club(app, bloc, Rect2(x, 0, wd, (h1 - E) / 2.0), "city")
	_legende(ville, wd, (h1 - E) / 2.0, "AUTOUR DU CLUB", str(d.ville))
	var centre := _photo(bloc, "training-session", Rect2(x, (h1 + E) / 2.0, wd, (h1 - E) / 2.0))
	_legende(centre, wd, (h1 - E) / 2.0, "L’ENTRAÎNEMENT", "Installations %d/10" % int(d.installations))
	var y := h1 + E
	var h2 := HAUTEUR - y
	var guide := _carte(bloc, Rect2(0, y, wg, h2))
	_visage(guide, d.guide, Rect2(28, (h2 - 200) / 2.0, 200, 200), Charte.REPOS, true)
	_titre(guide, 258, 74, str(d.guide.name), 40, C.IVORY, wg - 280)
	_petit(guide, 258, 106, "Intendant · %d ans" % int(d.guide.age), C.MUTED, 21, wg - 280)
	_phrase(guide, Rect2(258, 122, wg - 284, h2 - 140), str(d.mot), 25)
	var lp := (wd - E) / 2.0
	var soin := _photo(bloc, "medical-recovery", Rect2(x, y, lp, h2))
	_legende(soin, lp, h2, "L’INFIRMERIE", "%d blessé%s" % [int(d.blesses), "s" if int(d.blesses) > 1 else ""])
	var jeunes := _photo(bloc, "academy-player", Rect2(x + lp + E, y, lp, h2))
	_legende(jeunes, lp, h2, "LE CENTRE", "%d jeunes" % int(d.jeunes))

static func _legende(cadre: Control, w: float, h: float, titre: String, texte: String) -> void:
	_voile(cadre, Rect2(0, h * .35, w, h * .65), Color(Charte.PANNEAU, 0), Color(Charte.PANNEAU, .95))
	_petit(cadre, 20, h - 60, titre, Charte.DORE, 18, w - 40)
	_titre(cadre, 20, h - 20, texte, 32, C.IVORY, w - 40)

# --- La première parole : trois engagements, les visages concernés ---------------------------------------------------------

static func _promesse(app: Control, bloc: Control, d: Dictionary, w: float, _sujet: String) -> void:
	var h1 := 236.0
	var mot := _carte(bloc, Rect2(0, 0, w, h1), "ArriveePromesse")
	_visage(mot, {"id": str(d.president.id), "name": str(d.president.nom), "age": 61}, Rect2(28, 24, 188, 188), Charte.CONFIANCE, true)
	_titre(mot, 250, 72, "TA PREMIÈRE PAROLE", 44, C.IVORY, w - 280)
	_petit(mot, 250, 106, str(d.president.nom) + " · Président", C.MUTED, 21, w - 280)
	_phrase(mot, Rect2(250, 116, w - 290, h1 - 128), str(d.mot), 26)
	var lc := (w - 2 * E) / 3.0
	var y := h1 + E
	var h := 620.0 - y
	for i in 3:
		var o: Dictionary = d.options[i]
		var teinte: Color = [Charte.MORAL, Charte.REPOS, Charte.DORE][i]
		var t := _carte(bloc, Rect2(i * (lc + E), y, lc, h))
		_titre(t, 24, 58, str(o.titre), 34, C.IVORY, lc - 48)
		_petit(t, 24, 92, str(o.mesure), C.MUTED, 20, lc - 48)
		var n := (o.joueurs as Array).size()
		for k in n:
			var p := _joueur(app, o.joueurs[k])
			var cx := lc * (k + .5) / n
			_visage(t, p, Rect2(cx - 54, 122, 108, 108), teinte)
			D.text(t, cx, 262, _famille(str(p.name)), 21, C.IVORY, 700, lc / n - 6, HORIZONTAL_ALIGNMENT_CENTER).tooltip_text = ""
		D.line(t, Vector2(24, 288), Vector2(lc - 24, 288), Charte.FILET)
		_petit(t, 24, 332, "Tenue : " + str(o.tenue), Charte.GAIN, 21, lc * .55)
		_petit(t, lc - 24, 332, "sinon " + str(o.rompue), Charte.PERTE, 21, lc * .4, HORIZONTAL_ALIGNMENT_RIGHT)
