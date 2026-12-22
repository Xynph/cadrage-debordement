extends RefCounted
## Onglet Blessures de la fiche joueur : planche anatomique (choix 28 C de Léo, 07/12/2026). Grandes silhouettes face et
## dos au centre (planche_corps.gd, dessin vectoriel), chaque blessure en fiche reliée à sa zone par un trait (date,
## gravité et durée, blessure, zone, origine, état) ; à droite la reprise : anneau des minutes conseillées sur 80′ par le
## médecin (« 60′ max », réponse de Léo), prochain adversaire, estimations en mots et trois compteurs.
## Données du moteur : clubLife.testsPhysiques.historique[id] (native/engine/tests-physiques.cjs), de la plus récente à
## la plus ancienne ; une blessure sans zone connue (type absent ou inconnu) a sa fiche, jamais de point sur le corps.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Blessure = preload("res://ui/immersive08/fenetre_blessure.gd")
const Tests = preload("res://ui/immersive08/tests_physiques.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const Corps = preload("res://ui/immersive08/planche_corps.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")

const CARTE_L := 384.0
const CARTE_H := 150.0
const ECART := 14.0
const HAUT := 76.0
const CAUSES := {"match": ["Match", R.BLEU, "ball"], "entrainement": ["Entraînement", R.ORANGE, "train"], "rechute": ["Rechute", R.VIOLET, "renew"]}
## Gravité lue dans la durée (voir `gravite`).
const GRAVITES := {"legere": ["Légère", Charte.ATTRIBUT_55], "moyenne": ["Moyenne", R.ORANGE], "grave": ["Grave", R.ROUGE]}
const ORDRE_GRAVITE := ["legere", "moyenne", "grave"]

static func historique(model: Dictionary, id: String) -> Array:
	var t: Variant = model.get("clubLife", {}).get("testsPhysiques", {})
	if not t is Dictionary or not t.get("historique") is Dictionary: return []
	var h: Variant = t.historique.get(id)
	return h if h is Array else []

static func _date(iso: String) -> String:
	return "%s/%s/%s" % [iso.substr(8, 2), iso.substr(5, 2), iso.substr(0, 4)] if iso.length() >= 10 else "?"

## Colonne de la vue de face : le côté touché (stable par joueur) reste toujours à l'extérieur des deux corps, pour que les
## traits ne traversent jamais une silhouette (de face, la droite du joueur est à gauche de l'image ; de dos, à droite).
static func _colonne_face(droite: bool) -> int:
	return 0 if droite else 1

## Seuils du Bureau (office_priorites_groupe.gd : rouge dès 3 semaines) : une semaine légère, deux moyenne, trois et plus grave.
static func gravite(semaines: int) -> String:
	return "legere" if semaines <= 1 else "moyenne" if semaines <= 2 else "grave"

static func _type(e: Dictionary) -> String:
	return str(e.get("type", "")) if e.get("type") is String else ""

static func _zone(type: String, droite: bool) -> String:
	var zone: Dictionary = Blessure.ZONES.get(type, {})
	var mot := str(zone.get("mot", ""))
	if mot.is_empty(): return "—"
	if not bool(zone.get("cote", false)): return mot
	var masculin := mot in ["Genou", "Mollet", "Ischios", "Pectoral", "Avant-bras", "Tendon d'Achille", "Pied"]
	return mot + (" droit" if masculin else " droite") if droite else mot + " gauche"

static func _jours(depuis_iso: String, jusqu_iso: String) -> int:
	if depuis_iso.length() < 10 or jusqu_iso.length() < 10: return -1
	var a := Time.get_unix_time_from_datetime_string(depuis_iso.substr(0, 10) + "T00:00:00")
	var b := Time.get_unix_time_from_datetime_string(jusqu_iso.substr(0, 10) + "T00:00:00")
	return int((b - a) / 86400) if a > 0 and b > 0 and b >= a else -1

static func _aujourdhui(model: Dictionary) -> String:
	var meta: Dictionary = model.get("meta", {}) if model.get("meta") is Dictionary else {}
	return str(meta.get("calendarToday", meta.get("date", "")))

## Taille de la carte en unités du gabarit (une carte vide, dans un test, prend la taille de la fiche).
static func _taille(card: Control) -> Vector2:
	var t := card.size / C.density
	return t if t.x > 100 and t.y > 400 else Vector2(1670, 946)

# ---------------------------------------------------------------- planche

## Vue (F ou B) de chaque zone touchée, par mot de zone (« Genou » réunit entorse et croisés) : une zone vue d'un seul
## côté y reste ; une zone visible des deux est mise sur la vue la moins chargée.
static func _vues_zones(h: Array) -> Dictionary:
	var vues := {}
	var compte := {"F": 0, "B": 0}
	for passe in 2:
		for e: Variant in h:
			if not e is Dictionary: continue
			var type := _type(e)
			var mot := str(Blessure.ZONES.get(type, {}).get("mot", ""))
			var v := Corps.vues(type)
			if mot.is_empty() or v.is_empty(): continue
			if passe == 0 and v.length() == 1 and not vues.has(mot): vues[mot] = v
			elif passe == 1 and not vues.has(mot): vues[mot] = "F" if compte.F <= compte.B else "B"
			if passe == 1: compte[vues[mot]] += 1
	return vues

## Place les fiches, de la plus récente à la plus ancienne : colonne de sa vue, sinon l'autre colonne si elle a de la
## place (sans trait, qui traverserait un corps : le point de la zone compte la blessure), sinon cachée (toutes restent dans la fenêtre « + N »).
## Rend [[{e, i, col, vue, point|null}], nombre de cachées].
static func _repartir(h: Array, droite: bool, capacite: int) -> Array:
	var vues := _vues_zones(h)
	var cartes: Array = []
	var n := [0, 0]
	var cachees := 0
	var i := 0
	var cf := _colonne_face(droite)
	for e: Variant in h:
		if not e is Dictionary: continue
		i += 1
		var type := _type(e)
		var vue := str(vues.get(str(Blessure.ZONES.get(type, {}).get("mot", "")), ""))
		var col: int = cf if vue == "F" else 1 - cf if vue == "B" else (0 if n[0] <= n[1] else 1)
		var sa_colonne := col
		if n[col] >= capacite: col = 1 - col
		if n[col] >= capacite:
			cachees += 1
			continue
		n[col] += 1
		var point: Variant = Corps.point(type, vue, droite, bool(Blessure.ZONES.get(type, {}).get("cote", false))) if not vue.is_empty() else null
		cartes.append({"e": e, "i": i, "col": col, "vue": vue, "point": point, "relie": point != null and col == sa_colonne})
	return [cartes, cachees]

## Repères du corps : un par zone touchée, avec TOUTES les blessures de l'historique (comme « N fois » à droite), même
## celles dont la fiche ne tient pas sur la planche. Rend {clé: {vue, point, g, n, type}}.
static func _reperes(h: Array, droite: bool) -> Dictionary:
	var vues := _vues_zones(h)
	var out := {}
	for e: Variant in h:
		if not e is Dictionary: continue
		var type := _type(e)
		var vue := str(vues.get(str(Blessure.ZONES.get(type, {}).get("mot", "")), ""))
		if vue.is_empty(): continue
		var p: Variant = Corps.point(type, vue, droite, bool(Blessure.ZONES.get(type, {}).get("cote", false)))
		if p == null: continue
		var cle := "%s:%d:%d" % [vue, roundi(p.x), roundi(p.y)]
		var g := gravite(int(Tests._n(e.get("semaines"), 1.0)))
		if not out.has(cle): out[cle] = {"vue": vue, "point": p, "g": g, "n": 0, "type": type}
		out[cle].n += 1
		if ORDRE_GRAVITE.find(g) > ORDRE_GRAVITE.find(out[cle].g): out[cle].g = g
	return out

## Hauteurs des fiches d'une colonne : au plus près de leur zone, sans chevauchement, dans la carte.
static func _empiler(souhaits: Array, haut: float, bas: float) -> Array:
	var ordre := range(souhaits.size())
	ordre.sort_custom(func(a: int, b: int) -> bool: return souhaits[a] < souhaits[b] or souhaits[a] == souhaits[b] and a < b)
	var y := {}
	var precedent := haut - CARTE_H - ECART
	for k: int in ordre:
		y[k] = maxf(clampf(souhaits[k], haut, bas - CARTE_H), precedent + CARTE_H + ECART)
		precedent = y[k]
	var suivant := bas + ECART
	for j in range(ordre.size() - 1, -1, -1):
		var k: int = ordre[j]
		y[k] = minf(y[k], suivant - CARTE_H - ECART)
		suivant = y[k]
	return range(souhaits.size()).map(func(k: int) -> float: return y[k])

static func construire(card: Panel, app: Control, player: Dictionary) -> void:
	var id := str(player.get("id", ""))
	var h := historique(app.model, id)
	var droite := hash(id + ":cote") % 2 == 0
	var taille := _taille(card)
	var w := taille.x
	var hauteur := taille.y
	# En-tête : nombre de blessures, en cours, légende des gravités.
	var x := 55.0 + R.largeur("BLESSURES", 26) + 16.0
	var total := R.pastille(card, x, 38, "%d" % h.size(), Charte.IVOIRE_2, "", "FicheBlessuresTotal", 18)
	x += total.size.x / C.density + 10.0
	var en_cours := h.filter(func(e: Variant) -> bool: return e is Dictionary and bool(e.get("enCours", false))).size()
	if en_cours > 0: x += R.pastille(card, x, 38, "%d en cours" % en_cours, R.ROUGE, "warning", "FicheBlessuresEnCours", 18).size.x / C.density + 10.0
	var lx := w - 20.0
	for g: String in ["grave", "moyenne", "legere"]:
		var mot: String = GRAVITES[g][0]
		lx -= R.largeur(mot, 17) + 26.0 + 8.0
		R.pastille(card, lx, 38, mot, GRAVITES[g][1], "", "FicheBlessuresLegende" + mot, 17)
	# Les deux corps.
	var y0 := HAUT + 4.0
	var bh := hauteur - y0 - 48.0
	var bw := bh * Corps.LARGEUR / Corps.HAUTEUR
	var k := bh / Corps.HAUTEUR
	var centres := [w / 2.0 - bw * .62, w / 2.0 + bw * .62]
	for v in 2:
		var corps: Control = Corps.new()
		corps.vue = "F" if v == _colonne_face(droite) else "B"
		corps.name = "FicheBlessuresCorps" + corps.vue
		card.add_child(corps)
		D.place(corps, Rect2(centres[v] - bw / 2.0, y0, bw, bh))
		D.text(card, centres[v], hauteur - 20.0, "FACE" if corps.vue == "F" else "DOS", 17, Charte.IVOIRE_3, 700, 120, HORIZONTAL_ALIGNMENT_CENTER).name = "FicheBlessuresVue" + corps.vue
	if h.is_empty():
		D.text(card, w / 2.0, HAUT + 40.0, "Aucune blessure", 26, Charte.IVOIRE_2, 600, 400, HORIZONTAL_ALIGNMENT_CENTER).name = "FicheBlessuresVide"
		return
	var capacite := maxi(1, int((hauteur - 16.0 - HAUT + ECART) / (CARTE_H + ECART)))
	var r := _repartir(h, droite, capacite)
	var cartes: Array = r[0]
	if int(r[1]) > 0:
		# Fiches qui ne tiennent pas : « + N » ouvre la liste complète.
		var plus := R.pastille(card, x, 38, "+ %d →" % int(r[1]), Charte.IVOIRE, "", "FicheBlessuresCachees", 18)
		R.cliquable(plus, func(): liste(card.get_parent() as Control, app, player), "FicheBlessuresToutes", "Toutes les blessures")
	var ancre := func(c: Dictionary) -> Vector2:
		var p: Vector2 = c.point
		return Vector2(centres[_colonne_face(droite) if c.vue == "F" else 1 - _colonne_face(droite)] + p.x * k, y0 + p.y * k)
	# Hauteur des fiches par colonne ; une fiche sans zone se range en bas.
	var cols_x := [24.0, w - 24.0 - CARTE_L]
	for col in 2:
		var dans := cartes.filter(func(c: Dictionary) -> bool: return c.col == col)
		var souhaits := dans.map(func(c: Dictionary) -> float: return ancre.call(c).y - CARTE_H / 2.0 if c.point != null else 99999.0)
		var ys := _empiler(souhaits, HAUT, hauteur - 16.0)
		for j in dans.size(): dans[j].y = ys[j]
	# Traits, sous les points et les fiches.
	var liens := Liens.new()
	liens.name = "FicheBlessuresLiens"
	card.add_child(liens)
	D.place(liens, Rect2(0, 0, w, hauteur))
	var reperes := _reperes(h, droite)
	for cle: String in reperes: reperes[cle].cartes = []
	for c: Dictionary in cartes:
		if not c.relie: continue
		var a: Vector2 = ancre.call(c)
		var g := gravite(int(Tests._n(c.e.get("semaines"), 1.0)))
		var bord := Vector2(cols_x[c.col] + (CARTE_L if c.col == 0 else 0.0), float(c.y) + CARTE_H / 2.0)
		var coude := bord + Vector2(22.0 if c.col == 0 else -22.0, 0)
		liens.segments.append([bord, coude, a, GRAVITES[g][1]])
		var cle := "%s:%d:%d" % [c.vue, roundi(c.point.x), roundi(c.point.y)]
		if reperes.has(cle): reperes[cle].cartes.append(c.i)
	liens.queue_redraw()
	var n := 0
	for cle: String in reperes:
		n += 1
		var rp: Dictionary = reperes[cle]
		var couleur: Color = GRAVITES[rp.g][1]
		var a: Vector2 = ancre.call({"vue": rp.vue, "point": rp.point})
		var halo := D.rect(card, Rect2(a - Vector2(34, 34), Vector2(68, 68)), Color(couleur, .22), 34)
		halo.name = "FicheBlessuresRepere%d" % n
		halo.set_meta("cartes", rp.cartes)
		halo.set_meta("nombre", int(rp.n))
		halo.set_meta("zone", _zone(str(rp.type), droite))
		halo.set_meta("ancre", a)
		halo.tooltip_text = _zone(str(rp.type), droite)
		halo.mouse_filter = Control.MOUSE_FILTER_PASS
		var rond := D.rect(halo, Rect2(13, 13, 42, 42), couleur, 21)
		var chiffre := D.text(rond, 21, 29, str(int(rp.n)), 24, Charte.PANNEAU, 800, 42, HORIZONTAL_ALIGNMENT_CENTER)
		chiffre.add_theme_font_override("font", Charte.TITRE_EXTRA)
		chiffre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c: Dictionary in cartes: _carte(card, app, player, c, Vector2(cols_x[c.col], float(c.y)), droite)

static func _carte(card: Panel, app: Control, player: Dictionary, c: Dictionary, pos: Vector2, droite: bool) -> void:
	var e: Dictionary = c.e
	var i: int = c.i
	var type := _type(e)
	var actif := bool(e.get("enCours", false))
	var semaines := int(Tests._n(e.get("semaines"), 1.0))
	var g := gravite(semaines)
	var couleur: Color = GRAVITES[g][1]
	var ligne := D.rect(card, Rect2(pos, Vector2(CARTE_L, CARTE_H)), Charte.PANNEAU_3, 14)
	ligne.name = "FicheBlessuresLigne%d" % i
	ligne.set_meta("vue", c.vue)
	D.rect(ligne, Rect2(0, 10, 5, CARTE_H - 20), couleur, 2)
	D.text(ligne, 20, 36, _date(str(e.get("date", ""))), 19, Charte.IVOIRE_2, 700, 130).name = "FicheBlessuresDate%d" % i
	# Commotion en cours : la date du protocole, comme dans les listes.
	var duree := "%d sem." % semaines
	if actif and type == "commotion": duree = ClubMail.duree_blessure(player, duree)
	var texte := "%s · %s" % [GRAVITES[g][0], duree]
	R.pastille(ligne, CARTE_L - 14.0 - (R.largeur(texte, 17) + 26.0), 36, texte, couleur, "", "FicheBlessuresDuree%d" % i, 17)
	var libelle := ClubMail.injury_label(app.model, {"injuryType": type}) if not type.is_empty() else "Blessure"
	D.text(ligne, 20, 74, libelle, 23, R.ROUGE if actif else Charte.IVOIRE, 700, CARTE_L - 34).name = "FicheBlessuresType%d" % i
	D.text(ligne, 20, 100, _zone(type, droite), 18, Charte.IVOIRE_3, 600, CARTE_L - 34).name = "FicheBlessuresZone%d" % i
	var x := 20.0
	var cause: Array = CAUSES.get(str(e.get("cause", "")), [])
	if not cause.is_empty(): x += R.pastille(ligne, x, 132, str(cause[0]), cause[1], cause[2], "FicheBlessuresOrigine%d" % i, 17).size.x / C.density + 10.0
	if actif: R.pastille(ligne, x, 132, "En cours", R.ROUGE, "warning", "FicheBlessuresEtat%d" % i, 17)
	else: R.pastille(ligne, x, 132, "Guéri · " + _date(str(e.get("fin", ""))).substr(0, 5), R.VERT, "check", "FicheBlessuresEtat%d" % i, 17)

## Petite fenêtre « Toutes les blessures » (ouverte par « + N ») : tout l'historique en lignes.
static func liste(page: Control, app: Control, player: Dictionary) -> void:
	if page == null: return
	var id := str(player.get("id", ""))
	var h := historique(app.model, id)
	var droite := hash(id + ":cote") % 2 == 0
	# Lignes sur deux niveaux (date, gravité, état ; blessure, zone) : rien de coupé à 1280 où la police plancher élargit
	# les mots. Dix lignes par colonne, trois colonnes au plus (l'historique en garde 30).
	var par_colonne := 10
	var colonnes := clampi(ceili(float(h.size()) / par_colonne), 1, 3)
	var lw := 700.0
	var ligne_h := 80.0
	var largeur := 56.0 + colonnes * lw + (colonnes - 1) * 20.0
	var hauteur := 100.0 + mini(h.size(), par_colonne) * ligne_h + 20.0
	var fond := Fenetre.ouvrir(page, "FicheBlessuresListe", "TOUTES LES BLESSURES · %d" % h.size(), "heart", largeur, hauteur)
	var i := 0
	for e: Variant in h.slice(0, par_colonne * 3):
		if not e is Dictionary: continue
		var x := 28.0 + int(i / par_colonne) * (lw + 20.0)
		var y := 100.0 + (i % par_colonne) * ligne_h
		i += 1
		var type := _type(e)
		var actif := bool(e.get("enCours", false))
		var semaines := int(Tests._n(e.get("semaines"), 1.0))
		var g := gravite(semaines)
		var ligne := D.rect(fond, Rect2(x, y, lw, ligne_h - 6), Color.TRANSPARENT, 8)
		ligne.name = "FicheBlessuresListeLigne%d" % i
		load("res://ui/survol_ligne.gd").rayer_ligne(ligne, i)
		D.rect(ligne, Rect2(0, 8, 4, ligne_h - 22), GRAVITES[g][1], 2)
		# Haut : date, gravité · durée, état à droite.
		D.text(ligne, 16, 30, _date(str(e.get("date", ""))), 18, Charte.IVOIRE_2, 700, R.largeur("00/00/0000", 18) + 6.0)
		var duree := "%d sem." % semaines
		if actif and type == "commotion": duree = ClubMail.duree_blessure(player, duree)
		R.pastille(ligne, 28.0 + R.largeur("00/00/0000", 18), 30, "%s · %s" % [GRAVITES[g][0], duree], GRAVITES[g][1], "", "", 16)
		var etat := "En cours" if actif else "Guéri · " + _date(str(e.get("fin", ""))).substr(0, 5)
		R.pastille(ligne, lw - 12.0 - (R.largeur(etat, 16) + 26.0), 30, etat, R.ROUGE if actif else R.VERT, "", "", 16)
		# Bas : blessure, zone à droite.
		var zone := _zone(type, droite)
		var zone_w := R.largeur(zone, 18, 600) + 6.0
		D.text(ligne, lw - 14.0 - zone_w, 62, zone, 18, Charte.IVOIRE_3, 600, zone_w)
		var libelle := ClubMail.injury_label(app.model, {"injuryType": type}) if not type.is_empty() else "Blessure"
		D.text(ligne, 16, 62, libelle, 21, R.ROUGE if actif else Charte.IVOIRE, 700, lw - 14.0 - zone_w - 12.0 - 16.0)

## Traits des fiches vers leur zone : [bord de la fiche, coude, zone, couleur] en unités du gabarit.
class Liens extends Control:
	var segments: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var k := preload("res://ui/immersive08/components.gd").density
		for t: Array in segments:
			var pts := PackedVector2Array([t[0] * k, t[1] * k, t[2] * k])
			draw_polyline(pts, Color(t[3], .9), maxf(1.0, 2.0 * k), true)

# ---------------------------------------------------------------- reprise

## Colonne de droite : test de reprise (anneau des minutes conseillées) ou retour prévu, estimations, compteurs.
static func colonne(page: Control, app: Control, player: Dictionary, rect: Rect2) -> Panel:
	var id := str(player.get("id", ""))
	var test := {}
	for c: Dictionary in Tests.lignes(app.model):
		if str(c.j.get("id", "")) == id: test = c
	var panel := D.panel(page, rect, "TEST DE REPRISE" if not test.is_empty() else "SUIVI MÉDICAL", "heart", "", "PlayerReturnTest" if not test.is_empty() else "PlayerInjuryFollow")
	var w := rect.size.x
	var y := HAUT + 8.0
	var d := Blessure.donnees(app.model, player)
	if not test.is_empty():
		var res: Array = Tests.RESULTATS[bool(test.ok)]
		var mot: String = res[0]
		R.pastille(panel, w - 20.0 - (R.largeur(mot, 19) + 21.0 + 7.0 + 26.0), 38, mot, res[1], res[2], "FicheBlessuresTestResultat", 19)
		var minutes := int(test.minutes)
		var couleur := Tests.couleur_minutes(minutes)
		var diametre := 250.0
		var anneau := Anneau.new()
		anneau.name = "FicheBlessuresTestAnneau"
		anneau.part = clampf(float(minutes) / 80.0, 0.0, 1.0)
		anneau.couleur = couleur
		panel.add_child(anneau)
		D.place(anneau, Rect2((w - diametre) / 2.0, y, diametre, diametre))
		var gros := D.text(panel, w / 2.0, y + diametre / 2.0 + 16.0, "%d′" % minutes, 68, couleur, 800, 200, HORIZONTAL_ALIGNMENT_CENTER)
		gros.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
		gros.name = "FicheBlessuresTestMinutes"
		var sous := "ne pas aligner" if minutes <= 0 else "match entier" if minutes >= 80 else "max · sur 80′"
		D.text(panel, w / 2.0, y + diametre / 2.0 + 46.0, sous.to_upper(), 15, Charte.IVOIRE_3, 700, 180, HORIZONTAL_ALIGNMENT_CENTER).name = "FicheBlessuresTestMinutesMot"
		y += diametre + 26.0
		var tests := Tests.donnees(app.model)
		var adv := str(tests.get("adversaire", "")) if tests.get("adversaire") is String else ""
		if not adv.is_empty():
			D.text(panel, 20, y + 20, "PROCHAIN MATCH", 16, Charte.IVOIRE_3, 700, 200)
			y += 34.0
			var mm := Tests.mot_minutes(minutes)
			var lp := R.largeur(mm, 18) + 26.0
			D.text(panel, 20, y + 30, adv, 22, Charte.IVOIRE, 700, w - 60 - lp).name = "FicheBlessuresTestAdversaire"
			R.pastille(panel, w - 20.0 - lp, y + 30, mm, couleur, "", "FicheBlessuresTestConseil", 18)
			D.line(panel, Vector2(20, y + 50), Vector2(w - 20, y + 50), Charte.FILET, 1)
			y += 58.0
	elif int(d.get("semaines", 0)) > 0 or bool(d.get("commotion", false)):
		D.text(panel, w / 2.0, y + 34, "RETOUR PRÉVU", 17, Charte.IVOIRE_3, 700, 300, HORIZONTAL_ALIGNMENT_CENTER)
		var retour := str(d.get("retour", ""))
		var gros := D.text(panel, w / 2.0, y + 112, retour if not retour.is_empty() else "?", 72, R.ROUGE, 800, 400, HORIZONTAL_ALIGNMENT_CENTER)
		gros.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
		gros.name = "FicheBlessuresRetour"
		D.text(panel, w / 2.0, y + 146, str(d.get("libelle", "")), 20, Charte.IVOIRE_2, 700, w - 40, HORIZONTAL_ALIGNMENT_CENTER)
		y += 176.0
	# Estimations du staff, en mots.
	var lignes: Array = []
	for j: Dictionary in d.get("jauges", []):
		if str(j.id) in ["risque", "rechute", "fragilite"] and float(j.valeur) >= 0.0 and str(j.mot) != "?":
			lignes.append([{"risque": "Risque de blessure", "rechute": "Rechute", "fragilite": "Fragilité"}[j.id], str(j.mot), j.couleur, "FicheBlessuresEstimation" + str(j.id).capitalize()])
	# Zone touchée plusieurs fois (même côté).
	var h := historique(app.model, id)
	var droite := hash(id + ":cote") % 2 == 0
	var zones := {}
	for e: Variant in h:
		if e is Dictionary and Blessure.ZONES.has(_type(e)): zones[_zone(_type(e), droite)] = int(zones.get(_zone(_type(e), droite), 0)) + 1
	for z: String in zones:
		if int(zones[z]) >= 2: lignes.append([z, "%d fois" % int(zones[z]), R.ORANGE, "FicheBlessuresZoneRepetee%d" % (lignes.filter(func(l: Array) -> bool: return str(l[3]).begins_with("FicheBlessuresZoneRepetee")).size() + 1)])
	var bas_tuiles := rect.size.y - 20.0 - 112.0
	for l: Array in lignes:
		if y + 50.0 > bas_tuiles - 10.0: break
		D.line(panel, Vector2(20, y), Vector2(w - 20, y), Charte.FILET, 1)
		D.text(panel, 20, y + 33, str(l[0]).to_upper(), 16, Charte.IVOIRE_2, 700, w - 220)
		R.pastille(panel, w - 20.0 - (R.largeur(str(l[1]), 18) + 26.0), y + 32, str(l[1]), l[2], "", str(l[3]), 18)
		y += 50.0
	# Compteurs.
	# Absence : seulement le temps déjà manqué (du début de la blessure à la guérison, ou à aujourd'hui si elle dure).
	var jours_manques := 0
	var aujourdhui := _aujourdhui(app.model)
	var derniere_fin := ""
	var actif := false
	for e: Variant in h:
		if not e is Dictionary: continue
		var fin := str(e.get("fin", "")) if e.get("fin") is String else ""
		if fin.is_empty() or (aujourdhui.length() >= 10 and fin > aujourdhui.substr(0, 10)): fin = aujourdhui
		var manques := _jours(str(e.get("date", "")), fin)
		jours_manques += manques if manques >= 0 else (0 if bool(e.get("enCours", false)) else int(Tests._n(e.get("semaines"), 1.0)) * 7)
		if bool(e.get("enCours", false)): actif = true
		elif str(e.get("fin", "")) > derniere_fin: derniere_fin = str(e.get("fin", ""))
	var sans := "—"
	if actif: sans = "Blessé"
	elif not derniere_fin.is_empty():
		var jours := _jours(derniere_fin, _aujourdhui(app.model))
		if jours >= 0: sans = "%d j" % jours
	var tuiles := [["%d" % h.size(), "Blessures", R.ROUGE if not h.is_empty() else R.VERT, "FicheBlessuresCompteTotal"],
		["%d sem." % roundi(jours_manques / 7.0), "Absence", R.ORANGE if jours_manques > 0 else R.VERT, "FicheBlessuresCompteAbsence"],
		[sans, "Sans blessure", R.ROUGE if actif else R.VERT, "FicheBlessuresCompteSans"]]
	var tl := (w - 40.0 - 2 * 10.0) / 3.0
	for t in 3:
		var tuile := D.rect(panel, Rect2(20 + t * (tl + 10.0), bas_tuiles, tl, 112), Charte.PANNEAU_3, 14)
		tuile.name = tuiles[t][3]
		var v := D.text(tuile, tl / 2.0, 58, tuiles[t][0], 40, tuiles[t][2], 800, tl - 12, HORIZONTAL_ALIGNMENT_CENTER)
		v.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
		v.name = "Valeur"
		D.text(tuile, tl / 2.0, 92, str(tuiles[t][1]).to_upper(), 15, Charte.IVOIRE_3, 700, tl - 12, HORIZONTAL_ALIGNMENT_CENTER)
	return panel

## Anneau des minutes conseillées : rail complet, part conseillée de la couleur des minutes, départ en haut.
class Anneau extends Control:
	var part := 0.0
	var couleur := Color.WHITE

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := minf(size.x, size.y) / 2.0
		var epaisseur := r * .17
		var centre := size / 2.0
		draw_arc(centre, r - epaisseur / 2.0, 0, TAU, 96, preload("res://ui/charte.gd").PANNEAU_3, epaisseur, true)
		if part > 0.0: draw_arc(centre, r - epaisseur / 2.0, -PI / 2.0, -PI / 2.0 + TAU * part, 96, couleur, epaisseur, true)
