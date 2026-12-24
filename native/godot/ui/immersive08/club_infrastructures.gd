extends RefCounted
## Club › Infrastructures, « Bandeaux photo » (maquette « club-infrastructures » C, choix de Léo du 07/12/2026) : l'argent
## disponible tout en haut (trésorerie face au devis du moteur), les excédents réinvestis du président quand il y en a, puis
## cinq bandeaux en photo, un bouton par ligne : centre d'entraînement, cellule médicale, académie, stade, salle d'analyse.
## Écran de lecture : les commandes (devis des installations, projet d'analyse vidéo) sont celles qui existaient déjà.
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const G = preload("res://ui/game_skin.gd")
const Strategy = preload("res://ui/strategy_view.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const ConseilLettre = preload("res://ui/immersive08/conseil_lettre.gd")
const Socle = preload("res://ui/immersive08/club_socle.gd")
const Ferme = preload("res://ui/ferme.gd")
const BanqueImages = preload("res://ui/banque_images.gd")

const W := 2248.0
## Gabarit de la page (corps du Club : dessiné depuis y = 214) ; le bas reste au-dessus de la ligne des raccourcis.
const HAUT_Y := 214.0
const BAS := 1350.0
const H_ARGENT := 112.0
const H_EXCEDENTS := 54.0
const ECART := 12.0
## Réserve que le moteur garde en caisse avant d'accepter un devis (dist/world-career.js, worldFacilityQuote).
const RESERVE := 500000
## Colonnes des bandeaux : x et largeur (unités du gabarit).
const COL_NIVEAU := Vector2(790, 250)
const COL_MOMENT := Vector2(1060, 260)
const COL_SUITE := Vector2(1325, 270)
const COL_COUT := Vector2(1600, 290)
const COL_ACTION := Vector2(1920, 300)

static func build(app: Control, corps: Control) -> void:
	var data := U.strategy(app.model)
	var finance: Dictionary = data.get("finance", {})
	var page := Control.new()
	page.name = "ClubInfrastructures"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(page)
	D.place(page, Rect2(0, 0, W, BAS))
	_argent(app, _panneau(page, Rect2(0, HAUT_Y, W, H_ARGENT), "ClubFacilityMoney"), finance)
	var y := HAUT_Y + H_ARGENT + ECART
	var excedents: Variant = finance.get("investissements")
	if excedents is Dictionary:
		_excedents(_panneau(page, Rect2(0, y, W, H_EXCEDENTS), "ClubPresidentProjects"), excedents)
		y += H_EXCEDENTS + ECART
	var h := (BAS - y - ECART * 4) / 5.0
	var bandes: Array[Callable] = [_entrainement, _medical, _academie, _stade, _analyse]
	for i in bandes.size():
		bandes[i].call(app, page, Rect2(0, y + i * (h + ECART), W, h), data)

static func _panneau(parent: Control, zone: Rect2, id: String) -> Panel:
	var p := D.rect(parent, zone, Charte.PANNEAU, 24)
	p.add_theme_stylebox_override("panel", Charte.style_panneau())
	p.name = id
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p

static func _boite(parent: Control, zone: Rect2, ecart: int = 10) -> HBoxContainer:
	var rangee := C.h(ecart)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rangee)
	D.place(rangee, zone)
	return rangee

static func _mot(parent: Control, texte: String, taille: int, couleur: Color, gras: int = 700, titre: bool = true) -> Label:
	var l := C.label(texte, taille, couleur, titre, gras)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l

# --- L'argent disponible --------------------------------------------------------------------------------------------

## Chiffre de la barre du haut : étiquette au-dessus, valeur colorée dessous.
static func _chiffre(parent: Control, x: float, largeur: float, etiquette: String, valeur: String, couleur: Color, nom: String = "") -> void:
	Kit.texte(parent, x, 40, etiquette.to_upper(), Charte.IVOIRE_3, largeur, 15)
	var l := D.text(parent, x, 88, valeur, 42, couleur, 800, largeur)
	if not nom.is_empty(): l.name = nom

