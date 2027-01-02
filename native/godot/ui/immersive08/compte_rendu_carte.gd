extends RefCounted
## Compte rendu du match en carte (idée FM n°19, choix de Léo du 23/11/2026 : option A + frise de B) : en tête de
## l'article « COMPTE RENDU » de la Réception (courrier de presse `article`, le lendemain du match), une carte du
## match, puis le texte du journal. Bandeau (écussons, noms, score, résultat), frise 0-80' des essais (minute,
## marqueur, origine ; mi-temps), puis trois colonnes : le match (lieu, météo, spectateurs) et l'homme du match ·
## stats en barres miroir · marqueurs. Version réduite (sans la colonne du match) dans la petite fenêtre
## « Dernière rencontre » de l'avant-match (avant_match_bilan.gd).
## Données : `decisions.report` (score, météo, affluence, stats, essais détaillés du moteur : minute, camp, origine,
## zone, marqueur) et `clubLife.matchNotes.dernier` (homme du match). Seule la dernière rencontre du club est connue :
## la carte ne se pose que sur l'article de ce match. Coordonnées en unités du gabarit (primitives.gd), relatives à la carte.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Bilan = preload("res://ui/immersive08/avant_match_bilan.gd")
const Notes = preload("res://ui/notes_match.gd")
const Link = preload("res://ui/entity_link.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const ClubMail = preload("res://ui/club_mail.gd")

const NOUS := R.VERT
const EUX := R.BLEU
## Essai de pénalité (loi 8) : ni marqueur ni transformation à tirer, 7 points à l'équipe.
const ESSAI_PENALITE := "Essai de pénalité"
const ORIGINES := {"j": ["Jeu courant", "ball"], "b": ["Ballon porté", "people"], "m": ["Mêlée", "shield"]}

## La carte du match pour ce courrier de presse, ou null (autre courrier, match inconnu, article d'un ancien match).
static func carte(app: Control, mail: Dictionary, largeur: float) -> Control:
	if str(mail.get("type", "")) != "article": return null
	var model: Dictionary = app.model
	var report := Bilan.rapport(model)
	if report.is_empty(): return null
	if mail.get("club") == null or _n(mail.get("club")) != _n(report.teams[1 - int(report.side)].get("id")): return null
	# Seul le dernier article porte la carte : un ancien papier contre le même club n'a plus ses chiffres.
	for autre: Dictionary in ClubMail.mails(model):
		if str(autre.get("type", "")) == "article":
			if str(autre.get("id", "")) != str(mail.get("id", "")): return null
			break
	return _racine(_contexte(app, report), largeur, false)

## La carte réduite du dernier match (petite fenêtre « Dernière rencontre » de l'avant-match), ou null sans match.
static func carte_rapport(app: Control, largeur: float) -> Control:
	var report := Bilan.rapport(app.model)
	if report.is_empty(): return null
	return _racine(_contexte(app, report), largeur, true)

static func _racine(ctx: Dictionary, largeur: float, reduite: bool) -> Control:
	var racine := Control.new()
	racine.name = "CompteRenduCarte"
	racine.mouse_filter = Control.MOUSE_FILTER_PASS
	var hauteur := _carte(racine, ctx, largeur, reduite)
	racine.custom_minimum_size = Vector2(C.px(largeur), C.px(hauteur))
	racine.set_meta("hauteur", hauteur)
	return racine

# ---- Données ---------------------------------------------------------------------------------------------------------

static func _n(v: Variant) -> int:
	return roundi(float(v)) if v is int or v is float else 0

static func _contexte(app: Control, report: Dictionary) -> Dictionary:
	var model: Dictionary = app.model
	var clubs: Array = [Bilan._club(model, report.teams[0]), Bilan._club(model, report.teams[1])]
	var dernier: Variant = model.get("clubLife", {}).get("matchNotes", {}).get("dernier") if model.get("clubLife") is Dictionary else null
	if not dernier is Dictionary or not dernier.get("score") is Array or _n(dernier.score[0]) != _n(report.score[0]) or _n(dernier.score[1]) != _n(report.score[1]): dernier = {}
	var essais: Array = report.get("essais", []) if report.get("essais") is Array else []
	var competition := ""
	var comp := str(dernier.get("comp", ""))
	for ligue: Variant in model.get("leagues", []):
		if ligue is Dictionary and str(ligue.get("id", "")) == comp: competition = str(ligue.get("name", ""))
	var stade := str(G.identity(clubs[0]).get("stadium", "")).strip_edges()
	return {"app": app, "model": model, "report": report, "clubs": clubs, "cote": int(report.side), "dernier": dernier,
		"essais": essais, "competition": competition, "comp": comp, "stade": stade}

## Lignes de stats [libellé, valeur gauche, valeur droite, texte gauche, texte droit] (domicile à gauche).
static func _stats(ctx: Dictionary) -> Array:
	var r: Dictionary = ctx.report
	var lignes: Array = []
	var e := [0, 0]
	for essai: Variant in ctx.essais:
		if essai is Dictionary: e[clampi(_n(essai.get("side")), 0, 1)] += 1
	lignes.append(["Essais", e[0], e[1], str(e[0]), str(e[1])])
	var s: Variant = r.get("stats")
	var t: Variant = r.get("tacticalStats")
	if s is Array and s.size() == 2 and s[0] is Dictionary and s[1] is Dictionary:
		var p := float(_n(s[0].get("possession")) + _n(s[1].get("possession")))
		if p > 0:
			var a := roundi(100.0 * _n(s[0].possession) / p)
			lignes.append(["Possession", a, 100 - a, "%d %%" % a, "%d %%" % (100 - a)])
		var te := float(s[0].get("territory", 0)) + float(s[1].get("territory", 0))
		if te > 0:
			var a := roundi(100.0 * float(s[0].territory) / te)
			lignes.append(["Territoire", a, 100 - a, "%d %%" % a, "%d %%" % (100 - a)])
	if t is Array and t.size() == 2 and t[0] is Dictionary and t[1] is Dictionary:
		lignes.append(["Mètres portés", _n(t[0].get("metres")), _n(t[1].get("metres")), str(_n(t[0].get("metres"))), str(_n(t[1].get("metres")))])
	if s is Array and s.size() == 2 and s[0] is Dictionary and s[1] is Dictionary:
		lignes.append(["Mêlées gagnées", _n(s[0].get("scrumsWon")), _n(s[1].get("scrumsWon")), "%d/%d" % [_n(s[0].get("scrumsWon")), _n(s[0].get("scrums"))], "%d/%d" % [_n(s[1].get("scrumsWon")), _n(s[1].get("scrums"))]])
		lignes.append(["Touches gagnées", _n(s[0].get("lineoutsWon")), _n(s[1].get("lineoutsWon")), "%d/%d" % [_n(s[0].get("lineoutsWon")), _n(s[0].get("lineouts"))], "%d/%d" % [_n(s[1].get("lineoutsWon")), _n(s[1].get("lineouts"))]])
		lignes.append(["Pénalités concédées", _n(s[0].get("penalties")), _n(s[1].get("penalties")), str(_n(s[0].get("penalties"))), str(_n(s[1].get("penalties")))])
	return lignes

## Auteur d'un essai : le marqueur, « Essai de pénalité », sinon « — ».
static func auteur(essai: Dictionary) -> String:
	if essai.get("penalite", false) == true: return ESSAI_PENALITE
	return str(essai.get("name")) if essai.get("name") != null else "—"

## Pastille d'un essai [mot, pictogramme] : son origine, ou les 7 points de l'essai de pénalité.
static func _origine(essai: Dictionary) -> Array:
	if essai.get("penalite", false) == true: return ["7 points", "warning"]
	return ORIGINES.get(str(essai.get("origin", "j")), ORIGINES.j)

static func _couleur_camp(ctx: Dictionary, camp: int) -> Color:
	return NOUS if camp == int(ctx.cote) else EUX

static func _joueur(ctx: Dictionary, id: String, nom: String) -> Dictionary:
	for p: Variant in ctx.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == id: return p
	return {"id": id, "name": nom}

## Place du (i) de la carte joueur à droite d'un nom (unités du gabarit) : son côté réel (14 px au moins), son décalage de 4 px et une marge.
## Réservée dans la carte, jamais prise sur le voisin (écusson, pastille d'origine, bord de la carte).
static func _place_info(ctx: Dictionary, id: String) -> float:
	return (float(maxi(14, C.px(18))) + 8.0) / C.density if _a_nous(ctx, id) else 0.0

static func _a_nous(ctx: Dictionary, id: String) -> bool:
	for p: Variant in ctx.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == id: return true
	return false

# ---- Briques -------------------------------------------------------------------------------------------------------

static func _ecusson(parent: Control, ctx: Dictionary, camp: int, zone: Rect2, id: String) -> Control:
	var club: Dictionary = ctx.clubs[camp]
	var e := G.crest(club, C.px(zone.size.x))
	e.name = id
	parent.add_child(e)
	D.place(e, zone)
	var cle := str(_n(ctx.report.teams[camp].get("id")))
	if camp != int(ctx.cote) and Link.available(ctx.app, "club", cle):
		var b := R.cliquable(e, func(): ctx.app.navigation_controller.open_entity({"kind": "club", "id": cle}), id + "Lien", "Fiche · " + G.club_name(club))
		b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return e

static func _nom_club(parent: Control, ctx: Dictionary, camp: int, x: float, baseline: float, largeur: float, taille: int, align: HorizontalAlignment, id: String) -> void:
	var club: Dictionary = ctx.clubs[camp]
	var nom := D.text(parent, x, baseline, G.club_name(club).to_upper(), taille, Charte.IVOIRE if camp == int(ctx.cote) else Charte.IVOIRE_2, 800, largeur, align)
	nom.name = id
	nom.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)

