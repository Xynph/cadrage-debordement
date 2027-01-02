extends RefCounted
## Courriers d'arrivée qui présentent le groupe (lot C, 02/01/2027) : effectif, vestiaire, contrats, santé, centre, saison,
## presse et supporters, lettre du prédécesseur. Une composition par courrier. Données figées : club_mail.arrivee
## (docs/etude-arrivee-club-20270102.md) ; le modèle ne sert qu'aux visages, aux lettres du staff et aux blasons.
## Entrée : `dessiner(app, bloc, type, d, largeur)`, appelée par reception_arrivee.gd. Valeur null : sa tuile disparaît.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Note = preload("res://ui/notation_staff.gd")
const Nom = preload("res://ui/person_name.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Manager = preload("res://ui/visage_manager.gd")
const A = preload("res://ui/immersive08/reception_arrivee.gd")
const Banque = preload("res://ui/banque_images.gd")
const TRAME := preload("res://ui/immersive08/canvas_presse_trame_papier.gdshader")
const LUMIERE := preload("res://ui/immersive08/lettre_papier.gdshader")
const ENCRE := preload("res://ui/immersive08/lettre_encre.gdshader")
const OMBRE := preload("res://ui/immersive08/enveloppe.gdshader")
const FLOU := preload("res://ui/immersive08/lettre_fond.gdshader")

const H := 776.0
const E := 16.0
## Plus petit texte : 24 unités = 12 px à 1280 × 720, la mise en page reste la même à toutes les tailles.
const PETIT := 24
## Retrait du premier mot d'un paragraphe de la lettre (espaces insécables).
const ALINEA := "\u00a0\u00a0\u00a0\u00a0\u00a0"
const GAUCHE := HORIZONTAL_ALIGNMENT_LEFT
const CENTRE := HORIZONTAL_ALIGNMENT_CENTER
const DROITE := HORIZONTAL_ALIGNMENT_RIGHT
const JOURS := ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]
const JOURS_ENTIERS := ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
const MOIS_ENTIERS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]
const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const COURTS := {"Deuxième ligne": "2e ligne", "Troisième ligne": "3e ligne", "Troisième ligne aile": "3e ligne aile", "Troisième ligne centre": "Numéro 8", "Demi d’ouverture": "Ouverture", "Demi d'ouverture": "Ouverture", "Demi de mêlée": "Mêlée"}
## Place des quinze sur le terrain (part de la largeur et de la hauteur), nos avants en haut.
const PLACES := [Vector2(.25, .075), Vector2(.5, .065), Vector2(.75, .075), Vector2(.37, .225), Vector2(.63, .225), Vector2(.13, .3), Vector2(.87, .3), Vector2(.5, .375),
	Vector2(.3, .52), Vector2(.57, .565), Vector2(.12, .745), Vector2(.37, .7), Vector2(.65, .7), Vector2(.88, .745), Vector2(.5, .86)]

static func hauteur(_type: String, _d: Dictionary) -> float: return H

static func dessiner(app: Control, bloc: Control, type: String, d: Dictionary, w: float) -> bool:
	match type:
		"arrivee_effectif": _effectif(app, bloc, d, w)
		"arrivee_vestiaire": _vestiaire(app, bloc, d, w)
		"arrivee_contrats": _contrats(app, bloc, d, w)
		"arrivee_sante": _sante(app, bloc, d, w)
		"arrivee_centre": _centre(app, bloc, d, w)
		"arrivee_saison": _saison(app, bloc, d, w)
		"arrivee_accueil": _accueil(app, bloc, d, w)
		"arrivee_predecesseur": _predecesseur(app, bloc, d, w)
		_: return false
	return true

# --- Outils --------------------------------------------------------------------------------------------------------------

static func _liste(v: Variant) -> Array: return v if v is Array else []
static func _dico(v: Variant) -> Dictionary: return v if v is Dictionary else {}
static func _dit(d: Dictionary, cle: String) -> String: return "" if d.get(cle) == null else str(d[cle])

## Ligne de texte qui se réduit plutôt que d'être coupée.
static func _ligne(parent: Control, x: float, base: float, texte: String, taille: int, couleur: Color, largeur: float, align := GAUCHE, police: Font = null) -> Label:
	var l := D.text(parent, x, base, texte, taille, couleur, 700, largeur, align)
	var f: Font = police if police != null else l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	while px > C.plancher and f.get_string_size(l.text, GAUCHE, -1, px).x > C.px(largeur) - 1.0: px -= 1
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", px)
	var gauche := x - largeur if align == DROITE else x - largeur / 2.0 if align == CENTRE else x
	l.size = Vector2(C.px(largeur), f.get_height(px))
	l.position = Vector2(C.px(gauche), C.px(base) - f.get_ascent(px))
	l.tooltip_text = ""
	return l

static func _titre(parent: Control, x: float, base: float, texte: String, taille: int, couleur: Color, largeur: float, align := GAUCHE) -> Label:
	return _ligne(parent, x, base, texte, taille, couleur, largeur, align, Charte.TITRE_FICHE)

## Surtitre en capitales.
static func _sur(parent: Control, x: float, base: float, texte: String, couleur: Color, largeur: float, align := GAUCHE) -> Label:
	return _ligne(parent, x, base, texte.to_upper(), PETIT, couleur, largeur, align)

## Paragraphe court : le corps baisse jusqu'à tenir dans sa zone.
static func _mot(parent: Control, zone: Rect2, texte: String, taille := 28, couleur := C.IVORY, police: Font = null, milieu := true) -> Label:
	var l := C.wrap(texte, taille, couleur)
	l.name = "ArriveeMot"
	if police != null: l.add_theme_font_override("font", police)
	l.add_theme_constant_override("line_spacing", C.px(2))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if milieu else VERTICAL_ALIGNMENT_TOP
	var f := l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	while px > C.plancher and f.get_multiline_string_size(l.text, GAUCHE, C.px(zone.size.x) - 2, px).y + C.px(2) * 5.0 > C.px(zone.size.y): px -= 1
	# Le mot le plus long tient aussi dans la largeur.
	for m: String in l.text.split(" ", false):
		while px > C.plancher and f.get_string_size(m, GAUCHE, -1, px).x > C.px(zone.size.x) - 2: px -= 1
	l.add_theme_font_size_override("font_size", px)
	# Largeur posée avant l'ajout : sinon le retour à la ligne se calcule sur une largeur nulle et grandit la boîte.
	D.place(l, zone)
	parent.add_child(l)
	D.place(l, zone)
	return l

static func _carte(parent: Control, zone: Rect2, nom: String) -> Panel: return A._carte(parent, zone, nom)

## Le joueur du modèle ; parti du club ou jamais vu chez nous : ce que le courrier sait de lui.
static func _fiche(app: Control, e: Variant) -> Dictionary:
	var entree: Dictionary = e if e is Dictionary else {"joueur": e}
	var id := str(entree.get("joueur", ""))
	for liste: Variant in [app.model.get("squad"), _dico(_dico(app.model.get("clubLife")).get("academyPathways")).get("players"), app.model.get("market")]:
		for p: Variant in _liste(liste):
			if p is Dictionary and str(p.get("id", "")) == id: return p
	if entree.get("joueur") == null or entree.get("nom") == null: return {}
	return {"id": id, "name": str(entree.nom), "pos": str(entree.get("poste", "")), "age": entree.get("age"), "parti": true}

## Entrées dont on connaît encore le joueur, `maximum` au plus.
static func _connus(app: Control, liste: Variant, maximum: int) -> Array:
	var out: Array = []
	for e: Variant in _liste(liste):
		var p := _fiche(app, e)
		if not p.is_empty() and out.size() < maximum: out.append([e if e is Dictionary else {"joueur": e}, p])
	return out

static func _au_club(app: Control, p: Dictionary) -> bool:
	return _liste(app.model.get("squad")).any(func(q: Variant): return q is Dictionary and str(q.get("id", "")) == str(p.get("id", "")))

static func _espoir(app: Control, p: Dictionary) -> bool:
	return _liste(_dico(_dico(app.model.get("clubLife")).get("academyPathways")).get("players")).any(func(q: Variant): return q is Dictionary and str(q.get("id", "")) == str(p.get("id", "")))

static func _nom(p: Dictionary) -> String: return Nom.surname(str(p.get("name", ""))).capitalize()
static func _poste(p: Dictionary) -> String: return str(COURTS.get(str(p.get("pos", "")), str(p.get("pos", ""))))
static func _ans(p: Dictionary) -> String: return "" if p.get("age") == null else "%d ans" % int(p.age)

## Membre du staff du modèle (même visage que sa fiche), sinon ce que le courrier sait de lui.
static func _equipe(app: Control, qui: Dictionary) -> Dictionary:
	return A.equipe(app, qui)

static func _calque(parent: Control, zone: Rect2, nom := "") -> Control:
	var c := Control.new()
	if not nom.is_empty(): c.name = nom
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	D.place(c, zone)
	return c

## Visage rond cerclé, avec sa lettre de Niveau si `lettre` > 0 (« ? » pour un joueur jamais observé).
static func _tete(app: Control, parent: Control, p: Dictionary, centre: Vector2, cote: float, anneau: Color, lettre := 0.0, staff := false) -> void:
	A._visage(parent, p, Rect2(centre - Vector2(cote, cote) / 2.0, Vector2(cote, cote)), anneau, staff)
	if lettre > 0.0: _lettre(app, parent, p, centre + Vector2(cote, cote) * .36, lettre)

static func _lettre(app: Control, parent: Control, p: Dictionary, centre: Vector2, taille: float) -> void:
	D.rect(parent, Rect2(centre - Vector2(taille, taille) / 2.0, Vector2(taille, taille)).grow(3), Charte.PANNEAU, Charte.RAYON_PILULE)
	Note.pastille_centree(parent, centre.x, centre.y, Note.lettre_niveau(app.model, p, _au_club(app, p) or _espoir(app, p)), taille)

## Zone cliquable vers la fiche du joueur ou du club ; muette si rien ne s'ouvre.
static func _vers(app: Control, parent: Control, zone: Rect2, cible: Dictionary, qui: String) -> void:
	var nav: Variant = app.get("navigation_controller")
	if not is_instance_valid(nav) or not nav.entity_available(cible): return
	var c := _calque(parent, zone)
	var b := R.cliquable(c, func(): nav.open_entity(cible), "ArriveeOuvrir_" + str(cible.id).validate_node_name(), "")
	b.accessibility_name = "Ouvrir la fiche : " + qui

