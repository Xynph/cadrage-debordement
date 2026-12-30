extends Control
## Écran de passage « Saison 2027-2028 » (choix 54 de Léo, maquette A, 07/12/2026) : plein écran ouvert juste après
## la commande next_season (bouton « Nouvelle saison » maintenu du récap, director.gd). Montre ce qui vient d'être
## réglé, d'après le moteur seulement :
## - fins de contrat : la liste des contrats arrivés à échéance gardée AVANT le passage (`seasonRecap.contracts`),
##   comparée au nouvel effectif (`squad`) : encore là avec un contrat plus long = prolongé, absent = parti ;
##   les retraites (`seasonRecap.retraites`, sous contrat ou non) viennent en tête ;
## - mouvements de division : classement archivé de la saison finie (`archives.seasons`) comparé aux championnats de la
##   nouvelle saison (`leagues[].rows`) ; le sens (montée, descente) est celui que le moteur archive (`movement`,
##   `nationale.movement`, `japan`), tous les mouvements de notre championnat sont montrés (« +N » au-delà) ;
## - objectif du conseil : jalon de classement du président (`clubLife.clubStrategy.board.objectives`, type rank) et
##   confiance (`meta.trust`).
## Un bloc sans donnée n'est pas dessiné. On en sort par « passer » (Espace, Entrée) ou à la fin de la barre du bas ;
## aucune commande du moteur n'en part.

const Charte = preload("res://ui/charte.gd")
const Outils = preload("res://ui/contextual/recap_saison_outils.gd")
const DUREE_S := 14.0
const SEGMENTS := 12
const BLEU := Color("5aa9e6")
const VIOLET := Color("a88bd6")
const VERT := Color("7fbf7a")
const ROUGE := Color("d9634f")
const CARTE := Color(0.031, 0.059, 0.063, 0.9)
const MOIS := ["janvier","février","mars","avril","mai","juin","juillet","août","septembre","octobre","novembre","décembre"]

var director: Node
var app: Control
var model: Dictionary = {}
var avant: Dictionary = {}
var ui: Control
var toile: Control
var o: Outils
var _empreinte := ""
var _temps := 0.0
var _segments: Array = []
var _ferme := false

func _ready() -> void:
	name = "ContextualPassageSaison"
	if director != null: app = director.app
	get_viewport().size_changed.connect(func() -> void:
		_empreinte = ""
		_rafraichir())

func update_frame(value: Dictionary, data: Dictionary = {}) -> void:
	model = value
	if not data.is_empty(): avant = data.duplicate(true)
	_rafraichir()

func _rafraichir() -> void:
	var empreinte := JSON.stringify([avant, model.get("meta", {}).get("season"), get_viewport_rect().size])
	if empreinte == _empreinte or not is_node_ready(): return
	_empreinte = empreinte
	_dessiner()

# --- Données (moteur seulement) ---

## Identifiant comparable : le JSON du moteur rend 3 en 3.0 ; « 3 » dans les deux cas.
static func cle(v: Variant) -> String:
	if v is float and is_equal_approx(v, roundf(v)): return str(int(v))
	return str(v)

## Retraites puis contrats arrivés à échéance : [{joueur, statut: "retraite" | "prolonge" | "parti"}] ; vide si le manager a changé de club.
static func contrats(m: Dictionary, av: Dictionary) -> Array:
	var club_id := cle(m.get("club", {}).get("id", "")) if m.get("club") is Dictionary else ""
	if cle(av.get("clubId", "")) != club_id: return []
	var saison := int(av.get("season", 0))
	var effectif := {}
	for j: Variant in m.get("squad", []):
		if j is Dictionary: effectif[cle(j.get("id", ""))] = j
	var sortie: Array = []
	var retraites := {}
	for j: Variant in av.get("retraites", []):
		if not j is Dictionary or effectif.has(cle(j.get("id", ""))): continue
		retraites[cle(j.get("id", ""))] = true
		sortie.append({"joueur": j, "statut": "retraite"})
	for j: Variant in av.get("contracts", []):
		if not j is Dictionary or retraites.has(cle(j.get("id", ""))): continue
		var reste: Variant = effectif.get(cle(j.get("id", "")))
		var prolonge: bool = reste is Dictionary and Outils.nb(reste.get("contractEnd"), 0) > saison
		sortie.append({"joueur": j, "statut": "prolonge" if prolonge else "parti"})
	return sortie