static func _score(parent: Control, ctx: Dictionary, centre: float, baseline: float, taille: int) -> void:
	var s: Array = ctx.report.score
	var t := D.text(parent, centre, baseline, "%d – %d" % [_n(s[0]), _n(s[1])], taille, Charte.IVOIRE, 800, 420, HORIZONTAL_ALIGNMENT_CENTER)
	t.name = "CompteRenduScore"
	t.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)

static func _resultat(ctx: Dictionary) -> Array:
	var res := Bilan.resultat(ctx.report)
	return [{"V": "Victoire", "N": "Nul", "D": "Défaite"}[res], R.VERT if res == "V" else R.ROUGE if res == "D" else R.BLEU, "trophy" if res == "V" else "flag"]

## Nom de joueur : lien vers sa fiche si elle existe, mini-fiche au survol pour nos joueurs.
static func _nom_joueur(parent: Control, ctx: Dictionary, id: String, nom: String, zone: Rect2, taille: int, couleur: Color, cle: String) -> Control:
	var n := Link.name_link(ctx.app, parent, zone, "player", id, nom, taille, couleur, cle)
	if _a_nous(ctx, id) and n is Button: CarteSurvol.lier_info(ctx.app, n, id, "squad", Callable(), false)
	return n

static func _portrait(parent: Control, ctx: Dictionary, zone: Rect2, joueur: Dictionary, bord: Color) -> void:
	var cadre := D.rect(parent, zone, Charte.PANNEAU_3, 999, bord)
	(cadre.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(3)))
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre.name = "CompteRenduPortrait"
	var im: Control = G.portrait_lazy(int(joueur.get("portraitIndex", 0)), C.px(zone.size.x), joueur)
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(im)
	D.place(im, Rect2(0, zone.size.y * .04, zone.size.x, zone.size.y * 1.12))

