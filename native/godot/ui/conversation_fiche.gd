extends RefCounted
## Écran de conversation (lot 2, forme F choisie par Léo le 05/12/2026) : haut du panneau de droite, c'est-à-dire le
## bandeau « ENTRETIEN EN COURS » avec ses points de progression, la fiche du joueur (portrait, numéro, nom, note,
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
## Portrait du dossier (maquette A : visage carré à gauche du nom).
const PORTRAIT := 190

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

## Fiche : portrait à gauche ; à droite le sujet, « 23 NOM » et la note, l'identité, l'attitude et le caractère.
static func fiche(model: Dictionary, c: Dictionary, p: Dictionary) -> Control:
	var cadre := C.h(24)
	cadre.name = "ConversationFiche"
	var photo := Control.new()
	photo.name = "ConversationPortrait"
	photo.custom_minimum_size = Vector2(C.px(PORTRAIT), C.px(PORTRAIT))
	photo.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	photo.clip_contents = true
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var identite: Dictionary = p if not p.is_empty() else {"id": str(c.get("playerId", "")), "name": str(c.get("nom", ""))}
	var visage := G.portrait(int(identite.get("portraitIndex", posmod(str(c.get("playerId", "")).hash(), 32))), C.px(PORTRAIT), identite)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visage.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.add_child(visage)
	visage.position = Vector2.ZERO
	visage.size = photo.custom_minimum_size
	cadre.add_child(photo)
	var colonne := C.v(10)
	colonne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Il a demandé à te voir : sujet qu'il amène lui-même (temps de jeu, moral, cadre) ou courrier de la Réception (lot 5).
	var demande := ["temps_jeu", "mecontent", "cadre"].has(str(c.get("sujet", ""))) or not str(c.get("courrier", "")).is_empty() or not str(c.get("invitation", "")).is_empty()
	var gabarit := "%s · IL A DEMANDÉ À TE VOIR" if demande else "%s · TU L'AS FAIT VENIR"
	# Réunion du groupe (lot 6) : le capitaine parle au nom du groupe.
	if bool(c.get("groupe", false)): gabarit = "RÉUNION DU GROUPE · %s"
	var sujet := Pastilles.pastille(gabarit % str(c.get("titre", "")).to_upper(), Pastilles.ORANGE, "people" if bool(c.get("groupe", false)) else "clock", "Sujet de l'entretien", 20, "ConversationSujet")
	colonne.add_child(sujet)
	var n := noms(str(identite.get("name", c.get("nom", ""))))
	var tete := C.h(16)
	tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	var ligne_civile := C.wrap(" · ".join(morceaux), 24, Charte.CREME, false, 600)
	ligne_civile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	civil.add_child(ligne_civile)
	colonne.add_child(civil)
	var etats := HFlowContainer.new()
	etats.add_theme_constant_override("h_separation", C.px(10))
	etats.add_theme_constant_override("v_separation", C.px(8))
	etats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etats.add_child(_caractere(c))
	colonne.add_child(etats)
	cadre.add_child(colonne)
	return cadre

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

## Fiche du staff : visage à gauche ; à droite le sujet, le NOM et le Niveau en lettre, la fonction, l'attitude et le tempérament
## (seulement une fois découvert). Aucun chiffre.
static func fiche_staff(_model: Dictionary, c: Dictionary, p: Dictionary) -> Control:
	var cadre := C.h(24)
	cadre.name = "ConversationFiche"
	var photo := Control.new()
	photo.name = "ConversationPortrait"
	photo.custom_minimum_size = Vector2(C.px(PORTRAIT), C.px(PORTRAIT))
	photo.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	photo.clip_contents = true
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var visage := G.portrait(0, C.px(PORTRAIT), p)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visage.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.add_child(visage)
	visage.position = Vector2.ZERO
	visage.size = photo.custom_minimum_size
	cadre.add_child(photo)
	var colonne := C.v(10)
	colonne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var demande := not str(c.get("invitation", "")).is_empty()
	colonne.add_child(Pastilles.pastille(("%s · DEMANDE À TE VOIR" if demande else "%s · TU L'AS FAIT VENIR") % str(c.get("titre", "")).to_upper(), Pastilles.BLEU, "people", "Sujet de l'entretien", 20, "ConversationSujet"))
	var n := noms(str(c.get("nom", p.get("name", ""))))
	var tete := C.h(16)
	tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tete.add_child(_titre(str(n[1]).to_upper(), "ConversationNom"))
	var lettre := lettre_staff(c.get("niveau", p.get("level")))
	if int(lettre.get("bas", -1)) >= 0:
		var note := Staff.porte_pastille(lettre, 46, "ConversationNote")
		note.tooltip_text = "Niveau"
		tete.add_child(note)
	colonne.add_child(tete)
	var morceaux: Array[String] = []
	if not str(n[0]).is_empty(): morceaux.append(str(n[0]))
	var role := _casse(str(c.get("roleLabel", p.get("roleLabel", p.get("role", "")))))
	if not role.is_empty(): morceaux.append(role)
	var civil := C.wrap(" · ".join(morceaux), 24, Charte.CREME, false, 600)
	civil.name = "ConversationIdentite"
	colonne.add_child(civil)
	var etats := HFlowContainer.new()
	etats.add_theme_constant_override("h_separation", C.px(10))
	etats.add_theme_constant_override("v_separation", C.px(8))
	etats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var temperament := str(c.get("temperament", ""))
	if not temperament.is_empty(): etats.add_child(Pastilles.pastille(temperament, Pastilles.VIOLET, "heart", "Tempérament", 24, "ConversationTemperament"))
	if etats.get_child_count() == 0: etats.visible = false
	colonne.add_child(etats)
	cadre.add_child(colonne)
	return cadre