## Mouvements entre championnats : {lignes:[{club, sens:"haut"|"bas"|"", genre:"part"|"arrive"}], propre:{club, statut},
## autres:{haut, bas}} ; vide sans classement archivé de la saison finie. Qui change de championnat : classement archivé
## comparé aux championnats de la nouvelle saison. Le SENS vient du moteur (sens_moteur) ; inconnu, il reste "".
static func mouvements(m: Dictionary, av: Dictionary) -> Dictionary:
	var archives: Variant = m.get("archives", {}).get("seasons") if m.get("archives") is Dictionary else null
	if not archives is Array or (archives as Array).is_empty(): return {}
	var saison := int(av.get("season", 0))
	var annee: Variant = archives[-1]
	for a: Variant in archives:
		if a is Dictionary and int(Outils.nb(a.get("season"), -1)) == saison: annee = a
	if not annee is Dictionary or not annee.get("standings") is Dictionary: return {}
	var ancien := {}   # club → championnat de la saison finie
	for lid: String in annee.standings:
		var liste: Variant = annee.standings[lid]
		if not liste is Array: continue
		for id: Variant in liste: ancien[cle(id)] = lid
	var nouveau := {}  # club → [championnat, ligne]
	for l: Variant in m.get("leagues", []):
		if not l is Dictionary or not annee.standings.has(str(l.get("id", ""))): continue
		for r: Variant in l.get("rows", []):
			if r is Dictionary: nouveau[cle(r.get("id", ""))] = [str(l.id), r]
	var nous := cle(m.get("club", {}).get("id", "")) if m.get("club") is Dictionary else ""
	var ici := str(m.get("meta", {}).get("leagueId", ""))
	if not nouveau.has(nous): return {}
	var sens_de := sens_moteur(annee)
	var lignes: Array = []
	var autres := {"haut": 0, "bas": 0}
	var propre := {"club": nouveau[nous][1], "statut": "maintien"}
	for id: String in nouveau:
		if not ancien.has(id) or str(ancien[id]) == str(nouveau[id][0]): continue
		var sens := str(sens_de.get(id, ""))
		if id == nous: propre.statut = {"haut": "monte", "bas": "descend"}.get(sens, "change")
		elif str(nouveau[id][0]) == ici: lignes.append({"club": nouveau[id][1], "sens": sens, "genre": "arrive"})
		elif str(ancien[id]) == ici: lignes.append({"club": nouveau[id][1], "sens": sens, "genre": "part"})
		elif autres.has(sens): autres[sens] += 1
	# Montées d'abord, puis descentes ; à égalité, par nom.
	lignes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka := "%d%s" % [int(a.sens != "haut"), str(a.club.get("name", ""))]
		var kb := "%d%s" % [int(b.sens != "haut"), str(b.club.get("name", ""))]
		return ka < kb)
	return {"lignes": lignes, "propre": propre, "autres": autres}

## Sens des mouvements donné par le moteur dans l'archive de la saison : `movement` (frontière haute française),
## `nationale.movement.topBoundary` / `.nationaleBoundary` ({promoted, relegated}) et `japan` (barrages : paires
## {upperId, lowerId} et issues {promoted}). Club → "haut" | "bas".
static func sens_moteur(annee: Dictionary) -> Dictionary:
	var sortie := {}
	var frontieres: Array = [annee.get("movement")]
	var nat: Variant = annee.get("nationale")
	if nat is Dictionary and nat.get("movement") is Dictionary:
		frontieres.append(nat.movement.get("topBoundary"))
		frontieres.append(nat.movement.get("nationaleBoundary"))
	for f: Variant in frontieres:
		if not f is Dictionary: continue
		for id: Variant in (f.get("promoted", []) if f.get("promoted") is Array else []): sortie[cle(id)] = "haut"
		for id: Variant in (f.get("relegated", []) if f.get("relegated") is Array else []): sortie[cle(id)] = "bas"
	var jp: Variant = annee.get("japan")
	if jp is Dictionary and jp.get("pairs") is Array and jp.get("outcomes") is Array:
		for i in mini((jp.pairs as Array).size(), (jp.outcomes as Array).size()):
			var paire: Variant = jp.pairs[i]
			var issue: Variant = jp.outcomes[i]
			if paire is Dictionary and issue is Dictionary and bool(issue.get("promoted", false)):
				sortie[cle(paire.get("lowerId"))] = "haut"
				sortie[cle(paire.get("upperId"))] = "bas"
	return sortie

