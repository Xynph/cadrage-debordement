extends RefCounted
## « La carte d'identité » (choix de Léo n° 10, 07/12/2026) : le bandeau aux couleurs du club et la vue d'ensemble de la
## fiche d'un club (le club, sa saison, le face-à-face). Dessin seul : la page (club_sheet_canvas.gd) porte les données et
## les actions. Coordonnées de référence 2248 × 1240.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Health = preload("res://ui/immersive08/finance_health.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Link = preload("res://ui/entity_link.gd")
const Palmares = preload("res://ui/immersive08/palmares_text.gd")
const Club = preload("res://ui/club_views.gd")
const Classement = preload("res://ui/immersive08/projection.gd")
const Notes = preload("res://ui/notes_match.gd")
const Identity = preload("res://ui/player_identity.gd")
const Competition = preload("res://ui/competition_tag.gd")
const Knowledge = preload("res://ui/player_knowledge_text.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")

## Âges de référence des visages du président et du directeur sportif (mêmes valeurs que la discussion avec la direction).
const AGE_PRESIDENT := 61
const AGE_DIRECTEUR := 52
static var _fonds: Dictionary = {}

# ---- Outils ---------------------------------------------------------------------------------------

static func couleur_club(page: Control) -> Color:
	var identite: Dictionary = page._identity(page.club_id)
	return Color(str(G.identity(identite).get("color", page.data.get("color", "#2d6a4f"))))

## Couleur du fond du bandeau : celle du club, assombrie tant que le texte crème n'y est pas lisible.
static func fond_lisible(couleur: Color) -> Color:
	var fond := Color(couleur, 1.0)
	if Charte.contraste(fond, Charte.IVOIRE) >= 3.8: return fond
	# Un jaune assombri vire au kaki : il garde sa chaleur en tirant vers l'or.
	if fond.h > .11 and fond.h < .19 and fond.s > .4: fond.h = .105
	for i in 14:
		if Charte.contraste(fond, Charte.IVOIRE) >= 3.8: break
		fond = fond.darkened(.08)
	return fond

## Liseré des visages : la couleur du club, éclaircie si elle disparaît sur le panneau sombre.
static func lisere(couleur: Color) -> Color:
	var c := Color(couleur, 1.0)
	for i in 10:
		if Charte.contraste(c, Charte.PANNEAU) >= 2.2: break
		c = c.lightened(.1)
	return c

## Dégradé en biais et fines rayures aux couleurs du club, coins du panneau.
static func _fond(couleur: Color, largeur: float, hauteur: float) -> Texture2D:
	var w := maxi(1, C.px(largeur))
	var h := maxi(1, C.px(hauteur))
	var cle := "%s:%d:%d" % [couleur.to_html(false), w, h]
	if _fonds.has(cle): return _fonds[cle]
	var rayures := ""
	var x := -h
	while x < w:
		rayures += "M%d %dL%d 0" % [x, h, x + int(h * .47)]
		x += maxi(8, C.px(34))
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><defs><linearGradient id="g" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="%d" y2="%d"><stop offset="0" stop-color="#%s"/><stop offset=".45" stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient></defs><rect width="%d" height="%d" rx="%d" fill="url(#g)"/><path d="%s" stroke="#ffffff" stroke-opacity=".05" stroke-width="%d" fill="none"/></svg>' % [w, h, w, h, couleur.darkened(.12).to_html(false), couleur.to_html(false), couleur.darkened(.5).to_html(false), w, h, maxi(3, C.px(24)), rayures, maxi(1, C.px(3))]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK: return null
	var texture := ImageTexture.create_from_image(image)
	if _fonds.size() >= 24: _fonds.erase(_fonds.keys()[0])
	_fonds[cle] = texture
	return texture

static func _image(parent: Node, texture: Texture2D, zone: Rect2, id: String = "") -> TextureRect:
	var image := TextureRect.new()
	if not id.is_empty(): image.name = id
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)
	return image

static func _icone(parent: Node, id: String, x: float, y: float, cote: float, couleur: Color) -> TextureRect:
	return _image(parent, C.icon_texture(id, couleur), Rect2(x, y, cote, cote))

static func _ecusson(page: Control, parent: Node, id: int, zone: Rect2, nom: String = "") -> Control:
	var ecusson := G.crest(page._identity(id), C.px(zone.size.x))
	if not nom.is_empty(): ecusson.name = nom
	parent.add_child(ecusson)
	D.place(ecusson, zone)
	return ecusson

## Largeur d'un texte en unités du gabarit.
static func _large(texte: String, taille: int, poids: int = 700) -> float:
	return C.font(poids).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

## Pastille teintée à la largeur de son texte ; renvoie sa largeur.
static func _pilule(parent: Control, x: float, centre_y: float, texte: String, teinte: Color, maximum: float, nom: String = "", icone: String = "") -> float:
	var marge := 34.0 if not icone.is_empty() else 0.0
	var largeur := minf(maximum, _large(texte, 21) + 34.0 + marge)
	var fond := D.rect(parent, Rect2(x, centre_y - 19, largeur, 38), Color(teinte, .17), 19)
	if not icone.is_empty(): _icone(fond, icone, 12, 7, 24, teinte)
	var etiquette := D.text(fond, 17 + marge, 27, texte, 21, teinte, 700, largeur - marge - 22)
	if not nom.is_empty(): etiquette.name = nom
	return largeur

## Pastille d'un texte trop long pour une ligne : deux lignes, jamais coupé par « … ».
static func _pilule_deux_lignes(parent: Control, zone: Rect2, texte: String, teinte: Color, nom: String) -> void:
	var fond := D.rect(parent, zone, Color(teinte, .17), 16)
	var etiquette := C.wrap(texte, 21, teinte, true, 700)
	etiquette.name = nom
	etiquette.max_lines_visible = 2
	etiquette.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiquette.add_theme_constant_override("line_spacing", 0)
	etiquette.custom_minimum_size = Vector2(C.px(zone.size.x - 28), 0)
	fond.add_child(etiquette)
	D.place(etiquette, Rect2(16, 2, zone.size.x - 28, zone.size.y - 4))