static func _argent(app: Control, p: Panel, finance: Dictionary) -> void:
	var devis: Variant = finance.get("facility")
	var caisse: Variant = finance.get("cash")
	var x := 28.0
	if devis is Dictionary:
		_chiffre(p, x, 220, "Installations", "%s / 10" % G.n(devis.level), _teinte_niveau(int(devis.level), 10), "ClubFacilityLevel")
		x += 250
		D.line(p, Vector2(x - 20, 28), Vector2(x - 20, H_ARGENT - 28), Charte.FILET)
	if caisse != null:
		_chiffre(p, x, 230, LF.libelle("tresorerie"), Pastilles.euros_courts(caisse), Charte.GAIN if float(caisse) >= 0.0 else Charte.PERTE, "ClubFacilityCash")
		x += 260
	if devis is Dictionary and caisse != null:
		# Le moteur compare le devis (travaux + douze semaines d'entretien) à la trésorerie moins sa réserve.
		var disponible := maxf(0.0, float(caisse) - RESERVE)
		var total := float(devis.get("total", devis.cost))
		var echelle := maxf(1.0, maxf(disponible, total))
		for ligne: Array in [["Disponible", disponible, Charte.GAIN, 26.0], ["Devis niv. %d" % int(devis.nextLevel), total, Pastilles.ORANGE, 66.0]]:
			Kit.texte(p, x, float(ligne[3]) + 17, str(ligne[0]).to_upper(), Charte.IVOIRE_2, 170, 15)
			D.rect(p, Rect2(x + 180, float(ligne[3]) + 4, 420, 16), Charte.PANNEAU_3, Charte.RAYON_PILULE)
			var large := 420.0 * clampf(float(ligne[1]) / echelle, 0.0, 1.0)
			if large > 0: D.rect(p, Rect2(x + 180, float(ligne[3]) + 4, maxf(16.0, large), 16), ligne[2], Charte.RAYON_PILULE)
		var aide := Control.new()
		aide.name = "ClubFacilityDuel"
		aide.tooltip_text = "Disponible : %s (trésorerie moins la réserve de %s)\nDevis : %s (travaux et entretien)" % [G.euros(disponible), G.euros(RESERVE), G.euros(total)]
		aide.mouse_filter = Control.MOUSE_FILTER_STOP
		p.add_child(aide)
		D.place(aide, Rect2(x, 20, 600, H_ARGENT - 40))
		x += 630
		var ecart := total - disponible
		_chiffre(p, x, 220, "Manque" if ecart > 0 else "Reste", ("−" if ecart > 0 else "+") + Pastilles.euros_courts(absf(ecart)), Charte.PERTE if ecart > 0 else Charte.GAIN, "ClubFacilityGap")
	var droite := W - 24.0
	Kit.bouton_ivoire(p, Rect2(droite - 400, (H_ARGENT - 56) / 2.0, 400, 56), "Décisions d’investissement", func(): Socle._open_strategy(app, 0), "ClubFacilityStrategy")
	Kit.bouton_ivoire(p, Rect2(droite - 640, (H_ARGENT - 56) / 2.0, 220, 56), "Finances", func(): app._navigate("Finances"), "ClubFacilityFinances")

static func _teinte_niveau(niveau: int, maximum: int) -> Color:
	var part := float(niveau) / maxf(1.0, float(maximum))
	if part >= .7: return Pastilles.VERT
	return Pastilles.ORANGE if part >= .4 else Pastilles.ROUGE

