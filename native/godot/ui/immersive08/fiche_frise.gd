extends RefCounted
## Fiche joueur › onglet « Parcours » › « Carrière au club » (19/12/2026) : la frise datée du joueur, assemblée par le moteur
## (`model.parcoursClub[id]`, native/engine/parcours-joueur.cjs). Trois structures proposées (cadrage DA du 19/12,
## direction-artistique/addictif/parcours-joueur.md) : A tableau-chronologie (une ligne par saison : club, matchs, essais,
## minutes, lettre, faits), B frise horizontale (courbe de la lettre du staff au-dessus, faits en pastilles), C cartes de saison
## (écusson, chiffres, lettre, faits). `VARIANTE` porte celle de la page, `CD_PARCOURS_VARIANTE` la force pour les captures.
## Aucune phrase, aucune infobulle, jamais de chiffre de Niveau : une seule note, la lettre du staff (rien pour un joueur jamais
## observé). Joueur sans fait : rien ; une arrivée sans saison jouée : une ligne « Arrivé · saison » avec l'écusson.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Notation = preload("res://ui/notation_staff.gd")

const VARIANTE := "A"
const LARGEUR := 2248.0
const HAUT_TITRE := 76.0
const MAX_SAISONS_B := 8
const COLONNES_C := 4
const HAUT_CARTE_C := 340.0
const HAUT_LIGNE := 76.0
const HAUT_PUCE := 44.0
const ICONES := {"arrivee": "arrow", "debut": "ball", "capitaine": "star", "titre": "trophy", "blessure": "cross", "retour": "check",
	"prolongation": "renew", "pret": "plane", "finpret": "home", "palier": "rating", "depart": "exit"}

static func variante() -> String:
	var v := OS.get_environment("CD_PARCOURS_VARIANTE").to_upper()
	return v if v in ["A", "B", "C"] else VARIANTE

## Faits bruts du joueur : [[saison, semaine|-1, genre, a, b, c, d]].
static func faits(app: Control, id: String) -> Array:
	var v: Variant = app.model.get("parcoursClub", {})
	var l: Variant = v.get(id, []) if v is Dictionary else []
	return l if l is Array else []

## Lignes montrées : {saison, semaine, genre, texte, ton ("or" | "bon" | "mal" | "norm"), note (lettre ou {})}, dans l'ordre
## du moteur, plus un « Palier » chaque fois que la lettre du staff monte. Une ligne de bilan porte matchs/essais/minutes/lettre.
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
				ligne.texte = "bilan"
				ligne.matchs = -1 if f[3] == null else int(f[3])
				ligne.essais = -1 if f[4] == null else int(f[4])
				ligne.minutes = int(f[5])
				if f[6] != null:
					var lb := Notation.lettre_passee(app.model, player, f[6], true)
					if int(lb.get("bas", -1)) >= 0: ligne.note = lb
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

static func _evenements(liste: Array[Dictionary], saison: int) -> Array[Dictionary]:
	return liste.filter(func(l: Dictionary) -> bool: return int(l.saison) == saison and l.genre != "bilan")

static func _bilan(liste: Array[Dictionary], saison: int) -> Dictionary:
	for l: Dictionary in liste:
		if int(l.saison) == saison and l.genre == "bilan": return l
	return {}

## Joueur arrivé sans aucune saison jouée connue : une seule ligne.
static func _vide(liste: Array[Dictionary]) -> bool:
	return saisons(liste).size() == 1 and _bilan(liste, int(liste[0].saison)).is_empty()

static func _largeur_texte(texte: String, taille: int) -> float:
	return C.font(600).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

static func _club(app: Control) -> Dictionary:
	var c: Variant = app.model.get("club", {})
	return c if c is Dictionary else {}

static func _ouvrir_club(app: Control, club: Dictionary) -> void:
	if club.has("id"): app.navigation_controller.open_entity({"kind": "club", "id": int(club.id)})

## Écusson du club du joueur + nom, cliquable vers la fiche du club ; rend la largeur prise.
static func _club_cellule(parent: Node, app: Control, x: float, centre_y: float, taille: float, corps: int, largeur_nom: float) -> void:
	var club := _club(app)
	var bouton := Button.new()
	bouton.name = "FriseClub"
	bouton.flat = true
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.tooltip_text = ""
	bouton.pressed.connect(_ouvrir_club.bind(app, club))
	parent.add_child(bouton)
	D.place(bouton, Rect2(x - 6.0, centre_y - taille / 2.0 - 6.0, taille + largeur_nom + 24.0, taille + 12.0))
	var blason := G.crest(club, C.px(taille))
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(blason)
	D.place(blason, Rect2(x, centre_y - taille / 2.0, taille, taille))
	var nom := _label(parent, x + taille + 16.0, centre_y + float(corps) * 0.35, str(club.get("name", "—")), corps, Charte.IVOIRE, 600, largeur_nom)
	nom.mouse_filter = Control.MOUSE_FILTER_IGNORE

