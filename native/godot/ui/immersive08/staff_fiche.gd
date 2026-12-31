extends RefCounted
## Fiche d'un membre du staff (maquette A, choix de Léo du 08/12/2026 : « pareil qu'une fiche joueur ») : mêmes pièces que
## player_canvas.gd (barre de retour et de précédent / suivant, bandeau d'identité, onglets, cartes, lignes, bouton de
## contrat), même grille. Seul ce que le moteur connaît est écrit : le staff n'a qu'un Niveau (en lettre, jamais en
## chiffre). Ouverte par `management_ui.staff.navigation_id` (route Staff), page dédiée de la coque.
## Exemple : `parent.add_child(StaffFiche.construire(app, personne))`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Charte = preload("res://ui/charte.gd")
const Fiche = preload("res://ui/immersive08/player_canvas.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const Notation = preload("res://ui/notation_staff.gd")
const ClubUI = preload("res://ui/immersive08/club_ui.gd")
const Conversation = preload("res://ui/conversation_fiche.gd")
const Services = preload("res://ui/immersive08/staff_services.gd")
const Negociation = preload("res://ui/immersive08/staff_negociation.gd")
const Identity = preload("res://ui/player_identity.gd")
const Ferme = preload("res://ui/ferme.gd")
const Nations = preload("res://ui/immersive08/creation_identite.gd")
const Attributs = preload("res://ui/immersive08/attributs_communs.gd")

const ONGLETS := [[0, "Vue d’ensemble"], [3, "Contrat"], [4, "Parcours"]]
## Hauteur utile : les cartes finissent à 1246, comme la fiche joueur.
const HAUTEUR := 1250.0
const TOP := 332.0
const PIED := 1246.0
const GAUCHE := 1420.0
const DROITE_X := 1440.0
const DROITE := 808.0
const EVENEMENTS := {"reference-already-retired":"Retraite", "player-conversion":"Reconversion dans le staff", "retirement":"Retraite", "voluntary-retirement":"Départ à la retraite", "contract-ended":"Fin de contrat", "ai-renewal":"Prolongation", "ai-hire":"Arrivée au club", "hire":"Arrivée au club", "renew":"Prolongation", "release":"Départ du club"}
const SERVICE_DU_ROLE := {"coach":"coaching", "assistant":"coaching", "fitness":"fitness", "medical":"medical"}

static func _vue() -> Variant: return load("res://ui/staff_view.gd")
static func _carriere() -> Variant: return load("res://ui/staff_career_view.gd")

## Membre dont la fiche prend la page (route Staff, aucune sous-page ouverte), sinon {}.
static func actuelle(app: Control) -> Dictionary:
	if app.route != "Staff" or not load("res://ui/immersive08/club_pages.gd").actuelle(app).is_empty(): return {}
	return _vue().person_by_id(app.model, str(_vue().reading(app).get("navigation_id", "")))

static func build(app: Control, canvas: Control) -> void:
	var personne := actuelle(app)
	if personne.is_empty(): return
	var page := construire(app, personne)
	canvas.add_child(page)
	D.place(page, Rect2(0, 0, 2248, HAUTEUR))

static func construire(app: Control, personne: Dictionary) -> Control:
	var page := Control.new()
	page.name = "StaffProfile"
	page.custom_minimum_size = Vector2(2248, HAUTEUR) * C.density
	C.fill(page, true)
	var infos := lire(app, personne)
	page.set_meta("staff_id", str(infos.id))
	_barre(page, app, infos)
	_bandeau(page, app, infos)
	var lecture: Dictionary = _vue().reading(app)
	var actif := int(lecture.get("fiche_tab", 0))
	if not ONGLETS.any(func(o: Array): return int(o[0]) == actif): actif = 0
	for k in ONGLETS.size():
		var index: int = ONGLETS[k][0]
		var id := "StaffProfileTab" + str(index)
		Fiche.onglet(page, Rect2(k * 236, 276, 224, 44), str(ONGLETS[k][1]), actif == index, id, func(): _aller(app, index))
	match actif:
		3:
			_contrat_complet(D.panel(page, Rect2(0, TOP, GAUCHE, PIED - TOP), "", "", "", "StaffContractFullCard"), app, infos)
			_echeances(D.panel(page, Rect2(DROITE_X, TOP, DROITE, PIED - TOP), "", "", "", "StaffServiceContractsCard"), app, infos)
		4:
			_parcours(D.panel(page, Rect2(0, TOP, GAUCHE, PIED - TOP), "", "", "", "StaffHistoryCard"), app, infos, 20)
			if infos.notre: _echanges(D.panel(page, Rect2(DROITE_X, TOP, DROITE, 300), "", "", "", "StaffTalksCard"), app, infos)
			else: _situation(D.panel(page, Rect2(DROITE_X, TOP, DROITE, 300), "", "", "", "StaffStatusCard"), infos)
			if _mentorat_possible(app, infos): _mentorat(D.panel(page, Rect2(DROITE_X, TOP + 316, DROITE, 210), "", "", "", "StaffMentoringCard"), app, infos)
		_:
			# Carrière à attributs (native/engine/attributs-staff.cjs) : la grille commune ; carrière d'avant : le Niveau et le poste.
			var carte := D.panel(page, Rect2(0, TOP, GAUCHE, 430), "", "", "", "StaffQualitiesCard")
			if Attributs.valeurs(personne).is_empty(): _qualites(carte, app, infos)
			else: _attributs(carte, app, infos)
			var y := TOP + 446
			if infos.notre and str(infos.service_id) != "club":
				_groupe(D.panel(page, Rect2(0, y, 700, PIED - y), "", "", "", "StaffGroupCard"), app, infos)
				_service(D.panel(page, Rect2(716, y, GAUCHE - 716, PIED - y), "", "", "", "StaffSameServiceCard"), app, infos, 1)
			else:
				_service(D.panel(page, Rect2(0, y, GAUCHE, PIED - y), "", "", "", "StaffSameServiceCard"), app, infos, 2)
			if infos.notre: _echanges(D.panel(page, Rect2(DROITE_X, TOP, DROITE, 300), "", "", "", "StaffTalksCard"), app, infos)
			else: _situation(D.panel(page, Rect2(DROITE_X, TOP, DROITE, 300), "", "", "", "StaffStatusCard"), infos)
			var milieu := Rect2(DROITE_X, TOP + 316, DROITE, 210)
			if _mentorat_possible(app, infos): _mentorat(D.panel(page, milieu, "", "", "", "StaffMentoringCard"), app, infos)
			else: _parcours(D.panel(page, milieu, "", "", "", "StaffHistoryCard"), app, infos, 3)
			_contrat_resume(D.panel(page, Rect2(DROITE_X, TOP + 542, DROITE, PIED - TOP - 542), "", "", "", "StaffContractCard"), app, infos)
	# Confirmation de départ EN PLACE (main_dialogues.confirmation_club), au-dessus de la carte du contrat.
	var hote := VBoxContainer.new()
	hote.name = "ClubConfirmHote"
	hote.alignment = BoxContainer.ALIGNMENT_END
	hote.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(hote)
	D.place(hote, Rect2(DROITE_X, TOP + 300, DROITE, PIED - TOP - 300))
	return page

static func _aller(app: Control, index: int) -> void:
	_vue().reading(app).fiche_tab = index
	app._render()
	ClubUI.focus(app, "StaffProfileTab" + str(index))

# --- Lecture (aucune écriture, aucune donnée inventée) -------------------------------------------------------------

static func lire(app: Control, personne: Dictionary) -> Dictionary:
	var model: Dictionary = app.model
	var vie: Dictionary = model.get("clubLife", {})
	var id := str(personne.get("id", ""))
	var carriere: Dictionary = vie.get("staffCareer", {})
	var club := int(model.get("club", {}).get("id", -1))
	var equipes: Array = model.get("staff", {}).get("teams", [])
	var equipe: Dictionary = {}
	for team: Dictionary in equipes:
		if team.get("members", []).any(func(m: Dictionary): return str(m.get("id", "")) == id):
			equipe = team
			break
	var notre := not equipe.is_empty() and int(equipe.get("id", -2)) == club
	var candidat: bool = equipe.is_empty() and carriere.get("candidates", []).any(func(m: Dictionary): return str(m.get("id", "")) == id)
	var retraite: bool = equipe.is_empty() and carriere.get("retired", []).any(func(m: Dictionary): return str(m.get("id", "")) == id)
	var service: Dictionary = {}
	var fonction := ""
	var projection: Variant = vie.get("staffServices")
	if notre and projection is Dictionary:
		for s: Dictionary in projection.get("services", []):
			for f: Dictionary in s.get("fonctions", []):
				if id in f.get("ids", []):
					service = s
					fonction = str(Services.FONCTIONS.get(str(f.get("cle", "")), ""))
			if service.is_empty() and (id in s.get("enPlus", []) or id in s.get("surnombre", [])): service = s
	var service_id := str(service.get("id", SERVICE_DU_ROLE.get(str(personne.get("role", "")), "club")))
	var evenements: Array = carriere.get("history", []).filter(func(e: Dictionary): return str(e.get("id", "")) == id)
	var depuis: Variant = null
	if notre:
		for e: Dictionary in evenements:
			if str(e.get("kind", "")) in ["hire", "ai-hire", "player-conversion"] and e.get("clubId") != null and int(e.clubId) == club: depuis = e.get("season")
	var negociation: Dictionary = vie.get("staffNegociation", {})
	var fiche_nego: Dictionary = negociation.get("membres", {}).get(id, {})
	var dossier: Dictionary = negociation.get("dossiers", {}).get(id, {})
	var emploi: Dictionary = _carriere()._employment_person(app, id)
	# Salaire réellement payé, sinon la paie ordinaire du club (comme le tableau) ; candidat : sa demande.
	var salaire: Variant = null
	var intitule_salaire := "Salaire"
	if emploi.get("employed", false): salaire = emploi.get("displayPaidSalary", emploi.get("paidSalary"))
	elif candidat and fiche_nego.get("demande") is Dictionary:
		salaire = fiche_nego.demande.get("salaire")
		intitule_salaire = "Salaire demandé"
	elif emploi.has("salary") and emploi.get("clubId") != null: salaire = emploi.get("displaySalary", emploi.salary)
	var statut := "Au club" if notre else "Candidat libre" if candidat else "Retraite" if retraite else str(equipe.get("name", ""))
	return {"id":id, "p":personne, "carriere":carriere, "notre":notre, "candidat":candidat, "equipe":equipe, "club":club,
		"role":_intitule(personne), "service":service, "service_id":service_id,
		"fonction":fonction, "evenements":evenements, "depuis":depuis, "emploi":emploi, "salaire":salaire,
		"intitule_salaire":intitule_salaire, "statut":statut, "nego":fiche_nego, "dossier":dossier,
		# Caractère : seulement une fois une négociation engagée (il y est alors affiché).
		"caractere":str(Negociation.MOT_TEMPERAMENT.get(str(fiche_nego.get("temperament", "")), "")) if not dossier.is_empty() else ""}

## Intitulé du poste ; ceux publiés tout en capitales reprennent la casse courante.
static func _intitule(membre: Dictionary) -> String:
	var texte := str(membre.get("roleLabel", membre.get("role", "Staff")))
	return Conversation._casse(texte) if texte == texte.to_upper() else texte

static func _titre_service(id: String) -> String:
	return str(Services.SERVICES.get(id, {}).get("titre", ""))

static func _lettre(niveau: Variant) -> Dictionary:
	return Conversation.lettre_staff(niveau)

static func _nom_service(infos: Dictionary) -> String:
	var titre := _titre_service(str(infos.service_id))
	return titre if titre.to_lower() != str(infos.role).to_lower() else ""

# --- Barre et bandeau (pièces de la fiche joueur) -------------------------------------------------------------------

static func _barre(page: Control, app: Control, infos: Dictionary) -> void:
	# Fiche ouverte depuis le Mentorat : le retour (et Échap, raccourcis_clavier.gd) y ramène.
	var mentorat := str(app.management_ui.get("retour_mentorat", "")) == str(infos.id)
	var x := Fiche.barre_retour(page, "Retour au Mentorat" if mentorat else "Retour au staff", func():
		_vue().reading(app).navigation_id = ""
		if mentorat:
			app.management_ui.erase("retour_mentorat")
			load("res://ui/immersive08/club_pages.gd").ouvrir(app, "mentorat")
		else: app._render(false), "StaffProfileMentorat" if mentorat else "StaffProfileDirectory")
	var voisins: Array = []
	var liste := "staff du club"
	if infos.candidat:
		voisins = infos.carriere.get("candidates", [])
		liste = "candidats"
	elif not infos.equipe.is_empty():
		voisins = infos.equipe.get("members", [])
		if not infos.notre: liste = str(infos.equipe.get("name", ""))
	var ids: Array[String] = []
	var noms := {}
	for m: Dictionary in voisins:
		ids.append(str(m.get("id", "")))
		noms[str(m.get("id", ""))] = str(m.get("name", ""))
	if not ids.has(str(infos.id)): return
	Fiche.barre_voisins(page, x, ids, str(infos.id), liste, func(cible: String) -> String: return str(noms.get(cible, "")),
		func(cible: String):
			if not cible.is_empty(): app.navigation_controller.open_entity({"kind":"staff", "id":cible}), "Membre")

static func _bandeau(page: Control, app: Control, infos: Dictionary) -> void:
	var personne: Dictionary = infos.p
	var apparence := personne.duplicate(true)
	apparence.portraitRole = "staff"
	var hero := Fiche.cadre_bandeau(page, G.portrait(0, C.px(210), apparence), "StaffProfileHero")
	var surtitre := "FICHE STAFF · " + str(infos.role).to_upper()
	if not _nom_service(infos).is_empty(): surtitre += " · " + _nom_service(infos).to_upper()
	var nom := Fiche.titre_bandeau(hero, surtitre, str(personne.get("name", "")), "StaffProfileKicker", "StaffProfileName")
	nom.uppercase = true
	_ajuster(hero.get_node("StaffProfileKicker") as Label)
	var faits: Array[String] = []
	if personne.has("age"): faits.append("%s ans" % G.n(personne.age))
	if infos.depuis != null: faits.append("au club depuis %s" % G.season_label(infos.depuis))
	if personne.get("sourcePlayerId") != null: faits.append("ancien joueur")
	if not str(infos.caractere).is_empty(): faits.append(str(infos.caractere))
	# Identité écrite comme sur la fiche joueur : drapeau et pays (staff dont le moteur connaît la nation), puis le reste.
	var identite := Identity.row(_nationalite(personne), 22, Charte.IVOIRE_2, app)
	identite.name = "StaffProfileFacts"
	var origine := identite.get_node_or_null("PlayerOriginFact") as Label
	if origine != null: origine.add_theme_color_override("font_color", Charte.IVOIRE)
	if not faits.is_empty():
		if identite.get_child_count() > 0: identite.add_child(C.label("·", 22, Charte.IVOIRE_2))
		identite.add_child(C.label(" · ".join(faits), 22, Charte.IVOIRE_2))
	hero.add_child(identite)
	D.place(identite, Rect2(300, 106, 1220, 34))
	var fin := Commune.echeance(app, personne)
	var accent: Color = app.get("accent") if app.get("accent") is Color else Charte.OR
	Fiche.ligne_verdict(hero, Charte.club_trait(accent), str(infos.statut), "contrat jusqu’en " + fin if fin != "—" else "",
		func(): _aller(app, 3), ["StaffVerdict", "StaffVerdictContract", "StaffVerdictPoint"])
	D.line(hero, Vector2(1600, 22), Vector2(1601, 188), Color(Charte.FILET, .9))
	if personne.get("level") != null:
		D.text(hero, 1640, 40, "NIVEAU", 17, Charte.IVOIRE_2, 700, 200)
		Notation.pastille_note(hero, 1640, 88, _lettre(personne.level), 64, "StaffProfileLevel")
	if infos.salaire != null:
		D.text(hero, 1850, 40, str(infos.intitule_salaire).to_upper(), 17, Charte.IVOIRE_2, 700, 360)
		Fiche._anton(D.text(hero, 1850, 102, G.salary(infos.salaire), 38, Charte.IVOIRE, 800, 380)).name = "StaffHeroSalary"

# --- Colonne de gauche ----------------------------------------------------------------------------------------------

## Nation d'un membre inventé (generation.nation) au format de la ligne d'identité des joueurs ; vide si inconnue.
static func _nationalite(personne: Dictionary) -> Dictionary:
	var origine: Variant = personne.get("generation")
	if not origine is Dictionary: return {}
	var code := str(origine.get("nation", ""))
	if code == "IRE": code = "IRL"
	for nation: Array in Nations.NATIONS:
		if nation[0] == code: return {"nationality":nation[2], "flagCode":nation[1], "sansSelections":true}
	return {}

## Intitulé long : la police se réduit jusqu'à ce qu'il tienne entier.
static func _ajuster(texte: Label) -> Label:
	var police: Font = texte.get_theme_font("font")
	var taille := texte.get_theme_font_size("font_size")
	var ecrit := texte.text.to_upper() if texte.uppercase else texte.text
	while taille > 8 and police.get_string_size(ecrit, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > texte.size.x:
		taille -= 1
	texte.add_theme_font_size_override("font_size", taille)
	return texte

static func _fait(card: Panel, x: float, y: float, largeur: float, libelle: String, valeur: String, couleur: Color, id: String) -> void:
	D.text(card, x, y, libelle, 20, Charte.IVOIRE_2, 500, 220, HORIZONTAL_ALIGNMENT_LEFT, true)
	var place := largeur - (130.0 if libelle.length() <= 8 else 230.0)
	var texte := D.text(card, x + largeur, y, valeur, 20, couleur, 600, place, HORIZONTAL_ALIGNMENT_RIGHT, true)
	texte.name = id
	_ajuster(texte)

## Qualités : le moteur ne note le staff que d'un Niveau ; il est situé sur l'échelle des lettres, puis son poste.
static func _qualites(card: Panel, app: Control, infos: Dictionary) -> void:
	Fiche._titre(card, "QUALITÉS")
	var personne: Dictionary = infos.p
	var rang := int(_lettre(personne.get("level")).get("bas", -1))
	D.text(card, 24, 96, "NIVEAU", 17, Charte.IVOIRE_2, 700, 300)
	var pas := (GAUCHE - 48.0) / Notation.LETTRES.size()
	for i in Notation.LETTRES.size():
		var taille := 70.0 if i == rang else 46.0
		Notation.pastille(card, 24.0 + i * pas + (pas - taille) / 2.0, 150, i, taille, "StaffLevelStep%d" % i)
		var rond := card.get_child(card.get_child_count() - 1) as Control
		if i != rang: rond.modulate.a = .22
	D.line(card, Vector2(24, 206), Vector2(GAUCHE - 24, 206), Color(Charte.FILET, .9))
	var gauche: Array = [["Fonction", str(infos.fonction) if not str(infos.fonction).is_empty() else str(infos.role)]]
	if not _titre_service(str(infos.service_id)).is_empty(): gauche.append(["Service", _titre_service(str(infos.service_id))])
	if personne.has("age"): gauche.append(["Âge", "%s ans" % G.n(personne.age)])
	if infos.depuis != null: gauche.append(["Au club depuis", G.season_label(infos.depuis)])
	if personne.get("sourcePlayerId") != null: gauche.append(["Passé", "Ancien joueur"])
	if not str(infos.caractere).is_empty() and gauche.size() < 4: gauche.append(["Caractère", str(infos.caractere)])
	# Sans colonne « service » à droite, les lignes prennent toute la carte.
	var large := GAUCHE - 48.0 if infos.service.is_empty() else 640.0
	for i in gauche.size():
		_fait(card, 24, 252.0 + i * 44.0, large, str(gauche[i][0]), str(gauche[i][1]), Charte.IVOIRE, "StaffQuality%d" % i)
	var service: Dictionary = infos.service
	if service.is_empty(): return
	D.text(card, 740, 252, "Effet du service", 20, Charte.IVOIRE_2, 500, 220, HORIZONTAL_ALIGNMENT_LEFT, true)
	var rangee := HBoxContainer.new()
	rangee.name = "StaffServiceEffect"
	rangee.alignment = BoxContainer.ALIGNMENT_END
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(rangee)
	D.place(rangee, Rect2(970, 226, GAUCHE - 24 - 970, 40))
	Services._effet(rangee, service)
	var avis: Array = Services.AVIS.get(str(service.get("avis", {}).get("verdict", "")), [])
	if not avis.is_empty(): _fait(card, 740, 296, GAUCHE - 24 - 740, "Dirigeants", str(avis[0]), avis[1], "StaffBoardView")
	_fait(card, 740, 340, GAUCHE - 24 - 740, "Postes pourvus", "%d / %d" % [int(service.get("occupes", 0)), int(service.get("vises", 0))], Charte.IVOIRE, "StaffServiceSeats")

## Attributs : les métiers à gauche (même geste que les rôles d'un joueur), la grille fixe à droite, une comparaison au choix.
static func _attributs(card: Panel, app: Control, infos: Dictionary) -> void:
	var personne: Dictionary = infos.p
	var sien := str(personne.get("metier", ""))
	var lecture: Dictionary = _vue().reading(app)
	var etat: Variant = lecture.get("attributs")
	if not etat is Dictionary or str(etat.get("id", "")) != str(infos.id): etat = {"id": infos.id, "metier": sien, "autre": ""}
	var changer := func(champ: String, valeur: String, cible: String) -> void:
		var suite: Dictionary = etat.duplicate()
		suite[champ] = valeur
		_vue().reading(app).attributs = suite
		app._render()
		ClubUI.focus(app, cible)
	Attributs.metiers(card, Rect2(12, 13, 290, 406), str(etat.metier), sien, func(id: String): changer.call("metier", id, "StaffRole_" + id))
	D.line(card, Vector2(314, 16), Vector2(315, 414), Color(Charte.FILET, .9))
	Fiche._anton(D.text(card, 338, 40, "ATTRIBUTS", 26, Charte.IVOIRE, 800, 200)).name = "CardTitle"
	Attributs.legende(card, 690, 38)
	var autre: Dictionary = {}
	var liste := OptionButton.new()
	liste.name = "StaffCompare"
	liste.add_item("Comparer à…")
	liste.set_item_metadata(0, "")
	for m: Dictionary in _comparables(app, infos, str(etat.metier)):
		liste.add_item(str(m.name) + (" · candidat" if m.get("clubId") == null else ""))
		liste.set_item_metadata(liste.item_count - 1, str(m.id))
		if str(m.id) == str(etat.autre):
			autre = m
			liste.select(liste.item_count - 1)
	# Toi aussi : même grille, même place.
	var toi: Variant = app.model.get("clubLife", {}).get("attributsManager")
	var valeurs_autre: Array = Attributs.valeurs(autre)
	if toi is Dictionary and infos.notre or toi is Dictionary and infos.candidat:
		liste.add_item("Toi")
		liste.set_item_metadata(liste.item_count - 1, "manager")
		if str(etat.autre) == "manager":
			liste.select(liste.item_count - 1)
			valeurs_autre = Attributs.LISTE.map(func(a: Array) -> Array: return [int(toi.valeurs.get(a[0], 1)), int(toi.valeurs.get(a[0], 1))])
	liste.accessibility_name = "Comparer à un autre membre du staff"
	_carriere().styler_liste(liste, 420)
	liste.item_selected.connect(func(i: int): changer.call("autre", str(liste.get_item_metadata(i)), "StaffCompare"))
	card.add_child(liste)
	D.place(liste, Rect2(GAUCHE - 24 - 420, 10, 420, 40))
	Attributs.grille(card, Rect2(338, 68, GAUCHE - 24 - 338, 350), Attributs.valeurs(personne), str(etat.metier), Attributs.EFFETS, valeurs_autre)

## Personnes à comparer pour ce métier : les nôtres d'abord, puis les candidats, du meilleur niveau au moins bon.
static func _comparables(app: Control, infos: Dictionary, metier: String) -> Array:
	var sortie: Array = []
	for team: Dictionary in app.model.get("staff", {}).get("teams", []):
		if int(team.get("id", -1)) == int(infos.club): sortie = team.get("members", []).duplicate()
	var tri := func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("level", 0)) > float(b.get("level", 0)) or a.get("level") == b.get("level") and str(a.id) < str(b.id)
	var retenir := func(l: Array) -> Array: return l.filter(func(m: Dictionary) -> bool: return str(m.get("metier", "")) == metier and str(m.id) != str(infos.id))
	sortie = retenir.call(sortie)
	sortie.sort_custom(tri)
	var libres: Array = retenir.call(infos.carriere.get("candidates", []))
	libres.sort_custom(tri)
	return sortie + libres.slice(0, 12)

## Ligne cliquable d'une carte.
static func _ligne_clic(card: Control, zone: Rect2, id: String, action: Callable, bulle: String, liste: bool = true) -> Button:
	var ligne := Button.new()
	ligne.name = id
	_carriere().styler_rangee(ligne, liste)
	ligne.accessibility_name = bulle
	ligne.pressed.connect(action)
	card.add_child(ligne)
	D.place(ligne, zone)
	return ligne

static func _tuile(card: Panel, x: float, largeur: float, valeur: String, libelle: String, couleur: Color, id: String, action: Callable) -> void:
	D.rect(card, Rect2(x, 72, largeur, 112), Charte.PANNEAU_3, Charte.RAYON_CARTE)
	var zone := _ligne_clic(card, Rect2(x, 72, largeur, 112), id, action, "%s · %s" % [libelle, valeur], false)
	zone.get_node("Filet").hide()
	Fiche._anton(D.text(zone, 16, 62, valeur, 44, couleur, 800, largeur - 32)).name = id + "Value"
	D.text(zone, 16, 94, libelle.to_upper(), 16, Charte.IVOIRE_2, 700, largeur - 24)

static func _groupe(card: Panel, app: Control, infos: Dictionary) -> void:
	Fiche._titre(card, "AVEC LE GROUPE")
	var diagnostic: Dictionary = app.model.get("clubLife", {}).get("clubSupport", {}).get("diagnostic", {})
	var effectif: Array = app.model.get("squad", [])
	var blesses: Array = effectif.filter(func(j: Dictionary): return float(j.get("injury", 0)) > 0)
	var largeur := card.size.x / C.density
	var tuile := (largeur - 48.0 - 24.0) / 3.0
	var travail := func(): app._navigate("Travail du club")
	if str(infos.service_id) == "coaching":
		_tuile(card, 24, tuile, _nombre(diagnostic.get("morale")), "Moral", Charte.IVOIRE, "StaffGroupMorale", travail)
	else:
		_tuile(card, 24, tuile, _nombre(diagnostic.get("fatigue")), "Sous 65", Charte.IVOIRE, "StaffGroupTired", travail)
	_tuile(card, 36 + tuile, tuile, _nombre(diagnostic.get("mean")), "Condition", Charte.IVOIRE, "StaffGroupCondition", travail)
	_tuile(card, 48 + tuile * 2, tuile, str(blesses.size()), "Blessés", Charte.D if not blesses.is_empty() else Charte.IVOIRE, "StaffGroupInjured", func(): app._navigate("Effectif"))
	var medical := str(infos.service_id) == "medical"
	var joueurs: Array = blesses
	if not medical:
		joueurs = effectif.filter(func(j: Dictionary): return float(j.get("injury", 0)) <= 0 and Commune.condition(j) != null)
		joueurs.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.condition) < float(b.condition) or (float(a.condition) == float(b.condition) and str(a.get("id", "")) < str(b.get("id", ""))))
	if joueurs.is_empty(): return
	D.text(card, 24, 220, "INFIRMERIE" if medical else "CONDITION LA PLUS BASSE", 17, Charte.IVOIRE_2, 700, largeur - 48)
	for i in mini(5, joueurs.size()):
		var joueur: Dictionary = joueurs[i]
		var pid := str(joueur.get("id", ""))
		var ligne := _ligne_clic(card, Rect2(12, 232.0 + i * 44.0, largeur - 24, 44), "StaffGroupPlayer%d" % i, func(): app.navigation_controller.open_entity({"kind":"player", "id":pid}), str(joueur.get("name", "")))
		D.text(ligne, 12, 29, str(joueur.get("name", "")), 20, Charte.IVOIRE, 600, 360, HORIZONTAL_ALIGNMENT_LEFT, true)
		var valeur := "%d %%" % roundi(float(joueur.get("condition", 0)))
		var couleur := Charte.IVOIRE
		if medical:
			valeur = "%d sem." % ceili(float(joueur.get("injury", 0)))
			couleur = Charte.D
		D.text(ligne, largeur - 36, 29, valeur, 20, couleur, 700, 200, HORIZONTAL_ALIGNMENT_RIGHT, true)

