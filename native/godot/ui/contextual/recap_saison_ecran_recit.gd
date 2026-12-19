extends "res://ui/contextual/recap_saison_ecran.gd"
## Récap de saison, écran « Récit » (juste après la soirée) : la courbe de classement de la saison, colorée par état
## (montée verte, chute rouge), avec les faits du récit du moteur (`recap.recit.parties[].ref`, native/engine/recit-saison.cjs)
## en pastilles-visage ou écusson ancrées sur la courbe quand le fait a une journée (début, tournant, finale), et en
## rangée du bas sinon (épreuve, révélation, verdict). Placement par le code (haut / bas alternés, décalage anti-chevauchement,
## jamais hors du panneau). Tout se clique vers les petites fenêtres du récap. Un fait absent du moteur n'est pas dessiné.
## Maquette choisie par Léo (variante A « courbe + moments »).

const Resultats = preload("res://ui/contextual/recap_saison_ecran_resultats.gd")
const W_CHIP := 400.0 ## largeur mini d'une pastille ; elle grandit avec ses textes (noms de clubs longs)
const W_MAX := 620.0
const X_LIBRE := 1520.0 ## à droite, les tuiles de chiffres commencent à 1560 : la rangée du bas reste à gauche
const X0 := 260.0
const X1 := 2050.0
const Y1 := 560.0
const BORD_G := 90.0
const BORD_D := 2470.0
const MOTS := {"V":"VICTOIRE", "N":"NUL", "D":"DÉFAITE"}

## Vrai si le récap porte un récit à montrer (sinon l'étape n'existe pas : ancienne sauvegarde, saison sans match).
static func present(r: Dictionary) -> bool:
	var rc := _d(r, "recit")
	return not _a(rc, "parties").is_empty()

