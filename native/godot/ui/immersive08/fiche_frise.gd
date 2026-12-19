extends RefCounted
## Fiche joueur › onglet « Parcours » › « Carrière au club » (19/12/2026) : la frise datée du joueur, assemblée par le moteur
## (`model.parcoursClub[id]`, native/engine/parcours-joueur.cjs : arrivée, débuts, saisons jouées, capitaine, titres,
## blessures et retours, prolongations, prêts). Trois présentations proposées à Léo (A frise horizontale, B liste datée, C cartes
## par saison) ; `VARIANTE` porte celle de la page, `CD_PARCOURS_VARIANTE` la force pour les captures.
## Aucune phrase, aucune infobulle, aucune seconde note : le Niveau passe par la connaissance du staff (lettre, ou rien pour un
## joueur jamais observé) et ne paraît que comme « Palier » quand la lettre monte. Joueur sans fait : rien n'est dessiné.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Notation = preload("res://ui/notation_staff.gd")

const VARIANTE := "A"
const LARGEUR := 2248.0
const HAUT_TITRE := 76.0
const MAX_SAISONS_A := 8
const COLONNES_C := 4
const HAUT_CARTE_C := 330.0

static func variante() -> String:
	var v := OS.get_environment("CD_PARCOURS_VARIANTE").to_upper()
	return v if v in ["A", "B", "C"] else VARIANTE

## Faits bruts du joueur : [[saison, semaine|-1, genre, a, b, c, d]].
static func faits(app: Control, id: String) -> Array:
	var v: Variant = app.model.get("parcoursClub", {})
	var l: Variant = v.get(id, []) if v is Dictionary else []
	return l if l is Array else []

## Lignes montrées : {saison, semaine, genre, texte, ton ("or" | "bon" | "mal" | "norm"), note (lettre ou {})}, dans l'ordre
## du moteur, plus un « Palier » chaque fois que la lettre du staff monte. Une ligne de bilan porte matchs/essais/minutes.
static func lignes(app: Control, player: Dictionary) -> Array[Dictionary]:
	var sortie: Array[Dictionary] = []
	var meilleur := -1.0
	for f: Variant in faits(app, str(player.get("id", ""))):
		if not (f is Array) or f.size() < 7: continue
		var genre := str(f[2])
		var ligne := {"saison": int(f[0]), "semaine": int(f[1]), "genre": genre, "texte": "", "ton": "norm", "note": {}}
		match genre:
			"arrivee":
				ligne.texte = "Formé au club" if str(f[3]) == "formation" else "Arrivée"
				ligne.ton = "or" if str(f[3]) == "formation" else "norm"
			"debut":
				ligne.texte = {1: "Première convocation", 2: "Première titularisation", 3: "Premier essai"}.get(int(f[3]), "")
				ligne.ton = "or"
			"bilan":
				var morceaux: Array[String] = []
				if f[3] != null: morceaux.append("%d match%s" % [int(f[3]), "s" if int(f[3]) > 1 else ""])
				if f[4] != null: morceaux.append("%d essai%s" % [int(f[4]), "s" if int(f[4]) > 1 else ""])
				ligne.court = " · ".join(morceaux) if not morceaux.is_empty() else "%s min" % G.n(int(f[5]))
				morceaux.append("%s min" % G.n(int(f[5])))
				ligne.texte = " · ".join(morceaux)
				ligne.matchs = -1 if f[3] == null else int(f[3])
				ligne.essais = -1 if f[4] == null else int(f[4])
				ligne.minutes = int(f[5])
			"capitaine": ligne.texte = "Capitaine"; ligne.ton = "or"
			"titre": ligne.texte = "Titre" if int(f[3]) < 2 else "Titre × %d" % int(f[3]); ligne.ton = "or"
			"blessure": ligne.texte = "Blessé · %d sem." % int(f[3]); ligne.ton = "mal"
			"retour": ligne.texte = "Retour"; ligne.ton = "bon"
			"prolongation": ligne.texte = "Prolongé · " + G.season_label(int(f[3]))
			"pret": ligne.texte = "Prêté"
			"finpret": ligne.texte = "Retour de prêt"; ligne.ton = "bon"
			"depart": ligne.texte = "Départ"
			_: continue
		if ligne.texte.is_empty(): continue
		sortie.append(ligne)
		# Niveau connu à cet instant (arrivée, premières, fin de saison) → lettre du staff ; une lettre qui monte = un palier.
		var niveau: Variant = f[4] if genre in ["arrivee", "debut"] else f[6] if genre == "bilan" else null
		if niveau == null: continue
		var lettre := Notation.lettre_passee(app.model, player, niveau, true)
		var rang := Notation.rang_lettre(lettre)
		if rang < 0.0: continue
		if meilleur >= 0.0 and rang > meilleur + 0.5:
			sortie.append({"saison": int(f[0]), "semaine": int(f[1]), "genre": "palier", "texte": "Palier", "ton": "bon", "note": lettre})
		meilleur = maxf(meilleur, rang)
	return sortie

