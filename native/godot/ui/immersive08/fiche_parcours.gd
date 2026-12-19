extends RefCounted
## Fiche joueur › onglet « Parcours » (maquette B du 14/12/2026, « Les débuts d'un jeune », choix de Léo) : le rail des
## semaines de la saison avec les premières (convocation, titularisation, essai) et quatre grosses tuiles (matchs,
## essais, minutes, Niveau). Les premières viennent du journal du moteur (`clubLife.memoireJoueurs.debuts`, un moment par
## joueur : native/engine/memoire-joueurs.cjs) ; une carrière d'avant n'en a pas : le rail montre alors la saison en
## cours sans repère. Une seule note (le Niveau, en lettres), aucun chiffre caché, aucune phrase, aucune infobulle.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const NotesMatch = preload("res://ui/notes_match.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Frise = preload("res://ui/immersive08/fiche_frise.gd")

## Index de l'onglet dans `immersive_player_tab` (après Développement, avant Repères).
const ONGLET := 7
const LARGEUR := 2248.0
const HAUT_RAIL := 350.0
const HAUT_TUILE := 300.0
const ECART := 24.0
const LIBELLES := {1: "Convocation", 2: "Titularisation", 3: "Essai"}
const MOMENTS := {1: "Première convocation", 2: "Première titularisation", 3: "Premier essai"}

## Bas de la page (marge comprise) : la fiche ne défile pas plus loin que les tuiles.
static func hauteur(top: float, app: Control = null, player: Dictionary = {}) -> float:
	var frise := Frise.hauteur(app, player) if app != null else 0.0
	return top + HAUT_RAIL + ECART + HAUT_TUILE + (ECART + frise if frise > 0.0 else 0.0) + 50.0

static func releve(app: Control) -> Dictionary:
	var v: Variant = app.model.get("clubLife", {}).get("memoireJoueurs", {})
	return v if v is Dictionary else {}

## Premiers moments d'un joueur, du plus ancien au plus récent :
## {moment 1|2|3, saison, semaine, minute (ou -1), pour, contre, adversaire (index du club), niveau (ou -1)}.
static func moments(app: Control, id: String) -> Array[Dictionary]:
	var sortie: Array[Dictionary] = []
	for e: Variant in releve(app).get("debuts", []):
		if not (e is Array) or e.size() < 9 or str(e[0]) != id: continue
		sortie.append({"moment": int(e[1]), "saison": int(e[2]), "semaine": int(e[3]), "minute": int(e[4]) if e[4] != null else -1,
			"pour": int(e[5]), "contre": int(e[6]), "adversaire": int(e[7]), "niveau": int(e[8]) if e[8] != null else -1})
	return sortie

## Dernier mouvement d'arrivée du joueur au club : {saison, semaine, niveau (ou -1)} ; {} s'il n'est pas connu.
static func arrivee(app: Control, id: String) -> Dictionary:
	var trouve := {}
	for m: Variant in releve(app).get("mouvements", []):
		if m is Array and m.size() >= 6 and int(m[1]) == 1 and str(m[2]) == id:
			trouve = {"saison": int(m[0]), "semaine": int(m[3]), "niveau": int(m[5]) if m[5] != null else -1}
	return trouve

static func _label(parent: Node, x: float, baseline: float, texte: String, taille: int, couleur: Color, poids: int, largeur: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, baseline, texte, taille, couleur, poids, largeur, align)
	l.tooltip_text = ""
	return l

## Carte (tuile de chiffre) : panneau r12 sur le fond de la page, ombre de la charte.
static func _carte(page: Control, zone: Rect2, id: String) -> Panel:
	var carte := D.panel(page, zone, "", "", "", id)
	carte.add_theme_stylebox_override("panel", Charte.style_panneau(C.PANEL, maxi(3, C.px(16)), 0))
	return carte

