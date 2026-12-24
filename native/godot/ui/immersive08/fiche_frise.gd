extends RefCounted
## Fiche joueur › onglet « Parcours » › « Carrière au club » (20/12/2026) : l'historique du joueur comme l'onglet Carrière d'un
## manager de football (choix de Léo) : un tableau, une ligne par saison (sélecteur rond, année, équipe avec écusson, infos,
## matchs, essais, plaquages, homme du match, note moyenne), une ligne « Total », la saison en cours surlignée, puis les
## statistiques de la saison choisie (par compétition pour la saison en cours, « Total club » pour les autres).
## Sources : `clubLife.matchNotes.joueurs[id]` (notes de match : saisons passées avec leur club, saison en cours) et
## `model.parcoursClub[id]` (faits du moteur, native/engine/parcours-joueur.cjs). Aucun Niveau, aucune lettre : la seule note est
## la note moyenne de match, un résultat. Colonne sans aucune donnée = colonne retirée ; rien n'est inventé (« — » sinon).
## Aucune phrase, aucune infobulle. Joueur sans fait ni match : rien ; arrivée sans match : une ligne avec l'écusson.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const NotesMatch = preload("res://ui/notes_match.gd")
const Competition = preload("res://ui/immersive08/competition_socle.gd")
const Berceau = preload("res://ui/immersive08/berceau.gd")

const LARGEUR := 2248.0
const HAUT_TITRE := 76.0
const HAUT_ENTETE := 56.0
const HAUT_LIGNE := 68.0
const HAUT_PUCE := 44.0
const HAUT_BLOC_TITRE := 64.0
const ICONES := {"arrivee": "arrow", "debut": "ball", "capitaine": "star", "titre": "trophy", "blessure": "cross", "retour": "check",
	"prolongation": "renew", "pret": "plane", "finpret": "home", "depart": "exit", "premiers": "home", "centre": "arrow"}
# Colonnes (bord droit, unités de maquette) ; une colonne sans donnée n'est pas dessinée.
const X_SEL := 40.0
const X_ANNEE := 100.0
const X_EQUIPE := 300.0
const X_INFOS := 880.0
const L_INFOS := 700.0
# Une seule grille pour le tableau et le bloc des statistiques (MIN et MÈTRES : bloc seulement).
const DROITE := {"minutes": 1440.0, "metres": 1570.0, "matchs": 1700.0, "essais": 1800.0, "plaquages": 1900.0, "hdm": 2090.0, "note": 2208.0}
const ENTETE := {"minutes": "MIN", "metres": "MÈTRES", "matchs": "MATCHS", "essais": "ESSAIS", "plaquages": "PLAQ.", "hdm": "H. DU MATCH", "note": "NOTE"}

## Faits bruts du joueur : [[saison, semaine|-1, genre, a, b, c, d]].
static func faits(app: Control, id: String) -> Array:
	var v: Variant = app.model.get("parcoursClub", {})
	var l: Variant = v.get(id, []) if v is Dictionary else []
	return l if l is Array else []

## Faits mis en mots : {saison, semaine, genre, texte, ton ("or" | "bon" | "mal" | "norm")} ; les bilans portent matchs/essais/minutes.
static func lignes(app: Control, player: Dictionary) -> Array[Dictionary]:
	var sortie: Array[Dictionary] = []
	for f: Variant in faits(app, str(player.get("id", ""))):
		if not (f is Array) or f.size() < 7: continue
		var genre := str(f[2])
		var ligne := {"saison": int(f[0]), "semaine": int(f[1]), "genre": genre, "texte": "", "ton": "norm"}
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
	# Avant le club (jeune né dans la carrière) : premiers pas au club amateur, entrée au centre (ui/immersive08/berceau.gd).
	var facts: Variant = player.get("playerFacts", {})
	if facts is Dictionary: sortie.append_array(Berceau.faits_frise(facts))
	return sortie

