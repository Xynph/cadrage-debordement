extends RefCounted
## Écran de conversation (lot 2, forme F choisie par Léo le 05/12/2026) : haut du panneau de droite, c'est-à-dire le
## bandeau « ENTRETIEN EN COURS » avec ses points de progression, la fiche du joueur (grand visage, numéro, nom, note,
## drapeau, prénom · poste · âge, pastilles du sujet, de l'attitude et du caractère) et la rangée de faits (minutes par
## match, entrées, prochain match, concurrent devant lui). Données : model.squad, model.next et la projection
## clubLife.conversations.courante ; rien de chiffré sur l'effet d'une phrase (ce sont des faits, pas des effets).
## Le fil, les pilules et le pied sont dans conversation_panneau.gd.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const Discussion = preload("res://ui/discussion_joueur.gd")
const Staff = preload("res://ui/notation_staff.gd")
const G = preload("res://ui/carnet_skin.gd")
const Identite = preload("res://ui/player_identity.gd")

## Fond olive du haut du panneau (voile doré de la charte).
const OLIVE := Charte.VOILE_DORE
const ENCRE := Charte.ENCRE
const NotesMatch = preload("res://ui/notes_match.gd")
const Role = preload("res://ui/role_contrat.gd")
const Base = preload("res://ui/game_skin.gd")
const Tenue = preload("res://ui/tenue_club.gd")
## Dossier (01/01/2027) : grand visage rond posé sur un bandeau aux couleurs du club, nom centré dessous.
## Côté du visage en unités (300 au plus : 225 px en 1080p, les visages du jeu en ont 256), réglé par le panneau selon la hauteur.
static var visage := 300.0
## Rangées de faits sous la fiche : au-delà, le dossier dépasserait l'écran.
const RANGEES := 6

static func joueur(model: Dictionary, id: String) -> Dictionary:
	for s: Variant in model.get("squad", []):
		if s is Dictionary and str(s.get("id", "")) == id: return s
	return {}

## Prénom et NOM : le nom de famille commence au premier mot entièrement en capitales (« Jean-Luc DE LA TOUR »), sinon au dernier mot.
static func noms(complet: String) -> Array:
	var mots := complet.strip_edges().split(" ", false)
	if mots.size() <= 1: return ["", complet.strip_edges()]
	var coupe := mots.size() - 1
	for i in range(1, mots.size()):
		if mots[i] == mots[i].to_upper() and mots[i] != mots[i].to_lower():
			coupe = i
			break
	return [" ".join(mots.slice(0, coupe)), " ".join(mots.slice(coupe))]

## Joueur qui joue devant lui à son poste (même règle que le moteur : meilleure note parmi les non blessés plus forts).
static func concurrent(model: Dictionary, p: Dictionary) -> Dictionary:
	var meilleur: Dictionary = {}
	for s: Variant in model.get("squad", []):
		if not (s is Dictionary) or str(s.get("id", "")) == str(p.get("id", "")): continue
		if str(s.get("pos", "")) != str(p.get("pos", "")) or int(s.get("injury", 0)) > 0: continue
		if float(s.get("rating", 0)) <= float(p.get("rating", 0)): continue
		if meilleur.is_empty() or float(s.rating) > float(meilleur.rating) or (float(s.rating) == float(meilleur.rating) and str(s.id) < str(meilleur.id)): meilleur = s
	return meilleur

## Nom de l'adversaire du prochain match (le club qui n'est pas le nôtre).
static func adversaire(model: Dictionary) -> String:
	var suivant: Variant = model.get("next")
	if not (suivant is Dictionary): return ""
	var nous := str(model.get("club", {}).get("name", "")) if model.get("club") is Dictionary else ""
	for cote: String in ["home", "away"]:
		var club: Variant = suivant.get(cote)
		if club is Dictionary and str(club.get("name", "")) != nous: return str(club.get("name", ""))
	return ""

