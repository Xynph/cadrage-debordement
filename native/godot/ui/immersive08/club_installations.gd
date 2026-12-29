extends "res://ui/immersive08/club_conseil.gd"
## Écran Club, vue d'ensemble : installations, « À décider » et vestiaire.

const RANG_VESTIAIRE := 52.0
const HAUT_VESTIAIRE := 168.0
## Place gardée à droite d'un nom pour son (i).
const PLACE_INFO := 40.0

static func _installations(panneau: Panel, app: Control, finance: Dictionary, strategie: Dictionary) -> void:
	var largeur := panneau.size.x / C.density
	var vers_projets := func(): _tab(app, "infrastructure", "ClubTab_infrastructure")
	_lien(panneau, Rect2(largeur - 24 - 260, 12, 260, 36), "Projets et devis →", vers_projets, "ClubFacilityDetails", 18).alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var devis: Variant = finance.get("facility")
	var academie: Variant = app.model.get("clubLife", {}).get("academyPathways", {}).get("facilities")
	var suivi: Dictionary = app.model.get("clubLife", {}).get("academyFollowUp", {})
	var centre_ouvert: bool = suivi.get("available", false) == true
	var soutien: Dictionary = app.model.get("clubLife", {}).get("clubSupport", {})
	var medical: Array = soutien.get("medical", {}).get("players", [])
	var fans: Dictionary = strategie.get("fans", {})
	var rangees: Array = []
	var valeur := "—"
	if devis is Dictionary: valeur = "Fait cette saison" if devis.get("used", false) else "Niveau %s · %s" % [G.n(devis.nextLevel), Pastilles.euros_courts(devis.cost)]
	rangees.append({"id": "ClubFacilityTraining", "nom": "Centre d’entraînement", "segments": [10, int(devis.level)] if devis is Dictionary else [], "detail": "" if devis is Dictionary else "Niveau indisponible", "valeur": valeur, "action": vers_projets})
	rangees.append({"id": "ClubFacilityMedical", "nom": "Cellule médicale", "segments": [], "detail": "%s suivi%s" % [G.n(medical.size()), "s" if medical.size() > 1 else ""] if not soutien.is_empty() else "—", "valeur": "Travail du club", "action": func(): app._navigate("Travail du club")})
	var academie_valeur := G.n(academie) + " / 3" if academie != null else "Niveau indisponible"
	var academie_detail := ""
	if academie == null and centre_ouvert:
		academie_valeur = "%s / %s" % [G.n(suivi.get("total", 0)), G.n(suivi.get("capacity", 75))]
		academie_detail = "%s Juniors · %s Espoirs" % [G.n(suivi.get("juniors", {}).get("count", 0)), G.n(suivi.get("espoirs", {}).get("count", 0))]
	rangees.append({"id": "ClubFacilityAcademy", "nom": "Académie", "segments": [3, int(academie)] if academie != null else [], "detail": academie_detail, "valeur": academie_valeur, "action": func(): app._navigate("Centre")})
	var public := "—"
	if fans.has("capacity") and fans.has("expectedAttendance"): public = "%s / %s" % [_milliers(fans.expectedAttendance), _milliers(fans.capacity)]
	elif fans.has("capacity"): public = _milliers(fans.capacity) + " places"
	rangees.append({"id": "ClubFacilityStadium", "nom": str(G.identity(app.model.club).get("stadium", "Le stade")), "segments": [], "detail": "", "valeur": public, "action": func(): _tab(app, "territory", "ClubTab_overview")})
	var pas := (panneau.size.y / C.density - 62.0 - 8.0) / rangees.size()
	for i in rangees.size():
		var donnees: Dictionary = rangees[i]
		var haut := 62.0 + i * pas
		D.line(panneau, Vector2(16, haut), Vector2(largeur - 16, haut), Charte.FILET)
		var rangee := _rangee(panneau, Rect2(16, haut + 2, largeur - 32, pas - 4), str(donnees.id), str(donnees.nom), donnees.action)
		var milieu := (pas - 4) / 2.0
		ConseilLettre.picto_ligne(rangee, str(donnees.id), Rect2(6, milieu - 46, 32, 32))
		var nom := Kit.texte(rangee, 50, milieu - 22, str(donnees.nom), Charte.IVOIRE, 360, 22)
		nom.add_theme_font_override("font", Kit.texte_gras())
		var etat := ConseilLettre.etat_installation(str(donnees.id), app, finance, strategie)
		var segments: Array = donnees.segments
		if not segments.is_empty():
			var teinte: Color = etat.get("couleur", Charte.IVOIRE_2)
			var part := 210.0 / int(segments[0])
			for n in int(segments[0]):
				D.rect(rangee, Rect2(50 + n * part, milieu - 4, part - 4, 12), teinte if n < int(segments[1]) else Charte.PANNEAU_3, 2)
			Kit.texte(rangee, 272, milieu + 8, "%d / %d" % [int(segments[1]), int(segments[0])], Charte.IVOIRE, 90, 18).name = "ClubFacilityLevel"
		elif not str(donnees.detail).is_empty():
			Kit.texte(rangee, 50, milieu + 8, str(donnees.detail), Charte.IVOIRE_2, 360, 18)
		if not etat.is_empty():
			var porte := Control.new()
			porte.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rangee.add_child(porte)
			D.place(porte, Rect2(50, milieu + 14, 330, 44))
			ConseilLettre.pastille_ligne(porte, etat, 0, str(donnees.id) + "Etat")
		var chiffre := D.text(rangee, largeur - 76, milieu + 8, str(donnees.valeur), 22, Charte.IVOIRE, 700, 230, HORIZONTAL_ALIGNMENT_RIGHT)
		chiffre.name = str(donnees.id) + "Valeur"
		Kit.texte(rangee, largeur - 46, milieu + 8, "→", Charte.IVOIRE_2, 26, 20, HORIZONTAL_ALIGNMENT_RIGHT)