static func _nombre(valeur: Variant) -> String:
	return G.n(valeur) if valeur is int or valeur is float else "—"

## Nos membres du même service (le sien compris).
static func _collegues(app: Control, infos: Dictionary) -> Array:
	var membres: Array = []
	for team: Dictionary in app.model.get("staff", {}).get("teams", []):
		if int(team.get("id", -1)) == int(infos.club): membres = team.get("members", [])
	var service: Dictionary = infos.service
	var sortie: Array = []
	if not service.is_empty():
		var ordre: Array = []
		var fonctions := {}
		for f: Dictionary in service.get("fonctions", []):
			for id: String in f.get("ids", []):
				ordre.append(id)
				fonctions[id] = str(Services.FONCTIONS.get(str(f.get("cle", "")), ""))
		ordre.append_array(service.get("enPlus", []))
		ordre.append_array(service.get("surnombre", []))
		for id: String in ordre:
			for m: Dictionary in membres:
				if str(m.get("id", "")) == id: sortie.append([m, str(fonctions[id]) if fonctions.has(id) else _intitule(m)])
	else:
		for m: Dictionary in membres:
			if str(SERVICE_DU_ROLE.get(str(m.get("role", "")), "club")) == str(infos.service_id): sortie.append([m, _intitule(m)])
	return sortie