static func _fond(couleur: Color, rayon: int, marge_x: int, marge_y: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = couleur
	style.set_corner_radius_all(maxi(3, C.px(rayon)))
	style.anti_aliasing = true
	style.content_margin_left = C.px(marge_x)
	style.content_margin_right = C.px(marge_x)
	style.content_margin_top = C.px(marge_y)
	style.content_margin_bottom = C.px(marge_y)
	return style

## Carré arrondi plein de la couleur, pictogramme sombre (icônes des pilules, des faits et du bandeau).
static func carre_icone(icone: String, couleur: Color, cote: float, encre: Color = ENCRE) -> Control:
	var fond := PanelContainer.new()
	fond.add_theme_stylebox_override("panel", _fond(couleur, 8, 0, 0))
	fond.custom_minimum_size = Vector2(C.px(cote), C.px(cote))
	fond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image := C.icon(icone, int(cote * .56), encre)
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fond.add_child(image)
	return fond

## Bandeau : « ENTRETIEN EN COURS » (cadenas) à gauche, un point par échange permis à droite (plein = dit).
static func bandeau(c: Dictionary, max_echanges: int) -> Control:
	var ligne := C.h(16)
	ligne.name = "ConversationBandeau"
	var fini := bool(c.get("fini", false))
	var cadre := PanelContainer.new()
	cadre.name = "ConversationEtat"
	var style := _fond(Color(Charte.DORE, .10), 10, 18, 6)
	style.set_border_width_all(2)
	style.border_color = Color(Charte.DORE, .65)
	cadre.add_theme_stylebox_override("panel", style)
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dedans := C.h(12)
	dedans.alignment = BoxContainer.ALIGNMENT_CENTER
	dedans.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var verrou := C.icon("check" if fini else "lock", 24, Charte.DORE)
	verrou.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dedans.add_child(verrou)
	var mot := "RÉUNION" if bool(c.get("groupe", false)) else "ENTRETIEN"
	dedans.add_child(C.label(mot + (" TERMINÉE" if mot == "RÉUNION" else " TERMINÉ") if fini else mot + " EN COURS", 24, Charte.DORE, true, 800))
	cadre.add_child(dedans)
	ligne.add_child(cadre)
	var points := C.h(8)
	points.name = "ConversationPoints"
	points.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var dits := int(c.get("echange", 0))
	for i in max_echanges:
		var point := ColorRect.new()
		point.name = "ConversationPoint%d" % i
		point.custom_minimum_size = Vector2(C.px(26), maxi(3, C.px(8)))
		point.color = Charte.CREME if i < dits else Color(Charte.CREME, .22)
		point.mouse_filter = Control.MOUSE_FILTER_IGNORE
		points.add_child(point)
	ligne.add_child(points)
	return ligne

## Staff : « Enthousiaste » est aussi un tempérament du staff, la pastille d'attitude dit « Ravi » à la place (échelle des joueurs inchangée).
static func _attitude(c: Dictionary, staff: bool = false) -> Control:
	var apres := clampi(int(c.get("attitude", 2)), 0, Discussion.ATTITUDES.size() - 1)
	var avant := clampi(int(c.get("attitudeAvant", apres)), 0, Discussion.ATTITUDES.size() - 1)
	var a: Array = Discussion.ATTITUDES[apres]
	var mot := str(a[0])
	if staff and mot == "Enthousiaste": mot = "Ravi"
	var texte := mot + (" ▲" if apres > avant else (" ▼" if apres < avant else ""))
	return Pastilles.pastille(texte, a[1], str(a[2]), "Attitude : " + mot, 24, "ConversationAttitude")

static func _caractere(c: Dictionary) -> Control:
	var trait_nom := str(c.get("caractere", ""))
	if trait_nom.is_empty(): return Pastilles.pastille("Caractère ?", Charte.IVOIRE_2, "info", "Caractère à découvrir", 24, "ConversationCaractere")
	return Pastilles.pastille(trait_nom, Pastilles.VIOLET, "heart", "Caractère", 24, "ConversationCaractere")

## Haut du dossier : bandeau aux couleurs du club (écusson en filigrane) et grand visage rond ; l'anneau prend la couleur de l'attitude.
static func _tete(model: Dictionary, identite: Dictionary, index: int, anneau: Color) -> Control:
	var scene := Control.new()
	scene.name = "ConversationTete"
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.custom_minimum_size.y = C.px(visage + 30)
	var club: Dictionary = model.get("club", {}) if model.get("club") is Dictionary else {}
	var fond := Panel.new()
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var style := StyleBoxFlat.new()
	style.bg_color = Charte.PANNEAU_2
	style.corner_radius_top_left = C.px(12)
	style.corner_radius_top_right = C.px(12)
	fond.add_theme_stylebox_override("panel", style)
	scene.add_child(fond)
	fond.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	fond.offset_bottom = C.px(visage * .79)
	var teinte: Color = Tenue.couleurs(club)[0] if not club.is_empty() else Charte.BANDEAU
	var degrade := Gradient.new()
	degrade.set_color(0, Charte.NOIR_PANNEAU.lerp(teinte, .62))
	degrade.set_color(1, Charte.NOIR_PANNEAU)
	var texture := GradientTexture2D.new()
	texture.gradient = degrade
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2.DOWN
	var voile := TextureRect.new()
	voile.texture = texture
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	voile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	voile.stretch_mode = TextureRect.STRETCH_SCALE
	fond.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not club.is_empty():
		for cote in 2:
			var blason := Base.crest(club, C.px(190), 1.0e9)
			blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
			blason.tooltip_text = ""
			blason.modulate = Color(1, 1, 1, .16)
			fond.add_child(blason)
			blason.set_anchors_preset(Control.PRESET_TOP_LEFT if cote == 0 else Control.PRESET_TOP_RIGHT)
			blason.offset_left = C.px(14) if cote == 0 else -C.px(204)
			blason.offset_right = blason.offset_left + C.px(190)
			blason.offset_top = C.px(18)
			blason.offset_bottom = C.px(208)
	var disque: Control = load("res://ui/immersive08/avant_match_delegation.gd").Disque.new()
	disque.name = "ConversationPortrait"
	disque.couleur = anneau
	scene.add_child(disque)
	var cote_px := float(C.px(visage))
	disque.anchor_left = .5
	disque.anchor_right = .5
	disque.offset_left = -cote_px / 2.0
	disque.offset_right = cote_px / 2.0
	disque.offset_top = C.px(22)
	disque.offset_bottom = C.px(22) + cote_px
	disque.size = Vector2.ONE * cote_px
	disque._poser()
	var image := G.portrait(index, C.px(visage), identite)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	disque.fond.add_child(image)
	image.position = Vector2.ZERO
	image.size = Vector2.ONE * cote_px
	return scene

static func _couleur_attitude(c: Dictionary) -> Color:
	return Discussion.ATTITUDES[clampi(int(c.get("attitude", 2)), 0, Discussion.ATTITUDES.size() - 1)][1]

static func _centre(contenu: Control) -> Control:
	contenu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return contenu

## Fiche : grand visage en haut ; dessous, centrés : « 23 NOM » et la note, l'identité, le sujet et le caractère.
static func fiche(model: Dictionary, c: Dictionary, p: Dictionary) -> Control:
	var colonne := C.v(8)
	colonne.name = "ConversationFiche"
	colonne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var identite: Dictionary = p if not p.is_empty() else {"id": str(c.get("playerId", "")), "name": str(c.get("nom", ""))}
	colonne.add_child(_tete(model, identite, int(identite.get("portraitIndex", posmod(str(c.get("playerId", "")).hash(), 32))), _couleur_attitude(c)))
	# Il a demandé à te voir : sujet qu'il amène lui-même (temps de jeu, moral, cadre) ou courrier de la Réception (lot 5).
	var demande := ["temps_jeu", "mecontent", "cadre"].has(str(c.get("sujet", ""))) or not str(c.get("courrier", "")).is_empty() or not str(c.get("invitation", "")).is_empty()
	var gabarit := "%s · IL A DEMANDÉ À TE VOIR" if demande else "%s · TU L'AS FAIT VENIR"
	# Réunion du groupe (lot 6) : le capitaine parle au nom du groupe.
	if bool(c.get("groupe", false)): gabarit = "RÉUNION DU GROUPE · %s"
	var sujet := Pastilles.pastille(gabarit % str(c.get("titre", "")).to_upper(), Pastilles.ORANGE, "people" if bool(c.get("groupe", false)) else "clock", "Sujet de l'entretien", 22, "ConversationSujet")
	var n := noms(str(identite.get("name", c.get("nom", ""))))
	var tete := C.h(16)
	tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tete.alignment = BoxContainer.ALIGNMENT_CENTER
	if identite.get("shirtNumber") is int or identite.get("shirtNumber") is float:
		tete.add_child(_titre(str(int(identite.shirtNumber)), "ConversationNumero"))
	tete.add_child(_titre(str(n[1]).to_upper(), "ConversationNom"))
	if identite.has("rating"):
		# Niveau en LETTRE (règle permanente), même pastille que le reste du jeu : jamais le chiffre du moteur.
		var lettre_joueur := Staff.lettre_niveau(model, identite, true)
		if int(lettre_joueur.get("bas", -1)) >= 0:
			var note := Staff.porte_pastille(lettre_joueur, 46, "ConversationNote")
			note.tooltip_text = "Niveau"
			tete.add_child(note)
	colonne.add_child(tete)
	var civil := C.h(8)
	civil.name = "ConversationIdentite"
	civil.alignment = BoxContainer.ALIGNMENT_CENTER
	civil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var drapeau := Identite.flag_texture(str(identite.get("flagCode", "")))
	if drapeau != null:
		var image := TextureRect.new()
		image.texture = drapeau
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2(C.px(34), C.px(26))
		image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		civil.add_child(image)
	var morceaux: Array[String] = []
	if bool(c.get("groupe", false)): morceaux.append("Capitaine")
	if not str(n[0]).is_empty(): morceaux.append(str(n[0]))
	if not str(identite.get("pos", "")).is_empty(): morceaux.append(str(identite.pos))
	if identite.has("age"): morceaux.append("%d ans" % int(identite.age))
	var ligne_civile := C.label(" · ".join(morceaux), 24, Charte.CREME, false, 600)
	civil.add_child(ligne_civile)
	colonne.add_child(civil)
	var etats := HFlowContainer.new()
	etats.alignment = FlowContainer.ALIGNMENT_CENTER
	etats.add_theme_constant_override("h_separation", C.px(8))
	etats.add_theme_constant_override("v_separation", C.px(8))
	etats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etats.add_child(sujet)
	# Réunion : le capitaine parle pour tous, son caractère n'est pas le sujet.
	if not bool(c.get("groupe", false)) or not str(c.get("caractere", "")).is_empty(): etats.add_child(_caractere(c))
	colonne.add_child(etats)
	return colonne

# ---- Staff (lot 4) ------------------------------------------------------------------------------------------------

## Membre du staff par id de carrière ou id de la source commune ({} s'il n'est plus là).
static func membre_staff(model: Dictionary, id: String) -> Dictionary:
	if id.is_empty(): return {}
	var equipes: Array = model.staff.get("teams", []) if model.get("staff") is Dictionary else []
	for team: Variant in equipes:
		if not (team is Dictionary): continue
		for m: Variant in team.get("members", []):
			if m is Dictionary and (str(m.get("id", "")) == id or str(m.get("sourceStaffId", "")) == id): return m
	var carriere: Variant = model.get("clubLife", {}).get("staffCareer") if model.get("clubLife") is Dictionary else null
	if carriere is Dictionary:
		for m: Variant in carriere.get("people", []):
			if m is Dictionary and (str(m.get("id", "")) == id or str(m.get("sourceStaffId", "")) == id): return m
	return {}

## Identité pour le visage du staff (portraitRole « staff », comme sa fiche) : le membre du modèle, sinon la projection.
static func visage_staff(model: Dictionary, c: Dictionary) -> Dictionary:
	var m := membre_staff(model, str(c.get("staffId", "")))
	if m.is_empty(): m = membre_staff(model, str(c.get("sourceId", "")))
	var identite: Dictionary = m.duplicate(true) if not m.is_empty() else {"id": str(c.get("staffId", "")), "name": str(c.get("nom", ""))}
	if not str(c.get("appearanceId", "")).is_empty() and str(identite.get("appearanceId", "")).is_empty(): identite["appearanceId"] = c.appearanceId
	identite["portraitRole"] = "staff"
	return identite

## Niveau d'un membre du staff en LETTRE (échelle E- à S+ des joueurs, jamais le chiffre) : B vers 60, un cran tous les 3.
static func lettre_staff(niveau: Variant) -> Dictionary:
	if not (niveau is int or niveau is float): return {"bas": -1, "haut": -1}
	var i := clampi(Staff.REFERENCE + roundi((float(niveau) - 60.0) / 3.0), 0, Staff.LETTRES.size() - 1)
	return {"bas": i, "haut": i}

## « MÉDECIN » → « Médecin ».
static func _casse(texte: String) -> String:
	var t := texte.strip_edges().to_lower()
	return t.substr(0, 1).to_upper() + t.substr(1) if not t.is_empty() else ""

## Fiche du staff : grand visage ; dessous le sujet, le NOM et le Niveau en lettre, la fonction, l'attitude et le tempérament
## (seulement une fois découvert). Aucun chiffre.
static func fiche_staff(model: Dictionary, c: Dictionary, p: Dictionary) -> Control:
	var colonne := C.v(8)
	colonne.name = "ConversationFiche"
	colonne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(_tete(model, p, 0, _couleur_attitude(c)))
	var demande := not str(c.get("invitation", "")).is_empty()
	var sujet := Pastilles.pastille(("%s · DEMANDE À TE VOIR" if demande else "%s · TU L'AS FAIT VENIR") % str(c.get("titre", "")).to_upper(), Pastilles.BLEU, "people", "Sujet de l'entretien", 22, "ConversationSujet")
	var n := noms(str(c.get("nom", p.get("name", ""))))
	var tete := C.h(16)
	tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tete.alignment = BoxContainer.ALIGNMENT_CENTER
	tete.add_child(_titre(str(n[1]).to_upper(), "ConversationNom"))
	var lettre := lettre_staff(c.get("niveau", p.get("level")))
	if int(lettre.get("bas", -1)) >= 0:
		var note := Staff.porte_pastille(lettre, 46, "ConversationNote")
		note.tooltip_text = "Niveau"
		tete.add_child(note)
	colonne.add_child(tete)
	var morceaux: Array[String] = []
	if not str(n[0]).is_empty(): morceaux.append(str(n[0]))
	var role := _casse(str(p.get("roleLabel", c.get("roleLabel", p.get("role", "")))))
	if not role.is_empty(): morceaux.append(role)
	var civil := C.wrap(" · ".join(morceaux), 24, Charte.CREME, false, 600)
	civil.name = "ConversationIdentite"
	civil.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	colonne.add_child(civil)
	var etats := HFlowContainer.new()
	etats.alignment = FlowContainer.ALIGNMENT_CENTER
	etats.add_theme_constant_override("h_separation", C.px(8))
	etats.add_theme_constant_override("v_separation", C.px(8))
	etats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etats.add_child(sujet)
	var temperament := str(c.get("temperament", ""))
	if not temperament.is_empty(): etats.add_child(Pastilles.pastille(temperament, Pastilles.VIOLET, "heart", "Tempérament", 24, "ConversationTemperament"))
	colonne.add_child(etats)
	return colonne

static func _titre(texte: String, nom: String) -> Label:
	# Anton, grand : le nom rétrécit quand il est long pour rester entier à côté de la note.
	var taille := 64 if texte.length() <= 9 else (52 if texte.length() <= 13 else 42)
	var mot := C.label(texte, taille, Charte.CREME, true, 700)
	mot.name = nom
	mot.add_theme_font_override("font", Charte.TITRE_FICHE)
	return mot

## Tuile d'un fait : pictogramme, légende courte, valeur en grand.
static func _fait(icone: String, couleur: Color, legende: String, valeur: String, nom: String, infobulle: String = "") -> Control:
	var col := _colonne_fait(legende)
	var mot := C.label(valeur, 30, couleur, true, 800)
	mot.clip_text = true
	mot.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(mot)
	return _tuile(carre_icone(icone, couleur, 52), col, null, nom, couleur, infobulle if infobulle != "" else "%s : %s" % [legende, valeur])

## Tuile d'un état en jauge (moral, condition) : la barre dit le niveau, sans chiffre.
static func _fait_jauge(icone: String, couleur: Color, legende: String, part: float, nom: String) -> Control:
	var col := _colonne_fait(legende)
	col.add_theme_constant_override("separation", C.px(12))
	var barre := C.gauge(clampf(part, 0.0, 100.0), couleur, 14)
	barre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(barre)
	return _tuile(carre_icone(icone, couleur, 52), col, null, nom, couleur, legende)

static func _colonne_fait(legende: String) -> VBoxContainer:
	var col := C.v(0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var titre := C.label(legende.to_upper(), 19, Charte.IVOIRE_2, true, 700)
	titre.clip_text = true
	titre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(titre)
	return col

static func _tuile(debut: Control, milieu: Control, fin: Control, nom: String, couleur: Color, infobulle: String = "") -> Control:
	var tuile := PanelContainer.new()
	tuile.name = nom
	tuile.add_theme_stylebox_override("panel", _fond(Charte.PANNEAU_2.lerp(couleur, .10), 12, 14, 10))
	tuile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tuile.custom_minimum_size.y = C.px(84)
	tuile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tuile.tooltip_text = infobulle
	var ligne := C.h(14)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for morceau: Control in [debut, milieu, fin]:
		if morceau == null: continue
		if morceau != milieu: morceau.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(morceau)
	tuile.add_child(ligne)
	return tuile

static func petit_visage(j: Dictionary, cote: float, index: int = -1) -> Control:
	var rond: Control = load("res://ui/immersive08/avant_match_delegation.gd").Disque.new()
	rond.couleur = Charte.IVOIRE_3
	rond.custom_minimum_size = Vector2.ONE * C.px(cote)
	var image := G.portrait(index if index >= 0 else int(j.get("portraitIndex", 0)), C.px(cote), j)
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.fond.add_child(image)
	image.position = Vector2.ZERO
	image.size = rond.custom_minimum_size
	rond.size = rond.custom_minimum_size
	rond._poser()
	return rond

static func _nom_ligne(texte: String, taille: int = 28) -> Label:
	var nom := C.label(texte, taille, Charte.CREME, true, 800)
	nom.clip_text = true
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return nom

## Prochain match : écusson et nom de l'adversaire, à domicile ou à l'extérieur. null sans match.
static func _prochain(model: Dictionary) -> Control:
	var adv := adversaire(model)
	if adv.is_empty(): return null
	var suivant: Dictionary = model.next
	var recoit := str(suivant.get("away", {}).get("name", "")) == adv
	var club: Dictionary = suivant.get("away" if recoit else "home", {})
	var col := _colonne_fait("Prochain match")
	col.add_child(_nom_ligne(adv))
	var blason := Base.crest(club, C.px(60), 7.5)
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lieu := "Terrain neutre" if bool(suivant.get("neutral", false)) else "Domicile" if recoit else "Extérieur"
	return _tuile(blason, col, Pastilles.pastille(lieu, Pastilles.VERT if recoit else Pastilles.ORANGE, "", lieu, 20), "ConversationFaitProchain", Charte.IVOIRE_2, "Prochain match : " + adv)

## Joueur devant lui à son poste, avec sa note en lettre. null s'il est le premier.
static func _devant(model: Dictionary, p: Dictionary) -> Control:
	var devant := concurrent(model, p)
	if devant.is_empty(): return null
	var col := _colonne_fait("Devant lui")
	col.add_child(_nom_ligne(str(noms(str(devant.get("name", "")))[1]).to_upper()))
	var lettre := Staff.lettre_niveau(model, devant, true)
	var note: Control = Staff.porte_pastille(lettre, 46, "ConversationNoteDevant") if int(lettre.get("bas", -1)) >= 0 else null
	return _tuile(petit_visage(devant, 60), col, note, "ConversationFaitDevant", Charte.IVOIRE_2, "Devant lui : " + str(devant.get("name", "")))

## Ses dernières notes de match, la plus récente à droite. null sans match noté.
static func _notes(model: Dictionary, p: Dictionary) -> Control:
	var notes := NotesMatch.forme(NotesMatch.joueur(model, str(p.get("id", ""))))
	if notes.is_empty(): return null
	var rangee := C.h(8)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for v: Variant in notes.slice(maxi(0, notes.size() - 5)):
		var case_ := PanelContainer.new()
		case_.add_theme_stylebox_override("panel", _fond(Charte.couleur_note(float(v)), 6, 8, 4))
		case_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		case_.add_child(C.label(NotesMatch.texte_note(v), 24, Charte.encre_note(float(v)), true, 800))
		rangee.add_child(case_)
	var col := _colonne_fait("Dernières notes")
	col.add_child(C.label("Moyenne " + NotesMatch.texte_note(NotesMatch.forme_moyenne(model, str(p.get("id", "")))), 26, Charte.CREME, true, 800))
	return _tuile(carre_icone("star", Charte.DORE, 52), col, rangee, "ConversationFaitNotes", Charte.DORE, "Dernières notes de match")

## Nos derniers matchs : écusson adverse, score et V / N / D. null tant qu'aucun match n'est joué.
static func _derniers(model: Dictionary) -> Control:
	if not model.get("calendar") is Array: return null
	var resultats: Array = load("res://ui/immersive08/office_affiche.gd")._nos_resultats(model)
	if resultats.is_empty(): return null
	if resultats.size() == 1:
		var seul: Dictionary = resultats[0]
		var texte := _colonne_fait("Dernier match")
		texte.add_child(_nom_ligne(str(seul.adversaire.get("name", ""))))
		var ecusson := Base.crest(seul.adversaire, C.px(60), 7.5)
		ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ton: Color = Pastilles.VERT if str(seul.issue) == "V" else Pastilles.ROUGE if str(seul.issue) == "D" else Charte.IVOIRE_2
		return _tuile(ecusson, texte, Pastilles.pastille("%s %s" % [str(seul.issue), str(seul.score)], ton, "", "Résultat", 24), "ConversationFaitDerniers", ton)
	var tuile := PanelContainer.new()
	tuile.name = "ConversationFaitDerniers"
	tuile.add_theme_stylebox_override("panel", _fond(Charte.PANNEAU_2, 12, 14, 12))
	tuile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pile := C.v(8)
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.add_child(C.label("DERNIERS MATCHS", 19, Charte.IVOIRE_2, true, 700))
	var rangee := C.h(8)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r: Dictionary in resultats:
		var issue := str(r.issue)
		var couleur: Color = Pastilles.VERT if issue == "V" else Pastilles.ROUGE if issue == "D" else Charte.IVOIRE_2
		var case_ := PanelContainer.new()
		case_.add_theme_stylebox_override("panel", _fond(Charte.PANNEAU_2.lerp(couleur, .22), 8, 6, 8))
		case_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		case_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		case_.tooltip_text = "%s · %s" % [str(r.adversaire.get("name", "")), str(r.score)]
		var col := C.v(4)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var blason := Base.crest(r.adversaire, C.px(48), 1.0e9)
		blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(_centre(blason))
		col.add_child(_centre(C.label("%s %s" % [issue, str(r.score)], 24, couleur.lerp(Charte.CREME, .35), true, 800)))
		case_.add_child(col)
		rangee.add_child(case_)
	pile.add_child(rangee)
	tuile.add_child(pile)
	return tuile

static func _grille(nom: String, tuiles: Array) -> GridContainer:
	var grille := GridContainer.new()
	grille.name = nom
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", C.px(12))
	grille.add_theme_constant_override("v_separation", C.px(12))
	grille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for tuile: Control in tuiles: grille.add_child(tuile)
	return grille

static func _nombre(v: Variant) -> bool:
	return v is int or v is float

# ---- Dossier (le fil, proposition A) --------------------------------------------------------------------------------

## Dossier du joueur sous la fiche : ce que le manager sait déjà de lui et qui compte dans l'échange (temps de jeu, rôle au
## contrat, condition, fin de contrat, promesse), puis ses notes, le prochain match et celui qui joue devant lui. Groupe : le vestiaire.
static func dossier_joueur(model: Dictionary, c: Dictionary, p: Dictionary, groupe: bool) -> Control:
	var pile := C.v(12)
	pile.name = "ConversationDossierFaits"
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if groupe:
		_collectif(pile, model, true)
		return pile
	var tuiles: Array = []
	if int(p.get("injury", 0)) > 0: tuiles.append(_fait("warning", Pastilles.ROUGE, "Santé", "Blessé", "ConversationFaitBlesse"))
	var tj: Dictionary = p.get("tempsJeu", {}) if p.get("tempsJeu") is Dictionary else {}
	if int(tj.get("juges", 0)) > 0:
		tuiles.append(_fait("clock", Pastilles.ORANGE, "Par match", "%d min" % int(tj.get("moyenne", 0)), "ConversationFaitMinutes"))
		tuiles.append(_fait("ball", Pastilles.BLEU, "Matchs joués", "%d / %d" % [int(tj.get("joues", 0)), int(tj.juges)], "ConversationFaitEntrees"))
	var pr: Variant = c.get("promesse")
	if pr is Dictionary:
		tuiles.append(_fait("check", Pastilles.VIOLET, "Promesse", "%d / %d" % [int(pr.get("joues", 0)), int(pr.get("sur", 3))], "ConversationFaitPromesse", "%s : %d match(s) joué(s) sur %d" % [str(pr.get("libelle", "")), int(pr.get("joues", 0)), int(pr.get("sur", 3))]))
	var role := Role.role(p)
	if not role.is_empty(): tuiles.append(_fait("flag", Role.couleur(role), "Rôle", Role.libelle(role), "ConversationFaitRole"))
	if _nombre(p.get("condition")): tuiles.append(_fait_jauge("heart", _teinte_condition(float(p.condition)), "Condition", float(p.condition), "ConversationFaitCondition"))
	if _nombre(p.get("contractEnd")): tuiles.append(_fait("mail", Charte.CREME, "Contrat", "jusqu’en " + G.contract_year(p.contractEnd), "ConversationFaitContrat"))
	if not tuiles.is_empty(): pile.add_child(_grille("ConversationFaits", tuiles))
	var restent := RANGEES - ceili(tuiles.size() / 2.0)
	# Gardés d'abord : celui qui joue devant lui et le prochain match ; les notes seulement s'il reste de la place.
	var devant := _devant(model, p)
	var prochain := _prochain(model)
	var notes: Control = _notes(model, p) if restent - int(devant != null) - int(prochain != null) > 0 else null
	for rangee: Control in [notes, devant, prochain]:
		if rangee != null: pile.add_child(rangee)
	return pile

static func _teinte_condition(valeur: float) -> Color:
	return Pastilles.VERT if valeur >= 75 else (Pastilles.ORANGE if valeur >= 60 else Pastilles.ROUGE)

## État du groupe : moral, condition moyenne, derniers matchs, prochain match ; `entames` : puis les joueurs les plus entamés.
static func _collectif(pile: Control, model: Dictionary, entames: bool) -> void:
	var tuiles: Array = []
	var meta: Dictionary = model.get("meta", {}) if model.get("meta") is Dictionary else {}
	if _nombre(meta.get("morale")): tuiles.append(_fait_jauge("heart", Charte.MORAL, "Moral du groupe", float(meta.morale), "ConversationFaitMoral"))
	var total := 0.0
	var n := 0
	for s: Variant in model.get("squad", []):
		if s is Dictionary and _nombre(s.get("condition")) and int(s.get("injury", 0)) <= 0:
			total += float(s.condition)
			n += 1
	if n > 0: tuiles.append(_fait_jauge("rating", _teinte_condition(total / n), "Condition", total / n, "ConversationFaitCondition"))
	if not tuiles.is_empty(): pile.add_child(_grille("ConversationFaitsGroupe", tuiles))
	for rangee: Control in [_derniers(model), _prochain(model)]:
		if rangee != null: pile.add_child(rangee)
	if entames: _liste(pile, model, false, 3)

## Dossier du staff : l'état dont il parle (infirmerie pour le médecin, groupe pour les autres), le prochain match et les joueurs
## concernés (blessés, ou les plus entamés), sans chiffre.
static func dossier_staff(model: Dictionary, c: Dictionary) -> Control:
	var pile := C.v(12)
	pile.name = "ConversationDossierStaff"
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if str(c.get("role", "")) != "medical":
		_collectif(pile, model, true)
		return pile
	var squad: Array = (model.get("squad", []) as Array).filter(func(s: Variant) -> bool: return s is Dictionary)
	var blesses := squad.filter(func(s: Dictionary) -> bool: return int(s.get("injury", 0)) > 0).size()
	if not squad.is_empty():
		var suspendus := squad.filter(func(s: Dictionary) -> bool: return int(s.get("injury", 0)) <= 0 and int(s.get("suspension", 0)) > 0).size()
		pile.add_child(_grille("ConversationFaitsInfirmerie", [
			_fait("heart", Pastilles.VERT if blesses == 0 else Pastilles.ROUGE, "Infirmerie", "Vide" if blesses == 0 else "%d blessé%s" % [blesses, "s" if blesses > 1 else ""], "ConversationFaitInfirmerie"),
			_fait("people", Pastilles.BLEU, "Disponibles", "%d / %d" % [squad.size() - blesses - suspendus, squad.size()], "ConversationFaitDisponibles")]))
	var prochain := _prochain(model)
	if prochain != null: pile.add_child(prochain)
	_liste(pile, model, blesses > 0, 5)
	# Peu de blessés : la place restante montre ceux qu'il surveille.
	if blesses in [1, 2]: _liste(pile, model, false, 4 - blesses)
	return pile

## Les joueurs dont on parle : à l'infirmerie, ou les plus entamés du groupe.
static func _liste(pile: Control, model: Dictionary, medical: bool, combien: int) -> void:
	var joueurs: Array = []
	for s: Variant in model.get("squad", []):
		if not (s is Dictionary): continue
		if medical and int(s.get("injury", 0)) <= 0: continue
		if not medical and (int(s.get("injury", 0)) > 0 or not _nombre(s.get("condition"))): continue
		joueurs.append(s)
	if medical: joueurs.sort_custom(func(a, b): return int(a.injury) > int(b.injury))
	else: joueurs.sort_custom(func(a, b): return float(a.condition) < float(b.condition))
	joueurs = joueurs.slice(0, combien)
	if joueurs.is_empty(): return
	var titre := C.label("À L'INFIRMERIE" if medical else "LES PLUS ENTAMÉS" if float(joueurs[0].condition) < 90.0 else "LE GROUPE EST FRAIS", 24, Charte.IVOIRE_2, true, 800)
	titre.name = "ConversationDossierTitre"
	pile.add_child(titre)
	for j: Dictionary in joueurs: pile.add_child(_ligne_joueur(j, medical))

static func _ligne_joueur(j: Dictionary, medical: bool) -> Control:
	var col := C.v(0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_nom_ligne(str(noms(str(j.get("name", "")))[1]).to_upper(), 26))
	col.add_child(C.label(str(j.get("pos", "")), 20, Charte.IVOIRE_2, false, 500))
	# État en barre (jamais le chiffre) ; « Blessé » pour le médecin.
	var fin: Control
	if medical: fin = Pastilles.pastille("Blessé", Pastilles.ROUGE, "warning", "Blessé", 20)
	else:
		var barre := C.gauge(float(j.get("condition", 0)), _teinte_condition(float(j.get("condition", 0))), 12)
		barre.custom_minimum_size.x = C.px(180)
		barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		barre.tooltip_text = "Condition"
		fin = barre
	return _tuile(petit_visage(j, 60), col, fin, "ConversationDossierJoueur", Pastilles.ROUGE if medical else Charte.IVOIRE_2)