## Excédents réinvestis par le président : travaux, accueil du stade, staff.
static func _excedents(p: Panel, inv: Dictionary) -> void:
	var inst: Dictionary = inv.get("installations", {})
	var acc: Dictionary = inv.get("accueil", {})
	var staff: Dictionary = inv.get("staff", {})
	var rangee := _boite(p, Rect2(28, 0, W - 56, H_EXCEDENTS), 16)
	_mot(rangee, "Excédents réinvestis · " + G.euros(inv.get("montant", 0)), 22, Charte.IVOIRE, 800)
	var separer := func():
		_mot(rangee, "|", 20, Charte.FILET, 500)
	separer.call()
	var travaux := "Installations au maximum"
	if inst.get("devis") != null:
		travaux = "Travaux du niveau %s · %s %% financés" % [G.n(int(inst.get("niveau", 0)) + 1), G.n(roundi(100.0 * float(inst.get("avancement", 0))))]
	if int(inst.get("achevesCetteSaison", 0)) > 0:
		var faits := int(inst.get("achevesCetteSaison", 0))
		travaux += " · %s achevé%s" % [G.n(faits), "s" if faits > 1 else ""]
	_mot(rangee, travaux, 20, Charte.IVOIRE, 600)
	separer.call()
	var accueil := "Accueil du stade · niveau %s / %s" % [G.n(acc.get("niveau", 0)), G.n(acc.get("max", 5))]
	if float(acc.get("effet", 0)) > 0.0: accueil += " · guichet +%s %%" % ("%.1f" % (100.0 * float(acc.get("effet", 0)))).replace(".", ",")
	if acc.get("degrade", false) == true: accueil += " · en recul"
	_mot(rangee, accueil, 20, Charte.IVOIRE, 600)
	separer.call()
	var points := int(staff.get("points", 0))
	var personnes := int(staff.get("personnes", 0))
	_mot(rangee, "Staff · aucune progression" if points == 0 else "Staff · %s point%s gagné%s par %s membre%s" % [G.n(points), "s" if points > 1 else "", "s" if points > 1 else "", G.n(personnes), "s" if personnes > 1 else ""], 20, Charte.IVOIRE, 600)
	var ressort := Control.new()
	ressort.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ressort.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(ressort)
	_mot(rangee, "Dépensé %s / %s" % [G.euros(inv.get("depense", 0)), G.euros(inv.get("montant", 0))], 19, Charte.IVOIRE_2, 600)

## Tuile cliquable : sa taille est mesurée avant d'entrer dans la page ; on la reprend une fois la police résolue.
static func _ajuster(tuile: Control) -> void:
	var contenu := tuile.get_node_or_null("Contenu") as Control
	if contenu == null: return
	var mesurer := func() -> void:
		var minimum := contenu.get_combined_minimum_size()
		var taille := Vector2(minimum.x, maxf(minimum.y, 30.0))
		contenu.position = Vector2(0, (taille.y - minimum.y) / 2.0)
		contenu.size = minimum
		tuile.custom_minimum_size = taille
		tuile.size = taille
	contenu.minimum_size_changed.connect(mesurer)
	mesurer.call_deferred()

# --- Les bandeaux ---------------------------------------------------------------------------------------------------

## Fond d'un bandeau : photo à gauche fondue dans le panneau, liseré de couleur, pictogramme, nom, sous-titre et état.
static func _bande(parent: Control, zone: Rect2, id: String, photo: Control, teinte: Color, picto: String, titre: String, sous: String, etat: Dictionary) -> Panel:
	var p := _panneau(parent, zone, id)
	# La photo prend les coins arrondis du bandeau (découpe par la forme du fond).
	var fenetre := D.rect(p, Rect2(0, 0, 950, zone.size.y), Charte.PANNEAU, 24)
	fenetre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	fenetre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.custom_minimum_size = Vector2.ZERO
	fenetre.add_child(photo)
	D.place(photo, Rect2(0, 0, 950, zone.size.y))
	var fondu := Gradient.new()
	fondu.set_color(0, Color(Charte.PANNEAU, .45))
	fondu.set_color(1, Color(Charte.PANNEAU, 1.0))
	fondu.add_point(.55, Color(Charte.PANNEAU, .62))
	var image := GradientTexture2D.new()
	image.gradient = fondu
	image.fill_to = Vector2.RIGHT
	var voile := TextureRect.new()
	voile.texture = image
	voile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fenetre.add_child(voile)
	D.place(voile, Rect2(0, 0, 950, zone.size.y))
	D.rect(p, Rect2(0, 8, 8, zone.size.y - 16), teinte, 4)
	var milieu := zone.size.y / 2.0
	D.rect(p, Rect2(34, milieu - 36, 72, 72), Color(Charte.PANNEAU, .8), 18)
	var icone := C.icon(picto, 40, teinte)
	p.add_child(icone)
	D.place(icone, Rect2(50, milieu - 20, 40, 40))
	var colonne := C.v(4)
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(colonne)
	D.place(colonne, Rect2(128, 4, 640, zone.size.y - 8))
	var nom := C.label(titre.to_upper(), 40, Charte.IVOIRE, true, 800)
	nom.name = id + "Titre"
	nom.add_theme_font_override("font", Charte.TITRE_GRAS)
	nom.clip_text = true
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_ombre(nom)
	colonne.add_child(nom)
	if not sous.is_empty():
		var ligne := C.label(sous, 19, Charte.IVOIRE, false, 500)
		ligne.name = id + "Sous"
		ligne.clip_text = true
		ligne.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_ombre(ligne)
		colonne.add_child(ligne)
	if not etat.is_empty():
		var pastille := Pastilles.pastille(str(etat.mot), etat.couleur, str(etat.icone), "", 18, id + "Etat")
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		colonne.add_child(pastille)
	return p