## Jalon de classement du président pour la nouvelle saison : « TOP 8 », « TITRE », ou "" s'il n'y en a pas.
static func objectif(m: Dictionary) -> String:
	var board: Variant = m.get("clubLife", {}).get("clubStrategy", {}).get("board") if m.get("clubLife") is Dictionary and m.clubLife.get("clubStrategy") is Dictionary else null
	if not board is Dictionary: return ""
	for ob: Variant in board.get("objectives", []):
		if ob is Dictionary and str(ob.get("type", "")) == "rank" and Outils.nb(ob.get("target"), 0) >= 1:
			var cible := int(Outils.nb(ob.target))
			return "TITRE" if cible == 1 else "TOP %d" % cible
	return ""

static func date_longue(iso: String) -> String:
	var p := iso.split("-")
	if p.size() != 3 or not p[1].is_valid_int() or not p[2].is_valid_int(): return ""
	var j := int(p[2])
	var mois := int(p[1])
	if mois < 1 or mois > 12: return ""
	return ("%s %s %s" % ["1er" if j == 1 else str(j), MOIS[mois - 1], p[0]]).to_upper()

# --- Dessin (unités de la maquette 2560 × 1440) ---

func _dessiner() -> void:
	if is_instance_valid(ui):
		remove_child(ui)
		ui.queue_free()
	_segments.clear()
	var vp := get_viewport_rect().size
	var k := minf(vp.x / 2560.0, vp.y / 1440.0)
	o = Outils.new(k)
	ui = Control.new()
	ui.name = "PassageSaisonUi"
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ui)
	var nuit := ColorRect.new()
	nuit.color = Outils.NUIT_PHOTO
	nuit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(nuit)
	toile = Control.new()
	toile.name = "PassageToile"
	toile.size = Vector2(2560.0, 1440.0) * k
	toile.position = ((vp - toile.size) * 0.5).floor()
	toile.clip_contents = true
	ui.add_child(toile)
	o.photo(toile, 0, 0, 2560, 1440, "tribune-vide", "normal", 0.45, 0.45, "PassagePhoto")
	_logo()
	_titre()
	_cap()
	var y := 788.0
	var h := 455.0
	_carte_contrats(86, y, 1020, h)
	_carte_division(1134, y, 760, h)
	_carte_objectif(1922, y, 552, h)
	_pied()
	_peindre_barre()

func _logo() -> void:
	var tex := Outils.image("res://branding/rugby-legacy-27-logo.png")
	if tex == null: return
	var r := TextureRect.new()
	r.name = "PassageLogo"
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position = Vector2(o.pf(84), o.pf(52))
	r.size = Vector2(o.pf(260), o.pf(260 * 581.0 / 2048.0))
	toile.add_child(r)

func _titre() -> void:
	var club: Dictionary = model.get("club", {}) if model.get("club") is Dictionary else {}
	if club.is_empty(): club = avant.get("club", {})
	o.ecusson(toile, 92, 400, 190, club)
	var meta: Dictionary = model.get("meta", {}) if model.get("meta") is Dictionary else {}
	var division := ""
	for l: Variant in model.get("leagues", []):
		if l is Dictionary and str(l.get("id", "")) == str(meta.get("leagueId", "")): division = str(l.get("name", ""))
	var surtitre := str(club.get("name", "")).to_upper()
	if not division.is_empty(): surtitre += " · " + division.to_upper()
	o.ombre_texte(o.texte(toile, surtitre, Outils.BARLOW_GRAS, 30, Charte.DORE, 326, 410, 1900, HORIZONTAL_ALIGNMENT_LEFT, 1))
	var saison := str(meta.get("seasonLabel", ""))
	if saison.is_empty(): saison = str(int(Outils.nb(meta.get("season"), 0)))
	var taille := 200.0
	while taille > 80.0 and o.largeur("SAISON " + saison, Outils.ANTON, taille) > 2100.0: taille -= 6.0
	var y := 455.0 + (200.0 - taille) * 0.5
	var mot := o.ombre_texte(o.texte(toile, "SAISON ", Outils.ANTON, taille, Charte.CREME, 320, y))
	mot.name = "PassageTitre"
	o.ombre_texte(o.texte(toile, saison, Outils.ANTON, taille, Charte.DORE, 320 + mot.size.x / o.k, y)).name = "PassageSaison"

