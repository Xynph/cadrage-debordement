extends RefCounted
## Pastille d'action de la charte (Recrutement, Effectif, Statistiques) : composant commun, sorti de recruitment_socle.gd
## sans changement de rendu. Les recherches gardées (gardees_rangee.gd) s'en servent partout.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")

## Hauteur (unités) d'une pastille d'action : 34, portée à 24 px affichés au moins sous la densité 0,75 (C.reach).
static func hauteur() -> float:
	return C.reach(34.0)

## Largeur (unités) d'une pastille d'action portant ce mot (avec ou sans icône).
static func largeur(texte: String, icone: bool) -> float:
	var mot := C.font(600).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(18)).x / C.density if not texte.is_empty() else 0.0
	return mot + (26.0 if icone else 0.0) + (28.0 if not texte.is_empty() else 16.0)

## Même largeur en mode compact : l'icône y garde 12 px réels, la pastille s'élargit d'autant et le mot reste entier.
static func largeur_compacte(texte: String, icone: bool) -> float:
	var larg := largeur(texte, icone)
	if icone and not texte.is_empty(): larg += maxf(0.0, float(_icone_px(texte, larg, hauteur())) / C.density - 18.0)
	return larg

## Largeur affichée (px) de l'icône en mode compact : 18 unités, jamais sous 12 px ; croix seule : au plus la moitié de la largeur de la pastille.
static func _icone_px(texte: String, larg: float, h: float) -> int:
	var px := maxi(C.plancher, C.px(18))
	if texte.is_empty(): px = mini(px, int(minf(larg * C.density - 6.0, h * C.density - 6.0)))
	return maxi(10, px)

## Pastille d'action (charte du 21/11 : icône + mot court + compteur, pas de lien à flèche) : pilule sans ombre, icône et
## mot à la couleur de la donnée, fond légèrement teinté ; actif = aplat crème avec coche. Le bouton porte `id` (noms lus
## par les tests) et son texte (lu par l'accessibilité). `y` = haut d'une pastille de 34 : sous la densité 0,75, elle
## grandit autour de son centre jusqu'à 24 px affichés. `droite` : `x` est son bord droit.
static func creer(parent: Node, x: float, y: float, texte: String, icone: String, id: String, couleur: Color = Charte.IVOIRE_2, action: Callable = Callable(), actif: bool = false, droite: bool = false, compact: bool = false) -> Button:
	var h := hauteur()
	var avec_icone := actif or not icone.is_empty()
	var larg := largeur_compacte(texte, avec_icone) if compact else largeur(texte, avec_icone)
	var encre: Color = Charte.PANNEAU if actif else couleur
	var neutre: bool = couleur == Charte.IVOIRE or couleur == Charte.IVOIRE_2
	var fond: Color = Charte.IVOIRE if actif else (Charte.PANNEAU_3 if neutre else Charte.PANNEAU_3.lerp(couleur, .16))
	var b := Button.new()
	b.name = id
	b.text = texte
	# `compact` (Effectif, Statistiques) : pastille déjà habillée, le style des anciens écrans (legacy_style.gd) ne la reprend pas,
	# et sa taille ne dépend pas du thème de l'écran. Sans `compact` : rendu d'origine du Recrutement, au pixel près.
	if compact: b.set_meta("immersive_style_applied", true)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_override("font", C.font(700 if actif else 600))
	b.add_theme_font_size_override("font_size", C.font_px(18))
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(etat, encre)
	b.add_theme_color_override("font_disabled_color", Color(encre, .45))
	if avec_icone:
		b.icon = C.icon_texture("check" if actif else icone, encre)
		b.expand_icon = compact
		b.add_theme_constant_override("icon_max_width", _icone_px(texte, larg, h) if compact else C.px(18))
		b.add_theme_constant_override("h_separation", C.px(8))
		b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, .45))
	for etat in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(999)
		s.anti_aliasing = true
		s.content_margin_left = C.px(12 if avec_icone else 14)
		s.content_margin_right = C.px(14)
		if compact:
			s.content_margin_top = 0
			s.content_margin_bottom = 0
			# Croix seule : l'icône est centrée, avec la place de se lire (jamais un trait de 8 px).
			if texte.is_empty() and avec_icone:
				var marge := maxf(0.0, (larg * C.density - float(_icone_px(texte, larg, h))) / 2.0)
				s.content_margin_left = marge
				s.content_margin_right = marge
		s.bg_color = fond
		if etat in ["hover", "pressed"]: s.bg_color = fond.lerp(Charte.IVOIRE, .12) if not actif else Charte.IVOIRE.darkened(.06)
		elif etat == "disabled": s.bg_color = Color(fond, .5)
		# Pastille neutre au repos : contour fin, comme les pastilles de poste (sinon elle se lit comme du texte).
		if neutre and not actif and etat != "focus":
			s.border_color = Charte.IVOIRE_3 if etat in ["hover", "pressed"] else Charte.FILET.lightened(.12)
			s.set_border_width_all(maxi(1, C.px(1)))
		elif etat == "focus":
			s.bg_color = Color.TRANSPARENT
			s.border_color = Charte.IVOIRE
			s.set_border_width_all(maxi(1, C.px(2)))
			s.set_expand_margin_all(2)
		b.add_theme_stylebox_override(etat, s)
	b.accessibility_name = texte + (" · actif" if actif else "")
	if action.is_valid(): b.pressed.connect(action)
	parent.add_child(b)
	var zone := Rect2(x - larg if droite else x, y + 17.0 - h / 2.0, larg, h)
	D.place(b, zone)
	# Entrée dans l'arbre : le thème de l'écran peut relever la taille minimale ; la pastille reprend sa taille.
	if compact: b.tree_entered.connect(func(): D.place.bind(b, zone).call_deferred(), CONNECT_ONE_SHOT)
	return b
