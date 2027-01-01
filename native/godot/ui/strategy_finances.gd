extends RefCounted
## Club › Direction › Stratégie, onglet Finances « Le bureau financier » (maquette A choisie par Léo, 08/12/2026) : cinq
## chiffres en bandeau, les trois partenaires comparés ligne à ligne (« Signer » sur la ligne, puis une petite confirmation), la trésorerie prévue
## jusqu'à la fin de saison ; à droite la relève, les installations et ce que veut la direction. Sans défilement.
## Lecture seule : tout vient de `clubLife.clubStrategy` et du modèle ; la courbe relie les relevés de la saison à la
## prévision du moteur (`finance.previsionSaison`, semaine par semaine ; sans elle, la seule fin prévue `baseForecast`),
## sans aucun point calculé par l'écran. Un partenaire pas encore signé n'a ni courbe ni flèche : l'avis du
## directeur commercial est un mot. Les décisions partent au clic par `actions.appliquer` (strategy_view.gd).
## Exemple : `Finances.construire(app, page, data, locked, {"appliquer": ..., "club": ..., "onglet": ...})`.
const LF = preload("res://ui/libelles_finance.gd")
const SemaineDate = preload("res://ui/semaine_date.gd")
const Ferme = preload("res://ui/ferme.gd")
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const G = preload("res://ui/game_skin.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const Tuile = preload("res://ui/tuile_choix.gd")
const LienZone = preload("res://ui/lien_zone.gd")
const Visuel = preload("res://ui/strategy_visuals.gd")
const Supporters = preload("res://ui/supporters_camembert.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Lettre = preload("res://ui/immersive08/conseil_lettre.gd")
const Conseil = preload("res://ui/contextual/board_discussion.gd")

## Largeur de la colonne de droite et des colonnes du tableau des partenaires (unités du gabarit ; 0 = le reste).
const DROITE := 720.0
const COLONNES := [["Offre", 0.0], ["Par semaine", 160.0], ["Avance", 170.0], ["Par victoire", 170.0], ["Avis commercial", 300.0], ["Décider", 180.0]]
## Un partenaire : couleur de sa famille et avis du directeur commercial (un mot, jamais un effet chiffré).
const PARTENAIRES := {"prudent": [Visuel.BLEU, "Du régulier"], "performance": [Visuel.VERT, "Pari sur les victoires"], "avance": [Visuel.VIOLET, "De l’air tout de suite"]}
## Les trois montants de la relève acceptés par le moteur (dist/career-integration.js, CAREER_ACADEMY_LEVELS).
const RELEVE := [[0, "Aucun"], [4000, "Soutien"], [12000, "Priorité"]]
const JALONS := {"wins": "Victoires ≥ ", "points": "Points ≥ ", "rank": "Classement ≤ ", "cash": "Trésorerie ≥ "}

static func construire(app: Control, page: Container, data: Dictionary, locked: bool, actions: Dictionary) -> void:
	var f: Dictionary = data.finance
	page.add_theme_constant_override("separation", C.px(12))
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(page.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	_entete(app, page)
	_bandeau(app, page, f)
	var corps := C.h(14)
	corps.name = "StrategieBureau"
	C.fill(corps, true)
	page.add_child(corps)
	var gauche := C.v(14)
	C.fill(gauche, true)
	corps.add_child(gauche)
	var droite := C.v(14)
	droite.custom_minimum_size.x = C.px(DROITE)
	droite.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps.add_child(droite)
	var visages := _visages(app)
	_partenaires(app, gauche, data, locked, actions, visages)
	_prevision(app, gauche, f)
	var verrou: bool = locked or bool(app.model.get("meta", {}).get("trained", false))
	_releve(app, droite, f, verrou, actions, visages)
	_installations(app, droite, data, verrou, actions)
	_direction(app, droite, data, actions, visages)

# --- Pièces communes ---------------------------------------------------------------------------------------------

## Panneau de la charte (rayon 18, sans bordure) ; renvoie sa colonne de contenu. La colonne de droite empile trois
## panneaux : lignes et marges haute et basse resserrées (`serre`) pour tenir à 1280×720 avec des cibles de 24 px.
static func _panneau(parent: Node, nom: String, etendu: bool = false, serre: bool = false) -> VBoxContainer:
	var cadre := PanelContainer.new()
	cadre.name = nom
	C.fill(cadre, etendu)
	var fond := C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PANNEAU, 16)
	if serre:
		fond.content_margin_top = C.px(12)
		fond.content_margin_bottom = C.px(12)
	cadre.add_theme_stylebox_override("panel", fond)
	parent.add_child(cadre)
	var colonne := C.v(6 if serre else 10)
	cadre.add_child(colonne)
	return colonne

## Titre d'un panneau (avec son « i » s'il y a une règle à connaître) ; ce qui suit se range à droite.
static func _titre(parent: Container, texte: String, detail: String = "") -> HBoxContainer:
	var ligne := C.h(12)
	parent.add_child(ligne)
	var titre := Tuile.titre_bloc(texte, detail)
	C.fill(titre)
	ligne.add_child(titre)
	return ligne

## Hauteur d'une cible cliquable : jamais sous 24 px affichés à 1280×720 (components.TARGET_MIN).
static func _hauteur_cible() -> float:
	return maxf(C.TARGET_MIN, float(C.px(36)))

static func _lien(parent: Container, texte: String, nom: String, action: Callable) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.text = texte
	C.style_bouton_lien(bouton, 19)
	bouton.custom_minimum_size.y = _hauteur_cible()
	bouton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bouton.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bouton.set_meta("style_charte", true)
	bouton.set_meta("immersive_style_applied", true)
	bouton.pressed.connect(action)
	parent.add_child(bouton)
	return bouton

static func _ecart(parent: Container) -> void:
	var vide := Control.new()
	C.fill(vide)
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(vide)

static func _texte(parent: Container, valeur: String, taille: int = 22, couleur: Color = Charte.IVOIRE, poids: int = 600) -> Label:
	var l := C.label(valeur, taille, couleur, true, poids)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l

## Ouvre un onglet de l'écran Finances (le même rangement que ses propres accès).
static func _finances(app: Control, onglet: String) -> Callable:
	return func():
		if onglet == "wages": app.management_ui["immersive08_finance_wages_due"] = false
		app.management_ui["immersive08_finance_tab"] = onglet
		app._navigate("Finances")

## Visages des dirigeants (mêmes que la salle du conseil) : trésorier, directeur commercial, centre de formation.
static func _visages(app: Control) -> Dictionary:
	var gens: Dictionary = Conseil.personnes(app.model)
	var club: Variant = app.model.get("club", {}).get("id")
	var visages: Dictionary = Conseil.visages(gens, "%d" % int(club) if (club is int or club is float) else str(club if club != null else ""))
	for cle: String in visages:
		visages[cle] = (visages[cle] as Dictionary).duplicate()
		visages[cle]["name"] = Conseil.nom(gens.get(cle, {"key": cle}))
	return visages

static func _visage(personne: Dictionary, cote: float) -> Control:
	var rond := PanelContainer.new()
	rond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	rond.add_theme_stylebox_override("panel", Charte.sans_ombre(C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 0)))
	rond.custom_minimum_size = Vector2(C.px(cote), C.px(cote))
	rond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rond.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var image := G.portrait_lazy(0, maxi(1, C.px(cote)), personne)
	image.custom_minimum_size = Vector2.ZERO
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_PASS
	image.tooltip_text = str(personne.get("name", ""))
	rond.add_child(image)
	return rond

## Sur cet onglet, la trésorerie est le premier chiffre du bandeau : la pastille de l'en-tête laisse sa place au lien
## vers l'écran Finances complet ; elle revient sur les deux autres onglets.
static func _entete(app: Control, page: Control) -> void:
	var racine: Node = page
	while racine != null and str(racine.name) != "CarnetStrategie": racine = racine.get_parent()
	var titre: Node = racine.find_child("StrategieTitre", true, false) if racine != null else null
	if titre == null: return
	var lien := _lien(titre.get_parent() as Container, "Écran Finances complet →", "StrategieFinancesCompletes", _finances(app, "summary"))
	var pastille := racine.find_child("ClubDirectionFinance", true, false) as Control
	var onglet := page.get_parent().get_parent() as Control
	var suivre := func():
		if not is_instance_valid(lien) or not is_instance_valid(onglet): return
		lien.visible = onglet.visible
		if is_instance_valid(pastille): pastille.visible = not onglet.visible
	onglet.visibility_changed.connect(suivre)
	suivre.call_deferred()

# --- Bandeau des cinq chiffres -----------------------------------------------------------------------------------

static func _chiffre(parent: Container, nom: String, destination: String, action: Callable, icone: String, couleur: Color, valeur: String, legende: String, suite: Control = null) -> PanelContainer:
	var cadre := PanelContainer.new()
	C.fill(cadre)
	var fond := C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_CARTE, 16)
	fond.content_margin_top = C.px(8)
	fond.content_margin_bottom = C.px(8)
	cadre.add_theme_stylebox_override("panel", fond)
	parent.add_child(cadre)
	var ligne := C.h(12)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(ligne)
	var image := C.icon(icone, 32, couleur)
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(image)
	var colonne := C.v(0)
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(colonne)
	colonne.add_child(C.label(valeur, 36, couleur, true, 700))
	colonne.add_child(C.label(legende.to_upper(), 16, Charte.IVOIRE_2, true, 600))
	if suite != null:
		_ecart(ligne)
		suite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(suite)
	LienZone.relier(cadre, nom, destination, action)
	return cadre