static func _service(card: Panel, app: Control, infos: Dictionary, colonnes: int) -> void:
	var liste := _collegues(app, infos)
	# « Tout le staff » prend la place du nom du service quand la liste ne tient pas (ou pour un membre d’ailleurs).
	var entiere: bool = liste.size() <= 6 * colonnes and infos.notre
	Fiche._titre(card, "MÊME SERVICE" if infos.notre else "CHEZ NOUS", _titre_service(str(infos.service_id)).to_upper() if entiere else "")
	var largeur := (card.size.x / C.density - 24.0) / colonnes
	var rangs := 6
	var places := rangs * colonnes
	var montres := mini(liste.size(), places)
	# Le membre affiché reste dans la liste même au-delà de la dernière place.
	for i in range(montres, liste.size()):
		if str(liste[i][0].get("id", "")) == str(infos.id): liste[montres - 1] = liste[i]
	for i in montres:
		var membre: Dictionary = liste[i][0]
		var id := str(membre.get("id", ""))
		var zone := Rect2(12.0 + (i / rangs) * largeur, 62.0 + (i % rangs) * 62.0, largeur - 8, 62)
		var ligne := _ligne_clic(card, zone, "StaffMate_%d" % i, func(): app.navigation_controller.open_entity({"kind":"staff", "id":id}), str(membre.get("name", "")))
		ligne.set_meta("staff_id", id)
		if id == str(infos.id): D.rect(ligne, Rect2(0, 9, 5, 44), Charte.OR, 0)
		D.text(ligne, 14, 23, str(membre.get("name", "")), 20, Charte.IVOIRE, 700, zone.size.x - 90, HORIZONTAL_ALIGNMENT_LEFT, true)
		_ajuster(D.text(ligne, 14, 55, str(liste[i][1]), 16, Charte.IVOIRE_2, 500, zone.size.x - 90, HORIZONTAL_ALIGNMENT_LEFT, true))
		if membre.get("level") != null: Notation.pastille_note(ligne, zone.size.x - 54, 31, _lettre(membre.level), 36)
	if liste.size() > places or not infos.notre:
		Kit.lien(card, Rect2(card.size.x / C.density - 20, 12, 0, 36), "Tout le staff →", func(): Services._tableau(app, 0), "StaffSameServiceAll", 18, true)