static func _ombre(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .7))
	l.add_theme_constant_override("shadow_offset_y", maxi(1, C.px(2)))

## Une colonne du bandeau : étiquette, grande valeur, légende.
static func _colonne(p: Panel, zone: Vector2, etiquette: String, valeur: String, couleur: Color = Charte.IVOIRE, legende: String = "", taille: int = 40) -> Label:
	var milieu := p.size.y / C.density / 2.0
	Kit.texte(p, zone.x, milieu - 34, etiquette.to_upper(), Charte.IVOIRE_3, zone.y, 15)
	var l := D.text(p, zone.x, milieu + 12, valeur, taille, couleur, 800, zone.y - 10)
	if not legende.is_empty(): Kit.texte(p, zone.x, milieu + 42, legende, Charte.IVOIRE_2, zone.y - 10, 17)
	return l

static func _niveau(p: Panel, etiquette: String, niveau: int, maximum: int, teinte: Color) -> void:
	var milieu := p.size.y / C.density / 2.0
	Kit.texte(p, COL_NIVEAU.x, milieu - 34, etiquette.to_upper(), Charte.IVOIRE_3, COL_NIVEAU.y, 15)
	D.text(p, COL_NIVEAU.x, milieu + 12, "%d / %d" % [niveau, maximum], 40, teinte, 800, COL_NIVEAU.y - 10)
	var pas := minf(22.0, 220.0 / maxf(1.0, float(maximum)))
	for i in maximum:
		D.rect(p, Rect2(COL_NIVEAU.x + i * pas, milieu + 26, pas - 5, 14), teinte if i < niveau else Charte.PANNEAU_3, 3)

## L'unique bouton de la ligne, à droite ; `pastille` (raison, état) passe dessous.
static func _action(p: Panel, texte: String, action: Callable, id: String, pastille: Control = null) -> Button:
	var milieu := p.size.y / C.density / 2.0
	var haut := milieu - (46.0 if pastille != null else 28.0)
	var b := Kit.bouton_ivoire(p, Rect2(COL_ACTION.x, haut, COL_ACTION.y, 56), texte, action, id)
	if pastille != null:
		pastille.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		p.add_child(pastille)
		var minimum := pastille.get_combined_minimum_size()
		var gauche := (COL_ACTION.x + COL_ACTION.y / 2.0) * C.density - minimum.x / 2.0
		pastille.position = Vector2(minf(gauche, (W - 16.0) * C.density - minimum.x), (haut + 64) * C.density)
		pastille.size = minimum
	return b

## Coût cliquable (tuile) avec sa légende.
static func _cout(p: Panel, montant: Variant, legende: String, couleur: Color, id: String, action: Callable) -> void:
	var milieu := p.size.y / C.density / 2.0
	Kit.texte(p, COL_COUT.x, milieu - 40, "COÛT", Charte.IVOIRE_3, COL_COUT.y, 15)
	var tuile := Pastilles.tuile(Pastilles.euros_courts(montant), legende, couleur, Charte.PANNEAU_2, 30, id, false, action)
	Pastilles.poser(p, tuile, COL_COUT.x, milieu - 26)
	_ajuster(tuile)

static func _projet(data: Dictionary, id: String) -> Dictionary:
	for projet: Dictionary in data.get("board", {}).get("projectOptions", []):
		if str(projet.get("id", "")) == id: return projet
	return {}