static func _vers_joueur(app: Control, parent: Control, zone: Rect2, p: Dictionary) -> void:
	var nav: Variant = app.get("navigation_controller")
	if not is_instance_valid(nav): return
	var genre := "academy" if _espoir(app, p) and not _au_club(app, p) else "player"
	_vers(app, parent, zone, {"kind": genre, "id": str(p.id)}, str(p.get("name", "")))

static func _club(app: Control, id: int, nom: String) -> Dictionary:
	var c: Dictionary = load("res://ui/immersive08/fenetres_club.gd").club_de(app, id)
	return c if not c.is_empty() else {"id": id, "name": nom}

static func _blason(parent: Control, club: Dictionary, zone: Rect2) -> void:
	var b := G.crest(club, C.px(zone.size.x))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.tooltip_text = ""
	parent.add_child(b)
	D.place(b, zone)

static func _maillot(parent: Control, club: Dictionary, zone: Rect2) -> void:
	var m := Tenue.maillot(club, Vector2.ONE * C.px(zone.size.x))
	if m == null: return
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.tooltip_text = ""
	m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	m.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(m)
	D.place(m, zone)

## Photo de la banque dans un cadre arrondi, `foyer` : part du haut gardée (0) ou du bas (1).
static func _photo(parent: Control, id: String, zone: Rect2, foyer := .4) -> Panel:
	var cadre := D.rect(parent, zone, Charte.PANNEAU_3, Charte.RAYON_CARTE)
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	D.photo(cadre, id, Rect2(Vector2.ZERO, zone.size), foyer).tooltip_text = ""
	return cadre

## Feuille de papier posée, légèrement tournée.
static func _feuille(parent: Control, zone: Rect2, angle: float, couleur := Charte.PAPIER, nom := "") -> Panel:
	var p := D.rect(parent, zone, couleur, Charte.RAYON_PETIT)
	if not nom.is_empty(): p.name = nom
	Charte.ombrer_droit(p.get_theme_stylebox("panel") as StyleBoxFlat)
	p.pivot_offset = p.size / 2.0
	p.rotation_degrees = angle
	return p

## « 2026-09-04 » → « vendredi 4 septembre » : dans une lettre, la date s'écrit en entier.
static func _jour_entier(iso: Variant) -> String:
	var m := str(iso).split("-")
	if m.size() < 3: return ""
	var t := Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_string(str(iso).left(10)))
	return "%s %s %s" % [JOURS_ENTIERS[int(t.weekday)], "1er" if int(t.day) == 1 else str(int(t.day)), MOIS_ENTIERS[int(t.month) - 1]]

## Prénom et nom, un patronyme en capitales remis en minuscules (comme le moteur l'écrit dans ses phrases).
static func _entier(p: Dictionary) -> String:
	var mots := str(p.get("name", "")).split(" ", false)
	for i in mots.size():
		if mots[i].length() < 2 or mots[i] != mots[i].to_upper(): continue
		var parts := mots[i].split("-")
		for k in parts.size(): parts[k] = parts[k].left(1) + parts[k].substr(1).to_lower()
		mots[i] = "-".join(parts)
	return " ".join(mots)

## « 2026-09-04 » → « ven. 4 sept. ».
static func _jour(iso: Variant) -> String:
	var m := str(iso).split("-")
	if m.size() < 3: return ""
	var t := Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_string(str(iso).left(10)))
	return "%s %s %s" % [JOURS[int(t.weekday)], "1er" if int(t.day) == 1 else str(int(t.day)), MOIS[int(t.month) - 1]]

static func _rang(n: Variant) -> String: return "" if n == null else A._ordinal(int(n))

## Trait lissé : net aussi sur une feuille tournée.
static func _trait(parent: Control, de: Vector2, a: Vector2, couleur: Color, epais := 2.0) -> void:
	_dessin(parent, Rect2(de, a - de), func(c: Control): c.draw_line(Vector2.ZERO, c.size, couleur, maxf(1.0, C.px(epais)), true))

## Dessin libre : `trace` reçoit le contrôle au moment de dessiner.
static func _dessin(parent: Control, zone: Rect2, trace: Callable) -> Control:
	var c := _calque(parent, zone)
	c.draw.connect(func(): trace.call(c))
	return c

# --- Gabi et l'effectif --------------------------------------------------------------------------------------------------

static func _effectif(app: Control, bloc: Control, d: Dictionary, w: float) -> void:
	var xv := _liste(d.get("xv"))
	var wt := 500.0 if not xv.is_empty() else -E
	var wg := w - wt - E
	var h1 := 196.0
	var mot := _carte(bloc, Rect2(0, 0, wg, h1), "ArriveeGabi")
	A._visage(mot, {}, Rect2(22, 34, 128, 128), Charte.DORE)
	# Mot très long : il prend la place du titre.
	var long := _dit(d, "mot").length() > 140
	if not long: _titre(mot, 174, 48, "L’EFFECTIF EN UN COUP D’ŒIL", 36, C.IVORY, wg - 190)
	_mot(mot, Rect2(174, 8 if long else 52, wg - 192, h1 - (16 if long else 54)), _dit(d, "mot"), 27)
	# Nos lignes contre celles du championnat.
	var y := h1 + E
	var h2 := 310.0
	var lignes := _liste(d.get("lignes"))
	var carte: Control = _carte(bloc, Rect2(0, y, wg, h2), "ArriveeLignes") if not lignes.is_empty() else null
	if carte == null: h2 = -E
	else: _sur(carte, 22, 36, "Nos lignes dans le championnat", C.MUTED, wg - 44)
	var pas := (h2 - 54.0) / maxf(1.0, lignes.size())
	for i in lignes.size():
		var l: Dictionary = lignes[i]
		var cy := 46.0 + pas * (i + .5)
		var teinte := A._teinte(int(l.rang), int(l.clubs))
		_ligne(carte, 22, cy + 10, str(l.nom), 27, C.IVORY, 190)
		A._cases(carte, Rect2(222, cy - 11, wg - 222 - 110, 22), int(l.rang), int(l.clubs), teinte)
		_titre(carte, wg - 22, cy + 12, A._ordinal(int(l.rang)), 32, teinte, 80, DROITE)
	# Trois noms.
	y += h2 + E
	var h3 := H - y
	var noms := _liste(d.get("noms"))
	var lc := (wg - E * (noms.size() - 1)) / maxf(1.0, noms.size())
	for i in noms.size():
		var n: Dictionary = noms[i]
		var teinte: Color = Charte.PERTE if n.get("joueur") == null else [Charte.DORE, Charte.REPOS, Charte.PERTE][i % 3]
		var t := _carte(bloc, Rect2(i * (lc + E), y, lc, h3), "ArriveeNom%d" % i)
		_sur(t, 20, 38, str(n.titre), teinte, lc - 40)
		var p := _fiche(app, n)
		if p.is_empty():
			_titre(t, 20, 106, str(n.nom), 38, C.IVORY, lc - 40)
			_mot(t, Rect2(20, 120, lc - 40, h3 - 132), _dit(n, "detail"), 25, C.MUTED)
			continue
		_tete(app, t, p, Vector2(64, 94), 84, teinte, 40)
		_ligne(t, 122, 86, _poste(p), 25, C.IVORY, lc - 126)
		_ligne(t, 122, 118, _ans(p), 25, C.MUTED, lc - 126)
		_titre(t, 20, 184, _nom(p), 34, C.IVORY, lc - 40)
		_ligne(t, 20, h3 - 22, _dit(n, "detail"), PETIT, C.MUTED, lc - 40)
		_vers_joueur(app, t, Rect2(0, 0, lc, h3), p)
	if not xv.is_empty(): _terrain(app, bloc, xv, Rect2(w - wt, 0, wt, H))

static func _terrain(app: Control, bloc: Control, xv: Array, zone: Rect2) -> void:
	var t := D.rect(bloc, zone, Charte.PELOUSE, Charte.RAYON_CARTE)
	t.name = "ArriveeXv"
	t.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	for i in 5: D.rect(t, Rect2(0, (i * 2 + 1) * zone.size.y / 10.0, zone.size.x, zone.size.y / 10.0), Charte.PELOUSE_2)
	for part: float in [.455, .965]: D.line(t, Vector2(16, zone.size.y * part), Vector2(zone.size.x - 16, zone.size.y * part), Color(1, 1, 1, .16), 3)
	var calque := _calque(bloc, zone)
	for e: Dictionary in xv:
		var p := _fiche(app, e)
		if p.is_empty(): continue
		var c: Vector2 = PLACES[int(e.numero) - 1] * zone.size
		_tete(app, calque, p, c, 74, Color(1, 1, 1, .5))
		_lettre(app, calque, p, c + Vector2(34, 22), 38)
		var nom := _nom(p)
		var l := clampf(R.largeur(nom, PETIT, 700) + 18.0, 60.0, 140.0)
		D.rect(calque, Rect2(c.x - l / 2.0, c.y + 40, l, 30), Color(Charte.PANNEAU, .82), Charte.RAYON_PILULE)
		_ligne(calque, c.x, c.y + 63, nom, PETIT, C.IVORY, l - 8, CENTRE)
		_vers_joueur(app, calque, Rect2(c.x - 54, c.y - 42, 108, 114), p)

# --- Le capitaine et le vestiaire ----------------------------------------------------------------------------------------