## Pastille de fait : icône + texte (+ lettre pour un palier), sur PANNEAU_3. Rend la largeur.
static func _puce_fait(parent: Node, x: float, centre_y: float, e: Dictionary, fond: Color = Charte.PANNEAU_3) -> float:
	var couleur := _couleur(str(e.ton))
	var avec_note := int(e.get("note", {}).get("bas", -1)) >= 0
	var l_texte := _largeur_texte(str(e.texte), 24)
	var largeur := 20.0 + 28.0 + 10.0 + l_texte + 18.0 + (46.0 if avec_note else 0.0)
	var fond_r := D.rect(parent, Rect2(x, centre_y - HAUT_PUCE / 2.0, largeur, HAUT_PUCE), fond, int(HAUT_PUCE / 2.0))
	fond_r.name = "FriseFait"
	var icone := C.icon(str(ICONES.get(str(e.genre), "check")), 28, couleur)
	fond_r.add_child(icone)
	D.place(icone, Rect2(16, HAUT_PUCE / 2.0 - 14.0, 28, 28))
	_label(fond_r, 54, HAUT_PUCE / 2.0 + 8.0, str(e.texte), 24, couleur, 600, l_texte + 12.0)
	if avec_note: Notation.pastille_note(fond_r, largeur - 46.0, HAUT_PUCE / 2.0, e.note, 34.0, "FrisePalier")
	return largeur

## Pastilles de faits d'une saison, sur une ou plusieurs lignes dans [x, x + largeur] ; rend la hauteur utilisée.
static func _puces(parent: Node, x: float, y: float, largeur: float, liste: Array[Dictionary], pas_y: float = 54.0) -> float:
	var cx := x
	var cy := y
	for e: Dictionary in liste:
		var w := 20.0 + 28.0 + 10.0 + _largeur_texte(str(e.texte), 24) + 18.0 + (46.0 if int(e.get("note", {}).get("bas", -1)) >= 0 else 0.0)
		if cx + w > x + largeur and cx > x:
			cx = x
			cy += pas_y
		_puce_fait(parent, cx, cy, e)
		cx += w + 10.0
	return cy - y + pas_y

static func _lettre(parent: Node, x: float, centre_y: float, l: Dictionary, taille: float) -> void:
	if int(l.get("bas", -1)) >= 0: Notation.pastille_note(parent, x, centre_y, l, taille, "FriseNote")

## Hauteur de la frise (marge du bas comprise) pour la variante montrée.
static func hauteur(app: Control, player: Dictionary) -> float:
	var liste := lignes(app, player)
	if liste.is_empty(): return 0.0
	var s := saisons(liste)
	if _vide(liste): return HAUT_TITRE + 30.0 + HAUT_LIGNE + 40.0
	match variante():
		"B": return HAUT_TITRE + 30.0 + 320.0 + 70.0 + 56.0 * float(_pic_evenements(liste, s)) + 40.0
		"C": return HAUT_TITRE + 30.0 + (HAUT_CARTE_C + 24.0) * float(ceili(float(s.size()) / float(COLONNES_C))) + 10.0
		_: return HAUT_TITRE + 30.0 + 56.0 + (HAUT_LIGNE + 6.0) * float(s.size()) + 30.0

static func _pic_evenements(liste: Array[Dictionary], s: Array[int]) -> int:
	var pic := 0
	for x: int in s.slice(maxi(0, s.size() - MAX_SAISONS_B)): pic = maxi(pic, _evenements(liste, x).size())
	return pic

## Pose le panneau « Carrière au club » à `y` ; rend sa hauteur (0 si le joueur n'a aucun fait).
static func construire(page: Control, app: Control, player: Dictionary, y: float) -> float:
	var liste := lignes(app, player)
	if liste.is_empty(): return 0.0
	var h := hauteur(app, player)
	var panneau := D.panel(page, Rect2(0, y, LARGEUR, h), "Carrière au club", "trophy", "", "PlayerFrise")
	panneau.set_meta("variante", variante())
	if _vide(liste): _ligne_unique(panneau, app, liste)
	else:
		match variante():
			"B": _courbe(panneau, app, liste)
			"C": _cartes(panneau, app, liste)
			_: _tableau(panneau, app, liste)
	_sans_infobulle(panneau)
	return h

static func _sans_infobulle(racine: Node) -> void:
	if racine is Control: (racine as Control).tooltip_text = ""
	for c: Node in racine.find_children("*", "Control", true, false): (c as Control).tooltip_text = ""