static func saisons(liste: Array[Dictionary]) -> Array[int]:
	var s: Array[int] = []
	for l: Dictionary in liste:
		if not s.has(int(l.saison)): s.append(int(l.saison))
	return s

static func _couleur(ton: String) -> Color:
	return Charte.OR if ton == "or" else Charte.GAIN if ton == "bon" else Charte.PERTE if ton == "mal" else Charte.IVOIRE

static func _label(parent: Node, x: float, baseline: float, texte: String, taille: int, couleur: Color, poids: int, largeur: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, baseline, texte, taille, couleur, poids, largeur, align)
	l.tooltip_text = ""
	return l

static func _date(l: Dictionary) -> String:
	return "S%d" % (int(l.semaine) + 1) if int(l.semaine) >= 0 else ""

static func _evenements(liste: Array[Dictionary], saison: int) -> Array[Dictionary]:
	return liste.filter(func(l: Dictionary) -> bool: return int(l.saison) == saison and l.genre != "bilan")

static func _bilan(liste: Array[Dictionary], saison: int) -> Dictionary:
	for l: Dictionary in liste:
		if int(l.saison) == saison and l.genre == "bilan": return l
	return {}

## Hauteur de la frise (marge du bas comprise) pour la variante montrée.
static func hauteur(app: Control, player: Dictionary) -> float:
	var liste := lignes(app, player)
	if liste.is_empty(): return 0.0
	var s := saisons(liste)
	match variante():
		"B": return HAUT_TITRE + 30.0 + 62.0 * float(liste.size() + s.size()) + 40.0
		"C": return HAUT_TITRE + 30.0 + (HAUT_CARTE_C + 24.0) * float(ceili(float(s.size()) / float(COLONNES_C))) + 10.0
		_:
			var pic := 0
			for x: int in s.slice(maxi(0, s.size() - MAX_SAISONS_A)): pic = maxi(pic, _evenements(liste, x).size())
			return HAUT_TITRE + 30.0 + 150.0 + 46.0 * float(pic) + 60.0

## Pose le panneau « Carrière au club » à `y` ; rend sa hauteur (0 si le joueur n'a aucun fait).
static func construire(page: Control, app: Control, player: Dictionary, y: float) -> float:
	var liste := lignes(app, player)
	if liste.is_empty(): return 0.0
	var h := hauteur(app, player)
	var panneau := D.panel(page, Rect2(0, y, LARGEUR, h), "Carrière au club", "trophy", "", "PlayerFrise")
	panneau.set_meta("variante", variante())
	match variante():
		"B": _liste(panneau, liste)
		"C": _cartes(panneau, liste)
		_: _horizontale(panneau, liste)
	_sans_infobulle(panneau)
	return h

static func _sans_infobulle(racine: Node) -> void:
	if racine is Control: (racine as Control).tooltip_text = ""
	for c: Node in racine.find_children("*", "Control", true, false): (c as Control).tooltip_text = ""

static func _puce(parent: Node, centre: Vector2, ton: String, nom: String = "") -> void:
	D.rect(parent, Rect2(centre.x - 15, centre.y - 15, 30, 30), Charte.PANNEAU, 15)
	var p := D.rect(parent, Rect2(centre.x - 10, centre.y - 10, 20, 20), _couleur(ton), 10)
	if not nom.is_empty(): p.name = nom

static func _note(parent: Node, x: float, centre_y: float, l: Dictionary, nom: String) -> void:
	if int(l.get("note", {}).get("bas", -1)) >= 0: Notation.pastille_note(parent, x, centre_y, l.note, 40.0, nom)

# --- A : frise horizontale, une colonne par saison (les huit dernières) -------------------------------------------------
static func _horizontale(panneau: Panel, liste: Array[Dictionary]) -> void:
	var toutes := saisons(liste)
	var vues: Array = toutes.slice(maxi(0, toutes.size() - MAX_SAISONS_A))
	var pas := (LARGEUR - 80.0) / float(maxi(1, vues.size()))
	var ligne_y := HAUT_TITRE + 60.0
	D.rect(panneau, Rect2(40, ligne_y - 4, LARGEUR - 80, 8), Charte.PANNEAU_3, 4)
	for i in vues.size():
		var saison := int(vues[i])
		var x := 40.0 + pas * float(i)
		var cx := x + 26.0
		D.rect(panneau, Rect2(x, ligne_y - 4, 4, 28), Charte.FILET)
		_label(panneau, x + 18.0, ligne_y + 60.0, G.season_label(saison), 30, Charte.IVOIRE, 700, pas - 30.0).name = "FriseSaison%d" % saison
		var bilan := _bilan(liste, saison)
		var y := ligne_y + 116.0
		if not bilan.is_empty():
			_label(panneau, x + 18.0, y, str(bilan.court), 24, Charte.IVOIRE_2, 500, pas - 30.0).name = "FriseBilan%d" % saison
			y += 46.0
		for e: Dictionary in _evenements(liste, saison):
			_puce(panneau, Vector2(x + 28.0, y - 9.0), str(e.ton), "FrisePoint")
			var n := _label(panneau, x + 56.0, y, str(e.texte), 24, _couleur(str(e.ton)) if e.ton != "norm" else Charte.IVOIRE, 600, pas - (110.0 if int(e.get("note", {}).get("bas", -1)) >= 0 else 70.0))
			n.name = "FriseFait"
			_note(panneau, x + pas - 66.0, y - 9.0, e, "FrisePalier")
			y += 46.0
		cx = cx