## Photo du centre d'entraînement accordée à son niveau (banque d'images du jeu : quatre paliers pour dix niveaux).
static func _photo_entrainement(devis: Variant) -> String:
	if devis is Dictionary:
		var id := "club-centre-entrainement-niveau-%d" % clampi(ceili(float(devis.level) * .4), 1, 4)
		if BanqueImages.existe(id): return id
	return "training-session"

static func _entrainement(app: Control, parent: Control, zone: Rect2, data: Dictionary) -> void:
	var finance: Dictionary = data.get("finance", {})
	var devis: Variant = finance.get("facility")
	var etat := ConseilLettre.etat_installation("ClubFacilityTraining", app, finance, data)
	var p := _bande(parent, zone, "ClubBand_training", C.photo(_photo_entrainement(devis), Vector2.ZERO, true, .45), Pastilles.ROUGE, "train", "Centre d’entraînement", "", etat)
	if not devis is Dictionary:
		_action(p, "Décisions", func(): Socle._open_strategy(app, 0), "ClubFacilityTrainingOpen", Pastilles.pastille("Aucun devis", Charte.IVOIRE_2, "warning", "Aucun devis d’installations disponible.", 18, "ClubFacilityNoQuote"))
		return
	_niveau(p, "Niveau", int(devis.level), 10, _teinte_niveau(int(devis.level), 10))
	_colonne(p, COL_MOMENT, "En ce moment", "Engagé" if devis.used else "Aucun", Charte.IVOIRE, "chantier cette saison")
	_colonne(p, COL_SUITE, "Prochaine étape", "Niveau %s" % G.n(devis.nextLevel), Charte.IVOIRE, "", 32)
	var entretien := int(round(maxf(0.0, float(devis.get("total", devis.cost)) - float(devis.cost)) / 12.0))
	_cout(p, devis.cost, "puis %s / sem." % G.euros(entretien) if entretien > 0 else "niveau %s" % G.n(devis.nextLevel), Pastilles.BLEU, "ClubFacilityNextLevel", func(): app._navigate("Finances"))
	var raison := Pastilles.pastille("1 par saison", Charte.IVOIRE_2, "calendar", "Un investissement par saison, avant la séance de la semaine.", 18, "ClubFacilityReason")
	if devis.used: raison = Pastilles.pastille("Déjà engagée", Charte.IVOIRE_2, "check", "Une amélioration a déjà été engagée cette saison.", 18, "ClubFacilityReason")
	# Fermé pour une autre cause que l'argent : la pastille sous le bouton dit laquelle (le bouton garde son mot, grisé).
	var ferme: String = "" if devis.used else Ferme.periode(app) if not data.get("available", false) else "hors_saison" if app.model.meta.get("phase", "") != "league" else "seance_faite" if app.model.meta.get("trained", false) else ""
	if not ferme.is_empty(): raison = Pastilles.pastille(Ferme.mot(ferme), Charte.IVOIRE_2, "lock", "", 18, "ClubFacilityReason")
	elif not devis.used and not devis.affordable: raison = Pastilles.pastille("À financer", Pastilles.ORANGE, "warning", "La trésorerie disponible est insuffisante pour ce devis.", 18, "ClubFacilityReason", func(): app._navigate("Finances"))
	var engager := _action(p, "Engager", func(): Strategy._appliquer(app, "club_facility_upgrade", {"cost": devis.cost, "level": devis.level}, true), "ClubFacilityQuote", raison)
	Ferme.si(engager, not data.get("available", false) or app.model.meta.get("trained", false) or app.model.meta.get("phase", "") != "league" or devis.used or not devis.affordable, ferme if not ferme.is_empty() else "engage" if devis.used else "tresorerie", "", Ferme.ECRAN)
	Ferme.occupe(engager, app.waiting)
	# La ligne qui porte un devis encore ouvert se démarque d'un liseré.
	if not devis.used:
		var cadre := Panel.new()
		cadre.name = "ClubBandSelected"
		var style := C.box(Color.TRANSPARENT, Color(Charte.IVOIRE, .55), 24, 0)
		style.set_border_width_all(maxi(1, C.px(3)))
		style.draw_center = false
		cadre.add_theme_stylebox_override("panel", style)
		cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(cadre)
		D.place(cadre, Rect2(Vector2.ZERO, zone.size))