# --- À décider -----------------------------------------------------------------------------------------------------------

static func _decider(panneau: Panel, app: Control, finance: Dictionary, board: Dictionary, strategie: Dictionary) -> void:
	var largeur := panneau.size.x / C.density
	var suivi := func(): _open_strategy(app, 1)
	var elements: Array = []
	var en_attente: Array = board.get("objectives", []).filter(func(objectif: Dictionary): return objectif.get("status") == "pending")
	en_attente.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.get("deadline", 0)) < int(b.get("deadline", 0)))
	if en_attente.is_empty():
		elements.append({"id": "ClubFixMilestone", "icone": "flag", "teinte": Pastilles.BLEU, "titre": "Aucun jalon fixé", "detail": "", "action": "Fixer", "ouvrir": suivi})
	else:
		var jalon: Dictionary = en_attente[0]
		var libelle := str(GOALS.get(str(jalon.get("type", "")), "conseil")).to_lower()
		elements.append({"id": "ClubNextMilestone", "icone": "flag", "teinte": Pastilles.BLEU, "titre": ("Jalon : %s" if C.dense() else "Prochain jalon : %s") % libelle, "detail": SemaineDate.echeance(app.model, int(jalon.deadline)) if jalon.has("deadline") else "—", "action": "Suivre", "ouvrir": suivi})
	var devis: Variant = finance.get("facility")
	if devis is Dictionary and not devis.get("used", false):
		var element := {"id": "ClubQuoteLink", "icone": "home", "teinte": Pastilles.ORANGE, "titre": "Devis : centre niveau %s" % G.n(devis.nextLevel), "detail": Pastilles.euros_courts(devis.cost), "bulle": "%s · 1 par saison" % G.euros(devis.cost), "action": "Voir le devis", "ouvrir": func(): _tab(app, "infrastructure", "ClubTab_infrastructure")}
		if not devis.get("affordable", true): element["pastille"] = ["Trésorerie insuffisante", Pastilles.ORANGE, func(): app._navigate("Finances")]
		elements.append(element)
	if strategie.get("available", false):
		elements.append({"id": "ClubBoardRequest", "icone": "mail", "teinte": Pastilles.VIOLET, "titre": "Demande à la direction", "detail": "possible cette semaine", "action": "Présenter", "ouvrir": suivi})
	Pastilles.poser_a_droite(panneau, Pastilles.pastille(str(elements.size()), Pastilles.ORANGE, "", "À décider", 18, "ClubDecideCount"), largeur - 24, 14)
	for i in mini(3, elements.size()):
		var element: Dictionary = elements[i]
		var haut := 62.0 + i * 100.0
		D.line(panneau, Vector2(16, haut), Vector2(largeur - 16, haut), Charte.FILET)
		var cadre := D.rect(panneau, Rect2(16, haut + 14, 56, 56), Color(element.teinte, .18), Charte.RAYON_CARTE)
		cadre.name = "ClubDecideRow%d" % i
		U.icon(cadre, str(element.icone), Vector2(13, 13), element.teinte, 30)
		var titre := _texte_lignes(panneau, 90, haut + 14, largeur - 90 - 230, str(element.titre), 20, Kit.texte_gras(), Charte.IVOIRE, 1)
		titre.name = "ClubDecideTitle%d" % i
		titre.mouse_filter = Control.MOUSE_FILTER_PASS
		titre.tooltip_text = str(element.get("bulle", element.titre))
		var x := 90.0
		if not str(element.detail).is_empty():
			var large := Kit.largeur(str(element.detail), 18) + 4.0
			Kit.texte(panneau, x, haut + 80, str(element.detail), Charte.IVOIRE_2, large, 18)
			x += large + 10.0
		if element.has("pastille"):
			var pastille: Array = element.pastille
			_puce_lien(panneau, x, haut + 73, str(pastille[0]), pastille[1], "ClubDecideBadge%d" % i, pastille[2])
		Kit.bouton_ivoire(panneau, Rect2(largeur - 24 - 196, haut + 10, 196, 46), str(element.action), element.ouvrir, str(element.id))
	if elements.is_empty(): Kit.texte(panneau, 24, 100, "Rien à trancher cette semaine.", Charte.IVOIRE, 600, 20).name = "ClubDecideNone"

