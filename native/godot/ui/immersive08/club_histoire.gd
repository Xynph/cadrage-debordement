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
		"souvenirs":
			load("res://ui/immersive08/histoire_souvenirs.gd").construire(app, canvas)
			return
		"succes":
			SuccesPage.construire(app, canvas)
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