# --- Colonne de droite ----------------------------------------------------------------------------------------------

static func _echanges(card: Panel, app: Control, infos: Dictionary) -> void:
	Fiche._titre(card, "ÉCHANGES")
	var y := 66.0
	var discuter: Control = load("res://ui/conversation_panneau.gd").carte_staff(app, infos.p)
	if discuter != null:
		discuter.name = "StaffProfileDiscuter"
		card.add_child(discuter)
		D.place(discuter, Rect2(16, y, DROITE - 32, 66))
		y += 76
	var projection: Variant = app.model.get("clubLife", {}).get("conversationsStaff")
	var passes: Array = []
	if projection is Dictionary:
		passes = projection.get("echanges", []).filter(func(e: Dictionary): return str(e.get("staffId", "")) in [str(infos.id), str(infos.p.get("sourceStaffId", ""))])
	if passes.is_empty():
		D.text(card, 24, y + 34, "Aucun entretien", 20, Charte.IVOIRE_3, 500, 500, HORIZONTAL_ALIGNMENT_LEFT, true).name = "StaffTalksEmpty"
		return
	var places := int((292.0 - y) / 38.0)
	for i in mini(places, passes.size()):
		var e: Dictionary = passes[i]
		var ligne := y + 28.0 + i * 38.0
		D.text(card, 24, ligne, str(e.get("titre", "")), 20, Charte.IVOIRE, 600, 360, HORIZONTAL_ALIGNMENT_LEFT, true).name = "StaffTalk%d" % i
		D.text(card, 400, ligne, "%s · sem. %d" % [G.season_label(e.get("season", 1)), int(e.get("week", 0)) + 1], 18, Charte.IVOIRE_2, 500, 220, HORIZONTAL_ALIGNMENT_LEFT, true)
		var sens := str(e.get("attitude", "="))
		D.text(card, DROITE - 24, ligne, "Attitude " + sens, 20, Charte.V if sens.begins_with("▲") else Charte.D if sens.begins_with("▼") else Charte.IVOIRE_2, 700, 170, HORIZONTAL_ALIGNMENT_RIGHT, true)