# --- B : liste datée, une ligne par fait, saison en tête ---------------------------------------------------------------
static func _liste(panneau: Panel, liste: Array[Dictionary]) -> void:
	var y := HAUT_TITRE + 60.0
	D.rect(panneau, Rect2(318, y - 24, 4, 62.0 * float(liste.size() + saisons(liste).size()) - 20.0), Charte.PANNEAU_3, 2)
	var derniere := -1
	for l: Dictionary in liste:
		if int(l.saison) != derniere:
			derniere = int(l.saison)
			_label(panneau, 40, y + 10.0, G.season_label(derniere), 30, Charte.IVOIRE, 700, 260).name = "FriseSaison%d" % derniere
			y += 62.0
		if l.genre == "bilan":
			_label(panneau, 360, y, str(l.texte), 26, Charte.IVOIRE_2, 500, 1500).name = "FriseBilan%d" % int(l.saison)
		else:
			_label(panneau, 40, y, _date(l), 24, Charte.IVOIRE_3, 500, 240)
			_puce(panneau, Vector2(320, y - 9.0), str(l.ton), "FrisePoint")
			_label(panneau, 360, y, str(l.texte), 28, _couleur(str(l.ton)) if l.ton != "norm" else Charte.IVOIRE, 600, 900).name = "FriseFait"
			_note(panneau, 1280, y - 9.0, l, "FrisePalier")
		y += 62.0

# --- C : une carte par saison, chiffres en grand, faits en pastilles ----------------------------------------------------
static func _cartes(panneau: Panel, liste: Array[Dictionary]) -> void:
	var toutes := saisons(liste)
	var largeur := (LARGEUR - 80.0 - 24.0 * float(COLONNES_C - 1)) / float(COLONNES_C)
	for i in toutes.size():
		var saison := toutes[i]
		var cx := 40.0 + float(i % COLONNES_C) * (largeur + 24.0)
		var cy := HAUT_TITRE + 30.0 + float(i / COLONNES_C) * (HAUT_CARTE_C + 24.0)
		var carte := D.rect(panneau, Rect2(cx, cy, largeur, HAUT_CARTE_C), Charte.PANNEAU_2, 16)
		carte.name = "FriseCarte%d" % saison
		_label(carte, 28, 56, G.season_label(saison), 30, Charte.IVOIRE, 700, largeur - 56.0)
		var bilan := _bilan(liste, saison)
		if not bilan.is_empty():
			var colonnes: Array = []
			if int(bilan.matchs) >= 0: colonnes.append([str(bilan.matchs), "Matchs"])
			if int(bilan.essais) >= 0: colonnes.append([str(bilan.essais), "Essais"])
			colonnes.append([G.n(int(bilan.minutes)), "Min"])
			var w := (largeur - 56.0) / float(colonnes.size())
			for k in colonnes.size():
				_label(carte, 28.0 + w * float(k), 150, str(colonnes[k][0]), 56, Charte.IVOIRE, 600, w - 8.0)
				_label(carte, 28.0 + w * float(k), 188, str(colonnes[k][1]).to_upper(), 22, Charte.IVOIRE_3, 600, w - 8.0)
		var x := 28.0
		var y := 250.0
		for e: Dictionary in _evenements(liste, saison):
			var police := C.font(600)
			var taille := maxi(C.plancher, C.px(22))
			var l_texte := int(police.get_string_size(str(e.texte), HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x / C.density) + 30
			var l_note := 44 if int(e.get("note", {}).get("bas", -1)) >= 0 else 0
			var l_pastille := float(l_texte + l_note)
			if x + l_pastille > largeur - 28.0 and x > 28.0:
				x = 28.0
				y += 44.0
			var fond := D.rect(carte, Rect2(x, y - 30.0, l_pastille, 38.0), Charte.PANNEAU_3, 19)
			fond.name = "FriseFait"
			_label(fond, 15, 27, str(e.texte), 22, _couleur(str(e.ton)) if e.ton != "norm" else Charte.IVOIRE, 600, l_pastille - 20.0 - float(l_note))
			if l_note > 0: _note(fond, l_pastille - 38.0, 19.0, e, "FrisePalier")
			x += l_pastille + 10.0