static func _ligne_unique(panneau: Panel, app: Control, liste: Array[Dictionary]) -> void:
	var cy := HAUT_TITRE + 30.0 + HAUT_LIGNE / 2.0
	_club_cellule(panneau, app, 40, cy, 52.0, 30, 520.0)
	var arrivee: Dictionary = liste[0]
	_label(panneau, 700, cy + 11.0, "Arrivé · " + G.season_label(int(arrivee.saison)), 32, Charte.IVOIRE, 700, 500).name = "FriseSaison%d" % int(arrivee.saison)
	_puces(panneau, 1200, cy, 1000.0, _evenements(liste, int(arrivee.saison)).slice(1))

# --- A : tableau-chronologie --------------------------------------------------------------------------------------------
const COL_A := {"saison": 40.0, "club": 260.0, "matchs": 800.0, "essais": 960.0, "min": 1120.0, "niveau": 1290.0, "faits": 1420.0}

static func _tableau(panneau: Panel, app: Control, liste: Array[Dictionary]) -> void:
	var y := HAUT_TITRE + 30.0
	for cle: String in ["saison", "club", "matchs", "essais", "min", "niveau", "faits"]:
		_label(panneau, COL_A[cle], y + 30.0, {"saison": "SAISON", "club": "CLUB", "matchs": "MATCHS", "essais": "ESSAIS", "min": "MIN", "niveau": "NIVEAU", "faits": "FAITS"}[cle], 22, Charte.IVOIRE_3, 600, 300)
	y += 56.0
	var toutes := saisons(liste)
	for i in toutes.size():
		var saison := toutes[i]
		var ligne := Button.new()
		ligne.name = "FriseLigne%d" % saison
		ligne.flat = true
		ligne.focus_mode = Control.FOCUS_NONE
		ligne.tooltip_text = ""
		var survol := StyleBoxFlat.new()
		survol.bg_color = Charte.PANNEAU_2
		survol.set_corner_radius_all(maxi(3, C.px(12)))
		ligne.add_theme_stylebox_override("hover", survol)
		ligne.add_theme_stylebox_override("pressed", survol)
		ligne.pressed.connect(_ouvrir_club.bind(app, _club(app)))
		panneau.add_child(ligne)
		D.place(ligne, Rect2(20, y, LARGEUR - 40.0, HAUT_LIGNE))
		var cy := y + HAUT_LIGNE / 2.0
		if i % 2 == 1: D.rect(panneau, Rect2(20, y, LARGEUR - 40.0, HAUT_LIGNE), Color(Charte.CREME, 0.03), 12).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bilan := _bilan(liste, saison)
		_label(panneau, COL_A.saison, cy + 11.0, G.season_label(saison), 32, Charte.IVOIRE, 700, 210).name = "FriseSaison%d" % saison
		_club_cellule(panneau, app, COL_A.club, cy, 46.0, 28, 400.0)
		if not bilan.is_empty():
			_label(panneau, COL_A.matchs, cy + 11.0, str(bilan.matchs) if int(bilan.matchs) >= 0 else "—", 32, Charte.IVOIRE, 600, 130).name = "FriseBilan%d" % saison
			_label(panneau, COL_A.essais, cy + 11.0, str(bilan.essais) if int(bilan.essais) >= 0 else "—", 32, Charte.IVOIRE, 600, 130)
			_label(panneau, COL_A.min, cy + 11.0, G.n(int(bilan.minutes)), 32, Charte.IVOIRE, 600, 150)
			_lettre(panneau, COL_A.niveau, cy, bilan.note, 46.0)
		_puces(panneau, COL_A.faits, cy, LARGEUR - COL_A.faits - 40.0, _evenements(liste, saison))
		y += HAUT_LIGNE + 6.0