static func _situation(card: Panel, infos: Dictionary) -> void:
	Fiche._titre(card, "SITUATION")
	Fiche._ligne(card, 96, "Statut", str(infos.statut), Charte.IVOIRE, "StaffStatusValue")
	var role := Fiche._ligne(card, 130, "Rôle", str(infos.role), Charte.IVOIRE, "StaffStatusRole")
	# Carte étroite : l'intitulé prend toute la place laissée par « Rôle ».
	role.position.x = C.px(110)
	role.size.x = C.px(DROITE - 134)
	_ajuster(role)
	if infos.p.has("age"): Fiche._ligne(card, 164, "Âge", "%s ans" % G.n(infos.p.age), Charte.IVOIRE, "StaffStatusAge")

static func _mentorat_possible(app: Control, infos: Dictionary) -> bool:
	var data: Dictionary = app.model.get("clubLife", {}).get("staffMentoring", {})
	if not infos.notre or not data.get("available", false): return false
	return data.get("mentors", []).any(func(m: Dictionary): return str(m.get("id", "")) == str(infos.id)) or data.get("assignments", []).any(func(a: Dictionary): return str(a.get("staffId", "")) == str(infos.id))

static func _mentorat(card: Panel, app: Control, infos: Dictionary) -> void:
	var data: Dictionary = app.model.get("clubLife", {}).get("staffMentoring", {})
	var duo: Dictionary = {}
	for a: Dictionary in data.get("assignments", []):
		if str(a.get("staffId", "")) == str(infos.id): duo = a
	var seances := 0
	for m: Dictionary in data.get("mentors", []):
		if str(m.get("id", "")) == str(infos.id): seances = int(m.get("observedSessions", 0))
	Fiche._titre(card, "MENTORAT", "LIBRE" if duo.is_empty() else ("EN COURS" if duo.get("active", false) else "SUSPENDU"))
	var pages: Script = load("res://ui/immersive08/club_pages.gd")
	if duo.is_empty():
		Fiche._ligne(card, 96, "Séances observées", "%d / 8" % mini(seances, 8), Charte.IVOIRE, "StaffMentoringSessions")
		var active: bool = data.get("enabled", false)
		var bouton := Kit.bouton_ivoire(card, Rect2(24, 126, 440, 48), "Choisir un jeune" if active else "Activer le mentorat", func():
			if active: pages.ouvrir(app, "mentorat", {"staffId": str(infos.id)})
			else: pages.ouvrir(app, "mentorat"), "StaffProfileMentor")
		Ferme.si(bouton, bool(data.get("locked", true)), _motif_mentorat(app))
		return
	var jeune := str(duo.get("playerId", ""))
	var nom := _ligne_clic(card, Rect2(12, 66, DROITE - 24, 38), "StaffMentoringPupil", func(): app.navigation_controller.open_entity({"kind":"player", "id":jeune}), str(duo.get("playerName", "")))
	D.text(nom, 12, 27, "Jeune suivi", 20, Charte.IVOIRE_2, 500, 300, HORIZONTAL_ALIGNMENT_LEFT, true)
	D.text(nom, DROITE - 36, 27, str(duo.get("playerName", "")) + " →", 20, Charte.IVOIRE, 700, 440, HORIZONTAL_ALIGNMENT_RIGHT, true)
	Fiche._ligne(card, 134, "Séances", "%d / 8" % mini(int(duo.get("sessions", 0)), 8), Charte.IVOIRE, "StaffMentoringSessions")
	Kit.lien(card, Rect2(16, 158, 0, 38), "Mentorat des jeunes →", func(): pages.ouvrir(app, "mentorat"), "StaffProfileMentoringPage", 20)