## Relevés de trésorerie de la saison en cours (moteur : finance.cashHistory), sans le jour même.
static func releves(app: Control) -> Array:
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var valeurs: Array = []
	for r: Variant in app.model.get("finance", {}).get("cashHistory", []):
		if r is Dictionary and r.get("cash") != null and int(r.get("saison", saison)) == saison: valeurs.append(float(r.cash))
	return valeurs

## Charges encore à payer d'ici la fin de saison : budget de saison s'il existe, sinon les charges de la semaine courante.
static func engagements(f: Dictionary) -> float:
	var budget: Variant = f.get("budget")
	if budget is Dictionary and budget.get("chargesPrevues") != null and budget.get("chargesPayees") != null:
		return maxf(0.0, float(budget.chargesPrevues) - float(budget.chargesPayees))
	return maxf(0.0, float(f.get("weeklyCosts", 0)) * float(f.get("remainingWeeks", 0)))

static func _bandeau(app: Control, page: Container, f: Dictionary) -> void:
	var bandeau := C.h(14)
	bandeau.name = "StrategieBandeau"
	page.add_child(bandeau)
	var cash := float(f.cash)
	var passe := releves(app)
	var mini_courbe: Control = null
	if passe.size() >= 2:
		mini_courbe = Etincelle.new(passe, Charte.GAIN if cash >= 0 else Charte.PERTE)
	_chiffre(bandeau, "DirectionLien_Tresorerie", "Finances", func(): app._navigate("Finances"), "money", Charte.GAIN if cash >= 0 else Charte.PERTE, G.euros(cash), LF.libelle("tresorerie"), mini_courbe)
	_chiffre(bandeau, "DirectionLien_Salaires", "Finances", _finances(app, "wages"), "people", Charte.INTENSIF, LF.montant_paie_de(preload("res://ui/immersive08/projection.gd").payroll(app.model), "charge"), LF.intitule("masse_totale" if f.has("budget") else "salaires_joueurs"), C.label("Masse →", 19, Charte.IVOIRE, true, 700))
	_chiffre(bandeau, "DirectionLien_Projection", "Finances", _finances(app, "budget"), "rating", Charte.MORAL, G.euros(engagements(f)), "Engagements à venir")
	_chiffre(bandeau, "DirectionLien_Semaines", "Calendrier", func(): app._navigate("Calendrier"), "calendar", Charte.REPOS, "%d / %d" % [int(f.remainingWeeks), int(f.weeksPerSeason)], "Semaines restantes")
	# Même verdict que l'écran Finances (finance_canvas.verdict) : un seul jugement pour tout le jeu.
	var verdict: Dictionary = load("res://ui/immersive08/finance_canvas.gd").verdict(app, app.model.get("finance", {}), f)
	var palier := int(verdict.palier)
	var teinte: Color = [Charte.GAIN, Charte.INTENSIF, Charte.PERTE][palier] if palier >= 0 else Charte.GRIS_VERT
	var tuile := _chiffre(bandeau, "StrategieVerdict", "Finances", _finances(app, "cash"), "warning" if palier > 0 else "check", teinte, str(verdict.mot), "Fin de saison · staff", C.label("Trésorerie →", 19, Charte.IVOIRE, true, 700))
	if palier > 0:
		var contour := (tuile.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
		contour.border_color = Color(teinte, .55)
		contour.set_border_width_all(maxi(1, C.px(2)))
		tuile.add_theme_stylebox_override("panel", contour)

# --- Partenaires --------------------------------------------------------------------------------------------------

static func _partenaires(app: Control, parent: Container, data: Dictionary, locked: bool, actions: Dictionary, visages: Dictionary) -> void:
	var panneau := _panneau(parent, "StrategiePartenaires")
	var tete := _titre(panneau, "Choisir son partenaire", "Une signature par saison, avant la cinquième journée.")
	var offres: Array = data.sponsors
	var signe: bool = offres.any(func(o: Dictionary): return bool(o.selected))
	var ouverte: bool = offres.any(func(o: Dictionary): return bool(o.available))
	if signe: tete.add_child(Tuile.pastille("Signé pour la saison", Charte.GAIN, "check"))
	elif not ouverte: tete.add_child(Tuile.pastille("Signature close", Charte.GRIS_VERT, "clock", "Les signatures se font avant la cinquième journée."))
	else: _texte(tete, "%d offres · 1 seule signature" % offres.size(), 19, Charte.IVOIRE_2)
	var table := C.v(4)
	panneau.add_child(table)
	var marge := MarginContainer.new()
	marge.add_theme_constant_override("margin_left", C.px(12))
	marge.add_theme_constant_override("margin_right", C.px(12))
	table.add_child(marge)
	var colonnes := C.h(16)
	marge.add_child(colonnes)
	for colonne: Array in COLONNES:
		var boite := C.h(8)
		if float(colonne[1]) <= 0: C.fill(boite)
		else: boite.custom_minimum_size.x = C.px(float(colonne[1]))
		colonnes.add_child(boite)
		if str(colonne[0]) == "Avis commercial" and visages.has("com"): boite.add_child(_visage(visages.com, 34))
		if not str(colonne[0]).is_empty(): _texte(boite, str(colonne[0]).to_upper(), 16, Charte.IVOIRE_3, 700)
	for offre: Dictionary in offres:
		var famille: Array = PARTENAIRES.get(str(offre.id), [Visuel.BLEU, ""])
		var choisi := bool(offre.selected)
		var raison := "Un partenaire est déjà signé" if signe else "Signature close après la quatrième journée" if not ouverte else ""
		# Le partenaire signé n'a plus de bouton : sa pastille le dit.
		var pilule: Button = null
		if not choisi: pilule = Tuile.pilule("Signer", "club_sponsor_sign_" + str(offre.id), not (locked or not offre.available), raison, func(): _confirmer_partenaire(app, offre, func(): (actions.appliquer as Callable).call("club_sponsor_sign", {"key": offre.id}, true)))
		if pilule != null:
			if not offre.available: Ferme.si(pilule, true, "deja_fait" if signe else "trop_tard" if not ouverte else "indisponible", raison)
			else: Ferme.si(pilule, locked and not app.waiting, Ferme.periode(app), "", Ferme.ECRAN)
			Ferme.occupe(pilule, locked)
		var decision: Control = Tuile.pastille("Signé", Charte.GAIN, "check") if choisi else pilule
		var nom := C.h(12)
		var picto := Visuel.picto("poignee", 38, famille[0])
		nom.add_child(picto)
		_texte(nom, str(offre.label), 25, Charte.IVOIRE, 700)
		var avis := Tuile.pastille(str(famille[1]), famille[0])
		avis.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var cellules: Array = [[nom, 0]]
		var montants := [[offre.weekly, Visuel.BLEU], [offre.signing, Visuel.VIOLET], [offre.win, Visuel.VERT]]
		for i in 3:
			var montant: float = float(montants[i][0])
			cellules.append([Supporters._texte(G.euros(montant) if montant > 0 else "—", 30, montants[i][1] if montant > 0 else Charte.IVOIRE_3, 700), COLONNES[i + 1][1]])
		cellules.append([avis, COLONNES[4][1]])
		cellules.append([decision, COLONNES[5][1]])
		# Clic sur la ligne = clic sur « Signer » ; ligne sans signature possible : elle ouvre le Budget.
		var ligne := Supporters.ligne("StrategiePartenaire_" + str(offre.id), cellules, func():
			if not choisi and not pilule.disabled: pilule.pressed.emit()
			else: _finances(app, "budget").call(), 76)
		if choisi: Kit.styler_ligne(ligne, Color(Charte.GAIN, .12))
		elif not pilule.disabled: pilule.mouse_filter = Control.MOUSE_FILTER_STOP
		table.add_child(ligne)
	var pied := C.h(14)
	panneau.add_child(pied)
	_lien(pied, "Recettes de la saison →", "StrategieRecettes", _finances(app, "budget"))

## Petite confirmation avant de signer un partenaire (accord de Léo, 01/01/2027) : le choix vaut pour toute la saison et ne se
## reprend pas. Exception voulue à « un clic suffit » ; la signature elle-même ne change pas.
static func _confirmer_partenaire(app: Control, offre: Dictionary, signer: Callable) -> void:
	app._clear_dialogs()
	var d := ConfirmationDialog.new()
	d.name = "PartenaireConfirmation"
	app._prepare_dialog(d, 650)
	d.title = str(offre.label)
	var montants: Array[String] = ["%s par semaine" % G.euros(offre.weekly)]
	if float(offre.signing) > 0: montants.append("%s à la signature" % G.euros(offre.signing))
	if float(offre.win) > 0: montants.append("%s par victoire" % G.euros(offre.win))
	d.dialog_text = " · ".join(montants) + "\nEngagement pour toute la saison : un seul partenaire."
	d.get_ok_button().text = "SIGNER"
	d.get_cancel_button().text = "ANNULER"
	load("res://ui/immersive08/petite_confirmation.gd").habiller(d, app)
	app.add_child(d)
	load("res://main_dialogues.gd").garder_focus(d)
	d.confirmed.connect(func():
		signer.call()
		d.queue_free())
	d.canceled.connect(d.queue_free)
	load("res://ui/immersive08/dialogs.gd").show_scaled(d, Vector2i(650, 180))

# --- Trésorerie prévue -------------------------------------------------------------------------------------------

static func _prevision(app: Control, parent: Container, f: Dictionary) -> void:
	var panneau := _panneau(parent, "StrategiePrevision", true)
	var tete := _titre(panneau, "Trésorerie prévue jusqu’à la fin de saison")
	var passe := releves(app)
	var restantes := int(f.get("remainingWeeks", 0)) if str(app.model.get("meta", {}).get("phase", "")) != "ended" else 0
	# Prévision de la saison (partenaire signé, formation et entretien comptés) quand le moteur la fournit.
	var saison: Variant = f.get("previsionSaison")
	var par_semaine: Array = []
	if restantes > 0 and saison is Dictionary:
		for s: Dictionary in saison.get("semaines", []): par_semaine.append(float(s.cash))
	var prevue: Variant = null
	if restantes > 0: prevue = f.get("baseForecast") if par_semaine.is_empty() else saison.fin
	if not passe.is_empty(): tete.add_child(Tuile.pastille("Relevé", Charte.GRIS_VERT))
	if prevue != null: tete.add_child(Tuile.pastille("Prévision", Charte.GAIN if float(prevue) >= 0 else Charte.PERTE))
	var courbe := Courbe.new(passe, float(f.cash), prevue, restantes, int(f.weeksPerSeason), par_semaine)
	C.fill(courbe, true)
	courbe.custom_minimum_size.y = C.px(220)
	panneau.add_child(courbe)
	LienZone.relier(courbe, "StrategieCourbe", "Finances › Trésorerie", _finances(app, "cash"))

# --- Relève -------------------------------------------------------------------------------------------------------

static func _releve(app: Control, parent: Container, f: Dictionary, locked: bool, actions: Dictionary, visages: Dictionary) -> void:
	var panneau := _panneau(parent, "StrategieReleve", false, true)
	var tete := _titre(panneau, "Financer la relève", "L’engagement est prélevé à la séance ; il développe les Espoirs.")
	var investi := C.h(8)
	_texte(investi, "Investi : " + G.euros(f.academySpent), 19, Charte.IVOIRE_2)
	investi.custom_minimum_size.y = _hauteur_cible()
	Tuile.proteger(investi)
	tete.add_child(LienZone.relier(investi, "DirectionLien_Releve", "Formation", func(): app._navigate("Formation")))
	var crans: Array = []
	var pilules: Array = []
	for cran: Array in RELEVE:
		var montant: int = cran[0]
		var actuel: bool = int(f.academyInvestment) == montant
		crans.append({"titre": cran[1], "montant": G.euros(montant), "actuel": actuel})
		var choisir := Tuile.pilule("Actuel" if actuel else "Choisir", "club_academy_investment_%d" % montant, not (locked or actuel), "Montant actuel" if actuel else "", func(): (actions.appliquer as Callable).call("club_academy_investment", {"amount": montant}, true))
		if not actuel: Ferme.si(choisir, locked and not app.waiting, Ferme.apres_seance(app))
		Ferme.occupe(choisir, locked)
		pilules.append(choisir)
	var regle := Crans.new(crans, pilules)
	regle.name = "StrategieRegleReleve"
	panneau.add_child(regle)
	var ligne := C.h(10)
	ligne.name = "StrategieAcademie"
	panneau.add_child(ligne)
	if visages.has("form"): ligne.add_child(_visage(visages.form, 44))
	_texte(ligne, "Académie", 22, Charte.IVOIRE, 700)
	var suivi: Dictionary = app.model.get("clubLife", {}).get("academyFollowUp", {})
	if suivi.get("available", false) == true:
		_texte(ligne, "%s / %s places" % [G.n(suivi.get("total", 0)), G.n(suivi.get("capacity", 75))], 20, Charte.IVOIRE_2)
	_ecart(ligne)
	_lien(ligne, "Centre de formation →", "StrategieCentre", func(): app._navigate("Formation"))

# --- Installations ------------------------------------------------------------------------------------------------

static func _rang(parent: Container, nom: String = "") -> HBoxContainer:
	var ligne := C.h(10)
	if not nom.is_empty(): ligne.name = nom
	ligne.custom_minimum_size.y = C.px(40)
	parent.add_child(ligne)
	return ligne

static func _installations(app: Control, parent: Container, data: Dictionary, locked: bool, actions: Dictionary) -> void:
	var f: Dictionary = data.finance
	var panneau := _panneau(parent, "StrategieBatiments", false, true)
	var tete := _titre(panneau, "Installations", "Entretien du prochain niveau indiqué au devis. Une amélioration par saison.")
	var devis_tous := _lien(tete, "Tous les devis →", "StrategieDevis", func(): (actions.club as Callable).call("infrastructure"))
	devis_tous.size_flags_horizontal = Control.SIZE_SHRINK_END
	if f.get("facility") is Dictionary:
		_devis(app, panneau, f.facility, locked, actions)
	else:
		_rang(panneau).add_child(Tuile.pastille("Aucun devis", Charte.GRIS_VERT, "settings"))
	var medical := _rang(panneau, "StrategieMedical")
	_texte(medical, "Cellule médicale", 22, Charte.IVOIRE, 700)
	var etat: Dictionary = Lettre.etat_installation("ClubFacilityMedical", app, f, data)
	if not etat.is_empty(): medical.add_child(Tuile.pastille(str(etat.mot), etat.couleur, str(etat.icone)))
	_ecart(medical)
	_lien(medical, "Travail du club →", "StrategieSoins", func(): app._navigate("Travail du club"))
	var fans: Dictionary = data.get("fans", {})
	var stade := _rang(panneau, "StrategieStade")
	var colonne := C.v(0)
	colonne.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stade.add_child(colonne)
	var identite: Dictionary = G.identity(app.model.club)
	var nom_stade := str(identite.get("stadium", "")).strip_edges()
	colonne.add_child(C.label(nom_stade if not nom_stade.is_empty() else "Stade", 22, Charte.IVOIRE, true, 700))
	var faits := PackedStringArray()
	if fans.get("capacity") != null: faits.append(G.euros(fans.capacity).replace("€", "").strip_edges() + " places")
	if fans.get("expectedAttendance") != null: faits.append("≈ " + G.euros(fans.expectedAttendance).replace("€", "").strip_edges() + " attendus")
	if not faits.is_empty(): colonne.add_child(C.label(" · ".join(faits), 18, Charte.IVOIRE_2, true, 600))
	_ecart(stade)
	_lien(stade, "Supporters →", "StrategieSupporters", func(): (actions.onglet as Callable).call(2))

## Centre d'entraînement : niveau en crans puis le devis du niveau suivant. Clic sur le devis = « Engager » ; grisé, il
## ouvre Club › Infrastructures.
static func _devis(app: Control, panneau: Container, q: Dictionary, locked: bool, actions: Dictionary) -> void:
	var niveau := _rang(panneau)
	_texte(niveau, "Centre d’entraînement", 22, Charte.IVOIRE, 700)
	_ecart(niveau)
	var crans := C.h(4)
	crans.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	niveau.add_child(crans)
	for i in 10:
		var cran := Panel.new()
		cran.custom_minimum_size = Vector2(C.px(20), C.px(10))
		cran.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cran.add_theme_stylebox_override("panel", Charte.sans_ombre(C.box(Visuel.ORANGE if i < int(q.level) else Charte.PANNEAU_3, Color.TRANSPARENT, 3, 0)))
		crans.add_child(cran)
	_texte(niveau, "%d / 10" % int(q.level), 20, Charte.IVOIRE_2)
	var bloque: bool = locked or q.used or not q.affordable
	var raison := "Une amélioration par saison" if q.used else "Trésorerie insuffisante" if not q.affordable else ""
	var ligne := _rang(panneau, "StrategieInstallations")
	var cout := C.v(0)
	cout.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(cout)
	cout.add_child(C.label(G.euros(q.cost), 28, Charte.IVOIRE, true, 700))
	cout.add_child(C.label("NIVEAU %d" % (int(q.level) + 1), 16, Charte.IVOIRE_2, true, 600))
	_ecart(ligne)
	if q.used: ligne.add_child(Tuile.pastille("Engagé", Charte.V, "check"))
	elif not q.affordable:
		var manque := LienZone.relier(Tuile.pastille("Trésorerie insuffisante", Visuel.ORANGE, "warning"), "DirectionLien_InstallationsTresorerie", "Finances", func(): app._navigate("Finances"))
		manque.custom_minimum_size.y = _hauteur_cible()
		ligne.add_child(manque)
	var pilule := Tuile.pilule("Engager", "club_facility_upgrade_action", not bloque, raison, func(): (actions.appliquer as Callable).call("club_facility_upgrade", {"cost": q.cost, "level": q.level}, true))
	# Déjà engagé ou trop cher : la pastille voisine le dit ; sinon le verrou s'écrit à la place du bouton.
	Ferme.si(pilule, locked and not app.waiting and not q.used and q.affordable, Ferme.apres_seance(app))
	Ferme.occupe(pilule, bloque)
	pilule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(pilule)
	Tuile.proteger(ligne)
	if not pilule.disabled: Visuel.zone_cliquable(ligne, func(): if not pilule.disabled: pilule.pressed.emit())
	else: LienZone.relier(ligne, "StrategieInstallations", "Infrastructures", func(): (actions.club as Callable).call("infrastructure"))

# --- La direction -------------------------------------------------------------------------------------------------

static func _direction(app: Control, parent: Container, data: Dictionary, actions: Dictionary, visages: Dictionary) -> void:
	var panneau := _panneau(parent, "StrategieDirection", true, true)
	var tete := _titre(panneau, "Ce que veut la direction")
	var conseil := _lien(tete, "Le conseil →", "StrategieConseil", func(): (actions.club as Callable).call("overview"))
	conseil.size_flags_horizontal = Control.SIZE_SHRINK_END
	var ligne := _rang(panneau, "StrategieNoteFinances")
	if visages.has("tres"): ligne.add_child(_visage(visages.tres, 44))
	var poids := 0
	for domaine: Array in Lettre.DOMAINES:
		if str(domaine[0]) == "finances": poids = int(domaine[2])
	_texte(ligne, "Finances · %d %%" % poids, 22, Charte.IVOIRE, 700)
	var bilans: Array = data.finance.get("boardHistory", [])
	var note: Variant = bilans.back().get("finances") if not bilans.is_empty() else null
	if note != null: ligne.add_child(Tuile.pastille("%s · %s" % [Lettre.palier(note), Lettre.lettre(note)], Lettre.couleur(note)))
	else: ligne.add_child(Tuile.pastille("Pas encore de bilan", Charte.GRIS_VERT, "clock"))
	var attente: Array = (data.board.get("objectives", []) as Array).filter(func(o: Dictionary): return o.get("status") == "pending")
	attente.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.get("deadline", 0)) < int(b.get("deadline", 0)))
	var jalon := _rang(panneau, "StrategieJalon")
	var drapeau := C.icon("flag", 30, Visuel.TURQUOISE)
	drapeau.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	jalon.add_child(drapeau)
	if attente.is_empty():
		_texte(jalon, "Aucun jalon posé", 22, Charte.IVOIRE_2)
	else:
		var o: Dictionary = attente[0]
		var cible := G.euros(o.target) if str(o.type) == "cash" else G.n(o.target)
		_texte(jalon, "%s%s · %s" % [JALONS.get(str(o.type), ""), cible, SemaineDate.echeance(app.model, int(o.deadline))], 22, Charte.IVOIRE, 700)
	_ecart(jalon)
	_lien(jalon, "Fixer un jalon →" if attente.is_empty() else "Les jalons →", "StrategieJalons", func(): (actions.onglet as Callable).call(1))