static func _nombre(v: Variant) -> int:
	return -1 if v == null else int(v)

## Une ligne par saison connue, de la plus ancienne à la plus récente :
## {saison, courant, club (Dictionary), matchs, essais, plaquages, metres, hdm, minutes, note (-1 : inconnue), infos [faits], competitions [lignes]}.
static func rangees(app: Control, player: Dictionary) -> Array[Dictionary]:
	var id := str(player.get("id", ""))
	var liste := lignes(app, player)
	var mn := NotesMatch.joueur(app.model, id)
	var courante := int(app.model.get("meta", {}).get("season", 1))
	var par: Dictionary = {}
	var ligne_de := func(saison: int) -> Dictionary:
		if not par.has(saison):
			par[saison] = {"saison": saison, "courant": saison == courante, "club": {}, "matchs": -1, "essais": -1, "plaquages": -1, "metres": -1,
				"hdm": -1, "minutes": -1, "note": -1.0, "infos": [] as Array[Dictionary], "competitions": []}
		return par[saison]
	for l: Dictionary in liste:
		var r: Dictionary = ligne_de.call(int(l.saison))
		if l.genre == "bilan":
			r.matchs = int(l.matchs)
			r.essais = int(l.essais)
			r.minutes = int(l.minutes)
		else:
			r.infos.append(l)
			if l.has("amateur") and r.club.is_empty(): r.club = {"amateur": str(l.amateur)}
			elif l.has("centreClub") and int(l.centreClub) >= 0 and r.club.is_empty(): r.club = Competition._target_club(app, str(int(l.centreClub)))
	var passees: Variant = mn.get("saisons", [])
	for s: Variant in passees if passees is Array else []:
		if not (s is Dictionary) or int(s.get("matchs", 0)) <= 0: continue
		var r: Dictionary = ligne_de.call(int(s.saison))
		r.matchs = int(s.matchs)
		r.essais = int(s.get("essais", 0))
		r.hdm = int(s.get("hommeDuMatch", 0))
		r.plaquages = _nombre(s.get("plaquages"))
		r.metres = _nombre(s.get("metres"))
		r.note = float(s.get("moyenne", -1.0))
		if s.get("clubId") != null: r.club = Competition._target_club(app, str(int(s.clubId)))
	if int(mn.get("matchs", 0)) > 0:
		var r: Dictionary = ligne_de.call(courante)
		r.matchs = int(mn.matchs)
		r.essais = int(mn.get("essais", 0))
		r.hdm = int(mn.get("hommeDuMatch", 0))
		r.plaquages = int(mn.get("plaquages", 0))
		r.metres = int(mn.get("metres", 0))
		r.minutes = int(mn.get("minutes", 0))
		r.note = float(mn.get("moyenne", -1.0)) if mn.get("moyenne") != null else -1.0
		r.competitions = _competitions(mn.get("historique", []))
	var sortie: Array[Dictionary] = []
	var cles: Array = par.keys()
	cles.sort()
	for k: Variant in cles:
		var r: Dictionary = par[k]
		if r.club.is_empty(): r.club = _club(app)
		sortie.append(r)
	return sortie

## Matchs de la saison en cours regroupés par compétition (ordre du premier match).
static func _competitions(historique: Variant) -> Array:
	var ordre: Array[String] = []
	var tot: Dictionary = {}
	var anciens: Array = (historique as Array).duplicate() if historique is Array else []
	anciens.reverse()
	for m: Variant in anciens:
		if not (m is Dictionary): continue
		var cle := str(m.get("competition", ""))
		if cle.is_empty(): continue
		if not tot.has(cle):
			ordre.append(cle)
			tot[cle] = {"nom": cle, "matchs": 0, "minutes": 0, "essais": 0, "plaquages": 0, "metres": 0, "hdm": 0, "somme": 0.0}
		var t: Dictionary = tot[cle]
		t.matchs += 1
		t.minutes += int(m.get("minutes", 0))
		t.essais += int(m.get("essais", 0))
		t.plaquages += int(m.get("plaquages", 0))
		t.metres += int(m.get("metres", 0))
		t.hdm += 1 if bool(m.get("hommeDuMatch", false)) else 0
		t.somme += float(m.get("note", 0.0))
	var sortie: Array = []
	for cle: String in ordre:
		var t: Dictionary = tot[cle]
		t["note"] = float(t.somme) / float(t.matchs)
		sortie.append(t)
	return sortie