static func _contrat_resume(card: Panel, app: Control, infos: Dictionary) -> void:
	var fin: Variant = infos.p.get("contractEnd")
	var cette_saison: bool = fin != null and int(fin) <= int(app.model.get("meta", {}).get("season", 1))
	Fiche._titre(card, "CONTRAT", "ÉCHÉANCE CETTE SAISON" if cette_saison else "")
	var y := 96.0
	if infos.salaire != null:
		Fiche._ligne(card, y, str(infos.intitule_salaire), G.salary(infos.salaire), Charte.IVOIRE, "StaffSalaryValue")
		y += 34
	Fiche._ligne(card, y, "Fin de contrat", Commune.echeance(app, infos.p), Charte.IVOIRE, "StaffContractEndValue")
	y += 34
	if infos.emploi.get("employed", false):
		Fiche._ligne(card, y, "Paies restantes", G.n(infos.emploi.get("remainingPayments", 0)), Charte.IVOIRE, "StaffPaymentsValue")
		y += 34
		if infos.emploi.get("severance") != null:
			Fiche._ligne(card, y, "Indemnité de rupture", "%s €" % G.n(infos.emploi.severance), Charte.IVOIRE, "StaffSeveranceValue")
	_actions(card, app, infos, 242)

## Pourquoi le mentorat est fermé (staff-mentoring.cjs : match en cours, séance faite, hors championnat).
static func _motif_mentorat(app: Control) -> String:
	if app.has_method("_live") and not app._live().is_empty(): return "match"
	var meta: Dictionary = app.model.get("meta", {})
	if bool(meta.get("trained", false)): return "seance_faite"
	return "saison_finie" if str(meta.get("phase", "")) == "ended" else "hors_saison"