# --- Vestiaire -----------------------------------------------------------------------------------------------------------

static func _portrait(parent: Control, zone: Rect2, joueur: Dictionary, bord: Color) -> void:
	load("res://ui/immersive08/office_priorites_groupe.gd")._portrait_cercle(parent, zone, joueur, bord)

## Nom de joueur à la largeur de son texte (« Angus Forbes », sinon « A. Forbes ») : son (i) le suit immédiatement.
static func _nom_avec_info(app: Control, parent: Control, x: float, y: float, place: float, nom_complet: String, joueur_id: String, id: String) -> Button:
	var texte := Kit.casse(nom_complet)
	if Kit.largeur(texte, 18) + 6.0 > place: texte = Kit.casse(nom_complet, true)
	return Kit.nom(app, parent, Rect2(x, y, minf(place, Kit.largeur(texte, 18) + 6.0), 34), texte, joueur_id, id, Charte.IVOIRE, 18)

static func _vestiaire(panneau: Panel, app: Control) -> void:
	var largeur := panneau.size.x / C.density
	var vers_vestiaire := func(): app._navigate("Vestiaire")
	_lien(panneau, Rect2(largeur - 24 - 270, 12, 270, 36), "Entrer au vestiaire →", vers_vestiaire, "ClubLockerAction", 18).alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var squad: Array = app.model.get("squad", [])
	var absents: Array = []
	for joueur: Variant in squad:
		if joueur is Dictionary and not Etat.indisponibilite(joueur).is_empty(): absents.append(joueur)
	var moral: Variant = app.model.meta.get("morale")
	var chiffres := [
		["ClubMorale", "Moral", G.n(moral) if moral != null else "—", "", Pastilles.BLEU, Rect2(18, 62, 96, 96)],
		["ClubAvailable", "Disponibles", str(P.aptes(app.model)), "/ %d" % squad.size(), Pastilles.VERT, Rect2(118, 62, 140, 96)]]
	for chiffre: Array in chiffres:
		var zone: Rect2 = chiffre[5]
		var bouton := _rangee(panneau, zone, str(chiffre[0]), "%s · %s %s · vestiaire" % [chiffre[1], chiffre[2], chiffre[3]], vers_vestiaire, false)
		# Mini-courbe du moral au survol (relevé hebdomadaire du moteur).
		if str(chiffre[0]) == "ClubMorale": preload("res://ui/mini_courbe_survol.gd").lier(app, bouton, "morale", "Moral du vestiaire")
		var valeur := D.text(bouton, 6, 52, str(chiffre[2]), 48, chiffre[4], 800, 90)
		valeur.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
		var fin := 6.0 + Charte.TITRE_EXTRA_ITALIQUE.get_string_size(str(chiffre[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(48))).x / C.density
		if not str(chiffre[3]).is_empty(): Kit.texte(bouton, fin + 8, 50, str(chiffre[3]), Charte.IVOIRE_2, 70, 19)
		Kit.etiquette(bouton, 6, 82, str(chiffre[1]), zone.size.x - 8)
	# Leader du vestiaire : le nom ouvre la fiche, le (i) la mini-fiche.
	var relation: Dictionary = app.model.get("clubLife", {}).get("relationships", {})
	var chef := P.player(app.model, str(relation.get("leaderId", "")))
	var tuile_chef := Control.new()
	tuile_chef.name = "ClubLeader"
	tuile_chef.mouse_filter = Control.MOUSE_FILTER_PASS
	panneau.add_child(tuile_chef)
	D.place(tuile_chef, Rect2(264, 62, largeur - 282, 96))
	if chef.is_empty(): Kit.texte(tuile_chef, 6, 54, "Capitaine à déterminer", Charte.IVOIRE_2, 210, 18)
	else:
		_portrait(tuile_chef, Rect2(0, 20, 56, 56), chef, Pastilles.ORANGE)
		var place_chef := largeur - 282 - 64
		var nom := _nom_avec_info(app, tuile_chef, 64, 18, place_chef - PLACE_INFO, str(chef.get("name", "")), str(chef.get("id", "")), "ClubLeaderLink")
		nom.accessibility_name = str(chef.get("name", "")) + " · leader du vestiaire"
		var poste := str(chef.get("pos", ""))
		var role := "capitaine · %s" % poste if not poste.is_empty() else "capitaine"
		if Kit.largeur(role, 16) + 4.0 > place_chef: role = "capitaine"
		var sous := Kit.texte(tuile_chef, 68, 74, role, Charte.IVOIRE_2, place_chef - 4, 16)
		sous.tooltip_text = poste
	var actions := _actions_vestiaire(app)
	absents.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.get("injury", 0)) > float(b.get("injury", 0)))
	# Aucun défilement : les absents qui ne tiennent pas sont comptés sur une ligne qui ouvre l'Effectif.
	var places := int((panneau.size.y / C.density - HAUT_VESTIAIRE - 8.0) / RANG_VESTIAIRE) - actions.size()
	var montres := absents.size() if absents.size() <= places else places - 1
	var haut := HAUT_VESTIAIRE
	for i in montres:
		_rang_absent(panneau, app, absents[i], haut, i, largeur)
		haut += RANG_VESTIAIRE
	if montres < absents.size():
		D.line(panneau, Vector2(16, haut), Vector2(largeur - 16, haut), Charte.FILET)
		var reste := _rangee(panneau, Rect2(16, haut + 2, largeur - 32, RANG_VESTIAIRE - 4), "ClubAbsentMore", "Autres absents", func(): app._navigate("Effectif"), false)
		Kit.texte(reste, 54, 30, "+ %s" % P.plural(absents.size() - montres, "autre absent", "autres absents"), Charte.IVOIRE, 360, 18)
		Kit.texte(reste, largeur - 44, 30, "→", Charte.IVOIRE_2, 30, 20, HORIZONTAL_ALIGNMENT_RIGHT)
		haut += RANG_VESTIAIRE
	elif absents.is_empty():
		D.line(panneau, Vector2(16, haut), Vector2(largeur - 16, haut), Charte.FILET)
		Kit.texte(panneau, 24, haut + 32, "Aucun absent", Pastilles.VERT, 400, 19).name = "ClubAbsentNone"
		haut += RANG_VESTIAIRE
	for action: Dictionary in actions:
		D.line(panneau, Vector2(16, haut), Vector2(largeur - 16, haut), Charte.FILET)
		U.icon(panneau, str(action.icone), Vector2(24, haut + 13), action.teinte, 26)
		var texte := str(action.texte)
		var large := minf(Kit.largeur(texte, 18) + 4.0, largeur - 62 - 190)
		Kit.texte(panneau, 62, haut + 33, texte, Charte.IVOIRE, large, 18)
		if action.has("pastille"):
			var etiquette := Pastilles.pastille(str(action.pastille), action.teinte, "", "", 16)
			# Trop longue pour tenir avant le bouton, elle est laissée de côté : le libellé du bouton dit déjà l'état.
			if 70 + large + etiquette.get_combined_minimum_size().x <= largeur - 196: Pastilles.poser(panneau, etiquette, 70 + large, haut + 12)
			else: etiquette.free()
		var bouton := Kit.bouton_ivoire(panneau, Rect2(largeur - 188, haut + 6, 170, 40), str(action.libelle), action.ouvrir, str(action.id))
		bouton.accessibility_name = "%s · %s" % [action.libelle, texte]
		haut += RANG_VESTIAIRE