## Cap du président sur trois saisons (cap-president.cjs) : ce qu'il dit cet été, et le chemin fait.
func _cap() -> void:
	var cap: Variant = model.get("clubLife", {}).get("capPresident") if model.get("clubLife") is Dictionary else null
	if not cap is Dictionary: return
	var texte := "« %s »" % str(cap.get("phrase", ""))
	var taille := 34.0
	while taille > 26.0 and o.largeur(texte, Outils.BARLOW, taille) > 2100.0: taille -= 2.0
	o.ombre_texte(o.texte(toile, texte, Outils.BARLOW, taille, Charte.CREME, 326, 700)).name = "PassageCap"
	var suite: Array = []
	if cap.get("auteur") is String: suite.append(str(cap.auteur))
	suite.append("Le président" if suite.is_empty() else "président")
	var qui := ", ".join(suite)
	var reste := int(Outils.nb(cap.get("restantes"), 0))
	if reste > 0: qui += " · " + ("dernière saison du plan" if reste == 1 else "%d saisons pour y arriver" % reste)
	o.ombre_texte(o.texte(toile, qui, Outils.BARLOW, 24, Charte.DORE, 326, 744)).name = "PassageCapAuteur"

func _cadre(x: float, y: float, w: float, h: float, nom: String, icone: String, titre: String, couleur: Color) -> Control:
	var c := o.aplat(toile, x, y, w, h, CARTE, 18, true, Color(1, 1, 1, 0.08), 1.5)
	c.name = nom
	o.icone(c, icone, 34, 40, 32, couleur, 2.0)
	o.texte(c, titre, Outils.BARLOW_GRAS, 32, couleur, 80, 56 - o.hauteur(Outils.BARLOW_GRAS, 32) * 0.5, w - 200, HORIZONTAL_ALIGNMENT_LEFT, 0.5)
	return c

func _carte_contrats(x: float, y: float, w: float, h: float) -> void:
	var liste := contrats(model, avant)
	var club_id := cle(model.get("club", {}).get("id", "")) if model.get("club") is Dictionary else ""
	if cle(avant.get("clubId", "")) != club_id: return   # nouveau club : ses contrats ne sont pas ceux d'hier
	# Personne de prolongé (cas courant : le moteur libère les contrats échus que rien n'a tranchés) : la carte dit
	# « DÉPARTS », en rouge. Les prolongations signées en cours de saison n'ont pas de relevé fiable dans le modèle.
	var que_departs := liste.all(func(e: Dictionary) -> bool: return e.statut != "prolonge")
	var avec_retraite := liste.any(func(e: Dictionary) -> bool: return e.statut == "retraite")
	var teinte := ROUGE if que_departs and not liste.is_empty() else BLEU
	var c := _cadre(x, y, w, h, "PassageContrats", "contrat", "DÉPARTS" if que_departs and not liste.is_empty() else "CONTRATS ET RETRAITES" if avec_retraite else "FINS DE CONTRAT", teinte)
	var n := str(liste.size())
	o.texte(c, n, Outils.ANTON, 50, teinte, w - 40 - o.largeur(n, Outils.ANTON, 50), 24).name = "PassageContratsNombre"
	if liste.is_empty(): o.texte(c, "Aucun contrat n’arrive à échéance", Outils.DM, 28, Charte.GRIS_VERT, 34, 112, w - 68).name = "PassageContratsAucun"
	var col_w := (w - 68 - 24) * 0.5
	var ligne_h := 84.0
	# Plus de 8 : 7 joueurs et « +N autres », qui montre la suite (et revient au début).
	var visibles := liste.size() if liste.size() <= 8 else 7
	var debut := (_decalage_contrats * 7) % liste.size() if liste.size() > 8 else 0
	for i in visibles + (1 if liste.size() > 8 else 0):
		var col := i / 4
		var rang := i % 4
		var lx := 34 + col * (col_w + 24)
		var ly := 102 + rang * ligne_h
		o.filet(c, lx, ly, col_w, Color(1, 1, 1, 0.08))
		if i >= visibles:
			var zp := o.zone(c, lx, ly, col_w, ligne_h, _suite_contrats, "PassageContratsPlus", 8)
			o.pilule(zp, 0, (ligne_h - 40) * 0.5, Outils.plus_autres(liste.size() - visibles), Color(teinte, 0.18), teinte, 24, "gens", 40, false, Outils.BARLOW)
			continue
		var e: Dictionary = liste[(debut + i) % liste.size()]
		var j: Dictionary = e.joueur
		var b := o.boite(c, lx, ly, col_w, ligne_h, "PassageContrat_%d" % i)
		o.portrait(b, 0, 13, 58, j, Color(1, 1, 1, 0.18), 2)
		var prolonge := str(e.statut) == "prolonge"
		var pil := ("PROLONGÉ" if prolonge else "RETRAITE" if str(e.statut) == "retraite" else "PARTI")
		var pw := o.largeur(pil, Outils.BARLOW_GRAS, 24) + 80.0
		var nom_w := col_w - 76 - pw - 12
		o.texte(b, Outils.nom_famille(str(j.get("name", ""))).to_upper(), Outils.BARLOW, 27, Charte.CREME, 76, 12, nom_w)
		# Poste et âge sur toute la largeur, sous le nom et la pastille ; poste abrégé s'il le faut (jamais coupé).
		var age := "%d ans" % int(Outils.nb(j.age)) if Outils.a(j, "age") else ""
		var formes: Array = []
		for p: String in Outils.postes_possibles(str(j.get("pos", ""))):
			formes.append(p + (" · " + age if not p.is_empty() and not age.is_empty() else age))
		var sous_w := col_w - 76
		o.texte(b, o.premier_qui_tient(formes, Outils.DM, 24, sous_w), Outils.DM, 24, Charte.GRIS_VERT, 76, 48, sous_w)
		o.pilule(b, col_w, 10, pil, Outils.sur_photo(VERT if prolonge else ROUGE), VERT if prolonge else ROUGE, 24, "check" if prolonge else "droite", 38, true, Outils.BARLOW_GRAS)