## Visage rond cerclé à la couleur du club ; sans personne connue, une silhouette.
static func _medaillon(parent: Control, zone: Rect2, personne: Dictionary, cercle: Color) -> void:
	var fond := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Charte.PANNEAU_3
	style.set_corner_radius_all(C.px(zone.size.x))
	fond.add_theme_stylebox_override("panel", style)
	fond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fond)
	D.place(fond, zone)
	if personne.is_empty():
		_icone(fond, "person", zone.size.x * .22, zone.size.y * .2, zone.size.x * .56, Charte.IVOIRE_3)
	else:
		var portrait := G.portrait(0, C.px(zone.size.x), personne)
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.tooltip_text = ""
		fond.add_child(portrait)
		D.place(portrait, Rect2(Vector2(0, zone.size.y * .04), zone.size))
	var anneau := Panel.new()
	var bord := StyleBoxFlat.new()
	bord.draw_center = false
	bord.border_color = cercle
	bord.set_border_width_all(maxi(2, C.px(4)))
	bord.set_corner_radius_all(C.px(zone.size.x))
	anneau.add_theme_stylebox_override("panel", bord)
	anneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(anneau)
	D.place(anneau, zone.grow(2))

# ---- Bandeau --------------------------------------------------------------------------------------

## Grand bandeau aux couleurs du club ; `complet` à faux tant que la fiche se prépare (écusson et nom seuls).
static func bandeau(page: Control, complet: bool) -> void:
	var identite: Dictionary = page._identity(page.club_id)
	var data: Dictionary = page.data
	var hero := D.panel(page, Rect2(0, 0, page.WIDTH, 300), "", "", "", "ClubSheetHero")
	hero.clip_contents = true
	var fond := _image(hero, _fond(fond_lisible(couleur_club(page)), page.WIDTH, 300), Rect2(0, 0, page.WIDTH, 300), "ClubColour")
	fond.stretch_mode = TextureRect.STRETCH_SCALE
	# Grand écusson en filigrane à droite (image seule : aucune initiale écrite derrière les chiffres).
	var filigrane := G.crest_surface_texture(identite) if not identite.is_empty() else null
	if filigrane != null: _image(hero, filigrane, Rect2(1900, -50, 400, 400)).modulate = Color(1, 1, 1, .12)
	var ecusson := G.crest(identite, C.px(220))
	ecusson.name = "ClubSheetCrest"
	hero.add_child(ecusson)
	D.place(ecusson, Rect2(40, 40, 220, 220))
	var nom_club := str(data.get("name", G.club_name(identite))) if not identite.is_empty() or data.has("name") else "Club"
	var nom := D.text(hero, 292, 192, nom_club, 88, Charte.IVOIRE, 800, 930)
	nom.name = "ClubSheetName"
	_titre(nom, 292, 192, 930)
	if not complet: return
	D.text(hero, 292, 74, "FICHE DU CLUB", 22, Color(Charte.IVOIRE, .8), 700, 190)
	_ligue(page, hero)
	_lieu(page, hero)
	if page._followed(): D.rect(hero, Rect2(292, 258, 172, 34), Color(0, 0, 0, .34), 17).add_child(_suivi())
	_tuiles(page, hero)

static func _suivi() -> Label:
	var etiquette := C.label("★ Club suivi", 19, Charte.IVOIRE, true, 700)
	etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiquette.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiquette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return etiquette