static func _vestiaire(app: Control, bloc: Control, d: Dictionary, w: float) -> void:
	var h1 := 286.0
	var photo := _photo(bloc, "lockerroom", Rect2(0, 0, w, h1))
	A._voile(photo, Rect2(0, 0, w, h1), Color(Charte.PANNEAU, .95), Color(Charte.PANNEAU, .15), false)
	var haut := _calque(bloc, Rect2(0, 0, w, h1), "ArriveeCapitaine")
	var cap := _fiche(app, d.capitaineFiche if d.get("capitaineFiche") is Dictionary else {"joueur": d.get("capitaine")})
	var x0 := 36.0
	if not cap.is_empty():
		_tete(app, haut, cap, Vector2(144, 142), 218, Charte.DORE, 64)
		x0 = 292.0
		_sur(haut, x0, 62, "Capitaine", Charte.DORE, 400)
		_titre(haut, x0, 124, str(cap.name), 56, C.IVORY, w * .62)
		_vers_joueur(app, haut, Rect2(26, 24, 236, 236), cap)
	_mot(haut, Rect2(x0, 138, w * .58, 128), _dit(d, "mot"), 28)
	var y := h1 + E
	var tuiles: Array = []
	if d.get("moral") != null: tuiles.append("moral")
	if d.get("mecontents") != null: tuiles.append("mecontents")
	if d.get("cadresFin") != null: tuiles.append("fin")
	var wd := 372.0 if not tuiles.is_empty() else -E
	var wg := w - wd - E
	var h := H - y
	var rangees: Array = []
	for r: Array in [["Ceux qu’on écoute", d.get("cadres"), Charte.DORE], ["Ceux qui poussent", d.get("relais"), Charte.REPOS]]:
		var connus := _connus(app, r[1], 5)
		if not connus.is_empty(): rangees.append([r[0], connus, r[2]])
	var hc := (h - E * (rangees.size() - 1)) / maxf(1.0, rangees.size())
	for i in rangees.size():
		var carte := _carte(bloc, Rect2(0, y + i * (hc + E), wg, hc), "ArriveeRang%d" % i)
		_sur(carte, 22, 36, str(rangees[i][0]), rangees[i][2], 500)
		var liste: Array = rangees[i][1]
		var pas := (wg - 24.0) / 5.0
		var dy := (hc - 229.0) / 2.0
		for k in liste.size():
			var e: Dictionary = liste[k][0]
			var p: Dictionary = liste[k][1]
			var cx := 12.0 + pas * (k + .5)
			_tete(app, carte, p, Vector2(cx, dy + 99), 104, C.IVORY if str(p.id) == str(d.get("capitaine")) else rangees[i][2], 42)
			_ligne(carte, cx, dy + 180, _nom(p), 26, C.IVORY, pas - 8, CENTRE)
			if e.get("detail") != null: _ligne(carte, cx, dy + 208, str(e.detail), PETIT, Charte.INTENSIF if e.get("alerte", false) else C.MUTED, pas - 8, CENTRE)
			_vers_joueur(app, carte, Rect2(cx - pas / 2.0 + 3, dy + 42, pas - 6, 184), p)
	var x := wg + E
	# Petite fenêtre : le moral et sa jauge se serrent, pour trois lignes de cause.
	var serre := C.density < .6
	var plus := 52.0 if serre else 44.0
	var ht := (h - 2 * E - plus) / 3.0
	var yy := y
	for quoi: String in tuiles:
		var haute := ht + (plus if quoi == "moral" else 0.0) if tuiles.size() == 3 else (h - E * (tuiles.size() - 1)) / tuiles.size()
		var t := _carte(bloc, Rect2(x, yy, wd, haute), "Arrivee" + quoi.capitalize())
		yy += haute + E
		match quoi:
			"moral":
				_sur(t, 22, 36, "Moral du groupe", C.MUTED, wd - 120)
				if serre: _titre(t, wd - 22, 44, str(int(d.moral)), 32, Charte.MORAL, 90, DROITE)
				else: _titre(t, 22, 90, str(int(d.moral)), 48, Charte.MORAL, 90)
				D.bar(t, Rect2(22, 54, wd - 44, 12) if serre else Rect2(106, 66, wd - 130, 14), float(d.moral), Charte.MORAL)
				if d.get("moralCause") != null: _mot(t, Rect2(22, 70, wd - 40, haute - 74) if serre else Rect2(22, 102, wd - 40, haute - 110), str(d.moralCause), 25, C.MUTED)
			"mecontents":
				var n := int(d.mecontents)
				_sur(t, 22, 34, "Veulent partir", C.MUTED, wd - 44)
				_titre(t, 22, 80, "Personne" if n == 0 else "%d joueur%s" % [n, "s" if n > 1 else ""], 44, Charte.GAIN if n == 0 else Charte.PERTE, wd - 44)
				if d.get("mecontentsDetail") != null: _ligne(t, 22, 110, str(d.mecontentsDetail), PETIT, C.MUTED, wd - 44)
			"fin":
				var n := int(d.cadresFin)
				_sur(t, 22, 34, "Cadres en fin de contrat", C.MUTED, wd - 44)
				_titre(t, 22, 80, "%d sur %d" % [n, _liste(d.get("cadres")).size()], 44, Charte.INTENSIF if n > 0 else Charte.GAIN, wd - 44)
				if d.get("cadresFinDetail") != null: _ligne(t, 22, 110, str(d.cadresFinDetail), PETIT, C.MUTED, wd - 44)

# --- Le directeur sportif : les contrats posés sur la table -----------------------------------------------------------------

static func _contrats(app: Control, bloc: Control, d: Dictionary, w: float) -> void:
	var h1 := 412.0
	var photo := _photo(bloc, "fond-bureau", Rect2(0, 0, w, h1), 1.0)
	A._voile(photo, Rect2(0, 0, w, h1), Color(Charte.PANNEAU, .8), Color(Charte.PANNEAU, .1), false)
	var table := _calque(bloc, Rect2(0, 0, w, h1), "ArriveeTable")
	var ds := _dico(d.get("directeur"))
	var fins := _connus(app, _dico(d.get("fins")).get("joueurs"), 4)
	var wm := 348.0
	if not ds.is_empty():
		_tete(app, table, {"id": _dit(ds, "id"), "name": _dit(ds, "nom"), "age": 52}, Vector2(92, 92), 128, Charte.CONFIANCE, 0.0, true)
		_titre(table, 174, 92, Nom.surname(_dit(ds, "nom")), 36, C.IVORY, wm - 180)
		_ligne(table, 174, 124, "Directeur sportif", PETIT, C.MUTED, wm - 170)
	var mot := str(d.mot) if d.get("mot") != null else "Ceux-là d’abord : le reste peut attendre." if not fins.is_empty() else "Rien ne presse : nos cadres sont liés au club."
	_mot(table, Rect2(28, 176, wm - 40, h1 - 200), mot, 30, C.IVORY, null, false)
	# Un contrat par joueur, prêt à signer.
	var lp := 224.0
	var hp := 352.0
	var place := w - wm - 24.0
	var pas := place / 4.0
	var x0 := wm + (place - pas * fins.size()) / 2.0
	for i in fins.size():
		var p: Dictionary = fins[i][1]
		var f := _feuille(table, Rect2(x0 + pas * i + (pas - lp) / 2.0, 30 + [6, -4, 4, -6][i], lp, hp), [-1.8, 1.2, -.9, 1.9][i], Charte.PAPIER, "FeuilleContrat%d" % i)
		_sur(f, lp / 2.0, 36, "Fin en juin", Charte.D_PAPIER, lp - 24, CENTRE)
		_tete(app, f, p, Vector2(lp / 2.0, 110), 112, Charte.ENCRE_2, 44)
		_titre(f, lp / 2.0, 214, _nom(p), 36, Charte.ENCRE, lp - 24, CENTRE)
		_ligne(f, lp / 2.0, 244, _poste(p), PETIT, Charte.ENCRE_2, lp - 24, CENTRE)
		if fins[i][0].get("salaire") != null: _ligne(f, lp / 2.0, 278, G.salary(fins[i][0].salaire), 27, Charte.ENCRE, lp - 24, CENTRE)
		_trait(f, Vector2(24, 294), Vector2(lp - 24, 294), Charte.FILET_PAPIER)
		_ligne(f, 24, 334, "×", 30, Charte.ENCRE_2, 24)
		_trait(f, Vector2(48, 332), Vector2(lp - 24, 332), Charte.ENCRE_2, 2)
		_vers_joueur(app, f, Rect2(0, 0, lp, hp), p)
	# Les plus gros salaires, la masse, les joueurs sans club.
	var y := h1 + E
	var h := H - y
	var salaires := _connus(app, d.get("salaires"), 3)
	var libres := _connus(app, d.get("libres"), 3)
	var effectif := _dico(d.get("effectif"))
	var blocs: Array = []
	if not salaires.is_empty(): blocs.append(["salaires", 1.22])
	if d.get("masse") != null or effectif.get("max") != null: blocs.append(["masse", .82])
	if not libres.is_empty() or not _liste(d.get("besoins")).is_empty(): blocs.append(["libres", 1.16])
	var total := 0.0
	for b: Array in blocs: total += float(b[1])
	var x := 0.0
	for b: Array in blocs:
		var l := (w - E * (blocs.size() - 1)) * float(b[1]) / total
		var t := _carte(bloc, Rect2(x, y, l, h), "Arrivee" + str(b[0]).capitalize())
		x += l + E
		match str(b[0]):
			"salaires":
				_sur(t, 24, 38, "Les plus gros salaires", C.MUTED, l - 48)
				var haut := maxf(1.0, float(salaires[0][0].get("salaire", 1)))
				for i in salaires.size():
					var p: Dictionary = salaires[i][1]
					var cy := 92.0 + i * 92.0
					_tete(app, t, p, Vector2(60, cy), 72, Charte.DORE if i == 0 else C.MUTED)
					_ligne(t, 112, cy - 4, _nom(p), 28, C.IVORY, l - 300)
					_titre(t, l - 24, cy - 2, G.salary_amount(salaires[i][0].get("salaire")), 30, Charte.DORE if i == 0 else C.IVORY, 170, DROITE)
					D.bar(t, Rect2(112, cy + 14, l - 136, 12), 100.0 * float(salaires[i][0].get("salaire", 0)) / haut, Charte.DORE if i == 0 else C.MUTED)
					_vers_joueur(app, t, Rect2(12, cy - 44, l - 24, 86), p)
			"masse":
				if d.get("masse") != null:
					_sur(t, 24, 38, "Masse salariale", C.MUTED, l - 48)
					_titre(t, 24, 98, G.salary_amount(d.masse), 50, C.IVORY, l - 48)
					_ligne(t, 24, 130, G.salary_period(), PETIT, C.MUTED, l - 48)
				if effectif.get("max") != null and effectif.get("occupees") != null:
					var n := int(effectif.max)
					var pris := int(effectif.occupees)
					D.line(t, Vector2(24, 154), Vector2(l - 24, 154), Charte.FILET)
					_sur(t, 24, 192, "Places", C.MUTED, 120)
					_titre(t, l - 24, 194, "%d sur %d" % [pris, n], 32, C.IVORY, l - 150, DROITE)
					var col := 13
					var pc := (l - 48.0) / col
					var ph := minf(pc, (h - 226.0) / ceilf(n / float(col)))
					for i in n: D.rect(t, Rect2(24 + (i % col) * pc, 214 + floorf(i / float(col)) * ph, ph * .68, ph * .68), Charte.CONFIANCE if i < pris else Charte.PANNEAU_3.lightened(.12), Charte.RAYON_PILULE)
			"libres":
				var besoins := _liste(d.get("besoins"))
				# Aucune piste libre : les postes à renforcer prennent la carte.
				if libres.is_empty():
					_sur(t, 24, 38, "Les postes à renforcer", C.MUTED, l - 48)
					for i in mini(2, besoins.size()):
						D.rect(t, Rect2(24, 84 + i * 96.0, 6, 64), Charte.PERTE, Charte.RAYON_PILULE)
						_titre(t, 48, 131 + i * 96.0, str(besoins[i]), 42, C.IVORY, l - 72)
					continue
				_sur(t, 24, 38, "Sans club, libres tout de suite", C.MUTED, l - 48)
				var bx := 24.0
				for i in besoins.size():
					var large := R.largeur(str(besoins[i]), PETIT, 700) + 36.0
					if bx + large > l - 20.0: break
					D.rect(t, Rect2(bx, 56, large, 42), Charte.PANNEAU_3.lerp(Charte.PERTE, .2), Charte.RAYON_PILULE)
					_ligne(t, bx + large / 2.0, 86, str(besoins[i]), PETIT, Charte.PERTE.lightened(.25), large - 16, CENTRE)
					bx += large + 12.0
				for i in libres.size():
					var p: Dictionary = libres[i][1]
					var pl := (l - 24.0) / 3.0
					var cx := 12.0 + pl * (i + .5)
					_tete(app, t, p, Vector2(cx, 170), 108, Charte.REPOS, 42)
					_ligne(t, cx, 262, _nom(p), 26, C.IVORY, pl - 10, CENTRE)
					_ligne(t, cx, 292, _poste(p), PETIT, C.MUTED, pl - 10, CENTRE)
					_ligne(t, cx, 322, _ans(p), PETIT, C.MUTED, pl - 10, CENTRE)
					_vers_joueur(app, t, Rect2(cx - pl / 2.0 + 3, 110, pl - 6, 224), p)