func _carte_division(x: float, y: float, w: float, h: float) -> void:
	var mv := mouvements(model, avant)
	if mv.is_empty(): return
	var c := _cadre(x, y, w, h, "PassageDivision", "trophee", "MOUVEMENTS DE DIVISION", VIOLET)
	# Tous les mouvements de notre championnat : départs à gauche, arrivées à droite ; trop nombreux, « +N » ouvre la suite.
	var colonnes := {"part": [], "arrive": []}
	for e: Dictionary in mv.lignes: colonnes[str(e.genre)].append(e)
	var lh := 56.0
	var y_bas := h - 12.0 - lh * 2.0
	var n_max := maxi((colonnes.part as Array).size(), (colonnes.arrive as Array).size())
	if n_max > 0:
		var col_w := (w - 60.0 - 20.0) * 0.5
		var haut_zone := y_bas - 136.0
		var places := maxi(1, int(haut_zone / 42.0))
		var rh := clampf(haut_zone / mini(n_max, places), 42.0, 62.0)
		var i_col := 0
		for genre: String in ["part", "arrive"]:
			var cx := 30.0 + i_col * (col_w + 20.0)
			i_col += 1
			var liste: Array = colonnes[genre]
			if liste.is_empty(): continue
			o.texte(c, "DÉPARTS" if genre == "part" else "ARRIVÉES", Outils.BARLOW_GRAS, 24, Charte.GRIS_VERT, cx + 8, 100, col_w - 16, HORIZONTAL_ALIGNMENT_LEFT, 0.5)
			var visibles := liste.size() if liste.size() <= places else places - 1
			for i in visibles:
				_mini_club(c, cx, 134 + i * rh, col_w, rh, liste[(i + _decalage_div * visibles) % liste.size()] if liste.size() > places else liste[i], "PassageMouvement_%s_%d" % [genre, i])
			if liste.size() > places:
				var mot := Outils.plus_autres(liste.size() - visibles)
				var zp := o.zone(c, cx, 134 + visibles * rh, col_w, rh, _suite_div, "PassageMouvementsPlus_" + genre, 6)
				o.pilule(zp, 8, (rh - 36) * 0.5, mot, Color(VIOLET, 0.18), VIOLET, 22, "", 36, false, Outils.BARLOW)
	var ly := y_bas
	var p: Dictionary = mv.propre
	var statut := str(p.statut)
	var t2 := VERT if statut == "monte" else (ROUGE if statut == "descend" else Charte.DORE)
	var pil2 := {"monte": "MONTÉ", "descend": "DESCENDU", "change": "NOUVELLE DIVISION"}.get(statut, "MAINTIEN") as String
	_ligne_club(c, 30, ly, w - 60, lh, p.club, {"monte": "haut", "descend": "bas"}.get(statut, "egal"), t2, pil2, true, "PassageMouvementNous")
	ly += lh
	var au: Dictionary = mv.autres
	var b := o.boite(c, 30, ly, w - 60, lh, "PassageMouvementAutres")
	o.filet(b, 0, 0, w - 60, Color(1, 1, 1, 0.08))
	o.aplat(b, 12, (lh - 44) * 0.5, 44, 44, Color(1, 1, 1, 0.12), 8)
	o.icone(b, "monde", 20, (lh - 28) * 0.5, 28, Charte.CREME, 1.8)
	var xd := w - 60.0
	var xb := xd - o.pilule(b, xd, (lh - 40) * 0.5, str(int(au.bas)), Outils.sur_photo(ROUGE), ROUGE, 24, "bas", 40, true, Outils.BARLOW_GRAS) - 10
	var xh := xb - o.pilule(b, xb, (lh - 40) * 0.5, str(int(au.haut)), Outils.sur_photo(VERT), VERT, 24, "haut", 40, true, Outils.BARLOW_GRAS) - 14
	o.texte(b, "AUTRES CHAMPIONNATS", Outils.BARLOW, 25, Charte.CREME, 72, (lh - o.hauteur(Outils.BARLOW, 25)) * 0.5, xh - 72)