static func _rang_absent(panneau: Panel, app: Control, joueur: Dictionary, haut: float, i: int, largeur: float) -> void:
	var id := str(joueur.get("id", ""))
	D.line(panneau, Vector2(16, haut), Vector2(largeur - 16, haut), Charte.FILET)
	var teinte: Color = Pastilles.BLEU if Etat.indisponibilite(joueur) == "selection" else Pastilles.ROUGE
	_portrait(panneau, Rect2(24, haut + 5, 42, 42), joueur, teinte)
	var nom := _nom_avec_info(app, panneau, 72, haut + 9, 168, str(joueur.get("name", "")), id, "ClubAbsentName%d" % i)
	nom.focus_mode = Control.FOCUS_ALL
	Kit.focus_clavier(nom)
	var statut := _statut_absent(joueur)
	# La colonne de l'état commence après la place du (i) ; trop long, il se réduit au mot (le détail reste en infobulle).
	var debut := 72.0 + 168.0 + PLACE_INFO
	var place := largeur - 96.0 - debut
	var court := statut if Kit.largeur(statut, 17) + 4.0 <= place else statut.get_slice(" · ", 0)
	var texte := Kit.texte(panneau, debut, haut + 33, court, teinte, place, 17)
	texte.tooltip_text = statut
	texte.name = "ClubAbsentState%d" % i
	_lien(panneau, Rect2(largeur - 92, haut + 9, 74, 34), "Fiche", func(): app.navigation_controller.open_entity({"kind": "player", "id": id}), "ClubAbsentSheet%d" % i, 18).alignment = HORIZONTAL_ALIGNMENT_RIGHT