## Nom du club en capitales de titre, réduit jusqu'à tenir sur une ligne (le texte du contrôle reste celui du club).
static func _titre(label: Label, x: float, base: float, largeur: float) -> void:
	var police: Font = Charte.TITRE_FICHE
	var corps := C.px(88)
	while corps > C.px(40) and police.get_string_size(label.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > C.px(largeur): corps -= 1
	label.add_theme_font_override("font", police)
	label.add_theme_font_size_override("font_size", corps)
	label.uppercase = true
	label.position = Vector2(C.px(x), C.px(base) - police.get_ascent(corps))
	label.size = Vector2(C.px(largeur), police.get_height(corps))

## Compétition du club : logo et nom dans sa couleur, cliquable vers son classement.
static func _ligue(page: Control, hero: Control) -> void:
	var ligue := str(page.data.get("leagueId", "")) if page.data.get("leagueId") != null else ""
	if ligue.is_empty(): return
	var publie := str(page.data.get("leagueName", "")) if page.data.get("leagueName") != null else ""
	if publie.is_empty(): publie = Club.competition_name(ligue, page.app.model)
	var tag := Competition.build(hero, Rect2(316 + _large("FICHE DU CLUB", 22), 44, 620, 44), ligue, page.app.model, {"pastille":true, "ajuste":true, "taille":22, "texte":publie, "nom":"ClubSheetLeagueTag"})
	if not Link.available(page.app, "competition", ligue): return
	var lien := Button.new()
	lien.name = "ClubSheetLeague"
	lien.flat = true
	lien.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	lien.add_theme_stylebox_override("hover", C.box(Color(1, 1, 1, .1), Color.TRANSPARENT, 22, 0))
	hero.add_child(lien)
	lien.position = tag.position
	lien.size = tag.size
	Link.bind(lien, page.app, Link.target("competition", ligue), publie)
	lien.tooltip_text = "Ouvrir le classement · " + publie

## Drapeau, ville et pays, stade et capacité. Donnée absente : omise, rien d'inventé.
static func _lieu(page: Control, hero: Control) -> void:
	var fiche: Dictionary = page._catalogue(page.club_id)
	var pays: String = page._country(page.club_id)
	var code := str(G.identity(page._identity(page.club_id)).get("country", fiche.get("country", ""))).to_lower()
	if pays == "Angleterre": code = "gb-eng"
	var x := 292.0
	var drapeau := Identity.flag_texture(code)
	if drapeau != null:
		_image(hero, drapeau, Rect2(x, 220, 40, 28))
		x += 52
	var morceaux := PackedStringArray()
	var ville := str(fiche.get("city", ""))
	if not ville.is_empty(): morceaux.append(ville)
	if not pays.is_empty(): morceaux.append(pays)
	if not morceaux.is_empty():
		var texte := "  ·  ".join(morceaux)
		var large := minf(_large(texte, 28, 600) + 4, 420.0)
		D.text(hero, x, 244, texte, 28, Charte.IVOIRE, 600, large)
		x += large + 30
	var stade := str(page.data.get("stadium", "")) if page.data.get("stadium") != null else ""
	var places: Variant = page.data.get("capacity")
	var salle := PackedStringArray()
	if not stade.is_empty(): salle.append(stade)
	if places is float or places is int: salle.append("%s places" % page._thousands(places))
	if salle.is_empty() or x > 1100: return
	_icone(hero, "home", x, 220, 28, Charte.IVOIRE)
	D.text(hero, x + 38, 244, "  ·  ".join(salle), 28, Charte.IVOIRE, 600, 1224 - x - 38).name = "ClubSheetVenue"

static func _tuiles(page: Control, hero: Control) -> void:
	var table: Dictionary = page.data.get("table", {})
	var zones := [Rect2(1248, 62, 200, 176), Rect2(1464, 62, 270, 176), Rect2(1750, 62, 250, 176), Rect2(2016, 62, 200, 176)]
	var titres := ["CLASSEMENT", "FORME", "RÉPUTATION", "EFFECTIF"]
	var tuiles: Array[Panel] = []
	for i in 4:
		var tuile := D.rect(hero, zones[i], Color(0.02, 0.05, 0.1, .5), 18)
		tuile.name = "ClubSheetTile%d" % i
		D.text(tuile, 20, 38, titres[i], 21, Color(Charte.IVOIRE, .78), 700, zones[i].size.x - 40)
		tuiles.append(tuile)
	D.text(tuiles[0], 20, 114, page._rank_text(), 64, Charte.IVOIRE, 800, 170)
	D.text(tuiles[0], 20, 154, "%s pts · %s J" % [G.n(table.get("points", 0)), G.n(table.get("played", 0))], 24, Color(Charte.IVOIRE, .82), 600, 170)
	_forme(page, tuiles[1], table.get("form", []))
	D.text(tuiles[1], 20, 154, "5 derniers", 24, Color(Charte.IVOIRE, .82), 600, 230)
	var reputation: Variant = page.data.get("reputation")
	if reputation is float or reputation is int:
		var valeur := "%d" % int(reputation)
		D.text(tuiles[2], 20, 112, valeur, 56, Charte.IVOIRE, 800, 80)
		var mot: String = page._reputation_text().get_slice(" · ", 1)
		_pilule(tuiles[2], 32 + _large(valeur, 56, 800), 94, mot, Charte.INTENSIF.lightened(.15), 150)
		D.rect(tuiles[2], Rect2(20, 136, 210, 12), Color(Charte.IVOIRE, .16), 6)
		D.rect(tuiles[2], Rect2(20, 136, 210 * clampf(float(reputation) / 100.0, .03, 1.0), 12), Charte.INTENSIF.lightened(.15), 6)
	else: D.text(tuiles[2], 20, 114, "—", 56, Charte.IVOIRE, 800, 200)
	D.text(tuiles[3], 20, 114, str(int(page.data.get("squadSize", 0))), 64, Charte.IVOIRE, 800, 170)
	D.text(tuiles[3], 20, 154, "%s ans de moy." % page._decimal(page.data.get("averageAge")), 24, Color(Charte.IVOIRE, .82), 600, 170)

## Cinq cases : les résultats joués en couleur, les autres en creux.
static func _forme(page: Control, tuile: Control, forme: Variant) -> void:
	var liste: Array = forme if forme is Array else []
	for i in 5:
		var x := 20.0 + i * 47.0
		if i >= liste.size():
			D.rect(tuile, Rect2(x, 68, 40, 40), Color(0, 0, 0, .18), 7, Color(Charte.IVOIRE, .3))
			continue
		var code := str(liste[i])
		var teinte: Color = page.TINTS.get(code, page.DRAW)
		var case := D.rect(tuile, Rect2(x, 68, 40, 40), teinte, 7)
		case.name = "Forme%d" % i
		D.text(case, 20, 30, code, 26, Charte.PANNEAU, 800, 40, HORIZONTAL_ALIGNMENT_CENTER)

# ---- Le club ----------------------------------------------------------------------------------------

static func vue_ensemble(page: Control) -> void:
	_le_club(page)
	_saison(page)
	_face_a_toi(page)

static func _le_club(page: Control) -> void:
	var club := D.panel(page.workspace, Rect2(0, 0, 720, 844), "Le club", "shield", "", "ClubSheetIdentity")
	_direction(page, club)
	var titres := [["tactic", "Finances"], ["money", "Masse salariale"], ["target", "Objectif"], ["people", "Stratégie"], ["shield", "Maillots"], ["trophy", "Palmarès"]]
	for rang in titres.size():
		var y := 286.0 + rang * 74.0
		# Rayure une ligne sur deux commune (ui/survol_ligne.gd), derrière les textes.
		var rayure = SurvolLigne.rayure(club, rang, "ClubSheetIdentityStripe%d" % rang)
		if rayure != null: D.place(rayure, Rect2(12, y, 696, 74))
		D.line(club, Vector2(24, y), Vector2(696, y), Color(C.LINE, .45))
		_icone(club, "money" if rang == 0 else str(titres[rang][0]), 24, y + 24, 26, Charte.IVOIRE_2)
		D.text(club, 64, y + 46, str(titres[rang][1]), 24, Charte.IVOIRE_2, 500, 220)
	var data: Dictionary = page.data
	if data.get("finances") is Dictionary: _finances(club, data.finances, 323)
	else: D.text(club, 292, 332, "—", 26, Charte.IVOIRE, 600, 400)
	D.text(club, 292, 408, page._wage_text(data.get("wageBill")), 30, Charte.IVOIRE, 800, 400).name = "ClubSheetWage"
	var objectif := str(data.goal) if data.get("goal") != null else ""
	if objectif.is_empty(): D.text(club, 292, 480, "—", 26, Charte.IVOIRE, 600, 400)
	elif _large(objectif, 21) + 34.0 <= 404.0: _pilule(club, 292, 471, objectif, Charte.REPOS.lightened(.15), 404, "ClubSheetGoal")
	else: _pilule_deux_lignes(club, Rect2(292, 440, 404, 62), objectif, Charte.REPOS.lightened(.15), "ClubSheetGoal")
	var strategie: String = page._strategy(data.get("strategy"))
	if strategie == "—": D.text(club, 292, 554, "—", 26, Charte.IVOIRE, 600, 400)
	else: _pilule(club, 292, 545, strategie, Charte.CONFIANCE.lightened(.1), 404, "ClubSheetStrategy")
	_maillots(page, club, 582)
	_palmares(page, club, 656)

## Entraîneur, président et directeur sportif en visages.
static func _direction(page: Control, club: Control) -> void:
	var data: Dictionary = page.data
	var cercle := lisere(couleur_club(page))
	var roles := [["Entraîneur", data.get("coach"), _visage_entraineur(page)],
		["Président", data.get("president"), _visage_dirigeant(page, "pres-", data.get("presidentId"), data.get("president"), AGE_PRESIDENT)],
		["Directeur sportif", data.get("director"), _visage_dirigeant(page, "ds-", data.get("directorId"), data.get("director"), AGE_DIRECTEUR)]]
	for i in roles.size():
		var centre := 128.0 + i * 232.0
		var nom := str(roles[i][1]) if roles[i][1] != null else ""
		# Poste sans titulaire nommé (repli du moteur « Entraîneur de <club> ») : un tiret, pas une personne inventée.
		if nom.begins_with("Entraîneur de "): nom = ""
		_medaillon(club, Rect2(centre - 48, 70, 96, 96), roles[i][2] if not nom.is_empty() else {}, cercle)
		var prenom := nom.get_slice(" ", 0) if nom.contains(" ") else ""
		var famille := nom.substr(prenom.length()).strip_edges()
		D.text(club, centre, 194, prenom, 19, Charte.IVOIRE_2, 500, 224, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(club, centre, 224, famille.to_upper() if not famille.is_empty() else "—", 26, Charte.IVOIRE, 800, 224, HORIZONTAL_ALIGNMENT_CENTER).name = "ClubSheetPerson%d" % i
		var role := str(roles[i][0])
		var large := _large(role, 21) + 34.0
		_pilule(club, centre - large / 2.0, 254, role, Charte.MORAL.lightened(.2), 224)

static func _visage_entraineur(page: Control) -> Dictionary:
	var id := str(page.data.get("coachId")) if page.data.get("coachId") != null else ""
	if id.is_empty(): return {}
	var personne := {"id":id, "name":str(page.data.get("coach", "")), "portraitRole":"staff"}
	var visage: Variant = page.data.get("coachFace")
	# Le visage publié par le moteur ne vaut que pour le même homme (un pack peut en désigner un autre).
	if visage is Dictionary and str(visage.get("id", "")) == id: personne.merge(visage, true)
	var profil: Variant = page.app.model.get("packs", {}).get("coachProfiles", {}).get(id)
	if profil is Dictionary: personne.merge(profil, true)
	return personne

static func _visage_dirigeant(page: Control, prefixe: String, id: Variant, nom: Variant, age: int) -> Dictionary:
	if nom == null or str(nom).is_empty(): return {}
	return {"id":str(id) if id != null else prefixe + str(page.club_id), "name":str(nom), "age":age, "portraitRole":"staff"}

## Santé financière : étiquette, propriétaire et mini-courbe des trois dernières saisons, sans montant.
static func _finances(club: Control, sante: Dictionary, centre_y: float) -> void:
	Health.chip(club, 292, centre_y - 19, sante, 128, "ClubSheetHealth", 38)
	# Aucune saison close : pas de courbe réduite à un trait, le propriétaire prend sa place.
	var close: bool = sante.get("courbe") is Array and not sante.courbe.is_empty()
	var proprietaire := Health.owner(sante)
	if proprietaire != "—": _pilule(club, 430, centre_y, proprietaire, Charte.INTENSIF.lightened(.15), 188 if close else 266, "ClubSheetOwner", "star")
	else: D.text(club, 430, centre_y + 8, proprietaire, 21, Charte.IVOIRE, 600, 180).name = "ClubSheetOwner"
	var courbe := Health.sparkline(club, Rect2(628, centre_y - 22, 68, 44), sante, "ClubSheetHealthCurve")
	courbe.visible = close

## Tenue du club (face et dos), cliquable pour la voir en entier.
static func _maillots(page: Control, club: Control, y: float) -> void:
	var identite: Dictionary = page._identity(page.club_id)
	var face := Tenue.maillot(identite)
	if face == null:
		D.text(club, 292, y + 46, "—", 26, Charte.IVOIRE, 600, 400)
		return
	var couleurs := Tenue.couleurs(identite)
	var dos := Tenue.image("maillot-%s-dos" % Tenue.motif(identite), couleurs[0], couleurs[1])
	var pieces: Array = [face, dos]
	for i in pieces.size():
		var piece := pieces[i] as TextureRect
		if piece == null: continue
		piece.name = "ClubSheetKit" if i == 0 else "ClubSheetKitBack"
		piece.tooltip_text = "Tenue du club · cliquer pour la voir en entier"
		piece.mouse_filter = Control.MOUSE_FILTER_STOP
		piece.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		piece.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: page._tenue_complete(identite))
		club.add_child(piece)
		D.place(piece, Rect2(292 + i * 78, y + 6, 68, 62))

## Palmarès connu dès le premier jour : nombre de titres, puis titres ou dernières saisons.
static func _palmares(page: Control, club: Control, y: float) -> void:
	var palmares: Dictionary = page.data.get("palmares", {})
	if palmares.is_empty(): return
	var titres := int(palmares.get("totalTitles", 0))
	_icone(club, "trophy", 292, y + 20, 36, Charte.INTENSIF if titres > 0 else Color(Charte.IVOIRE, .25))
	D.text(club, 340, y + 52, str(titres), 40, Charte.IVOIRE if titres > 0 else Charte.IVOIRE_3, 800, 70).name = "ClubSheetTitles"
	if bool(palmares.get("vide", false)):
		_pilule(club, 420, y + 38, "Palmarès vierge", Charte.IVOIRE_2, 270, "ClubSheetPalmaresVide")
		return
	var recentes := Palmares.recent_lines(page.app.model, palmares, 2)
	var lignes := PackedStringArray(recentes)
	var detail := Palmares.titles_text(page.app.model, palmares, 2)
	if not detail.is_empty():
		lignes = PackedStringArray([detail])
		if not recentes.is_empty(): lignes.append(recentes[0])
	page._paragraph(club, Rect2(24, y + 84, 672, 96), "\n".join(lignes), 21, "ClubSheetPalmaresDetail")

# ---- Saison en cours --------------------------------------------------------------------------------

static func _saison(page: Control) -> void:
	var panneau := D.panel(page.workspace, Rect2(742, 0, 820, 844), "Saison en cours", "trophy", "", "ClubSheetSeason")
	var data: Dictionary = page.data
	var ligue := str(data.get("leagueId", "")) if data.get("leagueId") != null else ""
	if not ligue.is_empty():
		var court := Competition.texte(ligue, page.app.model, true)
		var large := minf(380.0, Competition.largeur(court, 21, 700, 28, 8) + 6.0)
		Competition.build(panneau, Rect2(800 - large, 12, large, 36), ligue, page.app.model, {"court":true, "taille":21, "logo":28})
	var table: Dictionary = data.get("table", {})
	var bande := D.rect(panneau, Rect2(20, 72, 780, 102), Charte.PANNEAU_2, 14)
	var cases := [["RANG", page._rank_text(), Charte.MORAL.lightened(.15)], ["PTS", table.get("points", 0), Charte.IVOIRE], ["J", table.get("played", 0), Charte.IVOIRE], ["V", table.get("won", 0), page.WIN], ["N", table.get("drawn", 0), Charte.INTENSIF], ["D", table.get("lost", 0), page.LOSS], ["PF", table.get("pf", 0), Charte.IVOIRE], ["PC", table.get("pa", 0), Charte.IVOIRE], ["BONUS", table.get("bonus", 0), Charte.CONFIANCE]]
	for i in cases.size():
		var x := 6.0 + i * 85.3 + 42.6
		var valeur: String = cases[i][1] if cases[i][1] is String else G.n(cases[i][1])
		D.text(bande, x, 54, valeur, 40, cases[i][2], 800, 84, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(bande, x, 86, str(cases[i][0]), 19, Charte.IVOIRE_3, 700, 84, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(panneau, 24, 208, "DERNIERS RÉSULTATS", 21, Charte.IVOIRE_2, 700, 400)
	var resultats: Array = data.get("results", [])
	for i in mini(resultats.size(), 5):
		_resultat(page, panneau, Rect2(20, 220 + i * 52, 780, 48), resultats[i], "ClubSheetResult%d" % i)
	if resultats.size() < 5:
		# Place du prochain résultat, en creux.
		var y := 220.0 + resultats.size() * 52.0
		D.rect(panneau, Rect2(28, y + 7, 34, 34), Color.TRANSPARENT, 7, Color(Charte.IVOIRE, .18))
		D.text(panneau, 72, y + 34, "—", 28, Charte.IVOIRE_3, 800, 90)
	_prochain(page, panneau)
	var rangees := _classement_utile(page, ligue)
	if not rangees.is_empty(): _classement(page, panneau, rangees)
	else: _a_venir(page, panneau)

static func _lieu_court(duel: Dictionary) -> String:
	return "Neutre" if duel.get("neutral", false) else "Dom." if duel.get("home", false) else "Ext."

static func _resultat(page: Control, parent: Control, zone: Rect2, resultat: Dictionary, nom: String) -> void:
	var ligne := D.rect(parent, zone, Color(Charte.PANNEAU_2, .55), 10)
	ligne.name = nom
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	var code := str(resultat.get("outcome", "N"))
	var teinte: Color = page.TINTS.get(code, page.DRAW)
	var case := D.rect(ligne, Rect2(8, 7, 34, 34), teinte, 7)
	D.text(case, 17, 26, code, 23, Charte.PANNEAU, 800, 34, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(ligne, 54, 34, "%d–%d" % [int(resultat.get("for", 0)), int(resultat.get("against", 0))], 28, Charte.IVOIRE, 800, 96)
	D.chip(ligne, Rect2(156, 9, 84, 30), _lieu_court(resultat), Charte.IVOIRE_2)
	var adversaire := int(resultat.get("opponent", -1))
	_ecusson(page, ligne, adversaire, Rect2(254, 7, 34, 34))
	page._club_link(ligne, Rect2(298, 5, 310, 38), adversaire, G.club_name(page._identity(adversaire)), 25, Charte.IVOIRE, nom + "Opponent")
	D.text(ligne, zone.size.x - 14, 32, page._date(resultat.get("date")), 20, Charte.IVOIRE_3, 600, 150, HORIZONTAL_ALIGNMENT_RIGHT)

static func _prochain(page: Control, panneau: Control) -> void:
	var en_cours: Dictionary = page._match_en_cours()
	D.text(panneau, 24, 512, "MATCH EN COURS" if not en_cours.is_empty() else "PROCHAIN MATCH", 21, Charte.IVOIRE_2, 700, 300)
	var carte := D.rect(panneau, Rect2(20, 524, 780, 86), Charte.PANNEAU_2, 14)
	carte.mouse_filter = Control.MOUSE_FILTER_PASS
	var suivant: Variant = page.data.get("next")
	if not en_cours.is_empty():
		# Le match du direct : lieu, minute et score lus dans le direct (le prochain match du moteur, c'est lui).
		var ids: Array = en_cours.get("ids", [])
		var marque: Array = en_cours.get("score", [0, 0])
		var domicile: bool = ids.size() >= 2 and int(ids[0]) == page.club_id
		var adversaire := int(ids[1] if domicile else ids[0]) if ids.size() >= 2 else -1
		_icone(carte, C.fixture_location_icon("home" if domicile else "away"), 18, 28, 30, Charte.INTENSIF)
		_ecusson(page, carte, adversaire, Rect2(62, 15, 56, 56))
		D.text(carte, 134, 40, G.club_name(page._identity(adversaire)), 28, Charte.IVOIRE, 800, 620)
		D.text(carte, 134, 70, "%s · %de minute · %d – %d" % ["Domicile" if domicile else "Extérieur", int(en_cours.get("minute", 0)), int(marque[0]), int(marque[1])], 22, Charte.IVOIRE_2, 600, 630).name = "ClubSheetLiveMatch"
	elif suivant is Dictionary:
		var adversaire := int(suivant.get("opponent", -1))
		var neutre: bool = suivant.get("neutral", false)
		var domicile: bool = suivant.get("home", false)
		var lieu := "Terrain neutre" if neutre else "Domicile" if domicile else "Extérieur"
		var teinte := Charte.IVOIRE_2 if neutre else Charte.GAIN if domicile else Charte.INTENSIF
		_icone(carte, C.fixture_location_icon("neutral" if neutre else "home" if domicile else "away"), 18, 28, 30, teinte)
		_ecusson(page, carte, adversaire, Rect2(62, 15, 56, 56))
		page._club_link(carte, Rect2(130, 10, 630, 38), adversaire, G.club_name(page._identity(adversaire)), 28, Charte.IVOIRE, "ClubSheetNextOpponent")
		var detail: String = lieu + " · " + page._date(suivant.get("date"), suivant.get("kickoffLocal")) + " · " + Club.competition_name(str(suivant.get("competitionId", "")), page.app.model)
		var stade: Variant = suivant.get("venue")
		if stade is String and not stade.is_empty(): detail += " · " + stade
		D.text(carte, 134, 70, detail, 20, Charte.IVOIRE_2, 600, 632)
	else: D.text(carte, 24, 52, "Aucun match programmé", 24, Charte.IVOIRE_3, 600, 700)

## Quatre lignes du classement : la tête, ce club et le tien. Vide tant que personne n'a joué.
static func _classement_utile(page: Control, ligue: String) -> Array:
	var rangees: Array = []
	for division: Dictionary in page.app.model.get("leagues", []):
		if str(division.get("id", "")) == ligue: rangees = division.get("rows", []).duplicate()
	rangees = rangees.filter(func(r: Dictionary) -> bool: return int(r.get("rank", 0)) > 0)
	if not rangees.any(func(r: Dictionary) -> bool: return Classement.standings_open(r)): return []
	rangees.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.rank) < int(b.rank))
	var sien := int(page.app.model.get("club", {}).get("id", -1))
	var voulus: Array = rangees.filter(func(r: Dictionary) -> bool: return int(r.get("id", -1)) in [page.club_id, sien])
	for r: Dictionary in rangees:
		if voulus.size() >= 4: break
		if not voulus.has(r): voulus.append(r)
	voulus.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.rank) < int(b.rank))
	return voulus