## Bouton de contrat à la place de « Proposer une prolongation » du joueur ; départs en liens à sa droite.
static func _actions(card: Panel, app: Control, infos: Dictionary, y: float) -> void:
	var personne: Dictionary = infos.p
	var carriere: Dictionary = infos.carriere
	if not carriere.get("active", false): return
	var libre: bool = not app.has_method("_live") or app._live().is_empty()
	var renouveler: bool = infos.notre and personne.get("canRenew", false)
	if renouveler or personne.get("canHire", false):
		var bouton := Kit.bouton_ivoire(card, Rect2(24, y, 440, 48), "Proposer une prolongation" if renouveler else "Proposer un contrat",
			func(): _carriere()._contract(app, personne, carriere, renouveler), "StaffRenew" if renouveler else "StaffHire")
		bouton.set_meta("staff_id", personne.get("id"))
		Ferme.si(bouton, not libre, "match")
	if not infos.notre: return
	var rangee := HBoxContainer.new()
	rangee.name = "StaffProfileActions"
	rangee.add_theme_constant_override("separation", C.px(24))
	card.add_child(rangee)
	D.place(rangee, Rect2(24, y + 62, 700, 38))
	if personne.get("canRelease", false):
		_carriere()._departure(app, rangee, personne, carriere, "staff_release", "Libérer", "Le membre du staff redeviendra disponible au recrutement.")
	if personne.get("canRetire", false):
		_carriere()._departure(app, rangee, personne, carriere, "staff_retire", "Retraite", "Cette personne quittera définitivement le marché du staff.")