static func _titre(texte: String, nom: String) -> Label:
	# Anton, grand : le nom rétrécit quand il est long pour rester entier à côté de la note.
	var taille := 64 if texte.length() <= 9 else (52 if texte.length() <= 13 else 42)
	var mot := C.label(texte, taille, Charte.CREME, true, 700)
	mot.name = nom
	mot.add_theme_font_override("font", Charte.TITRE_FICHE)
	return mot

static func _fait(icone: String, couleur: Color, texte: String, nom: String, poids: float = 1.0, infobulle: String = "") -> Control:
	var tuile := PanelContainer.new()
	tuile.name = nom
	tuile.add_theme_stylebox_override("panel", _fond(Charte.PANNEAU_2.lerp(couleur, .13), 12, 10, 8))
	tuile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tuile.size_flags_stretch_ratio = poids
	tuile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tuile.tooltip_text = infobulle if infobulle != "" else texte
	var ligne := C.h(10)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(carre_icone(icone, couleur, 48))
	var mot := C.label(texte, 28, couleur, true, 700)
	mot.clip_text = true
	mot.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(mot)
	tuile.add_child(ligne)
	return tuile

## Rangée de faits : minutes par match, entrées, prochain match, concurrent devant lui (avec sa note).
static func faits(model: Dictionary, p: Dictionary) -> Control:
	var rangee := C.h(10)
	rangee.name = "ConversationFaits"
	var tj: Dictionary = p.get("tempsJeu", {}) if p.get("tempsJeu") is Dictionary else {}
	if int(tj.get("juges", 0)) > 0:
		rangee.add_child(_fait("clock", Pastilles.ORANGE, "%d min" % int(tj.get("moyenne", 0)), "ConversationFaitMinutes", .8, "%d min par match" % int(tj.get("moyenne", 0))))
		rangee.add_child(_fait("ball", Pastilles.BLEU, "%d entrée%s" % [int(tj.get("joues", 0)), "s" if int(tj.get("joues", 0)) > 1 else ""], "ConversationFaitEntrees", 1.0))
	var adv := adversaire(model)
	if not adv.is_empty(): rangee.add_child(_fait("calendar", Charte.ATTRIBUT_55, adv, "ConversationFaitProchain", 1.45))
	var devant := concurrent(model, p)
	if not devant.is_empty():
		var tuile := PanelContainer.new()
		tuile.name = "ConversationFaitDevant"
		tuile.add_theme_stylebox_override("panel", _fond(Charte.PANNEAU_2.lerp(Charte.ATTRIBUT_55, .13), 12, 10, 8))
		tuile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tuile.size_flags_stretch_ratio = 1.3
		tuile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tuile.tooltip_text = "Devant lui : " + str(devant.get("name", ""))
		var ligne := C.h(10)
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rond := Control.new()
		rond.custom_minimum_size = Vector2(C.px(48), C.px(48))
		rond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rond.clip_contents = true
		rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var visage := G.portrait(int(devant.get("portraitIndex", 0)), C.px(48), devant)
		visage.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rond.add_child(visage)
		visage.size = rond.custom_minimum_size
		ligne.add_child(rond)
		var colonne := C.v(0)
		colonne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		colonne.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		colonne.add_child(C.label("Devant lui", 21, Charte.CREME, true, 600))
		var nom := C.label(str(noms(str(devant.get("name", "")))[1]).to_upper(), 24, Charte.CREME, true, 800)
		nom.clip_text = true
		nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		colonne.add_child(nom)
		ligne.add_child(colonne)
		var lettre_devant := Staff.lettre_niveau(model, devant, true)
		if int(lettre_devant.get("bas", -1)) >= 0:
			var note := Staff.porte_pastille(lettre_devant, 40, "ConversationNoteDevant")
			ligne.add_child(note)
		tuile.add_child(ligne)
		rangee.add_child(tuile)
	return rangee

# ---- Dossier (le fil, proposition A) --------------------------------------------------------------------------------