static func _classement(page: Control, panneau: Control, rangees: Array) -> void:
	D.text(panneau, 24, 642, "CLASSEMENT", 21, Charte.IVOIRE_2, 700, 300)
	var teinte := lisere(couleur_club(page))
	for i in rangees.size():
		var r: Dictionary = rangees[i]
		var id := int(r.get("id", -1))
		var rang := int(r.get("rank", 0))
		var ligne := D.rect(panneau, Rect2(20, 654 + i * 46, 780, 44), Color(teinte, .3) if id == page.club_id else Color.TRANSPARENT, 10)
		ligne.name = "ClubSheetStandingRow%d" % i
		ligne.mouse_filter = Control.MOUSE_FILTER_PASS
		if id != page.club_id: D.line(ligne, Vector2(4, 0), Vector2(776, 0), Color(C.LINE, .35))
		D.text(ligne, 14, 32, "1er" if rang == 1 else "%de" % rang, 24, Charte.IVOIRE, 800, 60)
		_ecusson(page, ligne, id, Rect2(86, 6, 32, 32))
		page._club_link(ligne, Rect2(130, 4, 480, 36), id, G.club_name(page._identity(id)), 24, Charte.IVOIRE, "ClubSheetStanding%d" % i)
		D.text(ligne, 766, 32, "%s pts" % G.n(r.get("points", 0)), 24, Charte.IVOIRE, 800, 120, HORIZONTAL_ALIGNMENT_RIGHT)