static func _note(parent: Control, zone: Rect2, note: Variant) -> void:
	if note == null: return
	Notes.pastille(parent, zone, float(note), 0.62 * C.density).name = "CompteRenduNote"

static func _titre(parent: Control, x: float, baseline: float, texte: String, icone: String, couleur: Color) -> void:
	var i := C.icon(icone, C.px(22), couleur)
	parent.add_child(i)
	D.place(i, Rect2(x, baseline - 19, 22, 22))
	D.text(parent, x + 32, baseline, texte, 20, Charte.IVOIRE, 800, 400)

# ---- La carte : bandeau, frise 0-80', puis trois colonnes (deux en version réduite) -------------------------------

const H_BANDEAU := 112.0
## Hauteur d'une étiquette de la frise et d'une ligne d'essai (unités du gabarit) : 30 et 36, portées à 32 px réels dès que la fenêtre
## est petite (le nom est un lien de 30 px au moins, le (i) doit tenir dans le cadre qui le porte).
static func _hf() -> float:
	return 30.0 if C.density >= .75 else ceilf(32.0 / C.density)

static func _hl() -> float:
	return 36.0 if C.density >= .75 else ceilf(32.0 / C.density)

static func _h_frise() -> float:
	return 150.0 + 2.0 * (_hf() - 30.0)