## Entretiens demandés, réunion du groupe proposée et prochain match : seulement ce que le jeu propose cette semaine.
static func _actions_vestiaire(app: Control) -> Array:
	var actions: Array = []
	var Panneau: Script = load("res://ui/conversation_panneau.gd")
	var demandes: Variant = Panneau.donnees(app.model).get("courriers", [])
	if demandes is Array and not demandes.is_empty():
		var vers_entretiens := func():
			app.management_ui["immersive08_locker_tab"] = "people"
			app._navigate("Vestiaire")
		actions.append({"id": "ClubTalks", "icone": "mail", "teinte": Pastilles.ORANGE, "texte": "Veulent te voir", "pastille": str(demandes.size()), "libelle": "Entretiens", "ouvrir": vers_entretiens})
	var en_cours: Dictionary = Panneau.courante_groupe(app.model)
	var reprise := not en_cours.is_empty() and not bool(en_cours.get("fini", false))
	var reunions: Variant = Panneau.donnees_groupe(app.model).get("reunions", [])
	if reprise or (reunions is Array and not reunions.is_empty()):
		var invitation := str(en_cours.get("invitation", "")) if reprise else str(reunions[0].get("invitation", ""))
		actions.append({"id": "ClubGroupMeeting", "icone": "people", "teinte": Pastilles.TURQUOISE, "texte": "Réunion du groupe", "pastille": "en cours" if reprise else "proposée", "libelle": "Reprendre" if reprise else "Réunir", "ouvrir": func(): Panneau.parler_groupe(app, invitation)})
	var match_suivant := P.next_fixture(app.model)
	if not match_suivant.is_empty():
		var chez_nous: bool = match_suivant.get("home", {}).get("id") == app.model.club.get("id")
		var adversaire: Dictionary = match_suivant.get("away" if chez_nous else "home", {})
		actions.append({"id": "ClubNextMatch", "icone": "ball", "teinte": Pastilles.BLEU, "texte": G.club_name(adversaire), "libelle": "Préparer", "ouvrir": func(): app._navigate("Préparation")})
	return actions

static func _statut_absent(joueur: Dictionary) -> String:
	match Etat.indisponibilite(joueur):
		"blesse":
			return "Blessé · " + preload("res://ui/club_mail.gd").duree_blessure(joueur, "%d sem." % ceili(float(joueur.get("injury", 0))))
		"suspendu":
			return "Suspendu · %s" % P.plural(int(joueur.get("suspension", 1)), "match", "matchs")
		"selection": return "En sélection"
	return ""