# --- Le médecin : la feuille de santé du groupe -----------------------------------------------------------------------------

static func _sante(app: Control, bloc: Control, d: Dictionary, w: float) -> void:
	# Le cabinet : le médecin et le préparateur.
	var wg := 404.0
	var photo := D.rect(bloc, Rect2(0, 0, wg, H), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	photo.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	D.photo(photo, "medical-recovery", Rect2(-610, 0, 1130, 565)).tooltip_text = ""
	A._voile(photo, Rect2(0, 250, wg, 318), Color(Charte.PANNEAU_2, 0), Charte.PANNEAU_2)
	var soignants := _calque(bloc, Rect2(0, 0, wg, H), "ArriveeSoignants")
	var y := 424.0
	for s: Array in [["medecin", "Médecin"], ["preparateur", "Préparateur physique"]]:
		var qui := _dico(d.get(s[0]))
		if qui.is_empty(): continue
		_tete(app, soignants, _equipe(app, qui), Vector2(98, y + 66), 136, Charte.REPOS if s[0] == "medecin" else Charte.INTENSIF, 0.0, true)
		_titre(soignants, 186, y + 66, Nom.surname(_dit(qui, "name")), 38, C.IVORY, wg - 200)
		_mot(soignants, Rect2(186, y + 74, wg - 196, 62), str(s[1]), 25, C.MUTED, C.font(700), false)
		y += 176.0
	# Le pouls du groupe.
	var x := wg + E
	var wd := w - x
	var h1 := 262.0
	var haut := _carte(bloc, Rect2(x, 0, wd, h1), "ArriveeCondition")
	var mot := _dit(d, "mot")
	if d.get("condition") != null:
		var v := clampf(float(d.condition), 0.0, 100.0)
		var teinte := Charte.CONDITION if v >= 85.0 else Charte.INTENSIF if v >= 70.0 else Charte.PERTE
		_dessin(haut, Rect2(252, 196, wd - 276, 54), func(c: Control):
			var s := c.size
			var pts := PackedVector2Array()
			for k in 5:
				for q: Vector2 in [Vector2(0, .6), Vector2(.3, .6), Vector2(.36, .42), Vector2(.42, .6), Vector2(.48, .7), Vector2(.54, .02), Vector2(.61, .98), Vector2(.67, .6), Vector2(.8, .5), Vector2(.88, .6), Vector2(1, .6)]:
					pts.append(Vector2((k + q.x) / 5.0 * s.x, q.y * s.y))
			c.draw_polyline(pts, Color(teinte, .55), maxf(1.5, C.px(4)), true))
		_dessin(haut, Rect2(28, 28, 206, 206), func(c: Control):
			var r := c.size.x / 2.0
			var ep := maxf(4.0, C.px(20))
			c.draw_arc(c.size / 2.0, r - ep / 2.0, 0, TAU, 96, Charte.PANNEAU_3, ep, true)
			c.draw_arc(c.size / 2.0, r - ep / 2.0, -PI / 2.0, -PI / 2.0 + TAU * v / 100.0, 96, teinte, ep, true))
		_titre(haut, 131, 152, "%d %%" % roundi(v), 58, C.IVORY, 160, CENTRE)
		_sur(haut, 262, 54, "Condition du groupe", C.MUTED, wd - 290)
		_titre(haut, 262, 112, "Prêt à jouer" if v >= 90.0 else "En état de jouer" if v >= 75.0 else "Les jambes sont lourdes", 46, teinte, wd - 290)
		if not mot.is_empty(): _mot(haut, Rect2(262, 120, wd - 290, 74), mot, 26)
	elif not mot.is_empty(): _mot(haut, Rect2(28, 20, wd - 56, h1 - 40), mot, 32)
	# À ménager : la fragilité en cinq crans.
	var fragiles := _connus(app, d.get("fragiles"), 3)
	var y2 := h1 + E
	var h2 := 250.0
	var carte := _carte(bloc, Rect2(x, y2, wd, h2), "ArriveeFragiles")
	_sur(carte, 24, 38, "À ménager", Charte.INTENSIF, wd - 48)
	if fragiles.is_empty(): _titre(carte, 24, 110, "Personne", 46, Charte.GAIN, wd - 48)
	for i in fragiles.size():
		var p: Dictionary = fragiles[i][1]
		var pas := (wd - 24.0) / 3.0
		var x0 := 12.0 + pas * i
		_tete(app, carte, p, Vector2(x0 + 70, 124), 112, Charte.INTENSIF, 42)
		_ligne(carte, x0 + 142, 108, _nom(p), 28, C.IVORY, pas - 150)
		_ligne(carte, x0 + 142, 140, _ans(p), PETIT, C.MUTED, pas - 150)
		if fragiles[i][0].get("fragilite") != null:
			var crans := clampi(ceili(float(fragiles[i][0].fragilite) / 20.0), 1, 5)
			var teinte := Charte.PERTE if crans >= 5 else Charte.INTENSIF if crans >= 4 else Charte.MORAL
			for k in 5: D.rect(carte, Rect2(x0 + 18 + k * ((pas - 36.0) / 5.0), 202, (pas - 36.0) / 5.0 - 6.0, 14), teinte if k < crans else Charte.PANNEAU_3.lightened(.1), Charte.RAYON_PILULE)
			_ligne(carte, x0 + 142, 172, "Très fragile" if crans >= 5 else "Fragile" if crans >= 4 else "À surveiller", PETIT, teinte.lightened(.1), pas - 150)
		_vers_joueur(app, carte, Rect2(x0 + 3, 50, pas - 6, h2 - 58), p)
	# L'infirmerie et les anciens.
	var y3 := y2 + h2 + E
	var h3 := H - y3
	var blesses := _connus(app, d.get("blesses"), 3)
	var anciens := _connus(app, d.anciensFiches if d.get("anciensFiches") is Array else d.get("anciens"), 3)
	var l1 := wd if anciens.is_empty() else floorf(wd * .52)
	var inf := _carte(bloc, Rect2(x, y3, l1, h3), "ArriveeInfirmerie")
	_sur(inf, 24, 38, "À l’infirmerie", Charte.PERTE, l1 - 48)
	if blesses.is_empty():
		_titre(inf, 24, 118, "Personne", 54, Charte.GAIN, l1 - 48)
		_ligne(inf, 24, 158, "Tout le monde s’entraîne", 26, C.MUTED, l1 - 48)
	for i in blesses.size():
		var p: Dictionary = blesses[i][1]
		var pas := (l1 - 24.0) / blesses.size()
		var x0 := 12.0 + pas * i
		var seul := blesses.size() < 3
		_tete(app, inf, p, Vector2(x0 + (72.0 if seul else pas / 2.0), 118 if seul else 102), 112 if seul else 92, Charte.PERTE, 42 if seul else 36)
		var semaines: Variant = blesses[i][0].get("semaines")
		var delai := "" if semaines == null else "%d semaine%s" % [int(semaines), "s" if int(semaines) > 1 else ""]
		if seul:
			_ligne(inf, x0 + 144, 110, _nom(p), 28, C.IVORY, pas - 150)
			_ligne(inf, x0 + 144, 142, delai, PETIT, Charte.PERTE.lightened(.15), pas - 150)
			if semaines != null:
				var cran := (pas - 160.0) / 8.0
				for k in 8: D.rect(inf, Rect2(x0 + 144 + k * cran, 162, cran - 6.0, 14), Charte.PERTE if k < int(semaines) else Charte.PANNEAU_3.lightened(.1), Charte.RAYON_PILULE)
		else:
			_ligne(inf, x0 + pas / 2.0, 178, _nom(p), 26, C.IVORY, pas - 8, CENTRE)
			_ligne(inf, x0 + pas / 2.0, 206, delai, PETIT, Charte.PERTE.lightened(.15), pas - 8, CENTRE)
		_vers_joueur(app, inf, Rect2(x0 + 3, 48, pas - 6, h3 - 54), p)
	if anciens.is_empty(): return
	var l2 := wd - l1 - E
	var vieux := _carte(bloc, Rect2(x + l1 + E, y3, l2, h3), "ArriveeAnciens")
	_sur(vieux, 24, 38, "Les anciens à doser", Charte.DORE, l2 - 48)
	for i in anciens.size():
		var p: Dictionary = anciens[i][1]
		var pas := (l2 - 24.0) / maxf(2.0, anciens.size())
		var cx := 12.0 + pas * (i + .5)
		_tete(app, vieux, p, Vector2(cx, 106), 100, Charte.DORE, 40)
		_ligne(vieux, cx, 182, _nom(p), 26, C.IVORY, pas - 8, CENTRE)
		_ligne(vieux, cx, 211, _ans(p), PETIT, C.MUTED, pas - 8, CENTRE)
		_vers_joueur(app, vieux, Rect2(cx - pas / 2.0 + 3, 48, pas - 6, h3 - 54), p)

# --- Le centre : trois pépites en cartes de collection ----------------------------------------------------------------------

static func _centre(app: Control, bloc: Control, d: Dictionary, w: float) -> void:
	var fond := _photo(bloc, "mail-jeunes", Rect2(0, 0, w, H), .35)
	A._voile(fond, Rect2(0, 0, w, H), Color(Charte.PANNEAU, .35), Color(Charte.PANNEAU, .96))
	A._voile(fond, Rect2(0, 0, w * .85, 210), Color(Charte.PANNEAU, .97), Color(Charte.PANNEAU, 0), false)
	var scene := _calque(bloc, Rect2(0, 0, w, H), "ArriveeCentre")
	var resp := _dico(d.get("responsable"))
	var pepites := _connus(app, d.get("pepites"), 3)
	var x0 := 36.0
	if not resp.is_empty():
		_tete(app, scene, _equipe(app, resp), Vector2(112, 106), 156, Charte.ROLE_ESPOIR, 0.0, true)
		x0 = 218.0
	_titre(scene, x0, 78, ["", "Une pépite à voir", "Deux pépites à voir", "Trois pépites à voir"][pepites.size()].to_upper() if not pepites.is_empty() else "LE CENTRE", 56, C.IVORY, w * .6)
	_mot(scene, Rect2(x0, 88, w * .52, 104), str(d.mot) if d.get("mot") != null else "Viens les voir travailler, ils le méritent.", 28)
	if d.get("installations") != null:
		D.rect(scene, Rect2(w - 372, 30, 340, 116), Color(Charte.PANNEAU, .85), Charte.RAYON_PETIT)
		_sur(scene, w - 52, 70, "Installations", C.MUTED, 200, DROITE)
		_titre(scene, w - 352, 74, "%d/10" % int(d.installations), 34, C.IVORY, 110)
		for k in 10: D.rect(scene, Rect2(w - 352 + k * 30.4, 102, 26, 18), Charte.ROLE_ESPOIR if k < int(d.installations) else Color(C.IVORY, .22), Charte.RAYON_PILULE)
	# Les cartes : maillot du club, visage en grand, lettres du staff.
	var club: Dictionary = G.identity(app.model.get("club", {}))
	var couleur: Color = Tenue.couleurs(club)[0]
	var lc := (w - 64.0 - 2 * 24.0) / 3.0
	var y := 214.0
	var h := H - y - 32.0
	var depart := (w - lc * pepites.size() - 24.0 * (pepites.size() - 1)) / 2.0
	for i in pepites.size():
		var p: Dictionary = pepites[i][1]
		var x := depart + i * (lc + 24.0)
		var hi := h - (0.0 if i == 1 or pepites.size() < 3 else 24.0)
		var carte := _carte(scene, Rect2(x, y + h - hi, lc, hi), "ArriveePepite%d" % i)
		carte.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var hp := hi - 152.0
		A._voile(carte, Rect2(0, 0, lc, hp), couleur.lightened(.12), couleur.darkened(.55))
		_maillot(carte, club, Rect2(lc - 226, 4, 232, 232))
		_titre(carte, lc - 26, hp - 22, _ans(p), 52, C.IVORY, 150, DROITE)
		var dessus := _calque(scene, Rect2(x, y + h - hi, lc, hi))
		_tete(app, dessus, p, Vector2(150, hp / 2.0 + 6), minf(244.0, hp - 40.0), Charte.ROLE_ESPOIR)
		_titre(dessus, 24, hp + 58, str(p.name), 42, C.IVORY, lc - 48)
		_ligne(dessus, 24, hp + 102, _poste(p), 27, C.MUTED, lc - 220)
		var notre := _au_club(app, p) or _espoir(app, p)
		for k in 2:
			var cx := lc - 156.0 + k * 98.0
			_ligne(dessus, cx, hp + 138, ["Niveau", "Potentiel"][k], PETIT, C.MUTED, 98, CENTRE)
			Note.pastille_centree(dessus, cx, hp + 88, Note.lettre_champ(p, ["rating", "potential"][k], notre, app.model), 48)
		_vers_joueur(app, dessus, Rect2(0, 0, lc, hi), p)

# --- L'analyste : le tableau noir -------------------------------------------------------------------------------------------

static func _saison(app: Control, bloc: Control, d: Dictionary, w: float) -> void:
	var prochains := _liste(d.get("prochains")).slice(0, 3)
	var wd := 480.0
	var wt := w - wd - E
	var craie := Color(C.IVORY, .9)
	var tableau := D.rect(bloc, Rect2(0, 0, wt, H), Charte.PELOUSE.darkened(.45), Charte.RAYON_CARTE)
	tableau.name = "ArriveeTableau"
	var points: Array = [Vector2(190, 244), Vector2(wt - 205, 352), Vector2(200, 604)]
	# Traits de craie : le terrain, les croix et les ronds, la flèche d'un match au suivant.
	_dessin(tableau, Rect2(0, 0, wt, H), func(c: Control):
		var u := c.size.x / wt
		var ep := maxf(1.5, 3.0 * u)
		var pale := Color(craie, .16)
		c.draw_rect(Rect2(Vector2(24, 104) * u, Vector2(wt - 48, H - 128) * u), pale, false, ep)
		for part: float in [.33, .66]: c.draw_dashed_line(Vector2(24, 104 + (H - 128) * part) * u, Vector2(wt - 24, 104 + (H - 128) * part) * u, pale, ep, 16.0 * u)
		for q: Vector2 in [Vector2(740, 150), Vector2(800, 190), Vector2(90, 410), Vector2(150, 445), Vector2(680, 670), Vector2(750, 705)]:
			c.draw_line((q + Vector2(-13, -13)) * u, (q + Vector2(13, 13)) * u, Color(craie, .3), ep * 1.3, true)
			c.draw_line((q + Vector2(13, -13)) * u, (q + Vector2(-13, 13)) * u, Color(craie, .3), ep * 1.3, true)
		for q: Vector2 in [Vector2(780, 236), Vector2(420, 716), Vector2(780, 640)]: c.draw_arc(q * u, 15.0 * u, 0, TAU, 28, Color(craie, .3), ep * 1.3, true)
		for i in prochains.size() - 1:
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			var p0 := a + (Vector2(74, 78) if i == 0 else Vector2(-106, 22))
			var p2 := b + (Vector2(-112, 4) if i == 0 else Vector2(62, -98))
			var p1 := (p0 + p2) / 2.0 + (Vector2(-20, 44) if i == 0 else Vector2(-40, -24))
			var avant := p0
			for k in range(1, 25):
				var t := k / 24.0
				var ici := p0.lerp(p1, t).lerp(p1.lerp(p2, t), t)
				if k % 2 == 1 or k > 22: c.draw_line(avant * u, ici * u, craie, ep * 1.5, true)
				avant = ici
			var dir := (p2 - p1).normalized()
			for angle: float in [.5, -.5]: c.draw_line(p2 * u, (p2 - dir.rotated(angle) * 28.0) * u, craie, ep * 1.5, true))
	_titre(tableau, 32, 72, "NOS TROIS PROCHAINS" if prochains.size() == 3 else "LA SUITE", 46, C.IVORY, wt - 64)
	for i in prochains.size():
		var m: Dictionary = prochains[i]
		var c: Vector2 = points[i]
		_dessin(tableau, Rect2(c - Vector2(94, 94), Vector2(188, 188)), func(n: Control): n.draw_arc(n.size / 2.0, n.size.x / 2.0 - C.px(5), .2 + i, TAU + .05 + i, 64, craie, maxf(2.0, C.px(5)), true))
		_blason(tableau, _club(app, int(m.get("club", 0)), _dit(m, "nom")), Rect2(c - Vector2(64, 64), Vector2(128, 128)))
		var droite := i == 1
		var tx := c.x - 112.0 if droite else c.x + 112.0
		# Le texte occupe le côté libre : sous le blason à droite, à côté à gauche.
		var large := 430.0
		var align := GAUCHE
		var base := c.y + 2.0
		if droite:
			tx = c.x
			align = CENTRE
			base = c.y + 138.0
			large = 400.0
		elif i == 0: base = c.y - 52.0
		_titre(tableau, tx, base, _dit(m, "nom"), 34, C.IVORY, large, align)
		var suite: Array = [_jour(m.get("date"))]
		if m.get("rang") != null: suite.append(_rang(m.rang) + " au classement")
		_ligne(tableau, tx, base + 34, " · ".join(suite), 26, C.MUTED, large, align)
		if m.get("domicile") != null: _ligne(tableau, tx, base + 66, "Chez nous" if m.domicile else "Chez eux", 26, Charte.GAIN if m.domicile else Charte.INTENSIF, large, align)
		_vers(app, tableau, Rect2(c - Vector2(96, 96), Vector2(192, 192)), {"kind": "club", "id": str(int(m.get("club", 0)))}, _dit(m, "nom"))
	# L'analyste et son mot.
	var x := wt + E
	var analyste := _dico(d.get("analyste"))
	var voisins := _liste(d.get("voisins")).filter(func(v: Variant): return v is Dictionary and v.get("rang") != null)
	var passee := _dico(d.get("passee"))
	var y := 0.0
	var h1 := 340.0
	var t := _carte(bloc, Rect2(x, 0, wd, h1), "ArriveeAnalyste")
	if not analyste.is_empty():
		_tete(app, t, _equipe(app, analyste), Vector2(92, 92), 128, Charte.MORAL, 0.0, true)
		_titre(t, 176, 90, Nom.surname(_dit(analyste, "name")), 40, C.IVORY, wd - 196)
		_ligne(t, 176, 124, "Analyste", 26, C.MUTED, wd - 196)
	_mot(t, Rect2(26, 168, wd - 52, h1 - 180), str(d.mot) if d.get("mot") != null else _mot_saison(prochains), 29)
	y += h1 + E
	var place := "Champions" if passee.get("titre") == true else "" if passee.get("rang") == null else _rang(passee.rang) + (" sur %d" % int(passee.clubs) if passee.get("clubs") != null else "")
	if voisins.is_empty():
		# Championnat pas commencé : la salle vidéo, et la saison passée si elle est connue.
		var hs := H - y
		var salle := D.rect(bloc, Rect2(x, y, wd, hs), Charte.PANNEAU_3, Charte.RAYON_CARTE)
		salle.name = "ArriveePassee"
		salle.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		D.photo(salle, "analysis-room", Rect2(wd - hs * 2.4, 0, hs * 2.4, hs)).tooltip_text = ""
		if place.is_empty(): return
		A._voile(salle, Rect2(0, 120, wd, hs - 120), Color(Charte.PANNEAU, 0), Color(Charte.PANNEAU, .97))
		_sur(salle, 26, hs - 136, "La saison passée", Charte.DORE, wd - 52)
		_titre(salle, 26, hs - 66, place, 60, C.IVORY, wd - 52)
		if passee.get("nom") != null: _ligne(salle, 26, hs - 26, str(passee.nom), 26, C.MUTED, wd - 52)
		return
	if not place.is_empty():
		var hp := 130.0
		var b := _carte(bloc, Rect2(x, y, wd, hp), "ArriveePassee")
		_sur(b, 26, 40, "La saison passée", C.MUTED, wd - 52)
		_titre(b, 26, 100, place, 46, Charte.DORE, wd - 52)
		y += hp + E
	# Autour de nous au classement.
	var h := H - y
	var v := _carte(bloc, Rect2(x, y, wd, h), "ArriveeVoisins")
	_sur(v, 26, 40, "Autour de nous", C.MUTED, wd - 52)
	var club: Dictionary = app.model.get("club", {})
	var lignes: Array = voisins.slice(0, 2)
	var rang: Variant = d.get("rang")
	if rang == null and lignes.size() == 2 and int(lignes[1].rang) - int(lignes[0].rang) == 2: rang = int(lignes[0].rang) + 1
	if rang != null: lignes.append({"club": int(club.get("id", 0)), "nom": str(club.get("name", "")), "rang": rang, "points": d.get("points"), "nous": true})
	lignes.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.rang) < int(b.rang))
	var pas := (h - 66.0) / lignes.size()
	for i in lignes.size():
		var l: Dictionary = lignes[i]
		var cy := 54.0 + pas * (i + .5)
		var moi: bool = l.get("nous", false)
		if moi: D.rect(v, Rect2(12, cy - pas / 2.0 + 4, wd - 24, pas - 8), Charte.CREME, Charte.RAYON_PETIT)
		_titre(v, 26, cy + 14, _rang(l.rang), 36, Charte.ENCRE if moi else C.MUTED, 74)
		_blason(v, _club(app, int(l.club), str(l.nom)), Rect2(84, cy - 24, 48, 48))
		_ligne(v, 138, cy + 10, str(l.nom), 27, Charte.ENCRE if moi else C.IVORY, wd - 138 - 26 - 54)
		if l.get("points") != null: _ligne(v, wd - 26, cy + 10, "%d pt%s" % [int(l.points), "s" if int(l.points) > 1 else ""], 28, Charte.ENCRE if moi else C.IVORY, 70, DROITE)
		if not moi: _vers(app, v, Rect2(12, cy - pas / 2.0 + 4, wd - 24, pas - 8), {"kind": "club", "id": str(int(l.club))}, str(l.nom))