static func construire(page: Control, app: Control, player: Dictionary, top: float) -> void:
	var id := str(player.get("id", ""))
	var meta: Dictionary = app.model.get("meta", {})
	var courante := int(meta.get("season", 1))
	var semaine_courante := int(meta.get("week", meta.get("round", 0)))
	var liste := moments(app, id)
	# Saison montrée : celle du dernier moment connu ; sinon la saison en cours.
	var saison := courante if liste.is_empty() else int(liste[liste.size() - 1].saison)
	var semaines := maxi(1, int(releve(app).get("semaines", 0)))
	for m: Dictionary in liste: semaines = maxi(semaines, int(m.semaine) + 1)
	semaines = maxi(semaines, semaine_courante + 1) if saison == courante else semaines
	var venue := arrivee(app, id)
	var badge := "Arrivée · S%d" % (int(venue.semaine) + 1) if not venue.is_empty() and int(venue.saison) == saison else ""
	var rail := D.panel(page, Rect2(0, top, LARGEUR, HAUT_RAIL), "Saison " + G.season_label(saison), "calendar", badge, "PlayerParcoursRail")
	_rail(rail, liste, saison, courante, semaine_courante, semaines)
	var y := top + HAUT_RAIL + ECART
	var largeur := (LARGEUR - 3.0 * ECART) / 4.0
	var totaux := _totaux(app, id, saison, courante, not liste.is_empty())
	var tuiles: Array = [["Matchs", "PlayerParcoursMatchs", str(totaux.matchs) if totaux.has("matchs") else "—"], ["Essais", "PlayerParcoursEssais", str(totaux.essais) if totaux.has("essais") else "—"],
		["Minutes", "PlayerParcoursMinutes", G.n(totaux.minutes) if totaux.has("minutes") else "—"], ["Niveau", "PlayerParcoursNiveau", ""]]
	for i in tuiles.size():
		var carte := _carte(page, Rect2(i * (largeur + ECART), y, largeur, HAUT_TUILE), str(tuiles[i][1]))
		_label(carte, 32, 66, str(tuiles[i][0]).to_upper(), 26, Charte.IVOIRE_2, 600, largeur - 64)
		if i < 3: _label(carte, 32, 236, str(tuiles[i][2]), 150, Charte.IVOIRE, 600, largeur - 64).name = "Valeur"
		else: _niveaux(carte, app, player, liste, arrivee(app, id))
	# Carrière au club : la frise datée des saisons, sous les tuiles (rien si le joueur n'a aucun fait).
	Frise.construire(page, app, player, y + HAUT_TUILE + ECART)
	sans_infobulle(rail)
	for enfant: Node in page.get_children():
		if enfant.name.begins_with("PlayerParcours") or enfant.name == "PlayerFrise": sans_infobulle(enfant)

## Aucune infobulle au survol (règle de Léo) : les libellés et pastilles que les gabarits communs posent en portent une.
static func sans_infobulle(racine: Node) -> void:
	if racine is Control: (racine as Control).tooltip_text = ""
	for c: Node in racine.find_children("*", "Control", true, false): (c as Control).tooltip_text = ""

static func _x(semaine: int, semaines: int) -> float:
	var pas := (LARGEUR - 80.0) / float(semaines)
	return 40.0 + (float(semaine) + 0.5) * pas

static func _rail(rail: Panel, liste: Array[Dictionary], saison: int, courante: int, semaine_courante: int, semaines: int) -> void:
	var y := 236.0
	D.rect(rail, Rect2(40, y - 4, LARGEUR - 80, 8), Charte.PANNEAU_3, 4)
	var plein := float(semaines) if saison != courante else float(mini(semaines, semaine_courante + 1))
	if plein > 0.0: D.rect(rail, Rect2(40, y - 4, (LARGEUR - 80) * plein / float(semaines), 8), Charte.VERT_FRANC, 4)
	for s in semaines:
		var repere := s == 0 or (s + 1) % 5 == 0
		var x := _x(s, semaines)
		D.rect(rail, Rect2(x - 1, y + 10, 2, 24 if repere else 14), Charte.FILET)
		if repere: _label(rail, x, y + 70, "S%d" % (s + 1), 22, Charte.IVOIRE_3, 500, 80, HORIZONTAL_ALIGNMENT_CENTER)
	# Les premières : un point doré sur le rail, son nom au-dessus ; des moments proches s'empilent sur des niveaux
	# successifs pour ne jamais se chevaucher.
	var niveau := 0
	var dernier_x := -1.0e9
	for m: Dictionary in liste:
		if int(m.saison) != saison: continue
		var x := _x(int(m.semaine), semaines)
		D.rect(rail, Rect2(x - 20, y - 20, 40, 40), Charte.PANNEAU, 20)
		var point := D.rect(rail, Rect2(x - 14, y - 14, 28, 28), Charte.OR, 14)
		point.name = "ParcoursPoint%d" % int(m.moment)
		niveau = niveau + 1 if x - dernier_x < 300.0 else 0
		dernier_x = x
		var centre := clampf(x, 170.0, LARGEUR - 170.0)
		var nom := _label(rail, centre, y - 48.0 - 46.0 * niveau, str(LIBELLES.get(int(m.moment), "")), 34, Charte.OR, 700, 320, HORIZONTAL_ALIGNMENT_CENTER)
		nom.name = "ParcoursNom%d" % int(m.moment)