static func _couleur(ton: String) -> Color:
	return Charte.OR if ton == "or" else Charte.GAIN if ton == "bon" else Charte.PERTE if ton == "mal" else Charte.IVOIRE

static func _label(parent: Node, x: float, baseline: float, texte: String, taille: int, couleur: Color, poids: int, largeur: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, baseline, texte, taille, couleur, poids, largeur, align)
	l.tooltip_text = ""
	return l

static func _largeur_texte(texte: String, taille: int) -> float:
	return C.font(600).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

static func _club(app: Control) -> Dictionary:
	var c: Variant = app.model.get("club", {})
	return c if c is Dictionary else {}

static func _ouvrir_club(app: Control, club: Dictionary) -> void:
	if club.has("id"): app.navigation_controller.open_entity({"kind": "club", "id": int(club.id)})

## Écusson + nom du club, cliquable vers sa fiche.
static func _club_cellule(parent: Node, app: Control, club: Dictionary, x: float, centre_y: float, taille: float, corps: int, largeur_nom: float) -> void:
	# Club amateur inventé (premiers pas) : écusson rond à initiales, sans lien (aucune fiche de club).
	if club.has("amateur"):
		Berceau.ecusson(parent, x, centre_y, taille, str(club.amateur))
		var amateur := _label(parent, x + taille + 16.0, centre_y + float(corps) * 0.35, str(club.amateur), corps, Charte.IVOIRE, 600, largeur_nom)
		amateur.name = "FriseAmateurNom"
		amateur.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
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
	var nom := _label(parent, x + taille + 16.0, centre_y + float(corps) * 0.35, G.club_name(club) if not club.is_empty() else "—", corps, Charte.IVOIRE, 600, largeur_nom)
	nom.mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _largeur_puce(e: Dictionary) -> float:
	return 16.0 + 26.0 + 8.0 + _largeur_texte(str(e.texte), 24) + 18.0

## Pastille de fait : icône + texte, sur PANNEAU_3. Rend la largeur.
static func _puce_fait(parent: Node, x: float, centre_y: float, e: Dictionary) -> float:
	var couleur := _couleur(str(e.ton))
	var largeur := _largeur_puce(e)
	var fond_r := D.rect(parent, Rect2(x, centre_y - HAUT_PUCE / 2.0, largeur, HAUT_PUCE), Charte.PANNEAU_3, int(HAUT_PUCE / 2.0))
	fond_r.name = "FriseFait"
	var icone := C.icon(str(ICONES.get(str(e.genre), "check")), 26, couleur)
	fond_r.add_child(icone)
	D.place(icone, Rect2(16, HAUT_PUCE / 2.0 - 13.0, 26, 26))
	_label(fond_r, 50, HAUT_PUCE / 2.0 + 9.0, str(e.texte), 24, couleur, 600, largeur)
	return largeur

## Nombre de lignes de pastilles qu'il faut pour `infos` dans `L_INFOS`.
static func _lignes_infos(infos: Array) -> int:
	var n := 1
	var cx := 0.0
	for e: Dictionary in infos:
		var w := _largeur_puce(e)
		if cx + w > L_INFOS and cx > 0.0:
			n += 1
			cx = 0.0
		cx += w + 10.0
	return n