static func _mot_saison(prochains: Array) -> String:
	var chez := prochains.filter(func(m: Variant): return m is Dictionary and m.get("domicile") == true)
	if prochains.is_empty(): return "Le calendrier n’est pas encore sorti."
	if chez.size() == 1: return "Un seul match chez nous sur ce tableau : on le prépare dès maintenant."
	return "Je t’ai tracé la route au tableau. On en parle quand tu veux."

# --- La presse et les supporters : la une et la tribune -----------------------------------------------------------------------

static func _accueil(app: Control, bloc: Control, d: Dictionary, w: float) -> void:
	var wj := 620.0
	var club: Dictionary = app.model.get("club", {})
	var humeur: Variant = d.get("humeur")
	# La tribune.
	var x := wj + E
	var wt := w - x
	var tribune := _photo(bloc, "mail-supporters", Rect2(x, 0, wt, H), .5)
	A._voile(tribune, Rect2(0, 260, wt, H - 260), Color(Charte.PANNEAU, 0), Color(Charte.PANNEAU, 1))
	A._voile(tribune, Rect2(0, 0, wt, 90), Color(Charte.PANNEAU, .75), Color(Charte.PANNEAU, 0))
	var gradins := _calque(bloc, Rect2(x, 0, wt, H), "ArriveeTribune")
	_sur(gradins, 32, 50, "Ce que la tribune attend", C.IVORY, wt - 64)
	var couleurs := Tenue.couleurs(G.identity(club))
	var attentes := _liste(d.get("attentes")).slice(0, 3)
	for i in attentes.size():
		var l := wt - 84.0
		var toile := _feuille(gradins, Rect2(42 + [-8, 12, -4][i], 78 + i * 142.0, l, 108), [-1.6, 1.3, -.8][i], couleurs[0] if i % 2 == 0 else Charte.CREME, "FeuilleBanderole%d" % i)
		var encre: Color = Charte.CREME if i % 2 == 0 else Charte.ENCRE
		if i % 2 == 0 and couleurs[0].get_luminance() > .5: encre = Charte.ENCRE
		for bord: float in [10.0, 92.0]: D.rect(toile, Rect2(0, bord, l, 6), Color(couleurs[1] if i % 2 == 0 else couleurs[0], .9))
		_titre(toile, l / 2.0, 72, str(attentes[i]).replace("Classement ≤ ", "Au moins la place ").to_upper(), 46, encre, l - 48, CENTRE)
	var bas := 552.0
	if humeur != null:
		var v := clampf(float(humeur), 0.0, 100.0)
		var teinte := Charte.GAIN if v >= 65.0 else Charte.INTENSIF if v >= 40.0 else Charte.PERTE
		_sur(gradins, 32, bas, "Humeur des supporters", C.MUTED, wt - 64)
		_titre(gradins, 32, bas + 62, "Le stade y croit" if v >= 65.0 else "On attend de voir" if v >= 40.0 else "La tribune gronde", 50, teinte, wt - 190)
		_titre(gradins, wt - 32, bas + 62, str(roundi(v)), 50, teinte, 110, DROITE)
		D.bar(gradins, Rect2(32, bas + 82, wt - 64, 16), v, teinte)
	if d.get("abonnes") != null:
		_titre(gradins, 32, 734, A._milliers(d.abonnes), 48, C.IVORY, 220)
		_ligne(gradins, 32 + Charte.TITRE_FICHE.get_string_size(A._milliers(d.abonnes), GAUCHE, -1, 48).x + 16, 734, "abonnés", 28, C.MUTED, 200)
	# La une du jour.
	var une := _feuille(bloc, Rect2(8, 8, wj - 20, H - 16), -.5, Charte.PAPIER, "FeuilleUne")
	var lu := wj - 20.0
	var m := 30.0
	var li := lu - 2 * m
	var encre := Charte.ENCRE
	_ligne(une, lu / 2.0, 66, str(d.journal) if d.get("journal") != null else "Le Journal du club", 58, encre, li, CENTRE, Charte.journal_titre(800))
	_trait(une, Vector2(m, 84), Vector2(lu - m, 84), encre, 3)
	_ligne(une, m, 112, "RUGBY", PETIT, Charte.ENCRE_2, 120)
	_ligne(une, lu - m, 112, str(club.get("name", "")), PETIT, Charte.ENCRE_2, li - 130, DROITE)
	_trait(une, Vector2(m, 122), Vector2(lu - m, 122), Charte.FILET_PAPIER, 2)
	var titre := str(d.titre) if d.get("titre") != null else "Nouvel entraîneur : la ville y croit déjà" if humeur != null and float(humeur) >= 65.0 else "Nouvel entraîneur, tout à prouver" if humeur == null or float(humeur) >= 40.0 else "Nouvel entraîneur, vieille colère"
	_mot(une, Rect2(m, 128, li, 132), titre, 54, encre, Charte.journal_titre(800))
	# Ta photo à la trame, devant les tribunes.
	var hp := 262.0
	var cadre := _calque(une, Rect2(m, 270, li, hp))
	cadre.clip_contents = true
	var decor := D.photo(cadre, "tribune-pleine-jour", Rect2(0, 0, li, hp), .5)
	decor.tooltip_text = ""
	decor.material = _trame()
	var visage := Manager.texture(app.model)
	if visage != null:
		var portrait := Manager.vue(visage, "ArriveePortrait")
		portrait.material = _trame()
		cadre.add_child(portrait)
		D.place(portrait, Rect2(li - hp - 10, 0, hp, hp))
	_blason(cadre, club, Rect2(24, hp - 160, 136, 136))
	_trait(une, Vector2(m, 548), Vector2(lu - m, 548), Charte.FILET_PAPIER, 2)
	var col := m
	if d.get("reputation") != null:
		_ligne(une, m, 594, "TA RÉPUTATION", PETIT, Charte.D_PAPIER, 186)
		_mot(une, Rect2(m, 600, 190, 120), str(d.reputation), 42, encre, Charte.journal_titre(800), false)
		_trait(une, Vector2(m + 200, 564), Vector2(m + 200, H - 46), Charte.FILET_PAPIER, 2)
		col = m + 218
	_mot(une, Rect2(col, 556, lu - m - col, H - 16 - 556 - 14), str(d.mot) if d.get("mot") != null else "Les supporters ont déjà leur liste. Le premier match dira s’il l’a lue.", 27, encre, Charte.JOURNAL_TEXTE)