static func _milliers(n: int) -> String:
	var t := str(absi(n))
	var out := ""
	while t.length() > 3:
		out = " " + t.substr(t.length() - 3) + out
		t = t.substr(0, t.length() - 3)
	return t + out

static func _carte(racine: Control, ctx: Dictionary, W: float, reduite: bool) -> float:
	var stats := _stats(ctx)
	var corps_h := maxf(64.0 + stats.size() * 38.0, 44.0 + 2 * 54.0 + maxf(1, ctx.essais.size()) * (_hl() + 2.0) + 38.0)
	if not reduite: corps_h = maxf(corps_h, 330.0)
	var H := H_BANDEAU + _h_frise() + 16.0 + corps_h + 16.0
	var fond := D.rect(racine, Rect2(0, 0, W, H), Charte.PANNEAU, Charte.RAYON_CARTE)
	fond.name = "CompteRenduFond"
	fond.add_theme_stylebox_override("panel", Charte.ombrer(fond.get_theme_stylebox("panel") as StyleBoxFlat, Charte.RAYON_CARTE))
	# Bandeau : noms, écussons et score, résultat dessous.
	var bandeau := D.rect(fond, Rect2(0, 0, W, H_BANDEAU), Charte.PANNEAU_3, Charte.RAYON_CARTE)
	bandeau.name = "CompteRenduBandeau"
	var m := W / 2.0
	_ecusson(bandeau, ctx, 0, Rect2(m - 290, 16, 74, 74), "CompteRenduEcusson0")
	_ecusson(bandeau, ctx, 1, Rect2(m + 216, 16, 74, 74), "CompteRenduEcusson1")
	_nom_club(bandeau, ctx, 0, m - 310, 64, m - 340, 30, HORIZONTAL_ALIGNMENT_RIGHT, "CompteRenduNom0")
	_nom_club(bandeau, ctx, 1, m + 310, 64, m - 340, 30, HORIZONTAL_ALIGNMENT_LEFT, "CompteRenduNom1")
	_score(bandeau, ctx, m, 72, 60)
	var res := _resultat(ctx)
	var w_res := R.largeur(res[0], 17) + 52
	R.pastille(bandeau, m - w_res / 2.0, 100, res[0], res[1], res[2], "CompteRenduResultat", 17)
	if not str(ctx.competition).is_empty():
		var lien := D.text(bandeau, 28, 100, str(ctx.competition).to_upper(), 17, Charte.IVOIRE_2, 700, m - 360)
		lien.name = "CompteRenduCompetition"
	_frise(fond, ctx, W, H_BANDEAU)
	D.line(fond, Vector2(0, H_BANDEAU + _h_frise()), Vector2(W, H_BANDEAU + _h_frise()), Charte.FILET)
	# Colonnes : le match et l'homme du match (carte complète) · stats en barres miroir · marqueurs.
	var y := H_BANDEAU + _h_frise() + 16.0
	var c1 := 32.0
	var w1 := 0.0 if reduite else W * .27
	var c2 := c1 + (0.0 if reduite else w1 + 32.0)
	var w2 := W * (.52 if reduite else .40)
	var c3 := c2 + w2 + 32.0
	var w3 := W - c3 - 32.0
	for x: float in ([c3 - 16.0] if reduite else [c2 - 16.0, c3 - 16.0]): D.line(fond, Vector2(x, y), Vector2(x, H - 16), Charte.FILET)
	if not reduite: _colonne_match(fond, ctx, c1, w1, y)
	_colonne_stats(fond, ctx, stats, c2, w2, y)
	_colonne_essais(fond, ctx, c3, w3, y)
	return H

