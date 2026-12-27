extends RefCounted
## Composant commun « compétition » : logo + nom écrit dans la couleur de la compétition (demande de Léo, 05/12/2026).
## Une seule source : meta.competitionIdentities du modèle (moteur : native/engine/competition-identities.cjs,
## champs `color`, `logo`, `name`, `shortName`, et `logoPath` si un pack d'identité fournit son logo, qui reste prioritaire).
## Repli sûr : id inconnu ou donnée absente = icône trophée neutre + texte clair, jamais de plantage.
## Variante `pastille` : même ligne dans une pastille sombre (fonds colorés, affiche du Bureau).

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")

const DOSSIER := "res://art/competitions/"
## Contraste minimal du texte coloré sur le plus clair des panneaux sombres (PANNEAU_3).
const CONTRASTE := 4.5
const FOND_PASTILLE := Color(0.027, 0.055, 0.071, 0.84)

static var _textures: Dictionary = {}

## Identité lue dans le modèle. `connu` est faux quand rien n'est publié pour cet id (même sans année finale).
static func identite(id: String, model: Dictionary) -> Dictionary:
	var table: Variant = model.get("meta", {}).get("competitionIdentities", {}) if model.get("meta") is Dictionary else {}
	if not table is Dictionary: table = {}
	var cle := id
	if not table.has(cle):
		# Compétition internationale d'une édition (id de compétition avec année) : l'identité est celle de la famille.
		var sans_annee := _sans_annee(id)
		if table.has(sans_annee): cle = sans_annee
	var ligne: Variant = table.get(cle, {})
	if not ligne is Dictionary: ligne = {}
	var brut := str(ligne.get("color", ""))
	var couleur := Color.html(brut) if Color.html_is_valid(brut) else Color(0, 0, 0, 0)
	return {
		"id": cle, "connu": table.has(cle) and not brut.is_empty(),
		"nom": str(ligne.get("name", "")).strip_edges(), "court": str(ligne.get("shortName", "")).strip_edges(),
		"couleur": couleur, "logo": str(ligne.get("logo", "")), "logo_pack": str(ligne.get("logoPath", "")),
	}

static func _sans_annee(id: String) -> String:
	var n := id.length()
	if n > 5 and id[n - 5] == "-" and id.substr(n - 4).is_valid_int(): return id.substr(0, n - 5)
	return id

## Couleur d'écriture : celle de la compétition, éclaircie seulement si elle manque de contraste ; crème si inconnue.
static func couleur(id: String, model: Dictionary) -> Color:
	var info := identite(id, model)
	if not info.connu: return Charte.IVOIRE
	return lisible(info.couleur)

static func lisible(c: Color) -> Color:
	var resultat := Color(c, 1.0)
	var pas := 0
	while Charte.contraste(resultat, Charte.PANNEAU_3) < CONTRASTE and pas < 40:
		resultat = resultat.lightened(.06)
		pas += 1
	return resultat

## Logo du pack s'il y en a un, sinon celui du jeu ; null si aucun (l'appelant pose l'icône trophée).
static func logo(id: String, model: Dictionary) -> Texture2D:
	var info := identite(id, model)
	if not str(info.logo_pack).is_empty():
		var fourni: Texture2D = G._pack_texture(str(info.logo_pack))
		if fourni != null: return fourni
	if str(info.logo).is_empty() or not str(info.logo).is_valid_filename(): return null
	var chemin := DOSSIER + str(info.logo) + ".png"
	if _textures.has(chemin): return _textures[chemin]
	var texture: Texture2D = load(chemin) as Texture2D if ResourceLoader.exists(chemin) else null
	_textures[chemin] = texture
	return texture

## Texte affiché : texte imposé, sinon nom court ou complet publié, sinon l'id (jamais vide).
static func texte(id: String, model: Dictionary, court: bool = false, impose: String = "") -> String:
	if not impose.is_empty(): return impose
	var info := identite(id, model)
	var nom := str(info.court) if court and not str(info.court).is_empty() else str(info.nom)
	if nom.is_empty(): nom = str(info.court)
	if nom.is_empty(): nom = "Compétition" if id.is_empty() else ("Club invité" if id == "guest" else id)
	return nom