static func _trame() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TRAME
	mat.set_shader_parameter("pas", maxf(3.0, C.px(5)))
	return mat

# --- Le prédécesseur : une lettre dans le tiroir ----------------------------------------------------------------------------

static func _predecesseur(app: Control, bloc: Control, d: Dictionary, w: float) -> void:
	var fond := _photo(bloc, "fond-reglages", Rect2(0, 0, w, H), 1.0)
	var flou := ShaderMaterial.new()
	flou.shader = FLOU
	(fond.get_child(0) as Control).material = flou
	var bureau := _calque(bloc, Rect2(0, 0, w, H), "ArriveeBureau")
	var lf := 800.0
	var hf := H - 52.0
	var encre := Color("1f2f5c")
	var main := _manuscrite(500)
	var f := _papier(bureau, Rect2(52, 26, lf, hf), -1.0, Charte.PAPIER, "FeuilleLettre", true)
	# Une lettre entière, signée (blocs) ; un courrier reçu avant garde son mot et ses trois conseils.
	var textes: Array = _liste(d.get("blocs")).duplicate()
	var cotes: Array = []
	if textes.is_empty():
		cotes = _liste(d.get("conseils")).filter(func(c: Variant): return c is Dictionary).slice(0, 3)
		textes = [str(d.mot) if d.get("mot") != null else "À toi qui prends ma place,"]
		for c: Dictionary in cotes: textes.append(_conseil(app, c))
	else:
		for cote: Array in [["joueur", "joueur"], ["match", "nom"]]:
			var v := _dico(d.get(cote[0]))
			if v.get(cote[1]) != null: cotes.append(v.merged({"genre": cote[0]}, true))
		if d.get("stade") is Dictionary: cotes.append(_dico(d.stade).merged({"genre": "stade"}, true))
	# La feuille est réglée d'abord, à pas fixe jusqu'en bas ; l'écriture se pose sur ses lignes.
	var pose := _mise_en_page(main, textes, lf, hf)
	var pas: float = pose.pas
	for k in int(pose.rangs) + 2:
		var y: float = pose.haut + k * pas + 3.0
		if y < hf - 6.0: _trait(f, Vector2(2, y), Vector2(lf - 2, y), Color(Charte.MORAL, .22), 1.6)
	_trait(f, Vector2(74, 2), Vector2(75, hf - 2), Color(Charte.PERTE, .38), 1.6)
	# Les deux plis qu'elle a pris dans l'enveloppe.
	for k: float in [1.0, 2.0]:
		_dessin(f, Rect2(0, hf * k / 3.0 - 15.0, lf, 30), func(c: Control):
			for b in 10: c.draw_rect(Rect2(0, c.size.y * (.5 + b * .05), c.size.x, c.size.y * .05 + .6), Color(0, 0, 0, .05 * (1.0 - b / 10.0)))
			c.draw_line(Vector2(0, c.size.y * .5), Vector2(c.size.x, c.size.y * .5), Color(0, 0, 0, .10), maxf(1.0, C.px(2)), true)
			c.draw_line(Vector2(0, c.size.y * .5 - C.px(2)), Vector2(c.size.x, c.size.y * .5 - C.px(2)), Color(1, 1, 1, .35), maxf(1.0, C.px(2)), true))
	var rang := 0
	for i in textes.size():
		var lignes := _ecrit(f, pose.haut + rang * pas, (pose.alinea if i > 0 else "") + str(textes[i]), encre, main, lf, pose.corps, pas)
		rang += lignes
		if pose.aere or i == 0 or (i == textes.size() - 2 and pose.finale): rang += 1
	# Signature à part, sur ses propres lignes, puis le club en plus petit.
	var ici := _dit(d, "ici")
	var sous := int(pose.rangs)
	var signe := str(d.auteur) if d.get("auteur") != null else "Celui d’avant"
	var gras := _manuscrite(600)
	var auteur := _ligne(f, lf - 44, pose.haut + (sous - 1) * pas + 2.0, signe, 54, encre, lf - 150, DROITE, gras)
	auteur.name = "SignatureLettre"
	var long := gras.get_string_size(signe, GAUCHE, -1, auteur.get_theme_font_size("font_size")).x / C.density
	auteur.set_meta("encre", long)
	auteur.pivot_offset = auteur.size
	auteur.rotation_degrees = -1.6
	_encrer(auteur, 5.0)
	_plume(f, Rect2(lf - 44 - long * .96, pose.haut + (sous - 1) * pas + 5.0, long * .96, 11), encre).name = "SignatureTrait"
	if not ici.is_empty():
		var club := _ligne(f, lf - 48, pose.haut + sous * pas + 1.0, ici, 32, encre, lf - 150, DROITE, main)
		club.name = "SignatureClub"
		_encrer(club, 9.0)
	# Ce qu'il a laissé avec : une photo, un billet, une vue du stade (ou un croquis).
	var x := lf + 92.0
	var l := w - x - 40.0
	var y := 34.0
	for c: Dictionary in cotes:
		match _dit(c, "genre"):
			"joueur":
				var p := _fiche(app, c)
				if p.is_empty(): continue
				# La lettre ne parle pas de lui : un mot sous sa photo dit pourquoi elle est là.
				var cite: bool = not d.get("blocs") is Array or " ".join(textes).contains(_entier(p))
				var h_photo := 272.0 if cite else 302.0
				var photo := _papier(bureau, Rect2(x + 84, 20, 250, h_photo), 5.0, Charte.PAPIER_CLAIR, "FeuillePhoto")
				# Le même nom que dans la phrase ; trop long pour une ligne, la photo se raccourcit et il en prend deux.
				var nom := _entier(p)
				var long_nom: bool = main.get_string_size(nom, GAUCHE, -1, C.font_px(32)).x > C.px(218) and " " in nom
				var image := G.portrait_lazy(int(p.get("portraitIndex", 0)), C.px(222), p)
				_image(photo, image, Rect2(14, 14, 222, 172 if long_nom else 200))
				if long_nom:
					_ligne(photo, 125, 222, nom.get_slice(" ", 0), 30, encre, 218, CENTRE, main)
					_ligne(photo, 125, 254, nom.substr(nom.find(" ") + 1), 30, encre, 218, CENTRE, main)
				else: _ligne(photo, 125, 252, nom, 34, encre, 218, CENTRE, main)
				if not cite: _ligne(photo, 125, 284, "tu vas l’aimer, lui", 30, encre, 218, CENTRE, main).name = "PhotoMot"
				_vers_joueur(app, photo, Rect2(0, 0, 250, h_photo), p)
				y += h_photo + 8.0
			"match":
				var billet := _billet(app, bureau, Rect2(x, y, l, 150), c, encre)
				_vers(app, billet, Rect2(0, 0, l, 150), {"kind": "club", "id": str(int(c.get("club", 0)))}, _dit(c, "nom"))
				y += 148.0
			"stade":
				var vue := _papier(bureau, Rect2(x + 30, y, l - 34, 244), 2.0, Charte.PAPIER_CLAIR, "FeuilleStade")
				var lv := l - 34.0
				# La même vue que dans les mots du président et de l'intendant.
				var image := TextureRect.new()
				var source := G.club_picture(app.model.club, "stadium", false) if app.model.get("club") is Dictionary else null
				if source != null:
					for n: Node in source.find_children("*", "TextureRect", true, false):
						if (n as TextureRect).texture != null:
							image.texture = (n as TextureRect).texture
							break
					source.free()
				if image.texture == null: image.texture = Banque.texture("stade-pelouse-sec-jour")
				_image(vue, image, Rect2(14, 14, lv - 28, 176))
				_ligne(vue, lv / 2.0, 226, str(c.nom) if c.get("nom") != null else "Notre pelouse", 34, encre, lv - 40, CENTRE, main)
				y += 250.0
			"ligne":
				var croquis := _papier(bureau, Rect2(x + 30, y, l - 34, 236), 2.0, Charte.PAPIER_CLAIR, "FeuilleCroquis")
				var postes := _numeros(_dit(c, "nom"))
				var lt := l - 34.0
				_dessin(croquis, Rect2(20, 14, lt - 40, 160), func(n: Control):
					var s := n.size
					var ep := maxf(1.5, C.px(3))
					n.draw_rect(Rect2(Vector2.ZERO, s), Color(encre, .5), false, ep)
					n.draw_line(Vector2(s.x / 2.0, 0), Vector2(s.x / 2.0, s.y), Color(encre, .35), ep)
					for k in 15:
						# Le terrain couché : nos avants à droite.
						var pt := Vector2(1.0 - PLACES[k].y * .96, PLACES[k].x) * s
						var la: bool = k + 1 in postes
						if la: n.draw_circle(pt, C.px(11), Charte.PERTE)
						else: n.draw_arc(pt, C.px(8), 0, TAU, 20, Color(encre, .6), ep, true)
						if la: n.draw_arc(pt, C.px(20), .3 + k, TAU + .1 + k, 28, Charte.PERTE, ep, true))
				_ligne(croquis, lt / 2.0, 218, _dit(c, "nom"), 36, encre, lt - 40, CENTRE, main)