## Matchs, essais et minutes de la saison montrée : le journal d'abord (instantané des notes de match gardé par le moteur,
## exact pour un Espoir reparti au centre ou une saison passée), puis les notes de match de l'effectif pro, puis les bilans
## gardés. Une valeur absente de la rendue = inconnue (« — »), jamais un 0 : un joueur suivi dès sa première convocation
## qui n'a pas joué compte vraiment 0.
static func _totaux(app: Control, id: String, saison: int, courante: int, suivi: bool) -> Dictionary:
	for r: Variant in releve(app).get("totaux", []):
		if r is Array and r.size() >= 5 and str(r[0]) == id and int(r[1]) == saison:
			return {"matchs": int(r[2]), "essais": int(r[3]), "minutes": int(r[4])}
	if suivi: return {"matchs": 0, "essais": 0, "minutes": 0}
	var notes := NotesMatch.joueur(app.model, id)
	if saison == courante:
		if notes.is_empty(): return {}
		return {"matchs": int(notes.get("matchs", 0)), "essais": int(notes.get("essais", 0)), "minutes": int(notes.get("minutes", 0))}
	var sortie := {}
	for b: Variant in notes.get("saisons", []):
		if b is Dictionary and int(b.get("saison", -1)) == saison:
			sortie.matchs = int(b.get("matchs", 0))
			sortie.essais = int(b.get("essais", 0))
	for l: Variant in releve(app).get("saisons", []):
		if l is Array and l.size() >= 3 and int(l[0]) == saison:
			for j: Variant in l[2]:
				if j is Array and str(j[0]) == id: sortie.minutes = int(j[1])
	return sortie

## Tuile Niveau : du Niveau à l'arrivée au Niveau d'aujourd'hui en passant par celui de la dernière première, en lettres.
static func _niveaux(carte: Panel, app: Control, player: Dictionary, liste: Array[Dictionary], venue: Dictionary) -> void:
	var etapes: Array = []
	if not venue.is_empty() and int(venue.niveau) >= 0: etapes.append(Notation.lettre_passee(app.model, player, venue.niveau, true))
	if not liste.is_empty() and int(liste[liste.size() - 1].niveau) >= 0: etapes.append(Notation.lettre_passee(app.model, player, liste[liste.size() - 1].niveau, true))
	etapes.append(Notation.lettre_niveau(app.model, player, true))
	var retenues: Array = []
	for l: Dictionary in etapes:
		if int(l.get("bas", -1)) < 0: continue
		if retenues.is_empty() or Notation.texte_note(retenues[retenues.size() - 1]) != Notation.texte_note(l): retenues.append(l)
	if retenues.is_empty():
		_label(carte, 32, 236, "—", 150, Charte.IVOIRE_3, 600, 200)
		return
	var taille := 120.0
	var x := 32.0
	for k in retenues.size():
		if k > 0:
			_label(carte, x, 190, "→", 64, Charte.IVOIRE_2, 500, 60, HORIZONTAL_ALIGNMENT_CENTER)
			x += 60.0
		Notation.pastille_note(carte, x, 184, retenues[k], taille, "ParcoursNiveau%d" % k)
		x += Notation.largeur_note(retenues[k], taille)