static func _hauteur_ligne(r: Dictionary) -> float:
	return maxf(HAUT_LIGNE, float(_lignes_infos(r.infos)) * (HAUT_PUCE + 8.0) + 24.0)

static func _puces(parent: Node, x: float, y: float, largeur: float, infos: Array) -> void:
	var cx := x
	var cy := y
	for e: Dictionary in infos:
		var w := _largeur_puce(e)
		if cx + w > x + largeur and cx > x:
			cx = x
			cy += HAUT_PUCE + 8.0
		_puce_fait(parent, cx, cy, e)
		cx += w + 10.0

static func _colonne_presente(liste: Array[Dictionary], cle: String) -> bool:
	for r: Dictionary in liste:
		if (float(r[cle]) >= 0.0 if cle == "note" else int(r[cle]) >= 0): return true
	return false

## Les cinq mêmes colonnes pour tous les joueurs (« — » quand une saison ne les connaît pas) : une seule grille, comme FM.
const COLONNES := ["matchs", "essais", "plaquages", "hdm", "note"]

static func _colonnes(_liste: Array[Dictionary]) -> Array[String]:
	var s: Array[String] = []
	s.assign(COLONNES)
	return s

## Filet fin entre deux lignes : le même trait que les lignes de joueur de l'Effectif (squad_lignes.gd, `RosterFilet`).
static func _filet(parent: Node, y: float, nom: String) -> void:
	var l := D.rect(parent, Rect2(20, y, LARGEUR - 40.0, 2), Charte.FILET, 0)
	l.name = nom
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE

## Pastille de note un peu plus grande à 720p : les chiffres (6, 8) restent distincts.
static func _rect_note(droite: float, centre_y: float) -> Rect2:
	var k := 1.3 if C.density < 0.7 else 1.0
	return Rect2(droite - 84.0 * k, centre_y - 22.0 * k, 84.0 * k, 44.0 * k)

static func _densite_note() -> float:
	return clampf(C.density, 0.55, 1.1)

