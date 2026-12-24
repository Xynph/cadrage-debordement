extends RefCounted
## Club › Histoire, les trois blocs du bas (maquette du 07/12/2026) : les cinq derniers matchs, le parcours du coach et
## les performances individuelles (interrupteur du suivi, dossier d'un joueur en panneau sur la page).
## Chiffres lus dans les projections (performanceAnalysis, managerCareer, matchNotes, playerMatchHistory).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const G = preload("res://ui/game_skin.gd")
const V = preload("res://ui/immersive08/histoire_visuels.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const EntityLink = preload("res://ui/entity_link.gd")
const Analyse = preload("res://ui/performance_analysis_view.gd")
const Competition = preload("res://ui/immersive08/competition_canvas.gd")
const NotesMatch = preload("res://ui/notes_match.gd")
const Copy = preload("res://ui/management_copy.gd")
const Postes = preload("res://ui/immersive08/squad_socle.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Accord = preload("res://ui/accord_manager.gd")
const VisageManager = preload("res://ui/visage_manager.gd")

const HAUT := 896.0
const BAS_H := 216.0
const MATCHS_W := 877.0
const COACH_X := 893.0
const COACH_W := 593.0
const PERF_X := 1502.0
const PERF_W := 746.0
const KEY_DOSSIER := "club_history_dossier"
const PHASES := {"pool": "Poule", "r16": "1/8", "quarter": "1/4", "semi": "1/2", "final": "Finale", "access": "Acc.", "barrage": "Barr."}

static func construire(app: Control, page: Control, data: Dictionary) -> void:
	var rangee := Control.new()
	rangee.name = "PerformanceAnalysis"
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(rangee)
	D.place(rangee, Rect2(0, HAUT, V.LARGEUR, BAS_H))
	_matchs(app, V.panneau(rangee, Rect2(0, 0, MATCHS_W, BAS_H), "ClubHistoryMatches"))
	_coach(app, page, V.panneau(rangee, Rect2(COACH_X, 0, COACH_W, BAS_H), "ClubHistoryCoach"), data)
	_individuel(app, page, V.panneau(rangee, Rect2(PERF_X, 0, PERF_W, BAS_H), "ClubHistoryPlayers"))

# --- Les cinq derniers matchs ----------------------------------------------------------------------------------------

static func _issue(lettre: String) -> Color:
	return Charte.GAIN if lettre == "V" else Charte.PERTE if lettre == "D" else V.OR

static func _matchs(app: Control, carte: Control) -> void:
	var data: Dictionary = app.model.get("clubLife", {}).get("performanceAnalysis", {})
	var resume: Dictionary = data.get("summary", {})
	var joues := int(resume.get("played", 0)) if data.get("available", false) else 0
	var titre := V.titre(carte, 16, 38, "rating", "Les cinq derniers matchs", MATCHS_W - 360, 28)
	titre.tooltip_text = "Résultats et statistiques collectives du club."
	var matchs: Array = data.get("matches", []) if joues > 0 else []
	var cote := 88.0
	for i in 5:
		var x := 16 + i * (cote + 6)
		if i >= matchs.size():
			var vide := V.Fantome.new()
			vide.name = "ClubHistoryNoTile%d" % i
			vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
			carte.add_child(vide)
			D.place(vide, Rect2(x, 52, cote, 154))
			V.ecrire(vide, 0, 86, "—", 30, Color(Charte.IVOIRE, .25), 700, cote, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		_tuile(app, carte, Rect2(x, 52, cote, 154), matchs[i], data.get("clubId"))
	var gauche := 16 + 5 * (cote + 6) + 8
	var large := MATCHS_W - gauche - 14
	if joues == 0:
		var vide := Pastilles.pastille("Aucun match joué", Charte.IVOIRE_2, "clock", "", 22, "ClubHistoryNoMatchB")
		Pastilles.poser(carte, vide, gauche + 10, 108)
		return
	# Bilan V / N / D à côté du titre : il mène aux Classements.
	var v := int(resume.get("won", 0))
	var n := int(resume.get("drawn", 0))
	var d := int(resume.get("lost", 0))
	var bilan := V.zone_cliquable(carte, Rect2(MATCHS_W - 296, 8, 282, 40), "ClubHistoryBilanB", "%d V · %d N · %d D" % [v, n, d])
	var x := 282.0
	for t: Array in [["D", d], ["N", n], ["V", v]]:
		var texte := "%d %s" % [int(t[1]), t[0]]
		var l := V.largeur_texte(texte, 22) + 28
		V.puce(bilan, x - l / 2.0, 4, texte, Color(_issue(t[0]), .16), _issue(t[0]), "", 22, 32).mouse_filter = Control.MOUSE_FILTER_IGNORE
		x -= l + 8
	bilan.pressed.connect(V.aller_classements(app))
	var barres := V.zone_cliquable(carte, Rect2(gauche, 52, large, 154), "ClubHistoryBars", "Statistiques")
	var pour := int(resume.get("pointsFor", 0))
	var contre := int(resume.get("pointsAgainst", 0))
	var maxi_points := float(maxi(1, maxi(pour, contre)))
	var lignes: Array = [["Marqués", "target", Charte.GAIN, str(pour), "points", pour / maxi_points], ["Encaissés", "shield", Charte.PERTE, str(contre), "points", contre / maxi_points]]
	for m: Array in [["lineouts", "Touche", Charte.MORAL], ["scrums", "Mêlée", Charte.CONFIANCE]]:
		var mesure: Dictionary = data.get("metrics", {}).get(m[0], {})
		var taux := -1.0 if mesure.get("rate") == null else float(mesure.rate)
		lignes.append([m[1], "people", m[2], "—" if taux < 0 else "%d %%" % roundi(taux * 100.0), "%d/%d" % [int(mesure.get("won", 0)), int(mesure.get("attempts", 0))], maxf(taux, 0.0)])
	var pen: Dictionary = data.get("metrics", {}).get("penalties", {})
	var moyenne: Variant = pen.get("average")
	lignes.append(["Pénalités", "flag-solid", Charte.INTENSIF, "—" if moyenne == null else Analyse._decimal(float(moyenne)), "/ match", 0.0 if moyenne == null else minf(float(moyenne) / 15.0, 1.0)])
	for i in lignes.size():
		var ligne: Array = lignes[i]
		var y := i * 30.8
		var couleur: Color = ligne[2]
		V.picto(barres, Rect2(4, y + 5, 20, 20), str(ligne[1]), couleur)
		V.ecrire(barres, 30, y + 23, str(ligne[0]), 22, Charte.IVOIRE, 700, 106)
		var rail := large - 140 - 160
		D.rect(barres, Rect2(140, y + 11, rail, 9), Charte.PANNEAU_3, 999)
		if float(ligne[5]) > 0: D.rect(barres, Rect2(140, y + 11, maxf(9.0, rail * float(ligne[5])), 9), couleur, 999)
		V.ecrire(barres, large - 82, y + 24, str(ligne[3]), 26, couleur, 800, 74, HORIZONTAL_ALIGNMENT_RIGHT)
		V.ecrire(barres, large - 76, y + 23, str(ligne[4]), 19, Charte.IVOIRE_3, 600, 76)
	barres.tooltip_text = "Pénalités concédées : %d" % int(pen.get("total", 0))
	barres.pressed.connect(V.aller_classements(app, "stats"))

static func _tuile(app: Control, carte: Control, zone: Rect2, match: Dictionary, club_id: Variant) -> void:
	var fond := D.rect(carte, zone, Charte.PANNEAU_2, 14)
	fond.mouse_filter = Control.MOUSE_FILTER_PASS
	var lettre := str(match.get("outcome", "")).to_upper().left(1)
	var couleur := _issue(lettre)
	var rond := D.rect(fond, Rect2(zone.size.x / 2.0 - 19, 5, 38, 38), couleur, 10)
	V.ecrire(rond, 0, 29, lettre, 28, Charte.ENCRE, 800, 38, HORIZONTAL_ALIGNMENT_CENTER)
	var fixture := str(match.get("fixtureId", "")) if match.get("fixtureId") is String else ""
	var cle := fixture if not fixture.is_empty() else "%s_%s_%s_%s" % [match.get("season", ""), match.get("week", match.get("round", "")), match.get("phase", ""), match.get("opponent", "")]
	var score := "%d - %d" % [int(match.get("pointsFor", 0)), int(match.get("pointsAgainst", 0))]
	var cible_score := Analyse._match_target(app, match, club_id)
	var taille := V.taille_pour(score, 24, zone.size.x - 6, 800, 20)
	if cible_score.is_empty(): V.ecrire(fond, 0, 70, score, taille, Charte.IVOIRE, 800, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var lien := V.zone_cliquable(fond, Rect2(2, 46, zone.size.x - 4, 32), "PerformanceMatchScore_" + fixture.validate_node_name(), score)
		V.ecrire(lien, 0, 24, score, taille, Charte.IVOIRE, 800, zone.size.x - 4, HORIZONTAL_ALIGNMENT_CENTER)
		EntityLink.bind(lien, app, cible_score, score)
	var adverse: Variant = match.get("opponent")
	var nom := str(match.get("opponentName", ""))
	var boite: Control = fond
	var origine := Vector2(zone.size.x / 2.0 - 22, 80)
	if EntityLink.available(app, "club", adverse):
		var lien := V.zone_cliquable(fond, Rect2(zone.size.x / 2.0 - 25, 78, 50, 48), "PerformanceOpponent_" + cle.validate_node_name(), nom)
		EntityLink.bind(lien, app, EntityLink.target("club", adverse), nom)
		boite = lien
		origine = Vector2(3, 2)
	var club: Dictionary = app.model.get("club", {}) if str(adverse) == str(app.model.get("club", {}).get("id", "")) else Competition._target_club(app, str(adverse))
	var ecusson := G.crest(club, C.px(44), 7.5)
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ecusson.custom_minimum_size = Vector2.ZERO
	boite.add_child(ecusson)
	D.place(ecusson, Rect2(origine, Vector2(44, 44)))
	var tour := ""
	if str(match.get("phase", "league")) != "league": tour = str(PHASES.get(str(match.get("phase", "")), "Coupe"))
	elif match.get("competitionRound") != null: tour = "J%d" % (int(match.competitionRound) + 1)
	elif match.get("week") != null: tour = "S%d" % (int(match.week) + 1)
	elif match.get("round") != null: tour = "J%d" % (int(match.round) + 1)
	var lieu := "" if match.get("neutral") == null else "Neutre" if bool(match.neutral) else "Dom." if bool(match.get("home", false)) else "Ext."
	var pied := ("%s %s" % [tour, lieu]).strip_edges()
	V.ecrire(fond, 0, 147, pied if V.largeur_texte(pied, 19, 600) <= zone.size.x - 4 else tour, 19, Charte.IVOIRE_3, 600, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var date := "Saison %s · %s%s" % [G.season_label(match.get("season", "—")), Analyse._phase(str(match.get("phase", ""))), " · après départage" if bool(match.get("decidedAfterTie", false)) else ""]
	fond.tooltip_text = "%s · %s · %s" % [nom, pied, date]

# --- Le parcours du coach --------------------------------------------------------------------------------------------

static func _ligne_club(app: Control) -> Dictionary:
	var id := str(app.model.get("club", {}).get("id", ""))
	for ligue: Dictionary in app.model.get("leagues", []):
		for ligne: Dictionary in ligue.get("rows", []):
			if str(ligne.get("id", "")) == id and ligne.has("played"): return ligne
	return {}

static func _coach(app: Control, page: Control, carte: Control, data: Dictionary) -> void:
	V.titre(carte, 16, 38, "renew", Accord.a(app.model, "Le parcours du coach", "Le parcours de la coach"), COACH_W - 32, 28)
	# Visage choisi à la création (ui/visage_manager.gd) ; carrières d'avant : l'icône.
	var visage := VisageManager.texture(app.model)
	if visage != null:
		var medaillon := VisageManager.disque(visage, C.px(56), V.OR, maxf(1.5, C.px(2)), "ClubHistoryCoachFace")
		carte.add_child(medaillon)
		D.place(medaillon, Rect2(16, 54, 56, 56))
	else:
		var disque := D.rect(carte, Rect2(16, 54, 56, 56), Charte.PANNEAU_3, 999, V.OR)
		V.picto(disque, Rect2(13, 13, 30, 30), "person", Charte.IVOIRE)
	var depuis := "Depuis " + V.saison_courte(G.season_label(data.manager_current_from)) if data.manager_current_from != null else "—"
	V.ecrire(carte, 82, 79, "Toi · Manager", 26, Charte.IVOIRE, 700, 190)
	V.ecrire(carte, 82, 107, depuis, 20, Charte.IVOIRE_2, 500, 190)
	var profil := V.zone_cliquable(carte, Rect2(10, 50, 262, 64), "ClubHistoryCareer", "Carrière")
	profil.pressed.connect(func(): app._navigate("Carrière"))
	var arrivees: Array = data.manager_history
	if arrivees.is_empty():
		var premiere := Pastilles.pastille("1re prise de poste", V.OR, "star", "Aucune prise de poste antérieure enregistrée.", 21, "ClubHistoryNoMove")
		Pastilles.poser_a_droite(carte, premiere, COACH_W - 16, 64)
	else:
		var texte := "%d clubs avant" % arrivees.size() if arrivees.size() > 1 else "1 club avant"
		var l := V.largeur_texte(texte.to_upper(), 21) + 40
		var bouton := V.zone_cliquable(carte, Rect2(COACH_W - 16 - l, 62, l, 40), "ClubHistoryMoves", "Prises de poste", 999)
		V.styler(bouton, Color(V.OR, .16), Color.TRANSPARENT, 999)
		V.ecrire(bouton, 0, 28, texte.to_upper(), 21, V.OR, 700, l, HORIZONTAL_ALIGNMENT_CENTER)
		var fenetre := _fenetre_arrivees(app, page, arrivees)
		bouton.pressed.connect(func():
			fenetre.visible = true
			(fenetre.find_child("ClubHistoryMovesClose", true, false) as Button).grab_focus())
	var ligne := _ligne_club(app)
	var chiffres := [["played", "Championnat", Charte.IVOIRE], ["won", "Victoires", Charte.GAIN], ["lost", "Défaites", Charte.PERTE]]
	var w := (COACH_W - 32 - 16) / 3.0
	for i in 3:
		var case_ := D.rect(carte, Rect2(16 + i * (w + 8), 120, w, 46), Charte.PANNEAU_2, 12)
		case_.name = "ClubHistoryCoach_" + str(chiffres[i][0])
		case_.tooltip_text = "Championnat, saison en cours"
		case_.mouse_filter = Control.MOUSE_FILTER_PASS
		var valeur := str(int(ligne.get(chiffres[i][0], 0))) if not ligne.is_empty() else "—"
		var legende := str(chiffres[i][1]).to_upper()
		var total := V.largeur_texte(valeur, 36, 800) + 8 + V.largeur_texte(legende, 18)
		var x := (w - total) / 2.0
		V.ecrire(case_, x, 36, valeur, 36, chiffres[i][2], 800, V.largeur_texte(valeur, 36, 800) + 2)
		V.ecrire(case_, x + V.largeur_texte(valeur, 36, 800) + 8, 32, legende, 18, Charte.IVOIRE_3, 700, V.largeur_texte(legende, 18) + 2)
	_objectif(app, carte)

static func _objectif(app: Control, carte: Control) -> void:
	var board: Dictionary = app.model.get("clubLife", {}).get("clubStrategy", {}).get("board", {})
	var objectifs: Array = board.get("objectives", [])
	var texte := "—"
	var bulle := "Objectif du conseil"
	if not objectifs.is_empty():
		var objectif: Dictionary = objectifs[0]
		var cible: Variant = objectif.get("target")
		match str(objectif.get("type", "")):
			"rank": texte = "Top %s" % G.n(cible)
			"wins": texte = "%s victoires" % G.n(cible)
			"points": texte = "%s points" % G.n(cible)
			"cash": texte = Pastilles.euros_courts(cible)
	V.picto(carte, Rect2(16, 177, 24, 24), "target", V.OR)
	var x := 48.0
	var l := V.largeur_texte(texte.to_upper(), 21) + 28
	var puce := V.zone_cliquable(carte, Rect2(x, 172, l, 34), "ClubHistoryGoal", bulle, 999)
	V.styler(puce, Color(V.OR, .14), Color.TRANSPARENT, 999)
	V.ecrire(puce, 0, 25, texte.to_upper(), 21, V.OR, 700, l, HORIZONTAL_ALIGNMENT_CENTER)
	puce.pressed.connect(func(): app._navigate("Stratégie"))
	x += l + 8
	# Tour en cours, sans le nom de la compétition (« Journée 2 » = « J2 ») ; le libellé entier est au survol.
	var entier := str(app.model.get("meta", {}).get("roundLabel", ""))
	if not entier.is_empty():
		var tour := entier.get_slice(" · ", entier.get_slice_count(" · ") - 1).replace("Journée ", "J").to_upper()
		var lt := minf(V.largeur_texte(tour, 21) + 28, 200)
		var pt := D.rect(carte, Rect2(x, 172, lt, 34), Color(Charte.IVOIRE, .07), 999)
		pt.mouse_filter = Control.MOUSE_FILTER_PASS
		pt.tooltip_text = entier
		var mot := V.ecrire(pt, 6, 25, tour, V.taille_pour(tour, 21, lt - 12, 700, 16), Charte.IVOIRE_2, 700, lt - 12, HORIZONTAL_ALIGNMENT_CENTER)
		mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		x += lt + 8
	var confiance: Variant = app.model.get("meta", {}).get("trust")
	var jauge := 84.0
	var debut := COACH_W - 16 - jauge
	D.rect(carte, Rect2(debut, 185, jauge, 9), Charte.PANNEAU_3, 999)
	if confiance != null: D.rect(carte, Rect2(debut, 185, jauge * clampf(float(confiance) / 100.0, 0.0, 1.0), 9), V.OR, 999)
	var legende := "CONSEIL" if confiance != null else "CONSEIL —"
	var place := debut - x - 8
	var etiquette := V.ecrire(carte, debut - 8, 196, legende, V.taille_pour(legende, 19, place, 700, 16), Charte.IVOIRE_3, 700, maxf(10, place), HORIZONTAL_ALIGNMENT_RIGHT)
	etiquette.name = "ClubHistoryTrust"

## Petit panneau posé sur la page (frise et blocs) ; la croix le referme.
static func _fenetre(page: Control, zone: Rect2, id: String, titre: String, largeur_titre: float) -> Panel:
	var fenetre := D.rect(page, zone, Charte.PANNEAU, 24, Color(V.OR, .45))
	fenetre.name = id
	fenetre.mouse_filter = Control.MOUSE_FILTER_STOP
	fenetre.z_index = 5
	V.titre(fenetre, 24, 46, "people", titre, largeur_titre)
	var fermer := V.zone_cliquable(fenetre, Rect2(zone.size.x - 66, 12, 50, 50), id + "Close", "Fermer", 999)
	V.styler(fermer, Color.TRANSPARENT, Charte.FILET, 999, 1)
	V.picto(fermer, Rect2(13, 13, 24, 24), "close", Charte.IVOIRE)
	fermer.pressed.connect(func(): fenetre.visible = false)
	fenetre.visible = false
	return fenetre

static func _fenetre_arrivees(app: Control, page: Control, arrivees: Array) -> Panel:
	var visibles: Array = arrivees.slice(maxi(0, arrivees.size() - 10))
	var h := 84 + visibles.size() * 46.0 + 12
	var fenetre := _fenetre(page, Rect2(COACH_X - 100, HAUT + BAS_H - h, COACH_W + 200, h), "ClubHistoryMovesPanel", "Prises de poste", 500)
	for i in visibles.size():
		var move: Dictionary = visibles[i]
		var texte := "Saison %s · %s  →  %s" % [G.season_label(move.arrivalSeason) if move.has("arrivalSeason") else "—", move.get("from_name", "—"), move.get("to_name", "—")]
		D.line(fenetre, Vector2(24, 76 + i * 46.0), Vector2(fenetre.size.x / C.density - 24, 76 + i * 46.0), Charte.FILET)
		V.ecrire(fenetre, 24, 108 + i * 46.0, texte, V.taille_pour(texte, 26, COACH_W + 150, 600, 22), Charte.IVOIRE, 600, COACH_W + 152).name = "ClubHistoryMove%d" % i
	return fenetre

# --- Performances individuelles --------------------------------------------------------------------------------------

static func _individuel(app: Control, page: Control, carte: Control) -> void:
	var registre: Dictionary = app.model.get("clubLife", {}).get("playerMatchHistory", {})
	var titre := V.titre(carte, 16, 38, "people", "Performances individuelles", PERF_W - 280, 28)
	titre.tooltip_text = "Saison en cours, matchs du club."
	_meneurs(app, carte)
	if not registre.get("available", false): return
	var actif: bool = registre.get("enabled", false)
	# Interrupteur du suivi : un clic l'allume (confirmation en place) ; il ne s'éteint plus ensuite.
	var inter := V.zone_cliquable(carte, Rect2(PERF_W - 82, 10, 66, 36), "PlayerMatchHistorySwitch" if actif else "PlayerMatchHistoryEnable", "Suivi individuel activé" if actif else "Activer le suivi individuel", 999)
	V.styler(inter, Charte.GAIN if actif else Charte.PANNEAU_3, Color.TRANSPARENT if actif else Charte.IVOIRE_3, 999, 0 if actif else 1)
	D.rect(inter, Rect2(34 if actif else 4, 4, 28, 28), Charte.IVOIRE if actif else Charte.IVOIRE_2, 999)
	if not actif:
		# Fermé en match et hors saison régulière : l’interrupteur garde son dessin, le mot est posé à sa gauche.
		var cle: String = Ferme.periode(app)
		if cle == "ferme": cle = "phase_finale" if str(app.model.get("meta", {}).get("phase", "league")) != "league" else "indisponible"
		if Ferme.si(inter, not registre.get("canEnable", false), cle, "", Ferme.ECRAN):
			Ferme.etiquette(carte, Rect2(PERF_W - 256, 10, 166, 36), cle, "PlayerMatchHistoryClosed")
		inter.pressed.connect(func():
			app.confirm("Suivre les performances individuelles", "Seuls les prochains matchs seront suivis, dans cette carrière.", func(): app._command("player_match_history_enable", {"context": registre.context.duplicate(true), "confirmed": true})))
		return
	var dossier := _dossier(app, page, registre)
	var nombre := "%d / 40" % int(registre.get("recordedMatches", 0))
	var l := V.largeur_texte(nombre, 22) + 46
	var ouvrir := V.zone_cliquable(carte, Rect2(PERF_W - 92 - l, 10, l, 36), "PerformanceRecorded", "%s suivis sur 40 au maximum. Le suivi continue d’une saison à l’autre." % Analyse._matches(int(registre.get("recordedMatches", 0))), 999)
	V.styler(ouvrir, Color(Charte.IVOIRE, .07), Charte.FILET, 999, 1)
	V.ecrire(ouvrir, 12, 26, nombre, 22, Charte.IVOIRE, 700, l - 36)
	V.trait_svg(ouvrir, Rect2(l - 28, 9, 18, 18), "M9 5L16 12L9 19", Charte.IVOIRE_2)
	# Disponible d'un clic tant qu'il n'est pas activé ; un clic ouvre le dossier détaillé.
	ouvrir.pressed.connect(func():
		app.management_ui[KEY_DOSSIER] = true
		dossier.visible = true
		(dossier.find_child("PerformancePlayerChoice", true, false) as OptionButton).grab_focus())

## Les quatre meneurs de la saison (feuilles de match) : visage, nom, chiffre et part dans le total de l'équipe.
static func _meneurs(app: Control, carte: Control) -> void:
	var mesures := [["plaquages", "Plaquages", Charte.MORAL], ["essais", "Essais", Charte.GAIN], ["points", "Points", V.OR], ["metres", "Mètres", Charte.CONFIANCE]]
	var petit := C.dense()
	var w := (PERF_W - 32 - 14) / 2.0
	for i in mesures.size():
		var cle: String = mesures[i][0]
		var meilleur: Dictionary = {}
		var valeur := 0
		var total := 0
		for joueur: Dictionary in app.model.get("squad", []):
			var chiffre: Variant = NotesMatch.joueur(app.model, str(joueur.get("id", ""))).get(cle)
			if chiffre == null: continue
			total += int(chiffre)
			if int(chiffre) > valeur:
				valeur = int(chiffre)
				meilleur = joueur
		var zone := Rect2(16 + (i % 2) * (w + 14), 54 + (i / 2) * 78.0, w, 76)
		var couleur: Color = mesures[i][2]
		D.line(carte, zone.position, zone.position + Vector2(zone.size.x, 0), Charte.FILET)
		var case_ := Control.new()
		case_.name = "ClubHistoryLeader_" + cle
		case_.mouse_filter = Control.MOUSE_FILTER_PASS
		carte.add_child(case_)
		D.place(case_, zone)
		var x := 0.0
		if not petit:
			if meilleur.is_empty(): D.rect(case_, Rect2(0, 14, 52, 52), Color.TRANSPARENT, 999, Color(Charte.IVOIRE, .2))
			else: V.visage(app, case_, Rect2(0, 14, 52, 52), meilleur.get("id"), str(meilleur.get("name", "")), Color.TRANSPARENT)
			x = 62.0
		var place := w - x - 4
		if meilleur.is_empty():
			V.ecrire(case_, x, 33, "—", 24, Charte.IVOIRE_3, 700, place)
		else:
			var nom := Kit.casse(str(meilleur.get("name", "")))
			if V.largeur_texte(nom, 24) > place: nom = Kit.casse(str(meilleur.get("name", "")), true)
			var poste := str(Postes.primary_caption(meilleur))
			V.ecrire(case_, x, 33, nom, V.taille_pour(nom, 24, place, 700, 20), Charte.IVOIRE, 700, place)
			var reste := place - V.largeur_texte(nom, 24) - 10
			if V.largeur_texte(poste, 19, 500) <= reste: V.ecrire(case_, x + V.largeur_texte(nom, 24) + 10, 33, poste, 19, Charte.IVOIRE_3, 500, reste)
		var legende := str(mesures[i][1]).to_upper()
		V.ecrire(case_, x, 62, legende, 19, couleur, 700, V.largeur_texte(legende, 19) + 2)
		var apres := x + V.largeur_texte(legende, 19) + 8
		var chiffre_texte := str(valeur) if not meilleur.is_empty() else "—"
		V.ecrire(case_, apres, 63, chiffre_texte, 24, Charte.IVOIRE, 800, V.largeur_texte(chiffre_texte, 24, 800) + 2).name = "ClubHistoryLeaderValue_" + cle
		apres += V.largeur_texte(chiffre_texte, 24, 800) + 10
		var rail := w - apres - 6
		if rail > 20:
			D.rect(case_, Rect2(apres, 51, rail, 8), Charte.PANNEAU_3, 999)
			if total > 0: D.rect(case_, Rect2(apres, 51, maxf(8.0, rail * float(valeur) / float(total)), 8), couleur, 999)
		if not meilleur.is_empty():
			var bulle := "%s · %d sur %d (%s de l’équipe)" % [str(meilleur.get("name", "")), valeur, total, str(mesures[i][1]).to_lower()]
			case_.tooltip_text = bulle
			if EntityLink.available(app, "player", meilleur.get("id")):
				var lien := V.zone_cliquable(case_, Rect2(0, 2, w, 74), "ClubHistoryLeaderOpen_" + cle, bulle)
				EntityLink.bind(lien, app, EntityLink.target("player", meilleur.get("id")), str(meilleur.get("name", "")))

# --- Dossier d'un joueur suivi ---------------------------------------------------------------------------------------

static func _club_nom(app: Control, id: Variant) -> String:
	var club := Competition._target_club(app, str(id))
	return G.club_name(club) if not club.is_empty() else "un autre club"

static func _nom_lien(app: Control, parent: Control, zone: Rect2, texte: String, cible: Dictionary, id: String, taille: float, couleur: Color = Charte.IVOIRE) -> void:
	var t := V.taille_pour(texte, taille, zone.size.x - 8, 700, 20)
	if cible.is_empty() or not EntityLink.available(app, str(cible.kind), cible.id):
		V.ecrire(parent, zone.position.x + 4, zone.position.y + zone.size.y / 2.0 + t * .36, texte, t, couleur, 700, zone.size.x - 8)
		return
	var lien := V.zone_cliquable(parent, zone, id, texte, 8)
	V.ecrire(lien, 4, zone.size.y / 2.0 + t * .36, texte, t, couleur, 700, zone.size.x - 8)
	var souligne := minf(V.largeur_texte(texte, t), zone.size.x - 8)
	D.line(lien, Vector2(4, zone.size.y - 6), Vector2(4 + souligne, zone.size.y - 6), Color(Charte.IVOIRE, .35))
	EntityLink.bind(lien, app, cible, texte)

static func _dossier(app: Control, page: Control, registre: Dictionary) -> Panel:
	var dossier := _fenetre(page, Rect2(0, V.FRISE_Y, V.LARGEUR, HAUT + BAS_H - V.FRISE_Y), "PerformanceDossier", "Performances individuelles", 520)
	var fermer := dossier.find_child("PerformanceDossierClose", true, false) as Button
	fermer.pressed.connect(func(): app.management_ui[KEY_DOSSIER] = false)
	var info := Pastilles.info("Les cinq derniers matchs de chaque joueur, sur les 40 derniers matchs du club. %s" % Copy.notice("performance", registre.get("notice", "")), "i", "PerformanceInfo")
	Pastilles.poser(dossier, info, 560, 22)
	var joueurs: Array = registre.get("players", [])
	if joueurs.is_empty():
		V.ecrire(dossier, 24, 130, "Aucun joueur dans l’effectif actuel.", 28, Charte.IVOIRE_2, 600, 900)
		return dossier
	var choix := OptionButton.new()
	choix.name = "PerformancePlayerChoice"
	choix.fit_to_longest_item = false
	choix.get_popup().max_size.y = C.px(640)
	choix.add_theme_font_override("font", C.BOLD)
	choix.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(24)))
	Kit.styler_liste(choix)
	for joueur: Dictionary in joueurs:
		choix.add_item("%s · %s · %s" % [str(joueur.name), str(joueur.pos), Analyse._matches(joueur.get("matches", []).size())])
	dossier.add_child(choix)
	D.place(choix, Rect2(620, 14, 760, 48))
	var detail := Control.new()
	detail.name = "PerformancePlayerDetail"
	detail.mouse_filter = Control.MOUSE_FILTER_PASS
	dossier.add_child(detail)
	D.place(detail, Rect2(24, 84, V.LARGEUR - 48, HAUT + BAS_H - V.FRISE_Y - 100))
	var lecture: Dictionary = app.management_ui
	var dessiner := func(index: int):
		for enfant in detail.get_children():
			detail.remove_child(enfant)
			enfant.queue_free()
		if index < 0 or index >= joueurs.size(): return
		var joueur: Dictionary = joueurs[index]
		lecture.performance_player_id = str(joueur.get("id", ""))
		_detail(app, detail, joueur)
	choix.item_selected.connect(func(index: int):
		lecture[KEY_DOSSIER] = true
		dossier.visible = true
		dessiner.call(index))
	var choisi := maxi(0, joueurs.find_custom(func(p: Dictionary): return str(p.get("id", "")) == str(lecture.get("performance_player_id", ""))))
	choix.select(choisi)
	dessiner.call(choisi)
	dossier.visible = bool(app.management_ui.get(KEY_DOSSIER, false))
	return dossier

static func _detail(app: Control, detail: Control, joueur: Dictionary) -> void:
	var matchs: Array = joueur.get("matches", [])
	V.visage(app, detail, Rect2(0, 0, 96, 96), joueur.get("id"), str(joueur.get("name", "")), V.OR)
	_nom_lien(app, detail, Rect2(112, 8, 560, 56), str(joueur.name), EntityLink.target("player", str(joueur.get("id", ""))), "PerformancePlayerLink", 36)
	if matchs.is_empty():
		Pastilles.poser(detail, Pastilles.pastille("Aucun match suivi", Charte.IVOIRE_2, "clock", "Pas encore de match suivi pour ce joueur.", 22, "PerformanceNoTracked"), 112, 70)
		return
	var resume := "%s minutes jouées · %s%s" % [Analyse._value(joueur.get("minutes")), Analyse._matches(matchs.size()), Analyse._partial(int(joueur.get("measuredMatches", 0)), matchs.size())]
	V.ecrire(detail, 116, 90, resume, V.taille_pour(resume, 22, 640, 600, 19), Charte.IVOIRE_2, 600, 660)
	var mesures := [["tries", "Essais", Charte.GAIN], ["penaltyGoals", "Pénalités réussies", V.OR], ["penaltyMisses", "Tirs de pénalité manqués", Charte.PERTE]]
	for i in mesures.size():
		var m: Dictionary = joueur.get("metrics", {}).get(mesures[i][0], {})
		var ratio := "—"
		if m.get("per80") != null: ratio = ("%.2f" % float(m.per80)).replace(".", ",")
		var y := 128 + i * 74.0
		var case_ := D.rect(detail, Rect2(0, y, 760, 64), Charte.PANNEAU_2, 12)
		var texte := "%s · %s au total · par 80 min : %s" % [str(mesures[i][1]), Analyse._value(m.get("total")), ratio]
		V.ecrire(case_, 20, 42, texte, V.taille_pour(texte, 26, 716, 700, 20), mesures[i][2], 700, 724)
	var colonnes := [["SAISON · SEMAINE", 800, 250], ["CLUB", 1060, 380], ["CONTRE", 1450, 380], ["MIN.", 1840, 90], ["ESSAIS", 1940, 110], ["PÉN. +/−", 2060, 140]]
	for colonne: Array in colonnes: V.ecrire(detail, colonne[1], 28, colonne[0], 20, Charte.IVOIRE_3, 700, colonne[2])
	for i in matchs.size():
		var m: Dictionary = matchs[i]
		var y := 44 + i * 62.0
		D.line(detail, Vector2(800, y), Vector2(2200, y), Charte.FILET)
		var cle := str(m.get("key", i)).validate_node_name()
		V.ecrire(detail, 800, y + 40, "%s · S%d" % [V.saison_courte(G.season_label(m.season)), int(m.week) + 1], 24, Charte.IVOIRE_2, 600, 250)
		_nom_lien(app, detail, Rect2(1056, y + 6, 380, 50), _club_nom(app, m.get("clubId")), EntityLink.target("club", m.get("clubId")), "PerformanceAppearanceClub_" + cle, 24)
		_nom_lien(app, detail, Rect2(1446, y + 6, 380, 50), _club_nom(app, m.get("opponent")), EntityLink.target("club", m.get("opponent")), "PerformanceAppearanceOpponent_" + cle, 24)
		V.ecrire(detail, 1840, y + 40, Analyse._value(m.get("minutes")), 24, Charte.IVOIRE, 700, 90)
		V.ecrire(detail, 1940, y + 40, Analyse._value(m.get("tries")), 24, Charte.IVOIRE, 700, 110)
		V.ecrire(detail, 2060, y + 40, "%s / %s" % [Analyse._value(m.get("penaltyGoals")), Analyse._value(m.get("penaltyMisses"))], 24, Charte.IVOIRE, 700, 140)