static func _medical(app: Control, parent: Control, zone: Rect2, data: Dictionary) -> void:
	var soutien: Dictionary = app.model.get("clubLife", {}).get("clubSupport", {})
	var suivis: Array = soutien.get("medical", {}).get("players", [])
	var noms: Array[String] = []
	for suivi: Variant in suivis.slice(0, 3):
		for joueur: Variant in app.model.get("squad", []):
			if suivi is Dictionary and joueur is Dictionary and str(joueur.get("id", "")) == str(suivi.get("id", "")):
				noms.append(Kit.casse(str(joueur.get("name", "")), true))
				break
	var etat := ConseilLettre.etat_installation("ClubFacilityMedical", app, data.get("finance", {}), data)
	var p := _bande(parent, zone, "ClubBand_medical", C.photo("club-salle-recuperation-bains" if BanqueImages.existe("club-salle-recuperation-bains") else "medical-recovery", Vector2.ZERO, true, .45), Pastilles.ORANGE, "heart", "Cellule médicale", " · ".join(noms), etat)
	if not soutien.is_empty(): _colonne(p, COL_MOMENT, "En ce moment", G.n(suivis.size()), Charte.IVOIRE, "joueurs suivis" if suivis.size() > 1 else "joueur suivi")
	var projet := _projet(data, "medical")
	if not projet.is_empty():
		_colonne(p, COL_SUITE, "Projet", str(projet.label), Charte.IVOIRE, "engagé" if projet.used else "", 28)
		if not projet.used: _cout(p, projet.cost, "projet", Pastilles.BLEU, "ClubMedicalCost", func(): Socle._open_strategy(app, 0))
	_action(p, "Travail du club", func(): app._navigate("Travail du club"), "ClubFacilityMedical")

static func _academie(app: Control, parent: Control, zone: Rect2, data: Dictionary) -> void:
	var finance: Dictionary = data.get("finance", {})
	var niveau: Variant = app.model.get("clubLife", {}).get("academyPathways", {}).get("facilities")
	var suivi: Dictionary = app.model.get("clubLife", {}).get("academyFollowUp", {})
	var ouvert: bool = suivi.get("available", false) == true
	var sous := "%s Juniors · %s Espoirs" % [G.n(suivi.get("juniors", {}).get("count", 0)), G.n(suivi.get("espoirs", {}).get("count", 0))] if ouvert else ""
	var etat := ConseilLettre.etat_installation("ClubFacilityAcademy", app, finance, data)
	var p := _bande(parent, zone, "ClubBand_academy", C.photo("academy-training", Vector2.ZERO, true, .35), Pastilles.VERT, "school", "Académie", sous, etat)
	if niveau != null: _niveau(p, "Niveau", int(niveau), 3, Pastilles.VERT)
	if ouvert: _colonne(p, COL_MOMENT, "En ce moment", "%s / %s" % [G.n(suivi.get("total", 0)), G.n(suivi.get("capacity", 75))], Charte.IVOIRE, "places occupées")
	if int(finance.get("academyInvestment", 0)) > 0:
		_cout(p, finance.academyInvestment, "par semaine", Pastilles.BLEU, "ClubAcademyCost", func(): app._navigate("Finances"))
	_action(p, "Centre de formation", func(): app._navigate("Centre"), "ClubAcademyFacilities")

