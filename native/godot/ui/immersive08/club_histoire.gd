extends "res://ui/immersive08/club_staff.gd"
## Écran Club, onglets Histoire, Territoire et Infrastructures : mémoire du club, monde, projets du président.

static func _history(app: Control, canvas: Control) -> void:
	# Sous-onglets de l'Histoire (barre posée par _header) : Records, Légendes, Anciens et recrues, sinon Saisons.
	match HistoireRecords.actif(app):
		"records":
			HistoireRecords.construire(app, canvas)
			return
		"legendes":
			HistoireLegendes.construire(app, canvas)
			return
		"devenus":
			HistoireDevenus.construire(app, canvas)
			return
	var page := Control.new()
	page.name = "ClubHistoryVisual"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	D.place(page, Rect2(0,214,W,1112))
	var data := History.project(app.model,int(app.model.club.id))
	if app.model.meta.get("mode") == "world": data.seasons = History.world_seasons(app,int(app.model.club.id))
	var histoire: Dictionary = app.model.get("histoireClub",{}) if app.model.get("histoireClub") is Dictionary else {}
	var compteurs: Dictionary = histoire.get("compteurs",{})
	var palmares: Dictionary = app.model.get("club",{}).get("palmares",{})
	var titres := int(palmares.get("totalTitles",compteurs.get("titres",0)))
	var finales := int(palmares.get("totalFinals",compteurs.get("finales",0)))
	# Palmarès connu dès le premier jour, fusionné aux saisons jouées en carrière ; rien de connu = tiret.
	var rangs := [
		["Titre" if titres == 1 else "Titres",Palmares.count_text(titres),"trophy",HistoireVisuels.OR],
		["Finale" if finales == 1 else "Finales",Palmares.count_text(finales),"star",HistoireVisuels.ARGENT],
		# Saisons passées connues de la frise (avant carrière comprises), pas les seules saisons jouées.
		["Saisons archivées",Palmares.count_text(int(compteurs.get("saisons",0))),"calendar",HistoireVisuels.EN_COURS],
		["Meilleur rang",HistoireVisuels.rang_texte(compteurs.get("meilleurRang")),"rang",Charte.GAIN],
		["Record d’affluence",HistoireVisuels.milliers(compteurs.get("recordAffluence")),"people",HistoireVisuels.AFFLUENCE],
	]
	# La frise se lit dans le temps : de la plus ancienne saison à celle en cours.
	var saisons: Array = histoire.get("saisons",[]).duplicate()
	saisons.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.get("saison","")) < str(b.get("saison","")))
	# La salle est posée avant la frise (ordre du clavier) ; un trophée gagné montre sa saison dans la frise.
	var salle := Control.new()
	salle.name = "ClubHistoryHall"
	salle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(salle)
	D.place(salle, Rect2(0,0,W,HistoireVisuels.SALLE_H))
	var choisir := HistoireVisuels.frise(app,page,saisons,data.seasons)
	HistoireVisuels.salle(app,salle,rangs,histoire.get("coupes",[]),choisir,HistoireVisuels.saisons_frise(saisons))
	HistoireBlocs.construire(app,page,data)

static func _territory(app: Control, canvas: Control) -> void:
	var page := Control.new()
	page.name = "ClubTerritory"
	canvas.add_child(page)
	D.place(page, Rect2(0,214,2248,1030))
	var identity := G.identity(app.model.club)
	var city_picture := ClubViews.territory_city_picture(app.model.club, false)
	var stadium_width := 1480 if city_picture == null else 1116
	for i in 2:
		var kind := "stadium" if i == 0 else "city"
		var x := 0 if i == 0 else stadium_width + 16
		var width := stadium_width if i == 0 else 2248 - x
		var panel := D.panel(page, Rect2(x,0,width,821), "Le stade" if i == 0 else "Le territoire", "home")
		var picture := G.club_picture(app.model.club, kind, false) if i == 0 else city_picture
		if picture == null:
			D.text(panel, 24, 120, "Ville non renseignée", 43, C.IVORY, 700, width - 52)
			continue
		panel.add_child(picture)
		D.place(picture, Rect2(16,68,width - 32,642))
		var from_pack: bool = picture.get_meta("photo_kind") == "pack"
		D.text(panel, 24, 760, identity.get("stadium",app.model.club.get("stadium","Le stade")) if i == 0 else identity.get("city","Le territoire"), 43, C.IVORY, 700, width - 52)
		var photo: Dictionary = identity.get("photos", {}).get(kind, {})
		var credit := D.text(panel, 24, 798, "Photo · " + str(photo.get("credit", "")) if from_pack else _venue_caption(picture), 23, C.MUTED, 500, width - 52)
		if from_pack:
			credit.name = "VenuePhotoCredit_" + kind
			_venue_credit(credit, photo)
	var links := D.panel(page, Rect2(0,837,2248,193), "Un territoire, une identité", "shield")
	_lien(links, Rect2(1415,86,0,40), "Crédits et licences →", app._credits, "ClubAtlasCredits")
	Kit.bouton_ivoire(links, Rect2(1804,80,420,52), "Revenir à la vue d’ensemble", func(): _tab(app, "overview", "ClubTab_overview"), "ClubAtlasBack")