# --- B : frise horizontale, courbe de la lettre au-dessus, faits en pastilles dessous ---------------------------------------
static func _courbe(panneau: Panel, app: Control, liste: Array[Dictionary]) -> void:
	var toutes := saisons(liste)
	var vues: Array = toutes.slice(maxi(0, toutes.size() - MAX_SAISONS_B))
	var pas := (LARGEUR - 80.0) / float(maxi(1, vues.size()))
	var haut_courbe := HAUT_TITRE + 30.0
	var bas_courbe := haut_courbe + 230.0
	var points: PackedVector2Array = PackedVector2Array()
	var rangs: Array = []
	var mini := 99.0
	var maxi_r := 0.0
	for s: Variant in vues:
		var rg := Notation.rang_lettre(_bilan(liste, int(s)).get("note", {}))
		rangs.append(rg)
		if rg >= 0.0: mini = minf(mini, rg); maxi_r = maxf(maxi_r, rg)
	var etendue := maxf(2.0, maxi_r - mini)
	for k in vues.size():
		var cx := 40.0 + pas * (float(k) + 0.5)
		if float(rangs[k]) >= 0.0:
			points.append(Vector2(cx, bas_courbe - 20.0 - (float(rangs[k]) - mini) / etendue * (bas_courbe - haut_courbe - 70.0)))
		else: points.append(Vector2(-1, -1))
	var trace := Line2D.new()
	trace.width = 4.0 * C.density
	trace.default_color = Charte.IVOIRE_3
	trace.antialiased = true
	panneau.add_child(trace)
	for p: Vector2 in points:
		if p.x >= 0.0: trace.add_point(p * C.density)
	for k in vues.size():
		if points[k].x < 0.0: continue
		var b := _bilan(liste, int(vues[k]))
		Notation.pastille_note(panneau, points[k].x - 23.0, points[k].y, b.note, 46.0, "FriseNote")
	D.rect(panneau, Rect2(40, bas_courbe + 20.0, LARGEUR - 80.0, 4), Charte.PANNEAU_3, 2)
	for k in vues.size():
		var x := 40.0 + pas * float(k)
		var saison := int(vues[k])
		D.rect(panneau, Rect2(x, bas_courbe + 16.0, 3, 52), Charte.FILET)
		_label(panneau, x + 16.0, bas_courbe + 60.0, G.season_label(saison), 30, Charte.IVOIRE, 700, pas - 24.0).name = "FriseSaison%d" % saison
		var bilan := _bilan(liste, saison)
		var y := bas_courbe + 118.0
		if not bilan.is_empty():
			var resume := "%s m · %s e" % [str(bilan.matchs) if int(bilan.matchs) >= 0 else "—", str(bilan.essais) if int(bilan.essais) >= 0 else "—"]
			_label(panneau, x + 16.0, y, resume, 24, Charte.IVOIRE_2, 600, pas - 24.0).name = "FriseBilan%d" % saison
		y += 52.0
		for e: Dictionary in _evenements(liste, saison):
			var w := _puce_fait(panneau, x + 10.0, y, e)
			if w > pas - 16.0: pass
			y += 56.0

# --- C : cartes de saison ---------------------------------------------------------------------------------------------------
static func _cartes(panneau: Panel, app: Control, liste: Array[Dictionary]) -> void:
	var toutes := saisons(liste)
	var largeur := (LARGEUR - 80.0 - 24.0 * float(COLONNES_C - 1)) / float(COLONNES_C)
	for i in toutes.size():
		var saison := toutes[i]
		var cx := 40.0 + float(i % COLONNES_C) * (largeur + 24.0)
		var cy := HAUT_TITRE + 30.0 + float(i / COLONNES_C) * (HAUT_CARTE_C + 24.0)
		var carte := D.rect(panneau, Rect2(cx, cy, largeur, HAUT_CARTE_C), Charte.PANNEAU_2, 12)
		carte.name = "FriseCarte%d" % saison
		var bouton := Button.new()
		bouton.flat = true
		bouton.focus_mode = Control.FOCUS_NONE
		bouton.name = "FriseClub"
		bouton.pressed.connect(_ouvrir_club.bind(app, _club(app)))
		carte.add_child(bouton)
		D.place(bouton, Rect2(0, 0, largeur, 74))
		var blason := G.crest(_club(app), C.px(44))
		blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(blason)
		D.place(blason, Rect2(24, 16, 44, 44))
		_label(carte, 84, 52, G.season_label(saison), 32, Charte.IVOIRE, 700, largeur - 110.0).name = "FriseSaison%d" % saison
		var bilan := _bilan(liste, saison)
		if not bilan.is_empty():
			var colonnes: Array = []
			if int(bilan.matchs) >= 0: colonnes.append([str(bilan.matchs), "MATCHS"])
			if int(bilan.essais) >= 0: colonnes.append([str(bilan.essais), "ESSAIS"])
			colonnes.append([G.n(int(bilan.minutes)), "MIN"])
			var w := (largeur - 160.0) / float(colonnes.size())
			for k in colonnes.size():
				_label(carte, 24.0 + w * float(k), 148, str(colonnes[k][0]), 50, Charte.IVOIRE, 600, w - 8.0)
				_label(carte, 24.0 + w * float(k), 182, str(colonnes[k][1]), 22, Charte.IVOIRE_3, 600, w - 8.0)
			_lettre(carte, largeur - 96.0, 120.0, bilan.note, 68.0)
		_puces(carte, 18, 252.0, largeur - 36.0, _evenements(liste, saison), 50.0)
