extends RefCounted
## PROTOTYPE JETABLE (image à montrer à Léo) : « Préparer la suite » avec le terrain. Jamais dans une PR.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Vertical = preload("res://ui/immersive08/tactics_vertical.gd")
const Liste = preload("res://ui/immersive08/tactics_liste.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Poste = preload("res://ui/immersive08/tactics_poste.gd")
const Visuels = preload("res://ui/contextual/training_visuels.gd")
const Etoiles = preload("res://ui/immersive08/liste_etoiles.gd")
const Sante = preload("res://ui/pastilles_sante.gd")
const Survol = preload("res://ui/survol_ligne.gd")
const JOURS := ["Dim.", "Lun.", "Mar.", "Mer.", "Jeu.", "Ven.", "Sam."]
const MOIS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]
const COURTS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const HAUT := 212.0

static func etat(app: Control) -> Dictionary:
	return app.management_ui.get_or_add("proto_suite", {"tab":0, "match":0, "slot":-1, "filtre":"tous"})

static func _date(iso: String, court := false) -> String:
	if iso.length() < 10: return "Date à fixer"
	var d := Time.get_datetime_dict_from_datetime_string(iso.substr(0, 10) + "T12:00:00", true)
	if court: return "%d %s" % [d.day, COURTS[d.month - 1]]
	return "%s %d %s" % [JOURS[d.weekday], d.day, MOIS[d.month - 1]]

static func _ecart(a: String, b: String) -> int:
	return roundi((Time.get_unix_time_from_datetime_string(b.substr(0, 10) + "T12:00:00") - Time.get_unix_time_from_datetime_string(a.substr(0, 10) + "T12:00:00")) / 86400.0)

static func _large(texte: String, police: Font, taille: int) -> float:
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / C.density

static func _titre(parent: Control, x: float, ligne: float, texte: String, largeur: float, taille: int) -> Label:
	var t := taille
	while t > 20 and _large(texte, Charte.TITRE_GRAS, t) > largeur - 8: t -= 1
	return Kit.titre(parent, x, ligne, texte, t, largeur)

static func _gras(l: Label) -> Label:
	l.add_theme_font_override("font", Kit.texte_gras())
	return l

static func construire(ecran: Control, app: Control, page: Control) -> float:
	var e := etat(app)
	var h := 1262.0 if C.dense() else 1298.0
	var data: Dictionary = app.model.get("managerPlanning", {})
	var retour: Button = ecran._bouton(page, Rect2(0, 4, 56, 48), "←", func(): ecran._ouvrir_sous(""), "ivoire", "", "PreparationSubBack")
	retour.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lt := _large("PRÉPARER LA SUITE", Charte.TITRE_FICHE, 42) + 12
	app.heading = Kit.titre_page(page, 74, 46, "Préparer la suite", 42, lt)
	var x := 74 + lt + 26
	for i in 3:
		var nom: String = ["Trois rencontres", "Effectif futur", "Objectif tactique"][i]
		var l := _large(nom.to_upper(), C.DISPLAY, 20) + 48
		load("res://ui/immersive08/tactics_canvas.gd").pilule(page, Rect2(x, 5, l, 46), nom, "ProtoOnglet%d" % i, e.tab == i, func():
			e.tab = i
			app._render())
		x += l + 8
	Kit.lien(page, Rect2(2248, 8, 0, 40), "La feuille se valide dans Composition →", func(): app._navigate("Composition"), "ProtoVersComposition", 18, true)
	if e.tab == 0: _rencontres(app, page, data, e, h)
	elif e.tab == 1: _futur(app, page, data, h)
	else: _objectif(app, page, data, h)
	return h