## Frise 0-80' : mi-temps marquée ; essais du club qui reçoit au-dessus, des visiteurs dessous (minute, marqueur, origine).
static func _frise(fond: Control, ctx: Dictionary, W: float, y_haut: float) -> void:
	var zone := D.rect(fond, Rect2(0, y_haut, W, _h_frise()), Color.TRANSPARENT, 0)
	zone.name = "CompteRenduFrise"
	zone.mouse_filter = Control.MOUSE_FILTER_PASS
	var y0 := _h_frise() / 2.0 + 4
	var gx := 90.0
	var gw := W - 180.0
	var fin := 80.0
	for essai: Variant in ctx.essais:
		if essai is Dictionary: fin = maxf(fin, float(_n(essai.get("minute"))))
	D.rect(zone, Rect2(gx, y0 - 3, gw, 6), Charte.PANNEAU_3, 3)
	for repere: Array in [[0, "0'"], [40, "MT"], [80, "80'"]]:
		var rx := gx + gw * float(repere[0]) / fin
		D.rect(zone, Rect2(rx - 1, y0 - 12, 2, 24), Charte.IVOIRE_2, 0)
		if repere[0] == 0: D.text(zone, gx - 14, y0 + 6, str(repere[1]), 16, Charte.IVOIRE_2, 700, 60, HORIZONTAL_ALIGNMENT_RIGHT)
		elif repere[0] == 80: D.text(zone, gx + gw + 14, y0 + 6, str(repere[1]), 16, Charte.IVOIRE_2, 700, 60)
		else: D.text(zone, rx + 8, y0 + 30, str(repere[1]), 15, Charte.IVOIRE_2, 700, R.largeur("MT", 15) + 4).name = "CompteRenduMiTemps"
	# Une rangée d'étiquettes par camp, sans chevauchement : une étiquette trop proche de la précédente glisse à droite,
	# puis, en partant de la fin, à gauche si la rangée déborde ; reliée à son repère par un coude.
	var rangees := [[], []]
	for essai: Variant in ctx.essais:
		if not essai is Dictionary: continue
		var camp := clampi(_n(essai.get("side")), 0, 1)
		var nom := auteur(essai)
		var o := _origine(essai)
		var lw := R.largeur(nom, 17) + 64 + (22.0 if o[1] != "ball" else 0.0) + _place_info(ctx, str(essai.get("id", "")))
		rangees[camp].append({"essai": essai, "ex": gx + gw * float(_n(essai.get("minute"))) / fin, "nom": nom, "o": o, "lw": lw,
			"mini": 48.0 + 24.0 + _place_info(ctx, str(essai.get("id", ""))) + (22.0 if o[1] != "ball" else 0.0)})
	# « MT » est écrit sous la frise, à droite du repère de la 40e : la rangée du dessous le contourne.
	var mt_x := gx + gw * 40.0 / fin
	var mt := Vector2(mt_x + 2.0, mt_x + 14.0 + R.largeur("MT", 15))
	for camp in 2:
		var rangee: Array = rangees[camp]
		var contourne := mt if camp == 1 else Vector2(-1.0, -1.0)
		# Rangée trop longue pour la carte : le nom de famille seul.
		if not _placer(rangee, W, contourne):
			for e: Dictionary in rangee:
				var mots := str(e.nom).split(" ", false)
				if mots.size() > 1:
					e.nom = "Pénalité" if e.essai.get("penalite", false) == true else str(load("res://ui/person_name.gd").surname(str(e.nom)))
					e.lw = R.largeur(str(e.nom), 17) + 64 + (22.0 if e.o[1] != "ball" else 0.0) + _place_info(ctx, str(e.essai.get("id", "")))
			# Encore trop longue : les plus longues étiquettes raccourcies (nom coupé « … », entier en infobulle),
			# jusqu'à la minute et l'initiale.
			var plafond := 0.0
			for e: Dictionary in rangee: plafond = maxf(plafond, float(e.lw))
			while not _placer(rangee, W, contourne) and plafond > LARGEUR_ETIQUETTE_MIN:
				plafond = maxf(LARGEUR_ETIQUETTE_MIN, floorf(plafond * .92))
				for e: Dictionary in rangee: e.lw = maxf(float(e.mini), minf(float(e.lw), plafond))
	var compte := [0, 0]
	for e: Dictionary in rangees[0] + rangees[1]:
		var essai: Dictionary = e.essai
		var camp := clampi(_n(essai.get("side")), 0, 1)
		var ex: float = e.ex
		var nom: String = e.nom
		var o: Array = e.o
		var lw: float = e.lw
		var lx: float = e.lx
		var sens := -1.0 if camp == 0 else 1.0
		var tige := 30.0
		var couleur := _couleur_camp(ctx, camp)
		D.rect(zone, Rect2(ex - 1, y0 + (sens * tige if sens < 0 else 0.0), 2, tige), Color(couleur, .7), 0)
		var centre := lx + lw / 2.0
		if absf(centre - ex) > 2: D.rect(zone, Rect2(minf(ex, centre) - 1, y0 + sens * tige - 1, absf(centre - ex) + 2, 2), Color(couleur, .7), 0)
		var pastille := D.rect(zone, Rect2(ex - 13, y0 - 13, 26, 26), couleur, 13)
		pastille.name = "CompteRenduFriseEssai%d_%d" % [camp, compte[camp]]
		var ball := C.icon("ball", C.px(16), Charte.ENCRE)
		pastille.add_child(ball)
		D.place(ball, Rect2(5, 5, 16, 16))
		var hf := _hf()
		var haut := y0 + sens * tige + (-hf if sens < 0 else 0.0)
		var cadre := D.rect(zone, Rect2(lx, haut, lw, hf), Charte.PANNEAU_2, 6, Color(couleur, .5))
		cadre.name = "CompteRenduFriseEtiquette%d_%d" % [camp, compte[camp]]
		D.text(cadre, 8, hf * .73, "%d'" % _n(essai.get("minute")), 17, couleur, 800, 44)
		var largeur_nom := maxf(0.0, minf(R.largeur(nom, 17) + 12, lw - 52.0 - (22.0 if o[1] != "ball" else 0.0) - _place_info(ctx, str(essai.get("id", "")))))
		_nom_joueur(cadre, ctx, str(essai.get("id", "")), nom, Rect2(48, -3.0 if hf <= 30.0 else 0.0, maxf(0.0, largeur_nom), 30.0 if hf <= 30.0 else hf), 17, Charte.IVOIRE, "CompteRenduFriseNom%d_%d" % [camp, compte[camp]])
		if o[1] != "ball":
			var io := C.icon(str(o[1]), C.px(16), R.TURQUOISE)
			io.tooltip_text = str(o[0])
			io.mouse_filter = Control.MOUSE_FILTER_STOP
			cadre.add_child(io)
			D.place(io, Rect2(lw - 26, (hf - 16.0) / 2.0, 16, 16))
		compte[camp] += 1

