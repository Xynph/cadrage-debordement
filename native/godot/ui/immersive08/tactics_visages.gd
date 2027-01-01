extends RefCounted
## Petites pièces des cartes de joueurs (Tireurs et lanceur, Rotation première ligne, Suivi, Vestiaire) : maillot numéroté,
## étiquette, texte qui se réduit. Dessin seul, aucune lecture du modèle hors de l'habillage du club.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const B = preload("res://ui/immersive08/recrutement_briques.gd")
const G = preload("res://ui/game_skin.gd")
const Tenue = preload("res://ui/tenue_club.gd")

## Maillot du club, numéro par-dessus.
static func maillot(model: Dictionary, parent: Control, zone: Rect2, numero: int) -> void:
	var image: TextureRect = Tenue.maillot(G.identity(model.get("club", {})))
	if image == null: D.rect(parent, zone.grow(-zone.size.x * .12), Charte.VERT_FRANC, 999)
	else:
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		parent.add_child(image)
		D.place(image, zone)
	var taille := int(zone.size.x * .36)
	var chiffre := B.texte(parent, zone.get_center().x, zone.get_center().y + taille * .42, str(numero), taille, Color.WHITE, 800, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	chiffre.add_theme_color_override("font_outline_color", Color(0, 0, 0, .85))
	chiffre.add_theme_constant_override("outline_size", maxi(3, C.px(8)))

## Étiquette en pilule ; rend sa largeur.
static func etiquette(parent: Control, x: float, y: float, mot: String, couleur: Color) -> float:
	var large := B.largeur(mot, 24) + 36.0
	var fond := D.rect(parent, Rect2(x, y, large, 42), Charte.PANNEAU_3.lerp(couleur, .16), 21)
	B.texte(fond, large / 2.0, 30, mot, 24, couleur, 700, large, HORIZONTAL_ALIGNMENT_CENTER)
	return large

## Texte trop long : la police se réduit jusqu'au plancher commun plutôt que de couper le nom.
static func serrer(label: Label) -> Label:
	var police := label.get_theme_font("font")
	var taille := label.get_theme_font_size("font_size")
	var depart := taille
	while taille > C.plancher and police.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > label.size.x: taille -= 1
	if taille == depart: return label
	var bas := label.position.y + police.get_ascent(depart)
	label.add_theme_font_size_override("font_size", taille)
	label.position.y = bas - police.get_ascent(taille)
	return label