# --- Onglets Contrat et Parcours ------------------------------------------------------------------------------------

static func _contrat_complet(card: Panel, app: Control, infos: Dictionary) -> void:
	Fiche._titre(card, "CONTRAT")
	var personne: Dictionary = infos.p
	var lignes: Array = [["Rôle", str(infos.role), "StaffFullRole"]]
	if personne.get("level") != null: lignes.append(["Niveau", Notation.texte_note(_lettre(personne.level)), "StaffFullLevel"])
	if infos.salaire != null: lignes.append([str(infos.intitule_salaire), G.salary(infos.salaire), "StaffSalaryValue"])
	lignes.append(["Fin de contrat", Commune.echeance(app, personne), "StaffContractEndValue"])
	if infos.emploi.get("employed", false):
		lignes.append(["Paies restantes", G.n(infos.emploi.get("remainingPayments", 0)), "StaffPaymentsValue"])
		if infos.emploi.get("severance") != null: lignes.append(["Indemnité de rupture", "%s €" % G.n(infos.emploi.severance), "StaffSeveranceValue"])
	var maximum := int(personne.get("maxYears", 0))
	var minimum := int(personne.get("minYears", 1))
	if maximum > 0: lignes.append(["Durée possible", "%d à %d saisons" % [minimum, maximum] if maximum > minimum else "%d saison%s" % [maximum, "s" if maximum > 1 else ""], "StaffFullYears"])
	if not infos.dossier.is_empty():
		lignes.append(["Négociation", str({"ouvert":"En cours", "accord":"Accord", "rompu":"Rompue"}.get(str(infos.dossier.get("statut", "")), "—")), "StaffFullTalks"])
	for i in lignes.size():
		Fiche._ligne(card, 100.0 + i * 40.0, str(lignes[i][0]), str(lignes[i][1]), Charte.IVOIRE, str(lignes[i][2]))
	_actions(card, app, infos, 116.0 + lignes.size() * 40.0)

static func _echeances(card: Panel, app: Control, infos: Dictionary) -> void:
	Fiche._titre(card, "ÉCHÉANCES", _titre_service(str(infos.service_id)).to_upper())
	var liste := _collegues(app, infos)
	for i in mini(18, liste.size()):
		var membre: Dictionary = liste[i][0]
		var id := str(membre.get("id", ""))
		var ligne := _ligne_clic(card, Rect2(12, 66.0 + i * 46.0, DROITE - 24, 46), "StaffMate_%d" % i, func(): app.navigation_controller.open_entity({"kind":"staff", "id":id}), str(membre.get("name", "")))
		ligne.set_meta("staff_id", id)
		if id == str(infos.id): D.rect(ligne, Rect2(0, 8, 5, 30), Charte.OR, 0)
		D.text(ligne, 14, 30, str(membre.get("name", "")), 20, Charte.IVOIRE, 700, 480, HORIZONTAL_ALIGNMENT_LEFT, true)
		D.text(ligne, DROITE - 38, 30, Commune.echeance(app, membre), 20, Charte.IVOIRE_2, 600, 250, HORIZONTAL_ALIGNMENT_RIGHT, true)

## Mouvements enregistrés dans la carrière, du plus récent au plus ancien ; reconversion d'un ancien joueur comprise.
static func _parcours(card: Panel, app: Control, infos: Dictionary, places: int) -> void:
	Fiche._titre(card, "PARCOURS")
	var clubs := {}
	for team: Dictionary in app.model.get("staff", {}).get("teams", []): clubs[int(team.get("id", -1))] = str(team.get("name", ""))
	var lignes: Array = []
	for e: Dictionary in infos.evenements:
		var club := str(clubs.get(int(e.clubId), "")) if e.get("clubId") != null else ""
		lignes.append([e.get("season"), str(EVENEMENTS.get(str(e.get("kind", "")), "Évolution")), club])
	var conversion: Variant = infos.p.get("conversion")
	if conversion is Dictionary: lignes.append([conversion.get("retiredSeason"), "Fin de carrière de joueur", ""])
	lignes.sort_custom(func(a: Array, b: Array): return int(a[0]) > int(b[0]))
	var largeur := card.size.x / C.density
	if lignes.is_empty():
		D.text(card, 24, 100, "Aucun mouvement", 20, Charte.IVOIRE_3, 500, 500, HORIZONTAL_ALIGNMENT_LEFT, true).name = "StaffHistoryEmpty"
		return
	var pas := 34.0 if places <= 3 else 40.0
	for i in mini(places, lignes.size()):
		var y := 96.0 + i * pas
		D.text(card, 24, y, G.season_label(lignes[i][0]), 20, Charte.OR, 700, 130, HORIZONTAL_ALIGNMENT_LEFT, true)
		D.text(card, 170, y, str(lignes[i][1]), 20, Charte.IVOIRE, 600, 320, HORIZONTAL_ALIGNMENT_LEFT, true).name = "StaffHistory%d" % i
		D.text(card, largeur - 24, y, str(lignes[i][2]), 20, Charte.IVOIRE_2, 500, largeur - 524, HORIZONTAL_ALIGNMENT_RIGHT, true)
