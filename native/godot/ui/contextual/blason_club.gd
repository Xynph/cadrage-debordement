extends RefCounted
## Blason d'un club sur les écrans du match (direct et après-match) : logo du pack d'identité, sinon l'écusson dessiné aux
## couleurs et initiales du club, dans une case de `largeur` px ; drapeau d'une nation pour un match de sélection.
const S = preload("res://ui/contextual/skin.gd")
const Charte = preload("res://ui/charte.gd")

## `initiales` faux : écusson aux seules couleurs (petite taille, le nom ou le sigle étant écrit à côté).
static func creer(club: Dictionary, largeur: int, initiales: bool = true) -> Control:
	var logo: Texture2D = S.G.Base._pack_texture(str(S.G.identity(club).get("logoPath", club.get("logoPath", ""))))
	if logo != null:
		var image := TextureRect.new()
		image.texture = logo
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2.ONE * largeur
		image.set_meta("logo_pack", true)
		return image
	# L'image de l'écusson dessiné a une marge transparente (forme ≈ 65 % du cadre) : dessinée à 150 % dans une case
	# de 44 px, la forme fait ≈ 44 px (taille choisie sur la planche) sans grandir le bandeau ni serrer les noms.
	# Un blason créé (clé `blason`) remplit déjà son cadre : agrandi, il déborderait du bandeau.
	var dessin_taille := largeur if S.G.identity(club).get("blason") is Dictionary else roundi(largeur * 1.5)
	var seuil := 11.0 if initiales else 1.0e9
	var dessin: Control = load("res://ui/tenue_club.gd").ecusson(club, dessin_taille, seuil)
	if dessin == null: dessin = S.G.crest(club, dessin_taille, seuil)
	dessin.custom_minimum_size = Vector2.ONE * dessin_taille
	dessin.size = Vector2.ONE * dessin_taille
	dessin.position = Vector2.ONE * float(largeur - dessin_taille) / 2.0
	var ecusson := Control.new()
	ecusson.custom_minimum_size = Vector2.ONE * largeur
	# Drapeau (sélection) : il remplit sa largeur, sans marge transparente ; la case prend sa largeur pour que le nom
	# garde son écart des deux côtés.
	if not str(club.get("flagCode", "")).is_empty():
		ecusson.custom_minimum_size.x = dessin_taille
		dessin.position.x = 0.0
	ecusson.add_child(dessin)
	# Initiales jamais masquées (l'écusson les cache sous 11 px) et toujours lues : ivoire, contour sombre.
	for lettres in dessin.find_children("*", "Label", true, false):
		var etiquette := lettres as Label
		etiquette.add_theme_font_size_override("font_size", maxi(11, roundi(dessin_taille * 0.22)))
		etiquette.add_theme_color_override("font_color", Charte.IVOIRE)
		etiquette.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.07, 0.95))
		etiquette.add_theme_constant_override("outline_size", maxi(3, roundi(dessin_taille * 0.07)))
	return ecusson