# --- Dessins ------------------------------------------------------------------------------------------------------

## Mini-courbe des relevés de la saison, dans la tuile de trésorerie.
class Etincelle extends Control:
	var valeurs: Array
	var couleur: Color
	func _init(liste: Array, teinte: Color) -> void:
		valeurs = liste
		couleur = teinte
		custom_minimum_size = Vector2(C.px(90), C.px(34))
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var bas: float = valeurs.min()
		var haut: float = valeurs.max()
		var points := PackedVector2Array()
		for i in valeurs.size():
			var part := 0.5 if is_equal_approx(haut, bas) else (float(valeurs[i]) - bas) / (haut - bas)
			points.append(Vector2(size.x * i / float(valeurs.size() - 1), size.y - 2.0 - (size.y - 4.0) * part))
		draw_polyline(points, couleur, maxf(1.5, C.px(3)), true)

## Trésorerie : relevés de la saison (trait ivoire), puis la prévision du moteur jusqu'à la dernière semaine (trait de
## couleur, semaine par semaine si `futur` est donné, sinon un trait droit) ; sous zéro, la zone rouge. La fin est une
## estimation (« ≈ »).
class Courbe extends Control:
	var passe: Array
	var aujourdhui := 0.0
	var prevue: Variant = null
	var futur: Array = []
	var restantes := 0
	var semaines := 0
	var minimum := 0.0
	var maximum := 1.0
	var pas := 1.0
	func _init(releves_lus: Array, caisse: float, fin: Variant, semaines_restantes: int, semaines_saison: int, par_semaine: Array = []) -> void:
		passe = releves_lus.duplicate()
		aujourdhui = caisse
		# Le dernier relevé est celui d'aujourd'hui quand la caisse n'a pas bougé depuis.
		if not passe.is_empty() and absf(float(passe.back()) - caisse) < 1.0: passe.pop_back()
		prevue = fin
		if fin != null: futur = par_semaine
		restantes = 0 if fin == null else semaines_restantes if futur.is_empty() else futur.size()
		semaines = semaines_saison
		var bas := minf(0.0, caisse)
		var haut := maxf(0.0, caisse)
		for v: float in passe + futur:
			bas = minf(bas, v)
			haut = maxf(haut, v)
		if prevue != null:
			bas = minf(bas, float(prevue))
			haut = maxf(haut, float(prevue))
		if haut - bas < 1000.0: haut = bas + 1000.0
		var brut := (haut - bas) / 4.0
		var ordre := pow(10.0, floorf(log(brut) / log(10.0)))
		var rapport := brut / ordre
		pas = (1.0 if rapport <= 1.0 else 2.0 if rapport <= 2.0 else 2.5 if rapport <= 2.5 else 5.0 if rapport <= 5.0 else 10.0) * ordre
		maximum = ceilf(haut / pas - 1e-9) * pas
		minimum = floorf(bas / pas + 1e-9) * pas
	## Bande réservée sous zéro (la zone rouge reste visible quand tout est positif).
	func _plancher() -> float:
		return minimum - pas * .45 if minimum >= 0.0 else minimum
	func _y(valeur: float, zone: Rect2) -> float:
		return zone.position.y + zone.size.y * (maximum - valeur) / (maximum - _plancher())
	func _draw() -> void:
		var corps := C.font_px(17)
		var grand := C.font_px(26)
		# Une bande libre au-dessus du tracé : le chiffre de fin s'y pose même quand la fin est tout en haut.
		var zone := Rect2(C.px(110), grand * 1.35, maxf(1.0, size.x - C.px(118)), maxf(1.0, size.y - grand * 1.35 - corps * 1.6))
		var zero := _y(0.0, zone)
		draw_rect(Rect2(zone.position.x, zero, zone.size.x, maxf(0.0, zone.end.y - zero)), Color(Charte.PERTE, .14))
		var valeur := minimum
		while valeur <= maximum + 1.0:
			var y := _y(valeur, zone)
			draw_line(Vector2(zone.position.x, y), Vector2(zone.end.x, y), Color(Charte.IVOIRE, .09), 1.0)
			draw_string(C.BOLD, Vector2(0, y + corps * .35), "0 €" if is_zero_approx(valeur) else U.amount(valeur), HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Charte.IVOIRE_2)
			valeur += pas
		var total := maxi(1, passe.size() + restantes)
		var x_jour := zone.position.x + zone.size.x * passe.size() / float(total)
		var ici := Vector2(x_jour, _y(aujourdhui, zone))
		if not passe.is_empty():
			var points := PackedVector2Array()
			for i in passe.size(): points.append(Vector2(zone.position.x + zone.size.x * i / float(total), _y(float(passe[i]), zone)))
			points.append(ici)
			draw_polyline(points, Charte.IVOIRE_2, maxf(1.5, C.px(3)), true)
		var bas_texte := zone.end.y + corps * 1.3
		var jour_x := clampf(x_jour - C.px(30), zone.position.x, zone.end.x - C.px(200))
		draw_string(C.BOLD, Vector2(jour_x, bas_texte), "auj.", HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Charte.IVOIRE_2)
		draw_string(C.BOLD, Vector2(zone.end.x - C.px(160), bas_texte), "sem. %d" % semaines, HORIZONTAL_ALIGNMENT_RIGHT, C.px(160), corps, Charte.IVOIRE_2)
		if prevue != null:
			var teinte: Color = Charte.GAIN if float(prevue) >= 0.0 else Charte.PERTE
			var fin := Vector2(zone.end.x, _y(float(prevue), zone))
			var trajet := PackedVector2Array([ici])
			for i in futur.size() - 1: trajet.append(Vector2(lerpf(x_jour, zone.end.x, (i + 1) / float(futur.size())), _y(float(futur[i]), zone)))
			trajet.append(fin)
			draw_polyline(trajet, teinte, maxf(2.0, C.px(4)), true)
			draw_circle(fin, maxf(3.0, C.px(7)), teinte)
			# Le chiffre se pose du côté que le trait ne traverse pas.
			var descend := futur.size() > 1 and float(futur[-2]) > float(prevue)
			var dessus := fin.y - grand * .6
			if descend and fin.y + grand * 1.4 <= zone.end.y: dessus = fin.y + grand * 1.4
			draw_string(C.BOLD, Vector2(zone.end.x - C.px(300), dessus), "≈ " + U.amount(prevue), HORIZONTAL_ALIGNMENT_RIGHT, C.px(292), grand, teinte)
		draw_circle(ici, maxf(3.0, C.px(7)), Charte.IVOIRE)