## Étiquette la plus courte de la frise : la minute et l'initiale du nom.
const LARGEUR_ETIQUETTE_MIN := 96.0

## Pose une rangée d'étiquettes (`lx` de chaque entrée) : une étiquette trop proche de la précédente glisse à droite,
## puis, en partant de la fin, à gauche si la rangée déborde ; `mt` (x début, x fin ; négatif = aucun) est contourné.
## Vrai si tout tient dans la carte, 10 d'écart entre étiquettes et « MT » libre.
static func _placer(rangee: Array, W: float, mt: Vector2) -> bool:
	var sur_mt := func(e: Dictionary) -> bool: return mt.y >= 0.0 and float(e.lx) < mt.y and float(e.lx) + float(e.lw) > mt.x
	var bout := 4.0 - 10.0
	for e: Dictionary in rangee:
		e.lx = maxf(float(e.ex) - float(e.lw) / 2.0, bout + 10.0)
		if sur_mt.call(e): e.lx = mt.y + 6.0
		bout = float(e.lx) + float(e.lw)
	var debut := W - 4.0 + 10.0
	for k in range(rangee.size() - 1, -1, -1):
		var e: Dictionary = rangee[k]
		e.lx = maxf(4.0, minf(float(e.lx), debut - 10.0 - float(e.lw)))
		if sur_mt.call(e): e.lx = maxf(4.0, mt.x - 6.0 - float(e.lw))
		debut = float(e.lx)
	var fin := 4.0 - 10.0
	for e: Dictionary in rangee:
		if float(e.lx) < fin + 10.0 - .5 or float(e.lx) + float(e.lw) > W - 4.0 + .5 or sur_mt.call(e): return false
		fin = float(e.lx) + float(e.lw)
	return true