static func recit(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var tours := _a(r, "rounds")
	var faits := _faits(v)
	var vide := faits.filter(func(m: Dictionary) -> bool: return m.cle != "verdict").is_empty()
	o.photo(p, 0, 100, 2560, 1236, "res://art/immersive08/champ-ground.png", "normal", 0.7, 0.6)
	o.aplat(p, 0, 100, 2560, 1236, Color(Outils.NUIT_PHOTO, 0.35))
	_entete(v, p)
	var panneau := o.aplat(p, 56, 330, 2448, 982, Color(Charte.NOIR_PANNEAU, 0.9), 18, true)
	panneau.name = "RecapRecitPanneau"
	var fin := _rang_finale(r)
	var courbe := {}
	if tours.size() >= 2:
		courbe = _courbe(o, p, r, tours, fin, vide)
	var pts: Array = courbe.get("pts", [])
	var ancrees: Array = []
	var hors: Array = []
	for m: Dictionary in faits:
		if int(m.i) >= 0 and int(m.i) < pts.size(): ancrees.append(m)
		else: hors.append(m)
	if not vide:
		for pl: Dictionary in _placer(ancrees, pts):
			var m: Dictionary = pl.m
			var haut: bool = pl.lane == "h"
			var yc := 406.0 if haut else 1012.0
			var pin_x: float = pl.x + (52.0 if pl.anc == "g" else float(m.w) - 52.0)
			var pt: Vector2 = pl.pt
			var trace: Control = courbe.trace
			trace.tirets.append([Vector2(pin_x, yc + 100.0 if haut else yc) * o.k, Vector2(pt.x, pt.y - 14.0 if haut else pt.y + 14.0) * o.k, Color(m.etat, 0.85), maxf(2.0, o.pf(3)), o.pf(8)])
			_chip(v, p, m, pl.x, yc, float(m.w), pl.anc)
		_rangee(v, p, hors, 1118.0, false)
		_tuiles(v, p, false)
	else:
		_rangee(v, p, hors, 984.0, true)
		_tuiles(v, p, true)
	if courbe.has("trace"): (courbe.trace as Control).queue_redraw()

# --- En-tête ---

static func _entete(v: Control, p: Control) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var club := _d(r, "club")
	var rec := _d(r, "record")
	var ec := o.zone(p, 72, 120, 120, 120, func() -> void: Fenetres.club(v, club), "RecapRecitEcusson")
	o.ecusson(ec, 0, 0, 120, club)
	var t := o.ombre_texte(o.texte(p, "LE RÉCIT", Outils.ANTON, 150, Charte.CREME, 220, 108))
	var x := 220.0 + t.size.x / o.k + 34.0
	x += bilan(o, p, x, 188, Outils.ent(rec.get("won", 0)), Outils.ent(rec.get("drawn", 0)), Outils.ent(rec.get("lost", 0)), Outils.BARLOW, 66) + 22.0
	var mot_pts := "%d pts" % Outils.ent(rec.get("points", 0))
	var wp := o.largeur(mot_pts, Outils.BARLOW, 28) + 44.0
	var zp := o.zone(p, x, 196, wp, 56, func() -> void: Resultats._chiffres_saison(v), "RecapRecitPoints", 999)
	o.pilule(zp, 0, 0, mot_pts, Charte.PANNEAU_3, Charte.CREME, 28, "", 56, false, Outils.BARLOW)
	x += wp + 12.0
	var ve := _d(r, "verdict")
	var code := str(ve.get("code", ""))
	var mot := str(ve.get("word", "")).capitalize()
	var teinte := Charte.GAIN if code == "champion" else (Charte.CONFIANCE if code == "finalist" else (Charte.PERTE if code == "relegated" else Charte.CREME))
	var icone := "trophee" if code in ["champion", "finalist"] else ("alerte" if code == "relegated" else "")
	var fond := Outils.voile(teinte, 0.2) if teinte != Charte.CREME else Charte.PANNEAU_3
	if mot.is_empty() and ve.has("regularRank"): mot = "%s sur %d" % [Outils.rang(ve.regularRank), _a(r, "standings").size()]
	if not mot.is_empty():
		var wv := o.largeur(mot, Outils.BARLOW_GRAS, 28) + 70.0
		var zv := o.zone(p, x, 196, wv, 56, func() -> void: Fenetres.club(v, club), "RecapRecitVerdict", 999)
		o.pilule(zv, 0, 0, mot, fond, teinte, 28, icone, 56, false, Outils.BARLOW_GRAS)

# --- Faits du récit ---

static func _club_de(r: Dictionary, ref_club: Variant, rond: Dictionary = {}) -> Dictionary:
	if not rond.is_empty() and rond.get("opponent") is Dictionary: return rond.opponent
	if ref_club is Dictionary:
		for l: Variant in _a(r, "standings"):
			if l is Dictionary and l.get("club") is Dictionary and str(l.club.get("id", "")) == str(ref_club.get("id", "")): return l.club
		return ref_club
	return {}

static func _rang_finale(r: Dictionary) -> int:
	var h := _d(r, "highlight")
	if str(h.get("reason", "")) != "Finale" or _a(r, "rounds").is_empty(): return 0
	return 1 if bool(h.get("won", false)) else 2

static func _rond(r: Dictionary, journee: int) -> Dictionary:
	var tours := _a(r, "rounds")
	return tours[journee - 1] if journee >= 1 and journee <= tours.size() and tours[journee - 1] is Dictionary else {}

static func _faits(v: Control) -> Array:
	var r: Dictionary = v.recap
	var tours := _a(r, "rounds")
	var sortie: Array = []
	var ordre := ["debut", "tournant", "epreuve", "revelation", "sommet", "verdict"]
	var par_cle := {}
	for pa: Variant in _a(_d(r, "recit"), "parties"):
		if pa is Dictionary: par_cle[str(pa.get("cle", ""))] = pa
	for cle: String in ordre:
		if not par_cle.has(cle): continue
		var ref := _d(par_cle[cle], "ref")
		var m := {}
		match cle:
			"debut":
				var ms := _a(ref, "matchs")
				if ms.is_empty() or not ms[0] is Dictionary: continue
				var m0: Dictionary = ms[0]
				var rd := _rond(r, Outils.ent(m0.get("journee", 1)))
				var res := str(m0.get("resultat", ""))
				var sc: Array = m0.get("score", [0, 0])
				m = {"i":0, "club":_club_de(r, m0.get("adversaire"), rd), "etat":couleur_resultat(res), "ico":"calendrier",
					"t1":"J%d · %s %d-%d" % [Outils.ent(m0.get("journee", 1)), MOTS.get(res, "MATCH"), int(sc[0]), int(sc[1])],
					"t2":str(_d(m0, "adversaire").get("name", "")), "cible":{"type":"match", "d":rd}}
			"tournant":
				if ref.has("serie"):
					var de := Outils.ent(ref.get("de", 1))
					var a := Outils.ent(ref.get("a", de))
					var tr: Array = tours.slice(de - 1, a)
					m = {"i":(de + a) / 2 - 1, "etat":Charte.GAIN, "ico":"check", "t1":"J%d-%d · SÉRIE" % [de, a], "t2":Outils.accord(ref.serie, "victoire"),
						"cible":{"type":"serie", "d":tr}}
				elif ref.has("rangAvant"):
					var j := Outils.ent(ref.get("journee", 1))
					var rd2 := _rond(r, j)
					var haut := Outils.ent(ref.rangApres) < Outils.ent(ref.rangAvant)
					m = {"i":j - 1, "club":_club_de(r, ref.get("adversaire"), rd2), "etat":Charte.GAIN if haut else Charte.PERTE, "ico":"haut" if haut else "bas",
						"t1":"J%d · %s → %s" % [j, Outils.rang(ref.rangAvant), Outils.rang(ref.rangApres)], "t2":str(_d(ref, "adversaire").get("name", "")),
						"cible":{"type":"match", "d":rd2}}
			"epreuve":
				var jo := _d(ref, "joueur")
				if jo.is_empty(): continue
				var blessure := str(ref.get("type", "")) == "blessure"
				m = {"i":-1, "joueur":jo, "etat":Charte.PERTE, "ico":"alerte" if blessure else "gauche",
					"t1":("BLESSURE · %d SEM." % Outils.ent(ref.get("semaines", 0))) if blessure else "DÉPART", "t2":str(jo.get("name", "")), "cible":{"type":"joueur", "d":jo}}
			"revelation":
				var jr := _d(ref, "joueur")
				if jr.is_empty(): continue
				m = {"i":-1, "joueur":jr, "etat":Charte.REPOS, "ico":"etoile", "t1":"RÉVÉLATION",
					"t2":"%s, %d ans" % [str(jr.get("name", "")), Outils.ent(jr.get("age", 0))] if Outils.a(jr, "age") else str(jr.get("name", "")), "cible":{"type":"joueur", "d":jr}}
			"sommet":
				var adv := _d(ref, "adversaire")
				var h := _d(r, "highlight")
				if adv.is_empty() and ref.has("rang"):
					var de2 := Outils.ent(ref.get("de", 1))
					var a2 := Outils.ent(ref.get("a", de2))
					m = {"i":(de2 + a2) / 2 - 1, "etat":Charte.GAIN, "ico":"haut", "t1":"MEILLEURE PLACE", "t2":"%s · J%d-%d" % [Outils.rang(ref.rang), de2, a2],
						"cible":{"type":"serie", "d":tours.slice(de2 - 1, a2)}}
				elif not adv.is_empty():
					var sc2: Array = ref.get("score", [0, 0])
					var finale := str(ref.get("raison", "")) == "Finale" and _rang_finale(r) > 0
					var gagne := bool(ref.get("gagne", false))
					m = {"i":tours.size() if finale else -1, "club":_club_de(r, adv), "etat":Charte.GAIN if gagne else Charte.PERTE, "ico":"trophee",
						"t1":("%s · %d-%d" % [str(ref.get("libelle", "FINALE")).to_upper(), int(sc2[0]), int(sc2[1])]), "t2":str(adv.get("name", "")), "cible":{"type":"match", "d":h}}
			"verdict":
				var code := str(ref.get("code", ""))
				var teinte := Charte.GAIN if code == "champion" else (Charte.CONFIANCE if code == "finalist" else (Charte.PERTE if code == "relegated" else Charte.CREME))
				var mot := str(ref.get("mot", "")).capitalize()
				var rang_txt := ("%s sur %d" % [Outils.rang(ref.rang), Outils.ent(ref.get("sur", 0))]) if ref.get("rang") != null and Outils.a(ref, "sur") else ""
				m = {"i":-1, "club":_d(r, "club"), "etat":teinte, "ico":"bouclier", "t1":"VERDICT",
					"t2":(mot + " · " + rang_txt) if not rang_txt.is_empty() and not mot.is_empty() else (mot if not mot.is_empty() else rang_txt), "cible":{"type":"club", "d":_d(r, "club")}}
		if m.is_empty(): continue
		m["cle"] = cle
		m["w"] = 0.0
		sortie.append(m)
	for m: Dictionary in sortie: m["w"] = _larg(v.o, m)
	return sortie

static func _ouvrir(v: Control, m: Dictionary) -> void:
	var c: Dictionary = m.cible
	match str(c.type):
		"match": Fenetres.match(v, c.d)
		"joueur": v.nom_joueur(c.d)
		"club": Fenetres.club(v, c.d)
		"serie": Fenetres.journees(v, "SÉRIE DE VICTOIRES" if str(m.cle) == "tournant" else "MEILLEURE PLACE", c.d)

# --- Courbe ---

static func _courbe(o: Outils, p: Control, r: Dictionary, tours: Array, fin: int, vide: bool) -> Dictionary:
	var trace := Trace.new()
	trace.size = p.size
	p.add_child(trace)
	var rangs: Array = []
	for t: Variant in tours: rangs.append(Outils.ent((t as Dictionary).get("rank", 1)))
	if fin > 0: rangs.append(fin)
	var r_max := 1
	for g: int in rangs: r_max = maxi(r_max, g)
	var y1 := 420.0 if vide else Y1
	var haut_dispo := 500.0 if vide else 440.0
	var pas := minf(84.0 if vide else 40.0, haut_dispo / float(maxi(1, r_max - 1)))
	var n := rangs.size()
	var pts: Array = []
	for i in n: pts.append(Vector2(X0 + (X1 - X0) * float(i) / float(n - 1), y1 + (float(rangs[i]) - 1.0) * pas))
	for z: Array in Resultats.zones(r):
		var haut := y1 + (float(z[0]) - 1.0) * pas - pas * 0.5
		var bas := minf(y1 + (float(z[1]) - 1.0) * pas + pas * 0.5, y1 + float(r_max) * pas)
		if haut >= y1 + float(r_max) * pas: continue
		var haut_c := maxf(haut, y1 - pas * 0.5)
		trace.bandes.append([Rect2(o.pf(X0 - 40), o.pf(haut_c), o.pf(X1 - X0 + 80), o.pf(bas - haut_c)), Color(z[2], 0.14)])
		o.texte(p, str(z[3]).to_upper(), Outils.BARLOW_GRAS, 24, z[2], X1 + 60.0, (haut_c + bas) * 0.5 - 14.0, 2490.0 - X1 - 60.0)
	var reperes: Array = []
	for rg: int in [1, 3, 6, 9, 12]:
		if rg <= maxi(r_max, 3) + 1: reperes.append(rg)
	for rg: int in reperes:
		var y := y1 + float(rg - 1) * pas
		trace.grille.append([Vector2(o.pf(X0 - 40), o.pf(y)), Vector2(o.pf(X1 + 40), o.pf(y)), Color(1, 1, 1, 0.07), maxf(1.0, o.pf(1))])
		o.texte(p, Outils.rang(rg), Outils.BARLOW, 26, Charte.GRIS_VERT, 130, y - o.hauteur(Outils.BARLOW, 26) * 0.5, 70, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in range(1, n):
		var d := int(rangs[i - 1]) - int(rangs[i])
		var c := Charte.GAIN if d > 0 else (Charte.PERTE if d < 0 else Charte.GRIS_VERT)
		trace.traits.append([PackedVector2Array([(pts[i - 1] as Vector2) * o.k, (pts[i] as Vector2) * o.k]), c, maxf(2.0, o.pf(7))])
	for i in n:
		var c2 := Charte.GAIN
		if i < tours.size(): c2 = couleur_resultat(str((tours[i] as Dictionary).get("result", "")))
		trace.points.append([(pts[i] as Vector2) * o.k, o.pf(9), c2, Color(0.02, 0.04, 0.045), o.pf(3)])
	for j: int in [1, 5, 9, 13, 17, 21, 26]:
		if j <= tours.size(): o.texte(p, "J%d" % j, Outils.DM, 24, Charte.GRIS_VERT, (pts[j - 1] as Vector2).x - 40.0, 350, 80, HORIZONTAL_ALIGNMENT_CENTER)
	if fin > 0: o.texte(p, "FINALE", Outils.BARLOW_GRAS, 24, Charte.GRIS_VERT, (pts[n - 1] as Vector2).x - 60.0, 352, 120, HORIZONTAL_ALIGNMENT_CENTER)
	return {"trace":trace, "pts":pts}

# --- Pastilles ---

static func _entite(o: Outils, p: Control, cx: float, cy: float, d: float, m: Dictionary) -> void:
	if m.has("joueur"):
		o.portrait(p, cx - d * 0.5, cy - d * 0.5, d, m.joueur, m.etat, 4.0)
	elif m.has("club"):
		o.rond(p, cx, cy, d + 8.0, Charte.PANNEAU_3, m.etat, 4.0)
		o.ecusson(p, cx - d * 0.5 + 6.0, cy - d * 0.5 + 6.0, d - 12.0, m.club)
	else:
		o.rond(p, cx, cy, d, m.etat)
		o.icone(p, str(m.ico), cx - 22.0, cy - 22.0, 44, Charte.ENCRE, 2.8)

static func _chip(v: Control, p: Control, m: Dictionary, x: float, yc: float, larg: float, anc: String, h: float = 100.0) -> void:
	var o: Outils = v.o
	var z := o.zone(p, x, yc, larg, h, func() -> void: _ouvrir(v, m), "RecapRecit_" + str(m.cle))
	o.aplat(z, 0, 0, larg, h, Charte.PANNEAU_2, 12, true)
	var gauche := anc == "g"
	_entite(o, z, 52.0 if gauche else larg - 52.0, h * 0.5, h - 12.0, m)
	var tx := 112.0 if gauche else 14.0
	var tw := larg - 126.0
	var ali := HORIZONTAL_ALIGNMENT_LEFT if gauche else HORIZONTAL_ALIGNMENT_RIGHT
	var y1 := (h - 72.0) * 0.5
	o.icone(z, str(m.ico), tx if gauche else tx + tw - 30.0, y1 + 2.0, 30, m.etat, 2.4)
	o.texte(z, str(m.t1), Outils.BARLOW_GRAS, 28, m.etat, tx + 38.0 if gauche else tx, y1, tw - 38.0, ali, 1)
	o.texte(z, str(m.t2), Outils.DM, 28, Charte.CREME, tx, y1 + 40.0, tw, ali)

## Largeur d'une pastille : celle de ses deux textes (nom de club long compris), de W_CHIP à W_MAX.
static func _larg(o: Outils, m: Dictionary) -> float:
	var w := maxf(o.largeur(str(m.t1), Outils.BARLOW_GRAS, 28) + 38.0, o.largeur(str(m.t2), Outils.DM, 28)) + 126.0 + 14.0
	return clampf(w, W_CHIP, W_MAX)

## Faits hors courbe, à gauche des tuiles de chiffres (jamais dessous) : une rangée si elle tient, sinon deux rangées de
## pastilles plus basses qui se partagent la largeur libre.
static func _rangee(v: Control, p: Control, hors: Array, y: float, grandes: bool) -> void:
	var o: Outils = v.o
	var n := hors.size()
	if n == 0: return
	var libre := (2460.0 if grandes else X_LIBRE) - 100.0
	var total := 16.0 * float(n - 1)
	for m: Dictionary in hors: total += _larg(o, m)
	if total <= libre:
		var x := 100.0
		for m: Dictionary in hors:
			_chip(v, p, m, x, y, _larg(o, m), "g")
			x += _larg(o, m) + 16.0
		return
	var cols := int(ceil(float(n) / 2.0))
	var larg := (libre - 16.0 * float(cols - 1)) / float(cols)
	for k in n:
		_chip(v, p, hors[k], 100.0 + float(k % cols) * (larg + 16.0), y + float(k / cols) * 92.0, larg, "g", 84.0)

## Placement : haut / bas alternés, décalage vers l'intérieur tant que la pastille touche sa voisine de la même rangée, ancre à
## droite près du bord droit, toujours entre BORD_G et BORD_D.
static func _placer(ancrees: Array, pts: Array) -> Array:
	var occupe := {"h":[], "b":[]}
	var sortie: Array = []
	var derniere := "b"
	var tri := ancrees.duplicate()
	tri.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.i) < int(b.i))
	for m: Dictionary in tri:
		var pt: Vector2 = pts[int(m.i)]
		var anc := "g"
		var w := float(m.w)
		var x := pt.x - 52.0
		if x + w > BORD_D:
			anc = "d"
			x = pt.x + 52.0 - w
		x = clampf(x, BORD_G, BORD_D - w)
		var ordre := ["h", "b"] if derniere == "b" else ["b", "h"]
		var choix := ""
		var xf := x
		for lane: String in ordre:
			var xt := x
			var libre := false
			for essai in 14:
				var coll := false
				for q: Rect2 in occupe[lane]:
					if q.intersects(Rect2(xt, 0, w, 10)): coll = true
				if not coll:
					libre = true
					break
				xt += 60.0 if anc == "g" else -60.0
				if xt < BORD_G or xt + w > BORD_D: break
			if libre:
				choix = lane
				xf = xt
				break
		if choix.is_empty(): choix = ordre[0]
		occupe[choix].append(Rect2(xf - 14.0, 0, w + 28.0, 10))
		derniere = choix
		sortie.append({"m":m, "x":xf, "lane":choix, "anc":anc, "pt":pt})
	return sortie