## Avant la première journée : les matchs suivants à la place d'un classement encore vide.
static func _a_venir(page: Control, panneau: Control) -> void:
	var suivant: Variant = page.data.get("next")
	var premier := str(suivant.get("fixtureId", "")) if suivant is Dictionary else ""
	var matchs: Array = page.data.get("fixtures", []).filter(func(f: Dictionary) -> bool: return not f.get("played", false) and str(f.get("fixtureId", "")) != premier)
	if matchs.is_empty(): return
	D.text(panneau, 24, 642, "À VENIR", 21, Charte.IVOIRE_2, 700, 300)
	for i in mini(matchs.size(), 4):
		var f: Dictionary = matchs[i]
		var adversaire := int(f.get("opponent", -1))
		var ligne := D.rect(panneau, Rect2(20, 654 + i * 46, 780, 44), Color.TRANSPARENT, 10)
		ligne.mouse_filter = Control.MOUSE_FILTER_PASS
		D.line(ligne, Vector2(4, 0), Vector2(776, 0), Color(C.LINE, .35))
		D.chip(ligne, Rect2(8, 7, 84, 30), _lieu_court(f), Charte.IVOIRE_2)
		_ecusson(page, ligne, adversaire, Rect2(108, 6, 32, 32))
		page._club_link(ligne, Rect2(152, 4, 440, 36), adversaire, G.club_name(page._identity(adversaire)), 24, Charte.IVOIRE, "ClubSheetUpcoming%d" % i)
		D.text(ligne, 766, 32, page._date(f.get("date")), 22, Charte.IVOIRE_2, 600, 170, HORIZONTAL_ALIGNMENT_RIGHT)