## Dossier du joueur sous la fiche : les faits (minutes, entrées, prochain match, devant lui) en grille de deux, et la promesse en cours.
static func dossier_joueur(model: Dictionary, c: Dictionary, p: Dictionary, groupe: bool) -> Control:
	var pile := C.v(14)
	pile.name = "ConversationDossierFaits"
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if groupe: return pile
	var rangee := faits(model, p)
	var grille := GridContainer.new()
	grille.name = "ConversationFaits"
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", C.px(10))
	grille.add_theme_constant_override("v_separation", C.px(10))
	grille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for enfant in rangee.get_children():
		rangee.remove_child(enfant)
		grille.add_child(enfant)
	rangee.free()
	var pr: Variant = c.get("promesse")
	if pr is Dictionary:
		grille.add_child(_fait("check", Pastilles.VIOLET, "Promesse %d/%d" % [int(pr.get("joues", 0)), int(pr.get("sur", 3))], "ConversationFaitPromesse", 1.0, "%s : %d match(s) joué(s) sur %d" % [str(pr.get("libelle", "")), int(pr.get("joues", 0)), int(pr.get("sur", 3))]))
	if grille.get_child_count() > 0: pile.add_child(grille)
	return pile

## Dossier du staff : prochain match et les joueurs dont il parle (blessés pour le médecin, les plus entamés sinon), sans chiffre.
static func dossier_staff(model: Dictionary, c: Dictionary) -> Control:
	var pile := C.v(12)
	pile.name = "ConversationDossierStaff"
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var adv := adversaire(model)
	if not adv.is_empty(): pile.add_child(_fait("calendar", Charte.ATTRIBUT_55, adv, "ConversationFaitProchain", 1.0, "Prochain match : " + adv))
	var medical := str(c.get("role", "")) == "medical"
	var joueurs: Array = []
	for s: Variant in model.get("squad", []):
		if not (s is Dictionary): continue
		if medical and int(s.get("injury", 0)) <= 0: continue
		if not medical and (int(s.get("injury", 0)) > 0 or not (s.get("condition") is int or s.get("condition") is float)): continue
		joueurs.append(s)
	if medical: joueurs.sort_custom(func(a, b): return int(a.injury) > int(b.injury))
	else: joueurs.sort_custom(func(a, b): return float(a.condition) < float(b.condition))
	joueurs = joueurs.slice(0, 3)
	if joueurs.is_empty(): return pile
	var titre := C.label("À L'INFIRMERIE" if medical else "LES PLUS ENTAMÉS", 24, Charte.IVOIRE_2, true, 800)
	titre.name = "ConversationDossierTitre"
	pile.add_child(titre)
	for j: Dictionary in joueurs: pile.add_child(_ligne_joueur(j, medical))
	return pile

static func _ligne_joueur(j: Dictionary, medical: bool) -> Control:
	var tuile := PanelContainer.new()
	tuile.name = "ConversationDossierJoueur"
	tuile.add_theme_stylebox_override("panel", _fond(Charte.PANNEAU_2, 10, 12, 8))
	tuile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ligne := C.h(12)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rond := Control.new()
	rond.custom_minimum_size = Vector2(C.px(46), C.px(46))
	rond.clip_contents = true
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var visage := G.portrait(int(j.get("portraitIndex", 0)), C.px(46), j)
	visage.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.add_child(visage)
	visage.size = rond.custom_minimum_size
	ligne.add_child(rond)
	var col := C.v(0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nom := C.label(str(noms(str(j.get("name", "")))[1]).to_upper(), 24, Charte.CREME, true, 800)
	nom.clip_text = true
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(nom)
	col.add_child(C.label(str(j.get("pos", "")), 21, Charte.IVOIRE_2, false, 500))
	ligne.add_child(col)
	# État en barre (jamais le chiffre) : condition pour le préparateur et l'adjoint ; « Blessé » pour le médecin.
	if medical:
		var mot := Pastilles.pastille("Blessé", Pastilles.ROUGE, "warning", "Blessé", 18)
		mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(mot)
	else:
		var valeur := float(j.get("condition", 0))
		var fond_barre := PanelContainer.new()
		fond_barre.add_theme_stylebox_override("panel", _fond(Charte.PANNEAU_3, 3, 0, 0))
		fond_barre.custom_minimum_size = Vector2(C.px(110), maxi(4, C.px(10)))
		fond_barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fond_barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond_barre.tooltip_text = "Condition"
		var plein := ColorRect.new()
		plein.color = Pastilles.VERT if valeur >= 75 else (Pastilles.ORANGE if valeur >= 60 else Pastilles.ROUGE)
		plein.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plein.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		plein.custom_minimum_size = Vector2(C.px(110) * clampf(valeur / 100.0, 0.0, 1.0), maxi(4, C.px(10)))
		fond_barre.add_child(plein)
		ligne.add_child(fond_barre)
	tuile.add_child(ligne)
	return tuile