static func _tuile(app: Control, page: Control, i: int, choisie: bool, clic: Callable) -> Button:
	var l := (2248.0 - 32.0) / 3.0
	var b := Button.new()
	b.name = "ProtoTuile%d" % i
	var s := C.box(Charte.BANDEAU if choisie else Charte.PANNEAU, Charte.IVOIRE if choisie else Charte.FILET, Charte.RAYON_CARTE, 0)
	if choisie: s.set_border_width_all(2)
	for n in ["normal", "pressed", "hover"]: b.add_theme_stylebox_override(n, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(clic)
	page.add_child(b)
	D.place(b, Rect2(i * (l + 16), 70, l, 128))
	return b

static func _rencontres(app: Control, page: Control, data: Dictionary, e: Dictionary, h: float) -> void:
	var matchs: Array = data.get("fixtures", [])
	var joueurs := {}
	for p: Dictionary in app.model.get("squad", []): joueurs[p.id] = p
	var admis := {}
	for p: Dictionary in data.get("players", []): admis[p.id] = p.get("eligible", []).map(func(v): return int(v))
	var club: int = int(app.model.club.id)
	for i in matchs.size():
		var m: Dictionary = matchs[i]
		var dom: bool = int(m.home.id) == club
		var eux: Dictionary = m.away if dom else m.home
		var b := _tuile(app, page, i, i == e.match, func():
			e.match = i
			e.slot = -1
			app._render())
		var w := (2248.0 - 32.0) / 3.0
		var blason := G.crest(eux, C.px(84))
		b.add_child(blason)
		D.place(blason, Rect2(20, 20, 84, 88))
		blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Kit.texte(b, 124, 35, _date(str(m.get("date", ""))), Charte.IVOIRE, 340, 19)
		_titre(b, 124, 76, G.club_name(eux), 390, 32)
		var lieu := "Domicile" if dom else "Extérieur"
		var ll := Kit.largeur(lieu, 17) + 26
		var puce := D.rect(b, Rect2(124, 87, ll, 30), Charte.PANNEAU if i == e.match else Charte.PANNEAU_3, Charte.RAYON_PILULE)
		D.text(puce, ll / 2.0, 21, lieu, 17, Charte.V if dom else Charte.IVOIRE, 600, ll, HORIZONTAL_ALIGNMENT_CENTER, true)
		if i > 0:
			var jours := _ecart(str(matchs[i - 1].date), str(m.date))
			Kit.texte(b, 124 + ll + 14, 108, "%d jours après" % jours, Charte.D if jours < 6 else Charte.IVOIRE_2, 240, 17)
		var faits := int(m.filled)
		var n := D.text(b, w - 24, 52, "%d / 23" % faits, 34, Charte.IVOIRE, 800, 170, HORIZONTAL_ALIGNMENT_RIGHT)
		n.add_theme_font_override("font", Charte.TITRE_GRAS)
		D.rect(b, Rect2(w - 184, 64, 160, 8), Charte.PANNEAU_3 if i != e.match else Charte.PANNEAU, Charte.RAYON_PILULE)
		if faits > 0: D.rect(b, Rect2(w - 184, 64, maxf(8, 160 * faits / 23.0), 8), Charte.CONDITION, Charte.RAYON_PILULE)
		var bas := "À préparer" if faits == 0 else "Complet" if faits == 23 else "%d place%s libre%s" % [23 - faits, "s" if faits < 22 else "", "s" if faits < 22 else ""]
		Kit.texte(b, w - 24, 108, bas, Charte.V if faits == 23 else Charte.D, 220, 17, HORIZONTAL_ALIGNMENT_RIGHT)
	if matchs.is_empty(): return
	var m: Dictionary = matchs[e.match]
	var titulaires := 0
	for s in 15: if m.slots[s] != null: titulaires += 1
	var remp := int(m.filled) - titulaires
	var bas := HAUT + 46.0
	var tt := Kit.titre(page, 0, HAUT + 32, "XV de départ", 28, 240)
	tt.add_theme_font_override("font", Charte.TITRE_FICHE)
	var changements := 0
	if e.match > 0:
		for s in 15:
			if m.slots[s] != null and not matchs[e.match - 1].slots.slice(0, 15).has(m.slots[s]): changements += 1
	var resume := "%d / 15" % titulaires + (" · %d changement%s" % [changements, "s" if changements > 1 else ""] if e.match > 0 else "")
	Kit.texte(page, 770, HAUT + 31, resume, Charte.IVOIRE_2, 420, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	# Vraie pelouse de la Composition.
	var pel := Vertical._pelouse(page, Rect2(0, bas, 770, h - bas))
	for numero in range(1, 16):
		var f: Vector2 = Vertical.PLACES[numero]
		if C.dense(): f.x = float(Vertical.PLACES_COMPACTES.get(numero, f.x))
		var centre := pel.point(f.x * 70.0, (f.y - .035) * 110.0) / C.density + Vector2(0, bas)
		var t := Vertical.CARTE_COMPACTE if C.dense() else Vertical.CARTE
		_maillot(app, page, Rect2(centre - t / 2.0, t), numero - 1, m, joueurs, admis, e)
	# Banc.
	var tb := Kit.titre(page, 794, HAUT + 32, "Banc", 28, 120)
	tb.add_theme_font_override("font", Charte.TITRE_FICHE)
	Kit.texte(page, 1074, HAUT + 31, "%d / 8" % remp, Charte.IVOIRE_2, 120, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	var pas := (h - bas + 8.0) / 8.0
	for k in 8: _banc(app, page, Rect2(794, bas + k * pas, 280, pas - 8), 15 + k, m, joueurs, admis, e)
	_groupe(app, page, Rect2(1098, HAUT, 1150, h - HAUT), matchs, e, admis)

static func _possibles(m: Dictionary, admis: Dictionary, slot: int) -> Array:
	return admis.keys().filter(func(id): return admis[id].has(slot) and not m.slots.has(id))

## Combien de joueurs libres dont c'est le métier (1er ou 2e poste) ; banc 19 à 23 : tous les postes conviennent.
static func _combien(app: Control, m: Dictionary, joueurs: Dictionary, admis: Dictionary, slot: int) -> String:
	if slot >= 18: return "Tous postes"
	var n := _possibles(m, admis, slot).filter(func(id): return slot >= 15 or Selection.familiarite(app.model, joueurs[id], slot) >= 2).size()
	return "%d au poste" % n

static func _choisir(app: Control, e: Dictionary, slot: int) -> void:
	e.slot = -1 if e.slot == slot else slot
	app._render()

static func _carte(app: Control, page: Control, zone: Rect2, slot: int, e: Dictionary, fond: Color) -> Button:
	var b := Button.new()
	b.name = "ProtoPlace%02d" % (slot + 1)
	var s := C.box(fond, Charte.DORE if e.slot == slot else Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
	if e.slot == slot: s.set_border_width_all(3)
	for n in ["normal", "pressed", "hover"]: b.add_theme_stylebox_override(n, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func(): _choisir(app, e, slot))
	page.add_child(b)
	D.place(b, zone)
	return b

static func _court(nom: String, large: float, taille: int) -> Array:
	var c := Kit.casse(nom, true)
	var t := Vertical._taille_nom(c, large, taille)
	if Kit.largeur(c, t) > large and c.find(". ") > 0:
		c = c.substr(c.find(". ") + 2)
		t = Vertical._taille_nom(c, large, taille)
	return [c, t]

static func _maillot(app: Control, page: Control, zone: Rect2, slot: int, m: Dictionary, joueurs: Dictionary, admis: Dictionary, e: Dictionary) -> void:
	var b := _carte(app, page, zone, slot, e, Color.TRANSPARENT)
	var w := zone.size.x
	var hh := zone.size.y
	var bas_y := hh - 58.0
	var cote := bas_y - 4.0
	var p: Dictionary = joueurs.get(m.slots[slot], {}) if m.slots[slot] != null else {}
	var plaque := D.rect(b, Rect2(2, bas_y, w - 4, 56), Color(Charte.PANNEAU, .9), Charte.RAYON_CARTE)
	if p.is_empty():
		var vide := D.rect(b, Rect2((w - cote) / 2.0, 2, cote, cote), Color(Charte.PANNEAU, .7), Charte.RAYON_PILULE, Charte.DORE)
		D.text(vide, cote / 2.0, cote / 2.0 + 9, str(slot + 1), 26, Charte.IVOIRE, 700, cote, HORIZONTAL_ALIGNMENT_CENTER, true)
		D.text(plaque, (w - 4) / 2.0, 22, "À choisir", 18, Charte.D, 600, w - 8, HORIZONTAL_ALIGNMENT_CENTER, true)
		D.text(plaque, (w - 4) / 2.0, 47, _combien(app, m, joueurs, admis, slot), 17, Charte.IVOIRE_2, 500, w - 8, HORIZONTAL_ALIGNMENT_CENTER, true)
		return
	var portrait := Vertical._portrait(p, cote)
	b.add_child(portrait)
	var px := w / 2.0 - cote + 10.0
	portrait.position = Vector2(px, 2) * C.density
	portrait.size = Vector2(cote, cote) * C.density
	Kit.ovale(b, Rect2(px - 12, cote - 20, 36, 24), str(slot + 1), app.accent)
	var c := _court(str(p.name), w - 16, 18)
	D.text(plaque, (w - 4) / 2.0, 22, c[0], c[1], Charte.IVOIRE, 500, w - 6, HORIZONTAL_ALIGNMENT_CENTER, true)
	var forme := float(p.get("condition", 0))
	_gras(D.text(plaque, (w - 4) / 2.0, 48, "%d %%" % roundi(forme), 17, Visuels.couleur_condition(forme), 700, w - 8, HORIZONTAL_ALIGNMENT_CENTER, true))
	Poste.poser(b, Rect2(w / 2.0 + 8.0, (cote - 30) / 2.0 + 2.0, 48, 30), Selection.lettre(app.model, p, slot), 3, "ProtoNote%02d" % (slot + 1))
	Sante.une(app, b, maxf(2.0, px - Sante.taille().x + 8.0), 6.0, p)

static func _banc(app: Control, page: Control, zone: Rect2, slot: int, m: Dictionary, joueurs: Dictionary, admis: Dictionary, e: Dictionary) -> void:
	var b := _carte(app, page, zone, slot, e, Charte.PANNEAU)
	var hh := zone.size.y
	var p: Dictionary = joueurs.get(m.slots[slot], {}) if m.slots[slot] != null else {}
	var cote := 76.0
	var y := (hh - cote) / 2.0
	if p.is_empty():
		var vide := D.rect(b, Rect2(12, y, cote, cote), Charte.PANNEAU_2, Charte.RAYON_PILULE, Charte.DORE)
		D.text(vide, cote / 2.0, cote / 2.0 + 9, str(slot + 1), 26, Charte.IVOIRE, 700, cote, HORIZONTAL_ALIGNMENT_CENTER, true)
		Kit.texte(b, 104, hh / 2.0 - 6, "À choisir", Charte.D, 168, 18)
		Kit.texte(b, 104, hh / 2.0 + 24, _combien(app, m, joueurs, admis, slot), Charte.IVOIRE_2, 168, 17)
		return
	var portrait := Vertical._portrait(p, cote)
	b.add_child(portrait)
	portrait.position = Vector2(12, y) * C.density
	portrait.size = Vector2(cote, cote) * C.density
	Kit.ovale(b, Rect2(4, y + cote - 22, 36, 24), str(slot + 1), app.accent)
	var c := _court(str(p.name), 164, 18)
	Kit.texte(b, 104, hh / 2.0 - 14, c[0], Charte.IVOIRE, 170, c[1])
	var forme := float(p.get("condition", 0))
	_gras(Kit.texte(b, 104, hh / 2.0 + 28, "%d %%" % roundi(forme), Visuels.couleur_condition(forme), 80, 17))
	Poste.poser(b, Rect2(196, hh / 2.0 + 10, 44, 27.5), Selection.lettre_principale(app.model, p), 3, "ProtoNoteBanc%02d" % (slot + 1))

const COLS := {"pos":[16.0, 52.0], "face":[70.0, 38.0], "name":[116.0, 292.0], "note":[412.0, 56.0], "cond":[484.0, 196.0]}
const M0 := 692.0
const ML := 116.0

static func _groupe(app: Control, page: Control, zone: Rect2, matchs: Array, e: Dictionary, admis: Dictionary) -> void:
	var bloc := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	var tous: Array = app.model.get("squad", []).duplicate()
	tous.sort_custom(func(a, b):
		var pa := int(a.get("primaryPosition", 99) if a.get("primaryPosition") != null else 99)
		var pb := int(b.get("primaryPosition", 99) if b.get("primaryPosition") != null else 99)
		if e.slot >= 0 and e.slot < 15:
			var fa := Selection.familiarite(app.model, a, e.slot)
			var fb := Selection.familiarite(app.model, b, e.slot)
			if fa != fb: return fa > fb
			pa = e.slot + 1
			pb = pa
		var na := float(a.get("positionRatings", {}).get(str(pa), 0))
		var nb := float(b.get("positionRatings", {}).get(str(pb), 0))
		return pa < pb if pa != pb else na > nb)
	var m: Dictionary = matchs[e.match]
	var filtres := [["tous", "Tous"], ["avants", "Avants"], ["arrieres", "Arrières"], ["libres", "Au repos"]]
	if e.slot >= 0: filtres = [["poste", "Au poste n° %d" % (e.slot + 1)], ["tous", "Tous"]]
	var x := 14.0
	for f: Array in filtres:
		var actif: bool = (f[0] == "poste") if e.slot >= 0 else f[0] == e.filtre
		var l := _large(str(f[1]).to_upper(), C.DISPLAY, 20) + 40
		load("res://ui/immersive08/tactics_canvas.gd").pilule(bloc, Rect2(x, 10, l, 42), f[1], "ProtoFiltre_" + f[0], actif, func():
			e.slot = -1
			e.filtre = f[0]
			app._render())
		x += l + 6
	var lignes := tous.filter(func(p):
		if e.slot >= 0: return admis.get(p.id, []).has(e.slot) and (e.slot >= 15 or Selection.familiarite(app.model, p, e.slot) >= 2)
		var pp := int(p.get("primaryPosition", 0) if p.get("primaryPosition") != null else 0)
		if e.filtre == "avants": return pp <= 8
		if e.filtre == "arrieres": return pp > 8
		if e.filtre == "libres": return not m.slots.has(p.id)
		return true)
	var au_repos := tous.filter(func(p): return not m.slots.has(p.id)).size()
	Kit.texte(bloc, zone.size.x - 22, 39, "%d joueurs au repos" % au_repos if e.slot < 0 else "Clique un joueur pour le placer", Charte.IVOIRE_2, 440, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	# En-têtes.
	D.rect(bloc, Rect2(0, 62, zone.size.x, 64), Charte.BANDEAU_ENTETE)
	D.rect(bloc, Rect2(M0 + e.match * ML, 62, ML, zone.size.y - 62 - 66), Color(Charte.IVOIRE, .07))
	Kit.texte(bloc, 16, 102, "Joueur", Charte.IVOIRE_2, 200, 17)
	Kit.texte(bloc, 440, 102, "Niveau", Charte.IVOIRE_2, 90, 17, HORIZONTAL_ALIGNMENT_CENTER)
	Kit.texte(bloc, 500, 88, "Condition", Charte.IVOIRE_2, 180, 17)
	Kit.texte(bloc, 500, 115, "aujourd’hui", Charte.IVOIRE_3, 180, 16)
	for i in matchs.size():
		var cx := M0 + ML * (i + .5)
		var c := Charte.IVOIRE if i == e.match else Charte.IVOIRE_2
		Kit.texte(bloc, cx, 88, "Match %d" % (i + 1), c, ML, 17, HORIZONTAL_ALIGNMENT_CENTER)
		Kit.texte(bloc, cx, 115, _date(str(matchs[i].date), true), c, ML, 16, HORIZONTAL_ALIGNMENT_CENTER)
	Kit.texte(bloc, 1090, 102, "Débuts", Charte.IVOIRE_2, 96, 17, HORIZONTAL_ALIGNMENT_CENTER)
	var defil := ScrollContainer.new()
	defil.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bloc.add_child(defil)
	D.place(defil, Rect2(0, 128, zone.size.x, zone.size.y - 128 - 66))
	var hl := 46.0 if C.dense() else 43.0
	var corps := Control.new()
	corps.custom_minimum_size = Vector2(10, C.px(hl * lignes.size()))
	corps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defil.add_child(corps)
	for k in lignes.size(): _ligne(app, corps, Rect2(0, k * hl, zone.size.x - 16, hl), lignes[k], matchs, e)
	# Pied : légende des repères et actions.
	var yp := zone.size.y - 66.0
	D.rect(bloc, Rect2(0, yp, zone.size.x, 1.5), Charte.FILET)
	_repere(bloc, Rect2(18, yp + 17, 42, 32), 0, "7")
	Kit.texte(bloc, 70, yp + 40, "débute", Charte.IVOIRE_2, 90, 17)
	_repere(bloc, Rect2(182, yp + 17, 42, 32), 1, "19")
	Kit.texte(bloc, 234, yp + 40, "banc", Charte.IVOIRE_2, 80, 17)
	Kit.texte(bloc, 318, yp + 40, "–  repos", Charte.IVOIRE_2, 124, 17)
	var droite := zone.size.x - 14
	Kit.bouton_ivoire(bloc, Rect2(droite - 170, yp + 11, 170, 44), "Tout vider", func(): pass, "ProtoVider")
	if e.match > 0: Kit.bouton_ivoire(bloc, Rect2(droite - 170 - 350, yp + 11, 338, 44), "Reprendre le match %d" % e.match, func(): pass, "ProtoReprendre")

static func _repere(parent: Control, zone: Rect2, genre: int, texte: String) -> void:
	var n := Liste.Numero.new()
	n.genre = genre
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	D.place(n, zone)
	_gras(D.text(parent, zone.position.x + zone.size.x / 2.0, zone.position.y + zone.size.y / 2.0 + (8 if C.dense() else 6), texte, 18, Charte.ENCRE if genre == 0 else Charte.IVOIRE, 700, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER, true))

static func _ligne(app: Control, corps: Control, zone: Rect2, p: Dictionary, matchs: Array, e: Dictionary) -> void:
	var b := Button.new()
	b.name = "ProtoLigne_" + str(p.id).validate_node_name()
	corps.add_child(b)
	Survol.appliquer(b, false, Color.TRANSPARENT, app.accent)
	D.place(b, zone)
	var h := zone.size.y
	var base := h / 2.0 + (8.0 if C.dense() else 6.0)
	D.line(b, Vector2(0, h - 1), Vector2(zone.size.x, h - 1), Charte.PANNEAU_2)
	_gras(D.text(b, COLS.pos[0], base, Etoiles.abrege(p), 17, Charte.IVOIRE_2, 700, COLS.pos[1], HORIZONTAL_ALIGNMENT_LEFT, true))
	var visage := G.portrait(int(p.get("portraitIndex", 0)), C.px(h - 7), p)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(visage)
	D.place(visage, Rect2(COLS.face[0], 3.5, h - 7, h - 7))
	var c := _court(str(p.name), 230, 18)
	Kit.texte(b, COLS.name[0], base, c[0], Charte.IVOIRE, 236, c[1])
	Sante.une(app, b, COLS.name[0] + 240, (h - Sante.taille().y) / 2.0, p)
	var note: Dictionary = Selection.lettre(app.model, p, e.slot) if e.slot >= 0 and e.slot < 15 else Selection.lettre_principale(app.model, p)
	Poste.poser(b, Rect2(COLS.note[0] + 8, h / 2.0 - 12.5, 40, 25), note, 3, "ProtoNiveau")
	var v := float(p.get("condition", 0))
	var teinte := Visuels.couleur_condition(v)
	D.rect(b, Rect2(COLS.cond[0] + 16, h / 2.0 - 4, 96, 8), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	D.rect(b, Rect2(COLS.cond[0] + 16, h / 2.0 - 4, 96 * v / 100.0, 8), teinte, Charte.RAYON_PILULE)
	_gras(D.text(b, COLS.cond[0] + 194, base, "%d %%" % roundi(v), 18, teinte, 700, 76, HORIZONTAL_ALIGNMENT_RIGHT, true))
	var debuts := 0
	for i in matchs.size():
		var s: int = matchs[i].slots.find(p.id)
		var cx := M0 + ML * (i + .5)
		if s < 0: D.text(b, cx, base, "–", 18, Charte.IVOIRE_3, 600, 40, HORIZONTAL_ALIGNMENT_CENTER, true)
		else: _repere(b, Rect2(cx - 23, 5, 46, h - 10), 0 if s < 15 else 1, str(s + 1))
		if s >= 0 and s < 15: debuts += 1
	_gras(D.text(b, 1090, base, "%d" % debuts if debuts > 0 else "–", 18, Charte.INTENSIF if debuts >= 3 else Charte.IVOIRE if debuts > 0 else Charte.IVOIRE_3, 700, 60, HORIZONTAL_ALIGNMENT_CENTER, true))

# --- Effectif futur (esquisse) ---
static func _futur(app: Control, page: Control, data: Dictionary, h: float) -> void:
	var hz: Array = data.get("horizons", [])
	var w := (2248.0 - 32.0) / 3.0
	for i in hz.size():
		var z: Dictionary = hz[i]
		var b := _tuile(app, page, i, i == 2, func(): pass)
		_titre(b, 28, 48, z.label, 400, 30)
		Kit.texte(b, 28, 82, "%d contrat%s à échéance" % [z.expiring, "s" if z.expiring > 1 else ""] if i < 2 else "Sans les contrats finis", Charte.IVOIRE_2, 420, 18)
		Kit.texte(b, 28, 112, "Salaires : " + ("à confirmer" if z.weeklyWages == null else G.salary(z.weeklyWages)), Charte.IVOIRE_2, 440, 18)
		var n := D.text(b, w - 24, 72, str(z.players.size()), 60, Charte.IVOIRE, 800, 170, HORIZONTAL_ALIGNMENT_RIGHT)
		n.add_theme_font_override("font", Charte.TITRE_GRAS)
		Kit.texte(b, w - 24, 108, "joueurs", Charte.IVOIRE_2, 160, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	var pel := Vertical._pelouse(page, Rect2(0, HAUT, 770, h - HAUT))
	var compte := func(liste: Array, r: Array) -> int:
		return liste.filter(func(p): return Etoiles.abrege(p) in r).size()
	var complet := {}
	for p: Dictionary in app.model.get("squad", []): complet[p.id] = p
	var apres: Array = hz[2].players.map(func(p): return complet.get(p.id, p))
	for g: Array in [["Pilier gauche", ["PG"], .19, .15, 2], ["Talonneur", ["T"], .5, .15, 2], ["Pilier droit", ["PD"], .81, .15, 2], ["2e ligne", ["2L"], .5, .29, 4], ["3e ligne", ["3L", "N8"], .5, .43, 6], ["Mêlée", ["DM"], .3, .57, 2], ["Ouverture", ["DO"], .7, .57, 2], ["Centres", ["C"], .5, .71, 4], ["Ailiers", ["AL"], .22, .85, 4], ["Arrière", ["AR"], .73, .85, 2]]:
		var c := pel.point(g[2] * 70.0, g[3] * 110.0) / C.density + Vector2(0, HAUT)
		var avant: int = compte.call(app.model.squad, g[1])
		var suite: int = compte.call(apres, g[1])
		var manque: bool = suite < g[4]
		var k := D.rect(page, Rect2(c.x - 108, c.y - 48, 216, 96), Color(Charte.PANNEAU, .92), Charte.RAYON_CARTE, Charte.DORE if manque else Color.TRANSPARENT)
		D.text(k, 108, 32, g[0], 18, Charte.IVOIRE, 600, 208, HORIZONTAL_ALIGNMENT_CENTER, true)
		_gras(D.text(k, 108, 74, "%d → %d" % [avant, suite], 26, Charte.D if manque else Charte.V, 700, 200, HORIZONTAL_ALIGNMENT_CENTER, true))
	var bloc := D.rect(page, Rect2(794, HAUT, 1454, h - HAUT), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	Kit.titre(bloc, 24, 42, "Contrats qui s’arrêtent en fin de saison", 26, 900)
	var saison := int(hz[0].season)
	var fins: Array = app.model.squad.filter(func(p): return p.get("contractEnd") != null and int(p.contractEnd) == saison)
	fins.sort_custom(func(a, b): return float(a.get("salary", 0)) > float(b.get("salary", 0)))
	Kit.texte(bloc, 1430, 40, "Tester n’engage rien", Charte.IVOIRE_2, 420, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	var hl := 60.0
	var defil := ScrollContainer.new()
	defil.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bloc.add_child(defil)
	D.place(defil, Rect2(0, 66, 1448, h - HAUT - 66 - 74))
	var cadre := bloc
	bloc = Panel.new()
	bloc.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	bloc.custom_minimum_size = Vector2(C.px(1430), C.px(hl * fins.size()))
	defil.add_child(bloc)
	for i in fins.size():
		var p: Dictionary = fins[i]
		var y := i * hl
		if i % 2 == 0: D.rect(bloc, Rect2(8, y, 1416, hl), Charte.PANNEAU_2, Charte.RAYON_PETIT)
		_gras(Kit.texte(bloc, 24, y + 38, Etoiles.abrege(p), Charte.IVOIRE_2, 60, 18))
		var visage := G.portrait(int(p.get("portraitIndex", 0)), C.px(50), p)
		bloc.add_child(visage)
		D.place(visage, Rect2(92, y + 5, 50, 50))
		Kit.texte(bloc, 160, y + 38, Kit.casse(str(p.name), false), Charte.IVOIRE, 400, 19)
		Kit.texte(bloc, 580, y + 38, "%d ans" % int(p.get("age", 0)), Charte.IVOIRE_2, 110, 18)
		Poste.poser(bloc, Rect2(720, y + 15, 48, 30), Selection.lettre_principale(app.model, p), 3, "ProtoFin%d" % i)
		Kit.texte(bloc, 1070, y + 38, G.salary(p.get("salary", 0)), Charte.IVOIRE, 290, 18, HORIZONTAL_ALIGNMENT_RIGHT)
		Kit.bouton_ivoire(bloc, Rect2(1106, y + 8, 306, 44), "Tester la prolongation", func(): pass, "ProtoTester%d" % i)
	bloc = cadre
	var yb := h - HAUT - 72
	D.rect(bloc, Rect2(0, yb, 1454, 1.5), Charte.FILET)
	Kit.texte(bloc, 24, yb + 44, "Tester aussi :", Charte.IVOIRE_2, 200, 18)
	Kit.bouton_ivoire(bloc, Rect2(220, yb + 14, 260, 44), "Un recrutement", func(): pass, "ProtoRecruter")
	Kit.bouton_ivoire(bloc, Rect2(496, yb + 14, 340, 44), "Un jeune du centre", func(): pass, "ProtoJeune")

# --- Objectif tactique (esquisse) ---
static func _objectif(app: Control, page: Control, data: Dictionary, h: float) -> void:
	var but: Variant = data.get("goal")
	var w := (2248.0 - 32.0) / 3.0
	var choix := [["Touches gagnées", "lineouts", "Au moins 85 %"], ["Mêlées gagnées", "scrums", "Au moins 80 %"], ["Pénalités", "penalties", "8 au plus par match"]]
	for i in 3:
		var actif: bool = but is Dictionary and but.metric == choix[i][1]
		var b := _tuile(app, page, i, actif, func(): pass)
		_titre(b, 28, 58, choix[i][0], 480, 34)
		Kit.texte(b, 28, 98, choix[i][2], Charte.IVOIRE if actif else Charte.IVOIRE_2, 460, 20)
		if actif:
			var pc := D.rect(b, Rect2(w - 170, 44, 146, 38), Charte.PANNEAU, Charte.RAYON_PILULE)
			D.text(pc, 73, 26, "En cours", 18, Charte.V, 600, 140, HORIZONTAL_ALIGNMENT_CENTER, true)
		else: Kit.bouton_ivoire(b, Rect2(w - 170, 42, 146, 44), "Choisir", func(): pass, "ProtoBut%d" % i)
	if not but is Dictionary: return
	var bloc := D.rect(page, Rect2(0, HAUT, 2248, 640), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	Kit.titre(bloc, 28, 46, "Match après match", 28, 600)
	Kit.texte(bloc, 2220, 44, "Compté à partir du prochain match", Charte.IVOIRE_2, 700, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	var x0 := 560.0
	var lb := 1420.0
	var fixtures: Array = data.get("fixtures", [])
	for i in fixtures.size():
		var f: Dictionary = fixtures[i]
		var dom: bool = int(f.home.id) == int(app.model.club.id)
		var eux: Dictionary = f.away if dom else f.home
		var y := 100.0 + i * 160.0
		var blason := G.crest(eux, C.px(80))
		bloc.add_child(blason)
		D.place(blason, Rect2(28, y + 20, 80, 84))
		Kit.texte(bloc, 128, y + 56, G.club_name(eux), Charte.IVOIRE, 410, 20)
		Kit.texte(bloc, 128, y + 90, _date(str(f.date)) + (" · Dom." if dom else " · Ext."), Charte.IVOIRE_2, 410, 18)
		D.rect(bloc, Rect2(x0, y + 48, lb, 28), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		Kit.texte(bloc, 2220, y + 70, "À jouer", Charte.IVOIRE_3, 200, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	var xc := x0 + lb * float(but.target) / 100.0
	D.rect(bloc, Rect2(xc, 120, 4, 450), Charte.DORE)
	D.text(bloc, xc, 612, "Cible %d %%" % int(but.target), 20, Charte.D, 700, 240, HORIZONTAL_ALIGNMENT_CENTER, true)