# ---- Face à toi -------------------------------------------------------------------------------------

static func _face_a_toi(page: Control) -> void:
	var panneau := D.panel(page.workspace, Rect2(1584, 0, 664, 844), "Face à toi", "tactic", "", "ClubSheetHeadToHead")
	var h2h: Dictionary = page.data.get("headToHead", {})
	var joues := int(h2h.get("played", 0))
	var a_venir: Variant = h2h.get("upcoming")
	var en_cours: Dictionary = page._match_en_cours()
	D.rect(panneau, Rect2(20, 72, 624, 258), Charte.PANNEAU_2, 14)
	if joues == 0 and not en_cours.is_empty():
		# Fiche ouverte depuis le direct : la première confrontation se joue en ce moment.
		var ids: Array = en_cours.get("ids", [])
		var marque: Array = en_cours.get("score", [0, 0])
		D.text(panneau, 332, 108, "MATCH EN COURS · %de MINUTE" % int(en_cours.get("minute", 0)), 21, Charte.INTENSIF, 700, 600, HORIZONTAL_ALIGNMENT_CENTER)
		if ids.size() >= 2:
			_ecusson(page, panneau, int(ids[0]), Rect2(60, 126, 100, 100))
			_ecusson(page, panneau, int(ids[1]), Rect2(504, 126, 100, 100))
		D.text(panneau, 332, 192, "%d – %d" % [int(marque[0]), int(marque[1])], 52, Charte.IVOIRE, 800, 300, HORIZONTAL_ALIGNMENT_CENTER)
		var noms := [G.club_name(page._identity(int(ids[0]))), G.club_name(page._identity(int(ids[1])))] if ids.size() >= 2 else ["", ""]
		D.text(panneau, 332, 282, "%s  %d – %d  %s" % [noms[0], int(marque[0]), int(marque[1]), noms[1]], 24, Charte.IVOIRE, 700, 600, HORIZONTAL_ALIGNMENT_CENTER).name = "ClubSheetHeadToHeadLive"
	elif joues == 0:
		page._upcoming_meeting(panneau, a_venir)
	else:
		_duel(page, panneau, a_venir, true)
	_bilan(page, panneau, h2h)
	var derniers: Array = h2h.get("last", [])
	for i in mini(derniers.size(), 3):
		var r: Dictionary = derniers[i]
		var code := str(r.get("outcome", "N"))
		var lieu := "à domicile" if r.get("home", false) else "à l’extérieur"
		if r.get("neutral", false): lieu = page._lieu_neutre(r)
		elif r.get("home") == null: lieu = "lieu non conservé"
		var date: String = page._date(r.get("date")) if r.get("date") != null else "saison %d" % int(r.get("season", 0))
		D.text(panneau, 332, 466 + i * 30, "%s  %d–%d  %s · %s" % [code, int(r.get("for", 0)), int(r.get("against", 0)), lieu, date], 22, page.TINTS.get(code, Charte.IVOIRE), 600, 616, HORIZONTAL_ALIGNMENT_CENTER)
	_joueurs_cles(page, panneau, 568.0 if joues > 0 else 470.0, 3 if joues > 0 else 4)

