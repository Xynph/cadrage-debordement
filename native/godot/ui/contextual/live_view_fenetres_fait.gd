extends "res://ui/contextual/live_view_fenetres.gd"
## Écran 13 « Match en direct » (live_view.gd), morceau : petites fenêtres de l'écran 2D : fait et match du multiplex.

## Petite fenêtre d'un fait du match (essai, pénalité, carton, repère de la frise, dernier fait) : écusson du club,
## type, minute, auteur (sa fenêtre s'il est des nôtres) et score d'après ; « Journal » ouvre le tiroir à ce fait.
func ouvrir_fenetre_fait(i: int) -> void:
	var live := _montre()
	var evenements: Array = live.get("events", []) if live.get("events") is Array else []
	var direct: Dictionary = live.get("direct", {}) if live.get("direct") is Dictionary else {}
	var repere: Dictionary = {}
	for r: Variant in direct.get("reperes", []) if direct.get("reperes") is Array else []:
		if r is Dictionary and int(r.get("i", -1)) == i: repere = r
	var evenement: Dictionary = evenements[i] if i >= 0 and i < evenements.size() and evenements[i] is Dictionary else {}
	if repere.is_empty() and evenement.is_empty(): return
	var kind := str(repere.get("kind", evenement.get("kind", "")))
	var rouge := bool(repere.get("rouge", false)) or str(evenement.get("text", "")).to_lower().contains("rouge")
	var type := ("Carton rouge" if rouge else "Carton jaune") if kind == "card" else str(TYPES_FAITS.get(kind, "Fait de jeu"))
	var teams: Array = live.get("teams", [])
	var cote := int(repere.get("equipe", evenement.get("team", evenement.get("equipe", -1))))
	var club: Dictionary = _club_complet(teams[cote]) if cote >= 0 and cote < teams.size() and teams[cote] is Dictionary else {}
	var texte := str(evenement.get("text", ""))
	var fond := _ouvrir_fenetre(FENETRE_FAIT, type.to_upper(), 960, 470 if not texte.is_empty() else 400)
	fond.set_meta("fait", i)
	_bande(fond, 150, [_couleur_club(club, cote) if not club.is_empty() else Charte.PANNEAU_3])
	if not club.is_empty(): _blason_fenetre(fond, club, Rect2(28, 10, 130, 130), "MatchFenetreFaitEcusson")
	# Le type et la minute crient ; le mot porte sa couleur (points, carton).
	var couleur_type: Color = Charte.PERTE.lightened(0.25) if rouge else (Charte.INTENSIF if kind == "card" else (Charte.VERT_CLAIR if kind in ["try", "goal", "transformation", "drop"] else Charte.IVOIRE))
	_titre_bande(fond, FENETRE_FAIT, 184, 102, 60, 480, couleur_type)
	var minute := str(repere.get("horloge", evenement.get("clock", "")))
	if minute.is_empty() and evenement.get("minute") != null: minute = "%d′" % int(evenement.minute)
	var heure := D.text(fond, 870, 102, minute if not minute.is_empty() else "—", 60, Charte.IVOIRE, 800, 180, HORIZONTAL_ALIGNMENT_RIGHT)
	heure.name = "MatchFenetreFaitMinute"
	# Club et auteur en pastilles ; l'auteur, s'il est des nôtres, ouvre sa petite fenêtre.
	var x := 236.0
	if not club.is_empty(): x += Pieces.pastille(fond, x, 306, S.G.club_name(club), "shield", "MatchFenetreFaitClub", "", Charte.IVOIRE, Charte.PANNEAU_3, func(): ouvrir_fiche_club(cote)) + 10.0
	var qui := str(repere.get("nom", "")).strip_edges()
	var scene: Dictionary = evenement.get("scene", {}) if evenement.get("scene") is Dictionary else {}
	var acteur := str(scene.get("actor", "")) if scene.get("actor") != null else ""
	if qui.is_empty() and not acteur.is_empty():
		for liste: String in ["lineup", "reserves"]:
			for j: Variant in live.get(liste, []) if live.get(liste) is Array else []:
				if j is Dictionary and str(j.get("id", "")) == acteur: qui = str(j.get("name", ""))
	var des_notres: bool = not acteur.is_empty() and not load("res://ui/immersive08/fiche_commune.gd").trouver(app, acteur, "squad").is_empty()
	if not qui.is_empty(): x += Pieces.pastille(fond, x, 306, qui, "people", "MatchFenetreFaitAuteur", "", Charte.IVOIRE, Charte.PANNEAU_3, (func(): ouvrir_fenetre_joueur(acteur)) if des_notres else Callable()) + 10.0
	Pieces.pastille(fond, x, 306, "Journal", "search", "MatchFenetreFaitJournal", "", Charte.IVOIRE, Charte.PANNEAU_3, func():
		fermer_fenetre()
		if regie != null and regie.has_method("ouvrir_journal_a"): regie.ouvrir_journal_a(i))
	# Son visage (ou le maillot du club) et le score d'après entre les deux blasons.
	_visage_fenetre(fond, Rect2(32, 172, 180, 204), acteur, club)
	var marque: Variant = repere.get("score") if repere.get("score") is Array else evenement.get("score")
	var carte := D.rect(fond, Rect2(236, 172, 692, 116), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "MatchFenetreFaitScore"
	D.text(carte, 346, 80, "%d – %d" % [int(marque[0]), int(marque[1])] if marque is Array and (marque as Array).size() == 2 else "—", 70, Charte.IVOIRE, 800, 300, HORIZONTAL_ALIGNMENT_CENTER).name = "MatchFenetreFaitScoreValeur"
	D.text(carte, 346, 105, "SCORE APRÈS", 14, Charte.IVOIRE_2, 600, 300, HORIZONTAL_ALIGNMENT_CENTER)
	for k in mini(2, teams.size()):
		if teams[k] is Dictionary: _blason_fenetre(carte, _club_complet(teams[k]), Rect2(40 if k == 0 else 568, 16, 84, 84), "MatchFenetreFaitEcusson%d" % k)
	if not texte.is_empty():
		var ligne := D.text(fond, 32, 414, texte, 20, Charte.IVOIRE, 500, 896, HORIZONTAL_ALIGNMENT_LEFT, true)
		ligne.name = "MatchFenetreFaitTexte"
		ligne.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ligne.size.y = C.px(66)
		ligne.custom_minimum_size.y = 0

## Petite fenêtre d'un autre match de la journée (carte du multiplex) : les deux clubs (écusson et nom, leur fenêtre au
## clic), le score en grandes tuiles, les essais, la minute ou « Terminé ».
func ouvrir_fenetre_match(rencontre: Dictionary) -> void:
	var cotes: Array = [rencontre.get("home", {}), rencontre.get("away", {})]
	if not cotes[0] is Dictionary or not cotes[1] is Dictionary: return
	var fini := bool(rencontre.get("fini", false))
	var clubs: Array = [_club_de_journee(cotes[0]), _club_de_journee(cotes[1])]
	var faits := _faits_du_match(rencontre)
	var rangs := ceili(faits.size() / 2.0)
	var fond := _ouvrir_fenetre(FENETRE_MATCH, "%s – %s" % [str(cotes[0].get("abbr", "")), str(cotes[1].get("abbr", ""))], 1000, 392 + (34 + rangs * 48 if rangs > 0 else 0))
	fond.set_meta("match_id", str(rencontre.get("id", "")))
	_bande(fond, 240, [_couleur_club(clubs[0], 0), _couleur_club(clubs[1], 1)])
	# L'affiche en grand remplace le titre aux sigles.
	var titre := fond.find_child(FENETRE_MATCH + "Titre", false, false) as Label
	if titre != null: titre.hide()
	var minute := "Terminé" if fini else "%d′" % int(rencontre.get("minute", 0))
	var large := Pieces.largeur_pastille(minute, "check" if fini else "clock")
	Pieces.pastille(fond, 500 - large / 2.0, 24, minute, "check" if fini else "clock", "MatchFenetreMatchMinute", "", Charte.IVOIRE_2 if fini else Charte.GAIN)
	D.text(fond, 500, 146, "–", 90, Charte.IVOIRE, 800, 60, HORIZONTAL_ALIGNMENT_CENTER)
	for k in 2:
		var c: Dictionary = cotes[k]
		var x := 80.0 if k == 0 else 770.0
		_blason_fenetre(fond, clubs[k], Rect2(x, 22, 150, 150), "MatchFenetreMatchEcusson%d" % k)
		var nom := D.text(fond, x - 45, 216, str(c.get("nom", S.G.club_name(clubs[k]))).to_upper(), 24, Charte.IVOIRE, 800, 240)
		nom.name = "MatchFenetreMatchNom%d" % k
		D.fit_title(nom, 240, 34, 1)
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var pour := int(c.get("score", 0))
		var contre := int(cotes[1 - k].get("score", 0))
		var valeur := D.text(fond, 388 if k == 0 else 612, 156, str(pour), 120, Charte.IVOIRE if pour >= contre else Charte.IVOIRE_2, 800, 180, HORIZONTAL_ALIGNMENT_CENTER)
		valeur.name = "MatchFenetreMatchScore%d" % k
		var id_club := int(float(c.get("id"))) if c.get("id") != null else -1
		if id_club >= 0:
			var zone := D.rect(fond, Rect2(x - 45, 12, 200, 218), Color.TRANSPARENT, Charte.RAYON_CARTE)
			Pieces.rendre_cliquable(zone, Vector2(200, 218), func(): ouvrir_fiche_club_id(id_club), "MatchFenetreMatchClub%d" % k, str(c.get("nom", "")), "", Charte.RAYON_CARTE)
		var place := _place_en_direct(id_club) if id_club >= 0 else {}
		var gauche := 32.0 + k * 474.0
		Pieces.tuile(fond, Rect2(gauche, 260, 140 if not place.is_empty() else 462, 104), str(int(c.get("essais", 0))), "essais", Charte.IVOIRE, "MatchFenetreMatchEssais%d" % k, 50)
		if not place.is_empty():
			var rang := int(place.get("rang", 0))
			var officiel: int = int(place.rangOfficiel) if place.get("rangOfficiel") != null else rang
			Pieces.tuile(fond, Rect2(gauche + 152, 260, 310, 104), "%s · %d pts" % ["1er" if rang == 1 else "%de" % rang, int(place.get("points", 0))], "si ça finit ainsi",
				Charte.GAIN if rang < officiel else Charte.PERTE if rang > officiel else Charte.IVOIRE, "MatchFenetreMatchPlace%d" % k, 44)
	for i in faits.size(): _ligne_fait_match(fond, Rect2(32 + (i % 2) * 474, 384 + floori(i / 2.0) * 48, 462, 42), faits[i], cotes, clubs)

## Derniers points de ce match, du plus récent au plus ancien (six au plus), lus dans le fil de la journée montrée.
func _faits_du_match(rencontre: Dictionary) -> Array:
	var liste: Array = []
	for f: Variant in _journee_montree().get("faits", []):
		if f is Dictionary and str(f.get("matchId", "")) == str(rencontre.get("id", "?")) and FAITS_MATCH.has(str(f.get("type", ""))) and int(f.get("minute", 0)) <= int(rencontre.get("minute", 0)): liste.append(f)
	liste.reverse()
	return liste.slice(0, 6)

const FAITS_MATCH := {"essai": "Essai", "trois-points": "Pénalité ou drop", "transformation": "Transformation", "points": "Points"}

func _ligne_fait_match(fond: Panel, zone: Rect2, fait: Dictionary, cotes: Array, clubs: Array) -> void:
	var ligne := D.rect(fond, zone, Charte.PANNEAU_2, Charte.RAYON_PETIT)
	ligne.name = "MatchFenetreMatchFait"
	var k := 0 if str(fait.get("clubId")) == str(cotes[0].get("id")) else 1
	D.text(ligne, 14, 29, "%d′" % int(fait.get("minute", 0)), 21, Charte.IVOIRE_2, 700, 54)
	_blason_fenetre(ligne, clubs[k], Rect2(72, 6, 30, 30), "MatchFenetreMatchFaitEcusson")
	var mot := "Essai transformé" if str(fait.type) == "essai" and int(fait.get("points", 0)) == 7 else str(FAITS_MATCH[str(fait.type)])
	D.text(ligne, 116, 29, mot, 21, Charte.VERT_CLAIR if str(fait.type) == "essai" else Charte.IVOIRE, 700, 220)
	var marque: Variant = fait.get("score")
	if marque is Array and (marque as Array).size() == 2: D.text(ligne, zone.size.x - 14, 29, "%d – %d" % [int(marque[0]), int(marque[1])], 22, Charte.IVOIRE, 800, 110, HORIZONTAL_ALIGNMENT_RIGHT)

# --- Pages du direct : relecture, réglages -----------------------------------------------------