static func _stade(app: Control, parent: Control, zone: Rect2, data: Dictionary) -> void:
	var fans: Dictionary = data.get("fans", {})
	var finance: Dictionary = data.get("finance", {})
	var photo := G.club_picture(app.model.club, "stadium", false)
	var nom := str(G.identity(app.model.club).get("stadium", "Le stade"))
	var p := _bande(parent, zone, "ClubBand_stadium", photo, Pastilles.BLEU, "home", nom, "", ConseilLettre.etat_installation("ClubFacilityStadium", app, finance, data))
	var vers_stade := func(): Socle._tab(app, "territory", "ClubTab_overview")
	var inv: Variant = finance.get("investissements")
	if inv is Dictionary:
		var accueil: Dictionary = inv.get("accueil", {})
		_niveau(p, "Accueil", int(accueil.get("niveau", 0)), int(accueil.get("max", 5)), Pastilles.BLEU)
	var tuiles := _boite(p, Rect2(COL_MOMENT.x, zone.size.y / 2.0 - 44, 600, 88), 14)
	for chiffre: Array in [["capacity", "places", Pastilles.TURQUOISE], ["expectedAttendance", "affluence", Pastilles.BLEU], ["subscribers", "abonnés", Pastilles.VIOLET]]:
		if not fans.has(chiffre[0]): continue
		var legende := str(chiffre[1])
		if chiffre[0] == "expectedAttendance" and float(fans.get("capacity", 0)) > 0:
			legende += " · %d %%" % roundi(100.0 * float(fans.expectedAttendance) / float(fans.capacity))
		var tuile := Pastilles.tuile(Socle._milliers(fans[chiffre[0]]), legende, chiffre[2], Charte.PANNEAU_2, 34, "ClubStadiumFigure_" + str(chiffre[0]), false, vers_stade)
		tuile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tuiles.add_child(tuile)
		_ajuster(tuile)
	_action(p, "Voir le stade", vers_stade, "ClubSeeStadiumLink")

static func _analyse(app: Control, parent: Control, zone: Rect2, data: Dictionary) -> void:
	var analystes: Array = []
	var services: Dictionary = app.model.get("clubLife", {}).get("staffServices", {})
	var ids: Array = []
	for s: Dictionary in services.get("services", []):
		for f: Dictionary in s.get("fonctions", []):
			if str(f.get("cle", "")) == "analyst": ids = f.get("ids", [])
	for team: Dictionary in app.model.get("staff", {}).get("teams", []):
		if int(team.get("id", -1)) != int(app.model.club.id): continue
		for membre: Dictionary in team.get("members", []):
			if str(membre.get("id", "")) in ids: analystes.append(Kit.casse(str(membre.get("name", "")), true))
	var projet := _projet(data, "video")
	var etat := {}
	if not projet.is_empty() and projet.used: etat = {"mot": "Vidéo engagée", "couleur": Charte.CONDITION, "icone": "check"}
	var p := _bande(parent, zone, "ClubBand_analysis", C.photo("analysis-room", Vector2.ZERO, true, .4), Pastilles.VIOLET, "search", "Salle d’analyse", " · ".join(analystes), etat)
	if services.get("available", false) == true: _colonne(p, COL_MOMENT, "En ce moment", G.n(ids.size()), Charte.IVOIRE, "analystes" if ids.size() > 1 else "analyste")
	if projet.is_empty():
		_action(p, "Staff", func(): app._navigate("Staff"), "ClubAnalysisStaff")
		return
	_colonne(p, COL_SUITE, "Projet", str(projet.label), Charte.IVOIRE, "engagé" if projet.used else "", 28)
	if projet.used:
		_action(p, "Staff", func(): app._navigate("Staff"), "ClubAnalysisStaff")
		return
	var court: bool = float(data.get("finance", {}).get("cash", 0)) < float(projet.cost)
	_cout(p, projet.cost, "projet", Pastilles.BLEU, "ClubAnalysisCost", func(): Socle._open_strategy(app, 0))
	var raison: Control = Pastilles.pastille("À financer", Pastilles.ORANGE, "warning", "La trésorerie disponible est insuffisante pour ce projet.", 18, "ClubAnalysisReason", func(): app._navigate("Finances")) if court else null
	# Fermé pour une autre cause que l'argent (match en cours…) : la pastille sous le bouton dit laquelle.
	if not court and not data.get("available", false): raison = Pastilles.pastille(Ferme.mot(Ferme.periode(app)), Charte.IVOIRE_2, "lock", "", 18, "ClubAnalysisReason")
	var lancer := _action(p, "Engager", func(): Strategy._appliquer(app, "club_board_project", {"kind": "video"}, true), "ClubAnalysisProject", raison)
	Ferme.si(lancer, not data.get("available", false) or court, "tresorerie" if court else Ferme.periode(app), "", Ferme.ECRAN)
	Ferme.occupe(lancer, app.waiting)