## Carte du prochain duel : les deux écussons, le lieu, la date (et le stade), la compétition.
static func _duel(page: Control, panneau: Control, a_venir: Variant, joue: bool) -> void:
	var sien := int(page.app.model.get("club", {}).get("id", -1))
	D.text(panneau, 332, 108, "PROCHAINE CONFRONTATION" if a_venir is Dictionary else "FACE À FACE", 21, Charte.IVOIRE_2, 700, 600, HORIZONTAL_ALIGNMENT_CENTER)
	_ecusson(page, panneau, sien, Rect2(60, 122, 104, 104), "ClubSheetOwnCrest")
	_ecusson(page, panneau, page.club_id, Rect2(500, 122, 104, 104))
	if not a_venir is Dictionary:
		D.text(panneau, 332, 186, "—", 44, Charte.IVOIRE_3, 800, 200, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var neutre: bool = a_venir.get("neutral", false)
	var domicile: bool = a_venir.get("home", false)
	D.chip(panneau, Rect2(237, 156, 190, 36), "Terrain neutre" if neutre else "Domicile" if domicile else "Extérieur", Charte.IVOIRE_2 if neutre else Charte.GAIN if domicile else Charte.INTENSIF)
	var stade := str(a_venir.get("stadium", "")) if a_venir.get("stadium") != null else ""
	var date: String = page._date(a_venir.get("date"), a_venir.get("kickoffLocal"))
	if joue:
		D.text(panneau, 332, 264, date + (" · " + stade if not stade.is_empty() else ""), 28, Charte.IVOIRE, 800, 604, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		D.text(panneau, 332, 262, date, 36, Charte.IVOIRE, 800, 604, HORIZONTAL_ALIGNMENT_CENTER)
		var lieu := "Terrain neutre" if neutre else "À domicile" if domicile else "À l’extérieur"
		if neutre:
			var site: String = page._lieu_neutre(a_venir)
			if site != lieu: lieu += " · " + site
		elif not stade.is_empty(): lieu += " · " + stade
		D.text(panneau, 332, 290, lieu, 22, Charte.IVOIRE_2, 600, 604, HORIZONTAL_ALIGNMENT_CENTER)
	var id := str(a_venir.get("competitionId", ""))
	var competition := Club.competition_name(id, page.app.model)
	if competition.is_empty(): competition = "Compétition à préciser"
	D.text(panneau, 332, 319, competition, 20, Competition.lisible(Competition.couleur(id, page.app.model)), 700, 604, HORIZONTAL_ALIGNMENT_CENTER)

## Victoires, nuls et défaites de ton club face à celui-ci ; en creux tant que rien n'est joué.
static func _bilan(page: Control, panneau: Control, h2h: Dictionary) -> void:
	var joues := int(h2h.get("played", 0))
	var cases := [["V", h2h.get("won", 0), page.WIN], ["N", h2h.get("drawn", 0), Charte.INTENSIF], ["D", h2h.get("lost", 0), page.LOSS]]
	for i in cases.size():
		var teinte: Color = cases[i][2]
		var case := D.rect(panneau, Rect2(68 + i * 182, 342, 164, 92), Color(teinte, .14 if joues > 0 else .03), 12, Color(teinte, .55 if joues > 0 else .28))
		case.name = "ClubSheetRecord%d" % i
		D.text(case, 82, 52, G.n(cases[i][1]), 44, teinte if joues > 0 else Color(teinte, .45), 800, 150, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(case, 82, 80, str(cases[i][0]), 20, Charte.IVOIRE_2, 700, 150, HORIZONTAL_ALIGNMENT_CENTER)

## Joueurs clés : meilleures notes moyennes (3 matchs au moins), puis les mieux connus avec leur avancée vers la note.
static func _joueurs_cles(page: Control, panneau: Control, base: float, combien: int) -> void:
	var bloc := Control.new()
	bloc.name = "ClubSheetKeyPlayers"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	panneau.add_child(bloc)
	D.place(bloc, Rect2(0, base - 30, 664, 874 - base))
	D.text(bloc, 24, 30, "JOUEURS CLÉS", 21, Charte.IVOIRE_2, 700, 400)
	var Notation: Variant = load("res://ui/notation_staff.gd")
	var effectif: Array = page.data.get("squad", [])
	var notes: Array = effectif.filter(func(p: Dictionary): return int(p.get("matches", 0)) >= 3 and p.get("average") != null)
	notes.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.average) > float(b.average) or (float(a.average) == float(b.average) and str(a.id) < str(b.id)))
	var choisis: Array = notes.slice(0, combien)
	if choisis.size() < combien:
		var rangs := {}
		var autres: Array = effectif.filter(func(p: Dictionary): return not choisis.has(p))
		for p: Dictionary in autres: rangs[str(p.get("id", ""))] = Notation.rang_tri(p, "rating", Knowledge.owned(p), page.app.model)
		autres.sort_custom(func(a: Dictionary, b: Dictionary):
			var x: float = rangs[str(a.get("id", ""))]
			var y: float = rangs[str(b.get("id", ""))]
			if x != y: return x > y
			if int(a.get("matches", 0)) != int(b.get("matches", 0)): return int(a.get("matches", 0)) > int(b.get("matches", 0))
			return str(a.get("id", "")) < str(b.get("id", "")))
		choisis += autres.slice(0, combien - choisis.size())
	for i in choisis.size():
		var p: Dictionary = choisis[i]
		var y := 44.0 + i * 86.0
		D.line(bloc, Vector2(24, y), Vector2(640, y), Color(C.LINE, .45))
		var visage := G.portrait(0, C.px(68), p)
		bloc.add_child(visage)
		D.place(visage, Rect2(24, y + 9, 68, 68))
		page._player_link(bloc, Rect2(104, y + 10, 400, 38), p, 26, "ClubSheetKey%d" % i)
		var matchs := int(p.get("matches", 0))
		var essais := int(p.get("tries", 0))
		D.text(bloc, 108, y + 70, "%s · %d match%s · %d essai%s" % [str(p.get("pos", "")), matchs, "" if matchs <= 1 else "s", essais, "" if essais <= 1 else "s"], 20, Charte.IVOIRE_2, 500, 396)
		var lettre: Dictionary = Notation.lettre_champ(p, "rating", Knowledge.owned(p), page.app.model)
		if int(lettre.get("bas", -1)) >= 0:
			var pastille: Control = Notation.pastille_note(bloc, 556 - Notation.largeur_note(lettre, 40), y + 43, lettre, 40, "ClubSheetKeyLevel%d" % i)
			pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if matchs >= 3 and p.get("average") != null: Notes.pastille(bloc, Rect2(572, y + 21, 68, 44), float(p.average), C.density * .8)
		else:
			# Note moyenne pas encore établie : avancée vers les trois matchs.
			var creux := D.rect(bloc, Rect2(572, y + 23, 68, 40), Color.TRANSPARENT, 9, Color(Charte.IVOIRE, .28))
			creux.mouse_filter = Control.MOUSE_FILTER_PASS
			creux.tooltip_text = "Note moyenne à partir de trois matchs"
			D.text(creux, 34, 28, "%d/3" % matchs, 21, Charte.IVOIRE_3, 700, 64, HORIZONTAL_ALIGNMENT_CENTER)