var _decalage_div := 0
var _decalage_contrats := 0

func _suite_contrats() -> void:
	_decalage_contrats += 1
	_temps = 0.0
	_empreinte = ""
	_rafraichir()

func _suite_div() -> void:
	_decalage_div += 1
	_temps = 0.0
	_empreinte = ""
	_rafraichir()

## Ligne courte d'un club qui bouge : flèche du sens donné par le moteur (grise s'il ne le donne pas), écusson, nom
## (son sigle s'il est trop long).
func _mini_club(c: Control, x: float, y: float, w: float, h: float, e: Dictionary, nom: String) -> void:
	var b := o.boite(c, x, y, w, h, nom)
	o.filet(b, 0, 0, w, Color(1, 1, 1, 0.08))
	var sens := str(e.sens)
	var teinte: Color = {"haut": VERT, "bas": ROUGE}.get(sens, Charte.GRIS_VERT)
	var d := minf(36.0, h - 8.0)
	o.aplat(b, 8, (h - d) * 0.5, d, d, Color(teinte, 0.85), 7)
	o.icone(b, sens if sens in ["haut", "bas"] else "droite", 8 + d * 0.18, (h - d * 0.64) * 0.5, d * 0.64, Charte.ENCRE, 2.6)
	o.ecusson(b, 16 + d, (h - d) * 0.5, d, e.club)
	var nx := 26.0 + d * 2.0
	var club_nom := str(e.club.get("name", "")).to_upper()
	if o.largeur(club_nom, Outils.BARLOW, 20) > w - nx - 6 and not str(e.club.get("abbr", "")).is_empty(): club_nom = str(e.club.abbr).to_upper()
	o.texte(b, club_nom, Outils.BARLOW, 24, Charte.CREME, nx, (h - o.hauteur(Outils.BARLOW, 24)) * 0.5, w - nx - 6)

func _ligne_club(c: Control, x: float, y: float, w: float, h: float, club: Dictionary, sens: String, teinte: Color, pil: String, nous: bool, nom: String) -> void:
	var b := o.boite(c, x, y, w, h, nom)
	if nous: o.aplat(b, 0, 0, w, h, Color(Charte.DORE, 0.1), 6)
	o.filet(b, 0, 0, w, Color(1, 1, 1, 0.08))
	o.aplat(b, 12, (h - 44) * 0.5, 44, 44, Color(teinte, 0.85), 8)
	o.icone(b, sens, 20, (h - 28) * 0.5, 28, Charte.ENCRE, 2.6)
	o.ecusson(b, 70, (h - 46) * 0.5, 46, club)
	var pw := o.pilule(b, w - 12, (h - 38) * 0.5, pil, Outils.sur_photo(teinte), teinte, 24, "", 38, true, Outils.BARLOW_GRAS)
	o.texte(b, str(club.get("name", "")).to_upper(), Outils.BARLOW, 25, Charte.CREME, 128, (h - o.hauteur(Outils.BARLOW, 25)) * 0.5, w - 12 - pw - 16 - 128)