## Billet du match : souche à nos couleurs et à notre blason, deux encoches, le reste à l'encre.
static func _billet(app: Control, bureau: Control, zone: Rect2, c: Dictionary, encre: Color) -> Panel:
	var b := _papier(bureau, zone, -3.5, Charte.PAPIER_CLAIR, "FeuilleBillet")
	var l := zone.size.x
	var souche := 122.0
	var nous := _dico(app.model.get("club"))
	var teinte: Color = Tenue.couleurs(nous)[0] if not nous.is_empty() else Charte.V_PAPIER
	var m := b.material as ShaderMaterial
	m.set_shader_parameter("bande", teinte)
	m.set_shader_parameter("bande_l", souche)
	m.set_shader_parameter("taille", b.size)
	if not nous.is_empty(): _blason(b, nous, Rect2(17, 31, 88, 88))
	_dessin(b, Rect2(souche - 1.5, 14, 3, zone.size.y - 28), func(n: Control):
		for k in 10: n.draw_rect(Rect2(0, n.size.y * k / 10.0, n.size.x, n.size.y * .055), Color(encre, .45)))
	var lt := l - souche - 34.0
	_ligne(b, souche + 18, 42, _jour(c.get("date")).to_upper() + " · CONTRE", 25, encre, lt)
	# Deux lignes au plus, jamais coupées à un trait d'union, serrées l'une sous l'autre.
	var px := C.font_px(34)
	var police := Charte.TITRE_FICHE
	var large := C.px(lt) - 2.0
	var plie := _plier(police, _dit(c, "nom"), px, large)
	while px > C.plancher and (plie.count("\n") > 1 or Array(plie.split("\n")).any(func(m: String): return police.get_string_size(m, GAUCHE, -1, px).x > large)):
		px -= 1
		plie = _plier(police, _dit(c, "nom"), px, large)
	var serree := FontVariation.new()
	serree.base_font = police
	var trop := maxi(0, ceili(police.get_height(px) - px * 1.14))
	serree.spacing_top = -(trop / 2)
	serree.spacing_bottom = -(trop - trop / 2)
	var titre := C.wrap(plie, 34, encre)
	titre.name = "ArriveeMot"
	titre.add_theme_font_override("font", serree)
	titre.add_theme_font_size_override("font_size", px)
	titre.add_theme_constant_override("line_spacing", 0)
	titre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var zone_nom := Rect2(souche + 18, 50, lt, 88)
	D.place(titre, zone_nom)
	b.add_child(titre)
	D.place(titre, zone_nom)
	return b