## Logo de la compétition devant un texte déjà posé, écrit dans sa couleur (rangée pour les conteneurs).
static func rangee(etiquette: Label, id: String, model: Dictionary, nom: String, cote: int) -> HBoxContainer:
	var ligne := HBoxContainer.new()
	ligne.name = nom
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.alignment = BoxContainer.ALIGNMENT_CENTER
	ligne.add_theme_constant_override("separation", roundi(cote * .4))
	var image := TextureRect.new()
	image.name = "CompetitionTagLogo"
	image.texture = logo(id, model)
	image.custom_minimum_size = Vector2(cote, cote)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(image)
	etiquette.add_theme_color_override("font_color", couleur(id, model))
	etiquette.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(etiquette)
	ligne.set_meta("competition_id", id)
	return ligne

## Largeur (unités du gabarit) d'une ligne logo + texte à la taille donnée.
static func largeur(texte_affiche: String, taille: int, poids: int, logo_taille: float, ecart: float) -> float:
	var police := C.font(poids)
	return logo_taille + ecart + police.get_string_size(texte_affiche, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

## Pose la ligne dans `parent`, à `zone` (unités du gabarit). Options : court, texte, taille (21), poids (700),
## logo (côté du logo), pastille, nom_texte (nom du nœud Label), nom (nom du nœud). Rend le conteneur ;
## ses méta : competition_id, couleur, logo_id, connu, largeur (unités), taille_police.
static func build(parent: Node, zone: Rect2, id: String, model: Dictionary, options: Dictionary = {}) -> Control:
	var info := identite(id, model)
	var taille := int(options.get("taille", 21))
	var poids := int(options.get("poids", 700))
	var cote := float(options.get("logo", minf(zone.size.y - 4.0, taille * 1.4)))
	var ecart := roundf(cote * .3)
	var pastille := bool(options.get("pastille", false))
	var marge := 10.0 if pastille else 0.0
	var ecrit := texte(id, model, bool(options.get("court", false)), str(options.get("texte", "")))
	var encre := couleur(id, model)
	if bool(options.get("ajuste", false)):
		# Le conteneur épouse son contenu (pastille ou nom court), borné par la zone donnée.
		zone.size.x = minf(zone.size.x, largeur(ecrit, taille, poids, cote, ecart) + marge * 2.0 + (6.0 if pastille else 2.0))
	var disponible := zone.size.x - cote - ecart - marge * 2.0 - (6.0 if pastille else 0.0)
	# On réduit la police avant de couper par « … ».
	while taille > 14 and C.font(poids).get_string_size(ecrit, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density > disponible:
		taille -= 1
	var conteneur := Control.new()
	conteneur.name = str(options.get("nom", "CompetitionTag_" + str(id).validate_node_name()))
	conteneur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(conteneur)
	D.place(conteneur, zone)
	if pastille:
		var fond := D.rect(conteneur, Rect2(Vector2.ZERO, zone.size), FOND_PASTILLE, int(zone.size.y / 2.0), Color(encre, .33))
		fond.name = "CompetitionTagPastille"
	var x := marge
	var texture := logo(id, model)
	var image: Control
	if texture != null:
		var vignette := TextureRect.new()
		vignette.texture = texture
		vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vignette.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vignette.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image = vignette
	else:
		# Repli neutre : icône trophée, jamais de trou.
		image = C.icon("trophy", int(cote), Charte.IVOIRE_2)
	image.name = "CompetitionTagLogo"
	conteneur.add_child(image)
	D.place(image, Rect2(x, (zone.size.y - cote) / 2.0, cote, cote))
	x += cote + ecart
	var etiquette := D.text(conteneur, x, zone.size.y / 2.0 + taille * .36, ecrit, taille, encre, poids, maxf(10.0, zone.size.x - x - marge))
	etiquette.name = str(options.get("nom_texte", "CompetitionTagName"))
	conteneur.set_meta("competition_id", id)
	conteneur.set_meta("couleur", encre)
	conteneur.set_meta("logo_id", str(info.logo))
	conteneur.set_meta("connu", bool(info.connu))
	conteneur.set_meta("taille_police", taille)
	conteneur.set_meta("largeur", largeur(ecrit, taille, poids, cote, ecart) + marge * 2.0)
	conteneur.tooltip_text = ""
	return conteneur