static func _case(parent: Node, cle: String, centre_y: float, r: Dictionary, corps: int = 30) -> void:
	var droite: float = DROITE[cle]
	if cle == "note":
		if float(r.note) >= 0.0:
			NotesMatch.pastille(parent, _rect_note(droite, centre_y), float(r.note), _densite_note()).name = "FriseNote"
		else: _label(parent, droite - 20.0, centre_y + float(corps) * 0.36, "—", corps, Charte.IVOIRE_3, 600, 110.0, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var v := int(r[cle])
	_label(parent, droite, centre_y + float(corps) * 0.36, "—" if v < 0 else G.n(v), corps, Charte.IVOIRE if v >= 0 else Charte.IVOIRE_3, 600, 120.0, HORIZONTAL_ALIGNMENT_RIGHT)

static func _total(liste: Array[Dictionary]) -> Dictionary:
	# -1 = aucune saison ne connaît cette valeur : « — », jamais un zéro inventé.
	var t := {"matchs": -1, "essais": -1, "plaquages": -1, "metres": -1, "hdm": -1, "note": -1.0, "minutes": -1}
	var somme := 0.0
	var pondere := 0
	for r: Dictionary in liste:
		for cle: String in ["matchs", "essais", "plaquages", "metres", "hdm", "minutes"]:
			if int(r[cle]) >= 0: t[cle] = maxi(0, int(t[cle])) + int(r[cle])
		if float(r.note) >= 0.0 and int(r.matchs) > 0:
			somme += float(r.note) * float(r.matchs)
			pondere += int(r.matchs)
	if pondere > 0: t.note = somme / float(pondere)
	return t

## Lignes du bloc « statistiques de la saison choisie » : une par compétition de la saison en cours (plus « Total club »), au moins une.
static func _lignes_bloc(liste: Array[Dictionary]) -> int:
	var n := 1
	for r: Dictionary in liste:
		if r.courant: n = maxi(n, r.competitions.size() + (1 if r.competitions.size() != 1 else 0))
	return n

## Saison choisie au départ : la saison en cours, sinon la plus récente.
static func _choix(rangs: Array[Dictionary]) -> int:
	var c := int(rangs.back().saison)
	for r: Dictionary in rangs:
		if r.courant: c = int(r.saison)
	return c

## Lignes du bloc pour la saison choisie : une par compétition (saison en cours) plus « Total club », au moins une.
static func _lignes_bloc_pour(rangs: Array[Dictionary], saison: int) -> int:
	var n := 1
	for r: Dictionary in rangs:
		if int(r.saison) == saison and r.courant: n = maxi(n, r.competitions.size() + (1 if r.competitions.size() != 1 else 0))
	return n

static func _hauteur_pour(rangs: Array[Dictionary], saison: int) -> float:
	var h := HAUT_TITRE + 30.0 + HAUT_ENTETE
	for r: Dictionary in rangs: h += _hauteur_ligne(r) + 4.0
	h += HAUT_LIGNE + 24.0
	return h + 16.0 + HAUT_BLOC_TITRE + HAUT_ENTETE + float(_lignes_bloc_pour(rangs, saison)) * HAUT_LIGNE + 30.0

## Hauteur du panneau (marge du bas comprise), 0 s'il n'y a rien à montrer.
static func hauteur(app: Control, player: Dictionary) -> float:
	var rangs := rangees(app, player)
	if rangs.is_empty(): return 0.0
	return _hauteur_pour(rangs, _choix(rangs))

## Pose le panneau « Carrière au club » à `y` ; rend sa hauteur.
static func construire(page: Control, app: Control, player: Dictionary, y: float) -> float:
	var rangs := rangees(app, player)
	if rangs.is_empty(): return 0.0
	var h := _hauteur_pour(rangs, _choix(rangs))
	var panneau := D.panel(page, Rect2(0, y, LARGEUR, h), "Carrière au club", "trophy", "", "PlayerFrise")
	_tableau(panneau, app, rangs)
	_sans_infobulle(panneau)
	return h

static func _sans_infobulle(racine: Node) -> void:
	if racine is Control: (racine as Control).tooltip_text = ""
	for c: Node in racine.find_children("*", "Control", true, false): (c as Control).tooltip_text = ""

# --- Tableau « comme FM » -------------------------------------------------------------------------------------------------

static func _en_tete(parent: Node, y: float, colonnes: Array[String]) -> void:
	_label(parent, X_ANNEE, y + 30.0, "ANNÉE", 24, Charte.IVOIRE_3, 600, 190)
	_label(parent, X_EQUIPE, y + 30.0, "ÉQUIPE", 24, Charte.IVOIRE_3, 600, 300)
	_label(parent, X_INFOS, y + 30.0, "INFOS", 24, Charte.IVOIRE_3, 600, 300)
	for cle: String in colonnes:
		_label(parent, float(DROITE[cle]), y + 30.0, str(ENTETE[cle]), 24, Charte.IVOIRE_3, 600, 200.0, HORIZONTAL_ALIGNMENT_RIGHT)

static func _tableau(panneau: Panel, app: Control, rangs: Array[Dictionary]) -> void:
	var colonnes := _colonnes(rangs)
	var y := HAUT_TITRE + 30.0
	_en_tete(panneau, y, colonnes)
	y += HAUT_ENTETE
	panneau.set_meta("rangees", rangs)
	panneau.set_meta("choix", _choix(rangs))
	var positions: Dictionary = {}
	# Surlignage de la saison choisie (suit le sélecteur), derrière les lignes.
	var surlignage := D.rect(panneau, Rect2(20, y, LARGEUR - 40.0, HAUT_LIGNE), Color(Charte.CREME, 0.09), 12)
	surlignage.name = "FriseSurlignage"
	surlignage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in rangs.size():
		var r: Dictionary = rangs[i]
		var hl := _hauteur_ligne(r)
		var cy := y + hl / 2.0
		var saison := int(r.saison)
		positions[saison] = [y, hl]
		if saison == int(panneau.get_meta("choix")): D.place(surlignage, Rect2(20, y, LARGEUR - 40.0, hl))
		_filet(panneau, y + hl + 2.0, "FriseFilet%d" % saison)
		var ligne := Button.new()
		ligne.name = "FriseLigne%d" % saison
		ligne.set_meta("note", float(r.note))
		ligne.flat = true
		ligne.focus_mode = Control.FOCUS_NONE
		ligne.tooltip_text = ""
		var survol := StyleBoxFlat.new()
		survol.bg_color = Color(Charte.CREME, 0.05)
		survol.set_corner_radius_all(maxi(3, C.px(12)))
		ligne.add_theme_stylebox_override("hover", survol)
		ligne.add_theme_stylebox_override("pressed", survol)
		ligne.pressed.connect(_choisir.bind(panneau, saison))
		panneau.add_child(ligne)
		D.place(ligne, Rect2(20, y, LARGEUR - 40.0, hl))
		# Sélecteur rond : anneau, point plein quand la saison est choisie.
		var anneau := D.rect(panneau, Rect2(X_SEL, cy - 15.0, 30, 30), Color.TRANSPARENT, 15, Charte.IVOIRE_3)
		anneau.name = "FriseSelecteur%d" % saison
		anneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var point := D.rect(anneau, Rect2(8, 8, 14, 14), Charte.IVOIRE, 7)
		point.name = "FrisePoint"
		point.visible = saison == int(panneau.get_meta("choix"))
		point.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label(panneau, X_ANNEE, cy + 11.0, Berceau.saison(saison), 32, Charte.IVOIRE, 700 if r.courant else 600, 190).name = "FriseSaison%d" % saison
		_club_cellule(panneau, app, r.club, X_EQUIPE, cy, 44.0, 28, 480.0)
		_puces(panneau, X_INFOS, cy - (float(_lignes_infos(r.infos)) - 1.0) * (HAUT_PUCE + 8.0) / 2.0, L_INFOS, r.infos)
		for cle: String in colonnes: _case(panneau, cle, cy, r)
		y += hl + 4.0
	panneau.set_meta("positions", positions)
	# Total.
	var total := _total(rangs)
	panneau.set_meta("note_total", float(total.note))
	D.rect(panneau, Rect2(20, y + 8.0, LARGEUR - 40.0, HAUT_LIGNE + 8.0), Color(Charte.CREME, 0.05), 12).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cy_t := y + 12.0 + HAUT_LIGNE / 2.0
	_label(panneau, X_ANNEE, cy_t + 11.0, "Total", 32, Charte.IVOIRE, 700, 190).name = "FriseTotal"
	for cle: String in colonnes: _case(panneau, cle, cy_t, total)
	y += HAUT_LIGNE + 24.0
	var bloc := Control.new()
	bloc.name = "FriseBloc"
	panneau.add_child(bloc)
	D.place(bloc, Rect2(0, y + 16.0, LARGEUR, HAUT_BLOC_TITRE + HAUT_ENTETE + float(_lignes_bloc(rangs)) * HAUT_LIGNE + 20.0))
	_bloc(bloc, rangs, int(panneau.get_meta("choix")))

## Clic sur une saison : le sélecteur et les statistiques de la saison choisie suivent.
static func _choisir(panneau: Panel, saison: int) -> void:
	panneau.set_meta("choix", saison)
	for c: Node in panneau.find_children("FriseSelecteur*", "Control", true, false):
		var pt := c.get_node_or_null("FrisePoint")
		if pt != null: (pt as Control).visible = str(c.name) == "FriseSelecteur%d" % saison
	var pos: Dictionary = panneau.get_meta("positions", {})
	var sur := panneau.get_node_or_null("FriseSurlignage")
	if sur != null and pos.has(saison): D.place(sur as Control, Rect2(20, float(pos[saison][0]), LARGEUR - 40.0, float(pos[saison][1])))
	var bloc := panneau.get_node_or_null("FriseBloc")
	if bloc == null: return
	# Le panneau s'ajuste à la saison choisie (une saison passée n'a qu'une ligne « Total club »).
	panneau.size.y = C.px(_hauteur_pour(panneau.get_meta("rangees"), saison))
	for e: Node in bloc.get_children():
		bloc.remove_child(e)
		e.queue_free()
	_bloc(bloc as Control, panneau.get_meta("rangees"), saison)
	_sans_infobulle(panneau)

## Statistiques de la saison choisie : une ligne par compétition (saison en cours), « Total club » dès qu'il y en a plusieurs ou aucune.
static func _bloc(bloc: Control, rangs: Array, saison: int) -> void:
	var r: Dictionary = {}
	for x: Dictionary in rangs:
		if int(x.saison) == saison: r = x
	if r.is_empty(): return
	_label(bloc, 40, 40.0, "Statistiques · " + G.season_label(saison), 30, Charte.IVOIRE, 700, 900).name = "FriseBlocTitre"
	var vue: Array[Dictionary] = []
	for comp: Dictionary in r.competitions: vue.append({"nom": str(comp.nom), "matchs": int(comp.matchs), "minutes": int(comp.minutes), "essais": int(comp.essais),
		"plaquages": int(comp.plaquages), "metres": int(comp.metres), "hdm": int(comp.hdm), "note": float(comp.note)})
	if vue.size() != 1:
		vue.append({"nom": "Total club", "matchs": int(r.matchs), "minutes": int(r.minutes), "essais": int(r.essais), "plaquages": int(r.plaquages),
			"metres": int(r.metres), "hdm": int(r.hdm), "note": float(r.note)})
	var colonnes: Array[String] = []
	for cle: String in ["matchs", "minutes", "essais", "plaquages", "metres", "hdm", "note"]:
		if cle in COLONNES or _colonne_presente(vue, cle): colonnes.append(cle)
	var y := HAUT_BLOC_TITRE
	_label(bloc, X_ANNEE, y + 30.0, "COMPÉTITION", 24, Charte.IVOIRE_3, 600, 400)
	for cle: String in colonnes: _label(bloc, float(DROITE[cle]), y + 30.0, str(ENTETE[cle]), 24, Charte.IVOIRE_3, 600, 200.0, HORIZONTAL_ALIGNMENT_RIGHT)
	y += HAUT_ENTETE
	for i in vue.size():
		var l: Dictionary = vue[i]
		var cy := y + HAUT_LIGNE / 2.0
		var dernier := str(l.nom) == "Total club"
		_filet(bloc, y + HAUT_LIGNE, "FriseFiletBloc%d" % i)
		_label(bloc, X_ANNEE, cy + 11.0, str(l.nom), 30, Charte.IVOIRE, 700 if dernier else 600, 760).name = "FriseCompetition%d" % i
		for cle: String in colonnes:
			var droite: float = DROITE[cle]
			if cle == "note":
				if float(l.note) >= 0.0: NotesMatch.pastille(bloc, _rect_note(droite, cy), float(l.note), _densite_note()).name = "FriseNoteBloc%d" % i
				else: _label(bloc, droite - 20.0, cy + 11.0, "—", 30, Charte.IVOIRE_3, 600, 110.0, HORIZONTAL_ALIGNMENT_RIGHT)
			else:
				var v := int(l[cle])
				_label(bloc, droite, cy + 11.0, "—" if v < 0 else G.n(v), 30, Charte.IVOIRE if v >= 0 else Charte.IVOIRE_3, 600, 140.0, HORIZONTAL_ALIGNMENT_RIGHT)
		y += HAUT_LIGNE