## Papier posé sous la lampe : lumière commune, grain, deux ombres opposées à la lampe (contact et portée).
static func _papier(bureau: Control, zone: Rect2, angle: float, couleur: Color, nom: String, grand := false) -> Panel:
	var p := D.rect(bureau, zone, couleur, 0)
	p.name = nom
	var style := p.get_theme_stylebox("panel") as StyleBoxFlat
	style.set_corner_radius_all(C.px(2))
	style.anti_aliasing = true
	p.pivot_offset = p.size / 2.0
	p.rotation_degrees = angle
	p.material = _lumiere(p, zone, angle)
	# Les ombres de contact et portée, à l'opposé de la lampe ; `hauteur` les éloigne tant que le papier tombe.
	var k := C.density * (1.0 if grand else .6)
	var marge := Vector2(90, 70)
	var ombre := ColorRect.new()
	ombre.name = "OmbrePortee"
	ombre.show_behind_parent = true
	ombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = OMBRE
	for reglage: Array in [["piece", 5], ["u", k], ["t", p.size / k], ["origine", -marge]]: m.set_shader_parameter(reglage[0], reglage[1])
	ombre.material = m
	p.add_child(ombre)
	ombre.position = -marge * k
	ombre.size = p.size + marge * k * 2.0
	return p

static func _lumiere(c: Control, zone: Rect2, angle: float, dans := Vector2.ZERO) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LUMIERE
	var axe := Vector2.from_angle(deg_to_rad(angle))
	var coin := dans - zone.size / 2.0
	m.set_shader_parameter("org", zone.get_center() + Vector2(axe.x * coin.x - axe.y * coin.y, axe.y * coin.x + axe.x * coin.y))
	m.set_shader_parameter("axe", axe)
	m.set_shader_parameter("u", C.density)
	c.set_meta("pose", [zone, angle])
	return m

## Image d'un tirage : remplit sa place, bords lissés même de travers, même lampe que son papier.
static func _image(papier: Control, image: TextureRect, place: Rect2) -> void:
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.custom_minimum_size = Vector2.ZERO
	image.tooltip_text = ""
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	papier.add_child(image)
	D.place(image, place)
	var pose: Array = papier.get_meta("pose")
	var m := _lumiere(image, pose[0], pose[1], place.position)
	m.set_shader_parameter("taille", image.size)
	m.set_shader_parameter("grain", .0)
	image.material = m

## L'encre de la plume : chaque ligne un peu décalée, plus ou moins chargée.
static func _encrer(l: Label, graine: float, pas := 0.0) -> void:
	var m := ShaderMaterial.new()
	m.shader = ENCRE
	m.set_shader_parameter("u", C.density)
	m.set_shader_parameter("graine", graine)
	m.set_shader_parameter("pas", float(C.px(pas)) if pas > 0.0 else 1000.0)
	l.material = m

## Trait de plume sous un mot, plus épais au milieu.
static func _plume(parent: Control, zone: Rect2, encre: Color) -> Control:
	return _dessin(parent, zone, func(c: Control):
		var haut := PackedVector2Array()
		var bas := PackedVector2Array()
		for k in 25:
			var x := k / 24.0
			var y := c.size.y * (.45 + .22 * sin(x * 3.4 + .5) - .10 * x)
			var e := maxf(.6, c.size.y * .11 * sin(PI * clampf(x * .94 + .04, 0.0, 1.0)))
			haut.append(Vector2(x * c.size.x, y - e))
			bas.append(Vector2(x * c.size.x, y + e))
		bas.reverse()
		for k in 24:
			var e := maxf(C.px(2.2), (bas[24 - k] - haut[k]).y)
			c.draw_line((haut[k] + bas[24 - k]) / 2.0, (haut[k + 1] + bas[23 - k]) / 2.0, Color(encre, .86), e, true))

## Manuscrite du jeu à la graisse voulue ; un signe qu'elle n'a pas (nom étranger) est pris dans le texte de la presse.
static func _manuscrite(graisse: int) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = Charte.MANUSCRITE
	v.variation_opentype = {Charte.TAG_GRAISSE: graisse}
	var repli: Array[Font] = [Charte.journal_texte()]
	v.fallbacks = repli
	return v

## Mise en page d'une lettre : pas des lignes, corps, blanc entre les paragraphes. Une ligne sautée partout si tout tient au-dessus
## de la signature, quitte à écrire un peu plus petit ; sinon un alinéa par paragraphe, et la ligne sautée reste après le salut et avant la formule finale.
static func _mise_en_page(main: Font, textes: Array, lf: float, hf: float) -> Dictionary:
	var pose := {}
	for essai: Array in [[40, 42.0, 84.0, true], [38, 38.0, 78.0, true], [36, 35.5, 76.0, true], [34, 33.0, 74.0, true], [38, 38.0, 78.0, false], [34, 33.0, 74.0, false]]:
		pose = {"corps": essai[0], "pas": essai[1], "haut": essai[2], "aere": essai[3], "alinea": "" if essai[3] else ALINEA, "rangs": floori((hf - 24.0 - essai[2]) / essai[1])}
		var n := 0
		for i in textes.size(): n += _lignes(main, (pose.alinea if i > 0 else "") + str(textes[i]), lf, pose.corps)
		# La formule finale tient sur une ligne ; un vrai paragraphe à la fin suit les autres.
		pose.finale = textes.size() > 2 and _lignes(main, pose.alinea + str(textes[-1]), lf, pose.corps) == 1
		n += textes.size() - 1 if essai[3] else 2 if pose.finale else 1
		# Une ligne vide au moins avant la signature.
		if n <= int(pose.rangs) - 2: break
	return pose

static func _lignes(main: Font, texte: String, lf: float, corps: int) -> int:
	return _plier(main, texte, C.font_px(corps), C.px(lf - 136.0) - 2.0).count("\n") + 1

## Retours à la ligne aux espaces seulement : un nom n'est jamais coupé à son trait d'union, ni « ? » ou « ! » envoyé seul à la ligne.
static func _plier(police: Font, texte: String, px: int, large: float) -> String:
	for signe: String in ["?", "!", ":", ";", "»"]: texte = texte.replace(" " + signe, "\u00a0" + signe)
	texte = texte.replace("« ", "«\u00a0")
	var out := ""
	var ligne := ""
	for mot: String in texte.split(" ", false):
		var essai := mot if ligne.is_empty() else ligne + " " + mot
		if not ligne.is_empty() and police.get_string_size(essai, GAUCHE, -1, px).x > large:
			out += ligne + "\n"
			ligne = mot
		else: ligne = essai
	return out + ligne

## Texte dont la première ligne repose à `base` ; rend son nombre de lignes.
static func _ecrit(f: Control, base: float, texte: String, encre: Color, main: FontVariation, lf: float, corps: int, regle: float) -> int:
	var px := C.font_px(corps)
	texte = _plier(main, texte, px, C.px(lf - 136.0) - 2.0)
	var lignes := texte.count("\n") + 1
	var l := C.wrap(texte, corps, encre)
	l.name = "ArriveeMot"
	# La hauteur propre de la police dépasse l'interligne : on la ramène à la réglure, sinon la boîte enfle.
	var serree := main.duplicate() as FontVariation
	var trop := maxi(0, ceili(main.get_height(px)) - floori(regle * C.density))
	serree.spacing_top = -(trop / 2)
	serree.spacing_bottom = -(trop - trop / 2)
	l.add_theme_font_override("font", serree)
	var interligne := roundi(regle * C.density - serree.get_height(px))
	l.add_theme_constant_override("line_spacing", interligne)
	var large := float(C.px(lf - 136.0))
	l.size.x = large
	f.add_child(l)
	l.position = Vector2(C.px(100), roundf(base * C.density - serree.get_ascent(px)))
	l.size = Vector2(large, ceilf(lignes * regle * C.density))
	_encrer(l, base, regle)
	return lignes

static func _numeros(ligne: String) -> Array:
	match ligne:
		"Piliers": return [1, 3]
		"Talonneur": return [2]
		"Deuxième ligne": return [4, 5]
		"Troisième ligne": return [6, 7, 8]
		"Mêlée": return [9]
		"Ouverture": return [10]
		"Centres": return [12, 13]
	return [11, 14, 15]

static func _conseil(app: Control, c: Dictionary) -> String:
	if c.get("texte") != null: return str(c.texte)
	match _dit(c, "genre"):
		"joueur":
			var p := _fiche(app, c)
			return "Parle vite à %s. Quand lui va bien, les autres suivent." % _entier(p) if not p.is_empty() else "Parle-leur un par un. C’est là que tout se joue."
		"match": return "Entoure le %s. %s, voilà le match à ne pas rater." % [_jour_entier(c.get("date")), _dit(c, "nom")]
		"ligne": return "Regarde bien cette ligne : %s. C’est là que ça coince." % _dit(c, "nom").to_lower()
	return ""