## 1. Le match (lieu, météo, spectateurs) puis l'homme du match.
static func _colonne_match(fond: Control, ctx: Dictionary, c1: float, w1: float, y: float) -> void:
	_titre(fond, c1, y + 22, "LE MATCH", "calendar", Charte.IVOIRE_2)
	var infos: Array = []
	infos.append(["home", "Lieu", str(ctx.stade) if not str(ctx.stade).is_empty() else ("Domicile" if int(ctx.cote) == 0 else "Extérieur"), R.TURQUOISE, "CompteRenduLieu"])
	if ctx.report.get("weather") is String and not str(ctx.report.weather).is_empty(): infos.append(["cloud", "Météo", str(ctx.report.weather), R.BLEU, "CompteRenduMeteo"])
	if ctx.report.get("affluence") is int or ctx.report.get("affluence") is float: infos.append(["people", "Public", _milliers(_n(ctx.report.affluence)), R.ORANGE, "CompteRenduAffluence"])
	var yy := y + 60.0
	for info: Array in infos:
		var ligne := D.rect(fond, Rect2(c1, yy - 26, w1, 40), Charte.PANNEAU_2, 6)
		ligne.name = str(info[4])
		var ic := C.icon(str(info[0]), C.px(20), info[3])
		ligne.add_child(ic)
		D.place(ic, Rect2(12, 10, 20, 20))
		D.text(ligne, 42, 26, str(info[1]), 17, Charte.IVOIRE_2, 600, 110)
		D.text(ligne, 150, 26, str(info[2]), 18, Charte.IVOIRE, 700, w1 - 160).name = str(info[4]) + "Valeur"
		yy += 44.0
	var hdm: Variant = ctx.dernier.get("hommeDuMatch")
	yy += 12.0
	_titre(fond, c1, yy, "HOMME DU MATCH", "star", R.ORANGE)
	if hdm is Dictionary:
		var id := str(hdm.get("id", ""))
		var camp := 0 if _n(hdm.get("club")) == _n(ctx.report.teams[0].get("id")) else 1
		var joueur := _joueur(ctx, id, str(hdm.get("nom", "")))
		_portrait(fond, ctx, Rect2(c1, yy + 20, 92, 92), joueur, _couleur_camp(ctx, camp))
		_nom_joueur(fond, ctx, id, str(hdm.get("nom", "")), Rect2(c1 + 106, yy + 24, minf(R.largeur(str(hdm.get("nom", "")), 22) + 12, w1 - 106 - 46 - _place_info(ctx, id)), 34), 22, Charte.IVOIRE, "CompteRenduHdm")
		var mini := G.crest(ctx.clubs[camp], C.px(26))
		fond.add_child(mini)
		D.place(mini, Rect2(c1 + w1 - 40, yy + 28, 26, 26))
		_note(fond, Rect2(c1 + 106, yy + 66, 58, 30), hdm.get("note"))
		var x := c1 + 106 + (68.0 if hdm.get("note") != null else 0.0)
		for fait: Array in [[_n(hdm.get("essais")), "ess.", NOUS], [_n(hdm.get("plaquages")), "plaq.", R.VIOLET], [_n(hdm.get("metres")), "m", R.BLEU]]:
			var t := "%d %s" % [fait[0], fait[1]]
			D.text(fond, x, yy + 89, t, 18, fait[2], 800, R.largeur(t, 18, 800) + 4)
			x += R.largeur(t, 18, 800) + 16