func _carte_objectif(x: float, y: float, w: float, h: float) -> void:
	var cible := objectif(model)
	var meta: Dictionary = model.get("meta", {}) if model.get("meta") is Dictionary else {}
	var confiance: Variant = meta.get("trust")
	if cible.is_empty() and not (confiance is float or confiance is int): return
	var c := _cadre(x, y, w, h, "PassageObjectif", "bouclier", "OBJECTIF DU CONSEIL", Charte.DORE)
	var cx := w * 0.5
	if not cible.is_empty():
		o.rond(c, cx, 232, 200, Color.TRANSPARENT, Charte.DORE, 9)
		var t := 66.0
		while t > 30.0 and o.largeur(cible, Outils.ANTON, t) > 168.0: t -= 2.0
		o.texte(c, cible, Outils.ANTON, t, Charte.DORE, cx - 100, 232 - o.hauteur(Outils.ANTON, t) * 0.5, 200, HORIZONTAL_ALIGNMENT_CENTER).name = "PassageObjectifCible"
	if confiance is float or confiance is int:
		var txt := "CONFIANCE %d / 100" % int(confiance)
		var pw := o.largeur(txt, Outils.BARLOW_GRAS, 24) + 40.0
		o.pilule(c, cx - pw * 0.5, 358 if not cible.is_empty() else 200, txt, Color(1, 1, 1, 0.08), Charte.GRIS_VERT, 24, "", 44, false, Outils.BARLOW_GRAS)

func _pied() -> void:
	var meta: Dictionary = model.get("meta", {}) if model.get("meta") is Dictionary else {}
	var date := date_longue(str(meta.get("calendarToday", "")))
	var x := 86.0
	if not date.is_empty():
		o.icone(toile, "calendrier", x, 1336, 30, Charte.DORE, 2.0)
		var l := o.texte(toile, date, Outils.ANTON, 34, Charte.CREME, x + 40, 1351 - o.hauteur(Outils.ANTON, 34) * 0.5)
		l.name = "PassageDate"
		x += 40 + l.size.x / o.k + 28
	var fin := 2300.0
	var sw := (fin - x - (SEGMENTS - 1) * 10.0) / SEGMENTS
	for i in SEGMENTS:
		var s := o.aplat(toile, x + i * (sw + 10.0), 1344, sw, 14, Color(1, 1, 1, 0.12), 4)
		_segments.append(s)
	var passer := o.zone(toile, 2318, 1320, 210, 62, fermer, "PassagePasser", 10)
	var kw := o.largeur("Espace", Outils.BARLOW_GRAS, 24) + 24.0
	o.aplat(passer, 8, 14, kw, 34, Charte.PANNEAU_3, 6, false, Color(1, 1, 1, 0.2), 1)
	o.texte(passer, "Espace", Outils.BARLOW_GRAS, 24, Charte.GRIS_VERT, 8, 31 - o.hauteur(Outils.BARLOW_GRAS, 24) * 0.5, kw, HORIZONTAL_ALIGNMENT_CENTER)
	o.texte(passer, "passer", Outils.BARLOW, 24, Charte.CREME, 8 + kw + 16, 31 - o.hauteur(Outils.BARLOW, 24) * 0.5)

func _peindre_barre() -> void:
	var plein := int(floor(_temps / DUREE_S * SEGMENTS))
	for i in _segments.size():
		var s: Panel = _segments[i]
		if not is_instance_valid(s): continue
		var st := s.get_theme_stylebox("panel") as StyleBoxFlat
		st.bg_color = Charte.DORE if i < plein else Color(1, 1, 1, 0.12)

func _process(delta: float) -> void:
	if _ferme or not is_visible_in_tree(): return
	var avant_plein := int(floor(_temps / DUREE_S * SEGMENTS))
	_temps += delta
	if int(floor(_temps / DUREE_S * SEGMENTS)) != avant_plein: _peindre_barre()
	if _temps >= DUREE_S: fermer()

func fermer() -> void:
	if _ferme: return
	_ferme = true
	if is_instance_valid(director): director.fermer_passage()

func _input(event: InputEvent) -> void:
	if _ferme or not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo: return
	var code: int = event.keycode if event.keycode != 0 else event.physical_keycode
	if code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		fermer()