## Les trois montants de la relève en cartes : titre, montant par semaine, pilule. Un clic sur la carte vaut un clic sur
## sa pilule. Les pilules sont les enfants directs de la règle.
class Crans extends Control:
	var crans: Array
	var boutons: Array
	var survole := -1
	func _init(liste: Array, pilules: Array) -> void:
		crans = liste
		boutons = pilules
		for bouton: Button in boutons:
			add_child(bouton)
			bouton.minimum_size_changed.connect(_placer)
		custom_minimum_size.y = _hauteur_texte() + _hauteur_pilule() + C.px(16)
		resized.connect(_placer)
		mouse_exited.connect(func():
			survole = -1
			queue_redraw())
	func _ready() -> void: _placer.call_deferred()
	func _hauteur_texte() -> float:
		return C.px(8) + C.font_px(17) * 1.25 + C.font_px(30) * 1.25
	func _hauteur_pilule() -> float:
		return maxf(28.0, float(C.px(44)))
	func _carte(index: int) -> Rect2:
		var ecart := float(C.px(10))
		var largeur := (size.x - ecart * (crans.size() - 1)) / crans.size()
		return Rect2(index * (largeur + ecart), 0, largeur, size.y)
	## Point cliquable d'un montant, dans le repère de la règle (tests : clic réel sur la carte).
	func centre_cran(index: int) -> Vector2:
		var carte := _carte(index)
		return Vector2(carte.get_center().x, _hauteur_texte() * .6)
	func _sous(point: Vector2) -> int:
		for i in crans.size():
			if _carte(i).has_point(point) and not (boutons[i] as Button).disabled: return i
		return -1
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var i := _sous(event.position)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if i >= 0 else Control.CURSOR_ARROW
			if i != survole:
				survole = i
				queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var i := _sous(event.position)
			if i >= 0:
				accept_event()
				(boutons[i] as Button).pressed.emit()
	func _placer() -> void:
		if not is_inside_tree(): return
		for i in boutons.size():
			var bouton: Button = boutons[i]
			var carte := _carte(i)
			var taille := Vector2(carte.size.x - C.px(20), _hauteur_pilule())
			bouton.position = Vector2(carte.position.x + C.px(10), size.y - taille.y - C.px(8))
			bouton.size = taille
		queue_redraw()
	func _draw() -> void:
		var petit := C.font_px(17)
		var grand := C.font_px(30)
		for i in crans.size():
			var carte := _carte(i)
			var actuel: bool = crans[i].actuel
			var fond := Color(Charte.GAIN, .13) if actuel else Charte.PANNEAU_3 if i == survole else Color.TRANSPARENT
			var style := C.box(fond, Charte.GAIN if actuel else Charte.IVOIRE_3 if i == survole else Charte.FILET, Charte.RAYON_CARTE, 0)
			style.set_border_width_all(maxi(1, C.px(2)))
			draw_style_box(style, carte)
			var x := carte.position.x + C.px(12)
			var y := float(C.px(8)) + petit
			draw_string(C.BOLD, Vector2(x, y), str(crans[i].titre).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, petit, Charte.GAIN if actuel else Charte.IVOIRE_2)
			y += grand * 1.15
			draw_string(C.BOLD, Vector2(x, y), str(crans[i].montant), HORIZONTAL_ALIGNMENT_LEFT, -1, grand, Charte.IVOIRE)
			var apres := x + C.BOLD.get_string_size(str(crans[i].montant), HORIZONTAL_ALIGNMENT_LEFT, -1, grand).x + C.px(6)
			draw_string(C.BOLD, Vector2(apres, y), "/ sem.", HORIZONTAL_ALIGNMENT_LEFT, -1, petit, Charte.IVOIRE_2)