# Excédents réinvestis par le président (carrière Monde) : où en sont les travaux, l'accueil du stade et le staff.
# Colonne de droite du panneau « Les moyens du club », à côté du devis du manager ; rien sans excédent cette saison.
static func _president_projects(projects: Panel, inv: Variant) -> void:
	if not inv is Dictionary: return
	var box := Control.new()
	box.name = "ClubPresidentProjects"
	box.position = Vector2(800, 74) * C.density
	box.size = Vector2(474, 214) * C.density
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	projects.add_child(box)
	var inst: Dictionary = inv.get("installations", {})
	var acc: Dictionary = inv.get("accueil", {})
	var staff: Dictionary = inv.get("staff", {})
	D.text(box, 0, 28, "Excédents réinvestis · " + G.euros(inv.get("montant", 0)), 26, Charte.IVOIRE, 700, 474)
	var travaux := "Installations au maximum"
	if inst.get("devis") != null:
		travaux = "Travaux du niveau %s · %s %% financés" % [G.n(int(inst.get("niveau", 0)) + 1), G.n(roundi(100.0 * float(inst.get("avancement", 0))))]
	if int(inst.get("achevesCetteSaison", 0)) > 0:
		var faits := int(inst.get("achevesCetteSaison", 0))
		travaux += " · %s achevé%s" % [G.n(faits), "s" if faits > 1 else ""]
	D.text(box, 0, 64, travaux, 23, C.IVORY, 600, 474)
	D.rect(box, Rect2(0, 75, 474, 10), Charte.PANNEAU_3, 0)
	D.rect(box, Rect2(0, 75, 474.0 * clampf(float(inst.get("avancement", 0)), 0.0, 1.0), 10), Charte.IVOIRE_2, 0)
	var accueil := "Accueil du stade · niveau %s / %s" % [G.n(acc.get("niveau", 0)), G.n(acc.get("max", 5))]
	if float(acc.get("effet", 0)) > 0.0: accueil += " · guichet +%s %%" % ("%.1f" % (100.0 * float(acc.get("effet", 0)))).replace(".", ",")
	if acc.get("degrade", false) == true: accueil += " · en recul"
	D.text(box, 0, 114, accueil, 23, C.IVORY, 600, 474)
	for segment in int(acc.get("max", 5)):
		D.rect(box, Rect2(segment * 96, 125, 90, 10), Charte.IVOIRE_2 if segment < int(acc.get("niveau", 0)) else Charte.PANNEAU_3, 0)
	var points := int(staff.get("points", 0))
	var staff_txt := "Staff · aucune progression pour l’instant" if points == 0 else "Staff · %s point%s gagné%s par %s membre%s" % [G.n(points), "s" if points > 1 else "", "s" if points > 1 else "", G.n(staff.get("personnes", 0)), "s" if int(staff.get("personnes", 0)) > 1 else ""]
	D.text(box, 0, 164, staff_txt, 23, C.IVORY, 600, 474)
	D.text(box, 0, 194, "Dépensé : %s sur %s" % [G.euros(inv.get("depense", 0)), G.euros(inv.get("montant", 0))], 20, C.MUTED, 500, 474)

