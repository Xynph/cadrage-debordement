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
const G = preload("res://ui/carnet_skin.gd")
const Identite = preload("res://ui/player_identity.gd")

## Fond olive du haut du panneau (voile doré de la charte).
const OLIVE := Charte.VOILE_DORE
const ENCRE := Charte.ENCRE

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
	var style := _fond(Color(Charte.DORE, .10), 999, 22, 8)
	style.set_border_width_all(2)
	style.border_color = Color(Charte.DORE, .65)
	cadre.add_theme_stylebox_override("panel", style)
	cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dedans := C.h(12)
	dedans.alignment = BoxContainer.ALIGNMENT_CENTER
	dedans.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var verrou := C.icon("check" if fini else "lock", 30, Charte.DORE)
	verrou.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dedans.add_child(verrou)
	dedans.add_child(C.label("ENTRETIEN TERMINÉ" if fini else "ENTRETIEN EN COURS", 30, Charte.DORE, true, 800))
	cadre.add_child(dedans)
	ligne.add_child(cadre)
	var points := C.h(8)
	points.name = "ConversationPoints"
	points.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var dits := int(c.get("echange", 0))
	for i in max_echanges:
		var point := ColorRect.new()
		point.name = "ConversationPoint%d" % i
		point.custom_minimum_size = Vector2(C.px(46), maxi(3, C.px(10)))
		point.color = Charte.CREME if i < dits else Color(Charte.CREME, .22)
		point.mouse_filter = Control.MOUSE_FILTER_IGNORE
		points.add_child(point)
	ligne.add_child(points)
	return ligne

static func _attitude(c: Dictionary) -> Control:
	var apres := clampi(int(c.get("attitude", 2)), 0, Discussion.ATTITUDES.size() - 1)
	var avant := clampi(int(c.get("attitudeAvant", apres)), 0, Discussion.ATTITUDES.size() - 1)
	var a: Array = Discussion.ATTITUDES[apres]
	var texte := str(a[0]) + (" ▲" if apres > avant else (" ▼" if apres < avant else ""))
	return Pastilles.pastille(texte, a[1], str(a[2]), "Attitude : " + str(a[0]), 24, "ConversationAttitude")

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
	photo.custom_minimum_size = Vector2(C.px(210), C.px(240))
	photo.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	photo.clip_contents = true
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var identite: Dictionary = p if not p.is_empty() else {"id": str(c.get("playerId", "")), "name": str(c.get("nom", ""))}
	var visage := G.portrait(int(identite.get("portraitIndex", posmod(str(c.get("playerId", "")).hash(), 32))), C.px(210), identite)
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
	var sujet := Pastilles.pastille("%s · IL A DEMANDÉ À TE VOIR" % str(c.get("titre", "")).to_upper(), Pastilles.ORANGE, "clock", "Sujet de l'entretien", 22, "ConversationSujet")
	colonne.add_child(sujet)
	var n := noms(str(identite.get("name", c.get("nom", ""))))
	var tete := C.h(16)
	tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if identite.get("shirtNumber") is int or identite.get("shirtNumber") is float:
		tete.add_child(_titre(str(int(identite.shirtNumber)), "ConversationNumero"))
	tete.add_child(_titre(str(n[1]).to_upper(), "ConversationNom"))
	if identite.has("rating"):
		var note := PanelContainer.new()
		note.name = "ConversationNote"
		note.add_theme_stylebox_override("panel", _fond(Charte.couleur_attribut(identite.rating), 6, 12, 2))
		note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		note.tooltip_text = "Note"
		note.add_child(C.label(str(int(identite.rating)), 30, ENCRE, true, 800))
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
	if not str(n[0]).is_empty(): morceaux.append(str(n[0]))
	if not str(identite.get("pos", "")).is_empty(): morceaux.append(str(identite.pos))
	if identite.has("age"): morceaux.append("%d ans" % int(identite.age))
	civil.add_child(C.label(" · ".join(morceaux), 28, Charte.CREME, true, 700))
	colonne.add_child(civil)
	var etats := HFlowContainer.new()
	etats.add_theme_constant_override("h_separation", C.px(10))
	etats.add_theme_constant_override("v_separation", C.px(8))
	etats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etats.add_child(_attitude(c))
	etats.add_child(_caractere(c))
	colonne.add_child(etats)
	cadre.add_child(colonne)
	return cadre

static func _titre(texte: String, nom: String) -> Label:
	# Anton, grand : le nom rétrécit quand il est long pour rester entier à côté de la note.
	var taille := 62 if texte.length() <= 11 else (50 if texte.length() <= 15 else 40)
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
		var note := PanelContainer.new()
		note.add_theme_stylebox_override("panel", _fond(Charte.couleur_attribut(devant.get("rating", 0)), 6, 10, 2))
		note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		note.add_child(C.label(str(int(devant.get("rating", 0))), 26, ENCRE, true, 800))
		ligne.add_child(note)
		tuile.add_child(ligne)
		rangee.add_child(tuile)
	return rangee