## 2. Stats en barres miroir : domicile à gauche, extérieur à droite, part de chacun depuis le centre.
static func _colonne_stats(fond: Control, ctx: Dictionary, stats: Array, c2: float, w2: float, y: float) -> void:
	_titre(fond, c2, y + 22, "STATS DU MATCH", "target", Charte.IVOIRE_2)
	for camp in 2:
		var p := R.pastille(fond, c2 + (230.0 if camp == 0 else w2 - 120.0), y + 22, G.club_abbr(ctx.clubs[camp]), _couleur_camp(ctx, camp), "", "CompteRenduLegende%d" % camp, 16)
		if camp == 1: p.position.x = C.px(c2 + w2) - p.size.x
	var ys := y + 66.0
	var mi := w2 / 2.0
	var trou := 92.0
	var demi := w2 / 2.0 - trou - 70.0
	for i in stats.size():
		var l: Array = stats[i]
		var total := float(l[1] + l[2])
		var ligne := D.rect(fond, Rect2(c2, ys - 14, w2, 32), Color.TRANSPARENT, 6)
		ligne.name = "CompteRenduStat%d" % i
		_survol(ligne)
		D.text(ligne, mi, 20, str(l[0]), 15, Charte.IVOIRE_2, 600, trou * 2 - 8, HORIZONTAL_ALIGNMENT_CENTER)
		for camp in 2:
			var bx := mi - trou - demi if camp == 0 else mi + trou
			D.rect(ligne, Rect2(bx, 8, demi, 14), Charte.PANNEAU_3, 7)
			var part := (float(l[1 + camp]) / total) if total > 0 else 0.0
			var w := demi * part
			if w > 2: D.rect(ligne, Rect2(mi - trou - w if camp == 0 else mi + trou, 8, w, 14), _couleur_camp(ctx, camp), 7)
			var gagne: bool = l[1 + camp] > l[2 - camp] if l[0] != "Pénalités concédées" else l[1 + camp] < l[2 - camp]
			D.text(ligne, 4.0 if camp == 0 else w2 - 4.0, 22, str(l[3 + camp]), 20, _couleur_camp(ctx, camp) if gagne else Charte.IVOIRE, 800, 64, HORIZONTAL_ALIGNMENT_LEFT if camp == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
		ys += 38.0

## 3. Marqueurs : par équipe, minute, nom, origine de l'essai.
static func _colonne_essais(fond: Control, ctx: Dictionary, c3: float, w3: float, y: float) -> void:
	_titre(fond, c3, y + 22, "ESSAIS", "ball", Charte.IVOIRE_2)
	var ye := y + 44.0
	for camp in 2:
		var e := G.crest(ctx.clubs[camp], C.px(28))
		fond.add_child(e)
		D.place(e, Rect2(c3, ye, 28, 28))
		D.text(fond, c3 + 38, ye + 21, G.club_name(ctx.clubs[camp]), 19, _couleur_camp(ctx, camp), 800, w3 - 40)
		ye += 40.0
		var n := 0
		for essai: Variant in ctx.essais:
			if not essai is Dictionary or _n(essai.get("side")) != camp: continue
			var ligne := D.rect(fond, Rect2(c3, ye, w3, _hl()), Color.TRANSPARENT, 6)
			ligne.name = "CompteRenduEssai%d_%d" % [camp, n]
			load("res://ui/survol_ligne.gd").rayer_ligne(ligne, n)
			_survol(ligne)
			D.text(ligne, 10, _hl() * .69, "%d'" % _n(essai.get("minute")), 19, _couleur_camp(ctx, camp), 800, 46)
			var nom := auteur(essai)
			var o := _origine(essai)
			var penalite: bool = essai.get("penalite", false) == true
			var po := R.pastille(ligne, 0, _hl() * .67, str(o[0]), R.TURQUOISE if o[1] != "ball" else Charte.IVOIRE_2, str(o[1]), "", 15)
			po.position.x = C.px(w3 - 8) - po.size.x
			# Le nom s'arrête avant la pastille d'origine, la place du (i) comprise.
			var libre := po.position.x / C.density - 56.0 - 6.0 - _place_info(ctx, str(essai.get("id", "")))
			# Nom trop long pour la place avant la pastille d'origine : l'initiale du prénom (« T. TURNBULL »), jamais un nom coupé.
			if not penalite and R.largeur(nom, 18) + 12 > libre and nom.contains(" "): nom = nom.left(1) + ". " + nom.substr(nom.find(" ") + 1)
			# Encore trop long (petite fenêtre) : la pastille d'origine ne garde que son pictogramme (le mot reste en infobulle) et rend sa place au nom.
			if R.largeur(nom, 18) + 12 > libre:
				po.free()
				po = R.pastille(ligne, 0, _hl() * .67, "", R.TURQUOISE if o[1] != "ball" else Charte.IVOIRE_2, str(o[1]), "", 15)
				po.position.x = C.px(w3 - 8) - po.size.x
				po.tooltip_text = str(o[0])
				po.mouse_filter = Control.MOUSE_FILTER_PASS
				libre = po.position.x / C.density - 56.0 - 6.0 - _place_info(ctx, str(essai.get("id", "")))
			_nom_joueur(ligne, ctx, str(essai.get("id", "")), nom, Rect2(56, 2.0 if _hl() <= 36.0 else 0.0, minf(R.largeur(nom, 18) + 12, maxf(40.0, libre)), 32.0 if _hl() <= 36.0 else _hl()), 18, Charte.IVOIRE, "CompteRenduMarqueur%d_%d" % [camp, n])
			ye += _hl() + 2.0
			n += 1
		if n == 0:
			D.text(fond, c3 + 10, ye + 22, "—", 19, Charte.IVOIRE_2, 700, 40)
			ye += 38.0
		ye += 14.0

## Survol d'une ligne (grammaire de l'Effectif) : la ligne se démarque sous la souris, sans changer d'écran.
static func _survol(ligne: Panel) -> void:
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := (ligne.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	var base := style.bg_color
	ligne.add_theme_stylebox_override("panel", style)
	ligne.mouse_entered.connect(func(): style.bg_color = Charte.SELECTION)
	ligne.mouse_exited.connect(func(): style.bg_color = base)