static func _infrastructure_detail(app: Control, corps: Control) -> void:
	var data := U.strategy(app.model)
	var finance: Dictionary = data.get("finance", {})
	_installations(_panneau(corps, Rect2(0, 214, 1404, 302), "Installations", "ClubFacilities"), app, finance, data)
	_stade(_panneau(corps, Rect2(1426, 214, W - 1426, 302), "Le stade", "ClubStadiumCard"), app, data.get("fans", {}))
	var projects := _panneau(corps, Rect2(0, 532, W, 640), "Les moyens du club", "ClubFacilityProjects", true)
	var quote: Variant = finance.get("facility")
	if quote is Dictionary:
		Kit.texte(projects, 24, 104, "Installations du club · niveau %s / 10" % G.n(quote.level), Charte.IVOIRE, 740, 26).add_theme_font_override("font", Kit.texte_gras())
		var tuile_niveau := Pastilles.tuile(Pastilles.euros_courts(quote.cost), "niveau %s" % G.n(quote.nextLevel), Pastilles.BLEU, Charte.PANNEAU_2, 26, "ClubFacilityNextLevel", true, func(): app._navigate("Finances"))
		Pastilles.poser(projects, tuile_niveau, 24, 108)
		var action := Kit.bouton_ivoire(projects, Rect2(24, 158, 300, 46), "Engager", func(): Strategy._appliquer(app, "club_facility_upgrade", {"cost": quote.cost, "level": quote.level}, true), "ClubFacilityQuote")
		action.disabled = not data.get("available", false) or app.waiting or app.model.meta.get("trained", false) or app.model.meta.get("phase", "") != "league" or quote.used or not quote.affordable
		var reason := Pastilles.pastille("1 par saison", Charte.IVOIRE_2, "calendar", "Un investissement par saison, avant la séance de la semaine.", 18, "ClubFacilityReason")
		if quote.used: reason = Pastilles.pastille("Déjà engagée cette saison", Charte.IVOIRE_2, "check", "Une amélioration a déjà été engagée cette saison.", 18, "ClubFacilityReason")
		elif not quote.affordable: reason = Pastilles.pastille("Trésorerie insuffisante", Pastilles.ORANGE, "warning", "La trésorerie disponible est insuffisante pour ce devis.", 18, "ClubFacilityReason", func(): app._navigate("Finances"))
		Pastilles.poser(projects, reason, 24, 214)
	else: Pastilles.poser(projects, Pastilles.pastille("Aucun devis", Charte.IVOIRE_2, "warning", "Aucun devis d’installations disponible.", 18, "ClubFacilityNoQuote"), 24, 90)
	_president_projects(projects, finance.get("investissements"))
	D.line(projects, Vector2(24, 262), Vector2(W - 24, 262), Charte.FILET)
	Kit.texte(projects, 24, 304, "Centre de formation", Charte.IVOIRE, 740, 26).add_theme_font_override("font", Kit.texte_gras())
	Pastilles.poser(projects, Pastilles.info("L’investissement hebdomadaire suit la séance de formation.", "i", "ClubAcademyInfo"), 24 + Kit.largeur("Centre de formation", 26) + 14, 282)
	_lien(projects, Rect2(24, 352, 0, 34), "Ouvrir le centre de formation →", func(): app._navigate("Centre"), "ClubAcademyFacilities")
	D.line(projects, Vector2(24, 400), Vector2(W - 24, 400), Charte.FILET)
	var photo := D.photo(projects, "club-salle-recuperation-bains" if BanqueImages.existe("club-salle-recuperation-bains") else "medical-recovery", Rect2(1300, 290, 880, 320), .4)
	photo.modulate = Color(1, 1, 1, .4)
	Kit.texte(projects, 24, 442, "Cellule médicale", Charte.IVOIRE, 740, 26).add_theme_font_override("font", Kit.texte_gras())
	Pastilles.poser(projects, Pastilles.info("Protocoles et décisions de retour des joueurs suivis.", "i", "ClubMedicalInfo"), 24 + Kit.largeur("Cellule médicale", 26) + 14, 420)
	_lien(projects, Rect2(24, 490, 0, 34), "Ouvrir le travail du club →", func(): app._navigate("Travail du club"), "ClubFacilityMedical")
	_lien(projects, Rect2(24, 570, 0, 34), "Décisions d’investissement →", func(): _open_strategy(app, 0), "ClubFacilityStrategy")