# --- Chiffres ---

static func _tuiles(v: Control, p: Control, grandes: bool) -> void:
	var o: Outils = v.o
	var r: Dictionary = v.recap
	var rec := _d(r, "record")
	var ve := _d(r, "verdict")
	var sp := _d(_d(r, "players"), "seasonPlayer")
	var liste: Array = []
	if ve.has("regularRank"): liste.append({"titre":"RANG", "type":"rang", "sous":"sur %d" % _a(r, "standings").size() if not _a(r, "standings").is_empty() else ""})
	if not rec.is_empty(): liste.append({"titre":"BILAN", "type":"bilan", "sous":"%d pts" % Outils.ent(rec.get("points", 0))})
	if not sp.is_empty(): liste.append({"titre":"JOUEUR", "type":"joueur", "sous":str(Outils.nom_famille(str(sp.get("name", ""))))})
	elif grandes and rec.has("diff"): liste.append({"titre":"DIFFÉRENCE", "type":"diff", "sous":"points"})
	var n := liste.size()
	for i in n:
		var t: Dictionary = liste[i]
		var w := 280.0 if not grandes else 760.0
		var h := 176.0 if not grandes else 190.0
		var x := 2440.0 - (n - i) * w - (n - i - 1) * 20.0 if not grandes else 100.0 + i * 800.0
		var y := 1128.0 if not grandes else 1108.0
		var z := o.zone(p, x, y, w, h, _ouvrir_chiffre.bind(v, str(t.type) == "joueur", sp), "RecapRecitChiffre_%d" % i)
		o.aplat(z, 0, 0, w, h, Charte.PANNEAU_2, 12, true)
		o.texte(z, str(t.titre), Outils.BARLOW_GRAS, 24 if not grandes else 26, Charte.GRIS_VERT, 24 if not grandes else 36, 14 if not grandes else 24, w - 48, HORIZONTAL_ALIGNMENT_LEFT, 1)
		var ty := 46.0 if not grandes else 56.0
		var tg := 62.0 if not grandes else 90.0
		match str(t.type):
			"rang": o.texte(z, Outils.rang(ve.regularRank), Outils.ANTON, tg, Charte.CREME, 24 if not grandes else 36, ty, w * 0.6)
			"bilan": bilan(o, z, 24 if not grandes else 36, ty + 4.0, Outils.ent(rec.get("won", 0)), Outils.ent(rec.get("drawn", 0)), Outils.ent(rec.get("lost", 0)), Outils.ANTON, tg * 0.84)
			"joueur": o.note_match(z, 24 if not grandes else 36, 54 if not grandes else 62, sp.get("moyenne", sp.get("noteMatch")), 100, 56, 36)
			"diff": o.texte(z, Outils.signe(Outils.ent(rec.get("diff", 0))), Outils.ANTON, tg, Charte.GAIN if Outils.ent(rec.get("diff", 0)) >= 0 else Charte.PERTE, 36, ty, w * 0.6)
		o.texte(z, str(t.sous), Outils.DM, 28 if not grandes else 30, Charte.GRIS_VERT, 24 if not grandes else 440, h - 42.0 if not grandes else 130.0, w - 48 if not grandes else 290, HORIZONTAL_ALIGNMENT_LEFT if not grandes else HORIZONTAL_ALIGNMENT_RIGHT)

static func _ouvrir_chiffre(v: Control, joueur: bool, sp: Dictionary) -> void:
	if joueur: v.nom_joueur(sp)
	else: Resultats._chiffres_saison(v)
