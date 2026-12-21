extends RefCounted
## Barre de pause du match (choix C de Léo, 08/12/2026, maquette revue-nuit-20261208 menu-match) : « PAUSE » en grand
## au centre, gros boutons à icône en bas, fond anthracite satiné des fenêtres du match. Briques seules : le menu
## (live_view_menu.gd) décide des boutons et de leurs actions ; `_placer_menu` (live_view_outils.gd) les pose.

const Charte = preload("res://ui/charte.gd")
const Satin = preload("res://ui/contextual/match_menu_joueur.gd")

## Largeur de la barre à l'échelle 1 (sept boutons, marges comprises) : au-delà de l'écran, l'échelle baisse.
const LARGEUR := 1240.0
const LARGE := 200.0
const ETROIT := 150.0
const HAUTEUR := 128.0
const ECART := 12.0
const CASE_SURVOL := Color("464e54")
const CASE_PRESSE := Color("30363a")
const CASE_ROUGE := Color("43363a")
const CASE_ROUGE_SURVOL := Color("54434a")

## Échelle de la barre : celle du direct, réduite si la barre dépasserait l'écran (1280 et moins).
static func echelle(echelle_vue: float, largeur_ecran: float, marge: float) -> float:
	return minf(echelle_vue, maxf(0.4, (largeur_ecran - 2.0 * marge) / LARGEUR))

## Cadre de la barre : anthracite satiné, comme les autres fenêtres du match.
static func cadre(e: float) -> StyleBox:
	var style := Satin.style_satin(true)
	style.set_content_margin_all(roundf(14 * e))
	return style

static func _case(fond: Color, e: float, bord: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	# Coins concentriques : rayon du cadre (RAYON_PANNEAU) moins sa marge (14 × échelle).
	s.set_corner_radius_all(roundi(Charte.rayon_interieur(Charte.RAYON_PANNEAU, 14.0 * e)))
	s.anti_aliasing = true
	if bord.a > 0.0:
		s.border_color = bord
		s.set_border_width_all(maxi(2, roundi(2 * e)))
		s.set_expand_margin_all(2)
	return s

static func _texte(texte: String, police: Font, taille: int, couleur: Color) -> Label:
	var l := Label.new()
	l.text = texte
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", police)
	l.add_theme_font_size_override("font_size", maxi(12, taille))
	l.add_theme_color_override("font_color", couleur)
	return l

## Gros bouton de la barre : icône, mot en capitales, petite ligne dessous (touche, état). `sorte` : « or » (action
## principale), « rouge » (Quitter) ou vide. `sous` : un texte, ou un Control déjà construit (réglage de la vitesse).
static func bouton(nom: String, libelle: String, sous: Variant, forme: String, sorte: String, e: float, action: Callable) -> Button:
	var b := Button.new()
	b.name = nom
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("contextual_enabled", true)
	b.accessibility_name = libelle
	b.pressed.connect(action)
	b.custom_minimum_size = Vector2(roundf((LARGE if sorte == "or" else ETROIT) * e), roundf(HAUTEUR * e))
	var fond := Charte.OR if sorte == "or" else (CASE_ROUGE if sorte == "rouge" else Satin.PAL.case)
	var survol := Charte.OR_VIF if sorte == "or" else (CASE_ROUGE_SURVOL if sorte == "rouge" else CASE_SURVOL)
	var encre := Charte.ENCRE if sorte == "or" else (Charte.ROUGE if sorte == "rouge" else Charte.IVOIRE)
	var anneau := Charte.IVOIRE if sorte == "or" else Charte.OR
	b.add_theme_stylebox_override("normal", _case(fond, e))
	b.add_theme_stylebox_override("hover", _case(survol, e))
	b.add_theme_stylebox_override("pressed", _case(fond.darkened(0.12) if sorte == "or" else CASE_PRESSE, e))
	b.add_theme_stylebox_override("focus", _case(survol, e, anneau))
	b.add_theme_stylebox_override("disabled", _case(Color(fond, 0.45), e))
	var pile := VBoxContainer.new()
	pile.name = "Pile"
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.alignment = BoxContainer.ALIGNMENT_CENTER
	pile.add_theme_constant_override("separation", roundi(6 * e))
	pile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pile.offset_left = roundf(6 * e)
	pile.offset_right = -roundf(6 * e)
	b.add_child(pile)
	var icone := Icone.new()
	icone.name = "Icone"
	icone.forme = forme
	icone.couleur = encre if sorte != "" else _teinte(forme)
	icone.custom_minimum_size = Vector2.ONE * roundf(34 * e)
	icone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icone.source = b
	pile.add_child(icone)
	var mot := _texte(libelle.to_upper(), Charte.TITRE_GRAS, roundi(21 * e), encre)
	mot.name = "Libelle"
	pile.add_child(mot)
	if sous is Control:
		(sous as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pile.add_child(sous)
	elif not str(sous).is_empty():
		var ligne := _texte(str(sous), Charte.TEXTE, roundi(12 * e), Color(encre, 0.72) if sorte != "" else Charte.IVOIRE_2)
		ligne.name = "Precision"
		ligne.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ligne.custom_minimum_size.x = b.custom_minimum_size.x - roundf(14 * e)
		pile.add_child(ligne)
	b.draw.connect(icone.queue_redraw)
	return b

## Couleur de l'icône d'un bouton ordinaire (une couleur franche par action, comme la maquette).
static func _teinte(forme: String) -> Color:
	match forme:
		"equipe": return Charte.MORAL
		"consignes": return Charte.CONDITION
		"cris": return Charte.INTENSIF
		"vitesse": return Charte.REPOS
		"croix": return Charte.IVOIRE_2
	return Charte.IVOIRE_2

## Ligne de réglage de la vitesse sous le mot : ◂ valeur ▸ (deux zones distinctes ; le bouton avance d'un cran).
static func reglage_vitesse(valeur: String, e: float, changer: Callable) -> HBoxContainer:
	var rangee := HBoxContainer.new()
	rangee.name = "Droite"
	rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	rangee.add_theme_constant_override("separation", roundi(2 * e))
	for sens: int in [-1, 1]:
		var fleche := Button.new()
		fleche.name = "MatchMenuVitesseMoins" if sens < 0 else "MatchMenuVitessePlus"
		fleche.text = "◂" if sens < 0 else "▸"
		fleche.focus_mode = Control.FOCUS_NONE
		fleche.flat = true
		fleche.tooltip_text = "Plus lent" if sens < 0 else "Plus rapide"
		fleche.set_meta("contextual_enabled", true)
		fleche.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		fleche.pressed.connect(changer.bind(sens))
		fleche.add_theme_font_override("font", Charte.texte_moyen())
		fleche.add_theme_font_size_override("font_size", maxi(12, roundi(15 * e)))
		for cle in ["font_color", "font_focus_color"]: fleche.add_theme_color_override(cle, Charte.REPOS)
		for cle in ["font_hover_color", "font_pressed_color"]: fleche.add_theme_color_override(cle, Charte.IVOIRE)
		for etat in ["normal", "hover", "pressed", "focus"]: fleche.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
		fleche.custom_minimum_size = Vector2(roundf(22 * e), roundf(22 * e))
		if sens > 0:
			var texte := _texte(valeur, Charte.texte_moyen(), roundi(12 * e), Charte.REPOS)
			texte.name = "Valeur"
			rangee.add_child(texte)
		rangee.add_child(fleche)
	return rangee

## Pictogrammes de la barre, dessinés au trait (charte §7.1 : pas de caractère de police, pas de bibliothèque).
class Icone extends Control:
	var forme := ""
	var couleur := Color.WHITE
	var source: BaseButton
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _p(x: float, y: float) -> Vector2:
		return Vector2(x * size.x, y * size.y)
	func _draw() -> void:
		var c := Color(couleur, 0.45) if is_instance_valid(source) and source.disabled else couleur
		var w := maxf(1.5, size.x * .075)
		match forme:
			"reprendre":
				draw_colored_polygon(PackedVector2Array([_p(.28, .16), _p(.84, .5), _p(.28, .84)]), c)
			"equipe":
				draw_arc(_p(.38, .32), size.x * .15, 0.0, TAU, 24, c, w, true)
				draw_arc(_p(.38, .92), size.x * .3, PI, TAU, 24, c, w, true)
				draw_arc(_p(.7, .3), size.x * .12, -PI * .5, PI * .6, 18, c, w, true)
				draw_arc(_p(.72, .88), size.x * .24, -PI * .5, 0.0, 14, c, w, true)
			"consignes":
				var r := Rect2(_p(.2, .1), _p(.6, .8))
				draw_rect(r, c, false, w)
				for y in [.34, .52, .7]: draw_line(_p(.33, y), _p(.67, y), c, w)
			"cris":
				draw_polyline(PackedVector2Array([_p(.14, .4), _p(.3, .4), _p(.62, .16), _p(.62, .84), _p(.3, .6), _p(.14, .6), _p(.14, .4)]), c, w, true)
				draw_line(_p(.76, .36), _p(.88, .28), c, w)
				draw_line(_p(.78, .5), _p(.92, .5), c, w)
				draw_line(_p(.76, .64), _p(.88, .72), c, w)
			"vitesse":
				draw_arc(_p(.5, .64), size.x * .38, PI * 1.05, PI * 1.95, 28, c, w, true)
				draw_line(_p(.5, .64), _p(.5, .64) + Vector2.from_angle(PI * 1.7) * size.x * .3, c, w)
				draw_circle(_p(.5, .64), w * .9, c)
			"reglages":
				draw_arc(_p(.5, .5), size.x * .17, 0.0, TAU, 24, c, w, true)
				for i in 8:
					var a := TAU * i / 8.0
					draw_line(_p(.5, .5) + Vector2.from_angle(a) * size.x * .28, _p(.5, .5) + Vector2.from_angle(a) * size.x * .44, c, w)
			"quitter":
				draw_arc(_p(.5, .52), size.x * .34, deg_to_rad(-60.0), deg_to_rad(230.0), 32, c, w, true)
				var bout := _p(.5, .52) + Vector2.from_angle(deg_to_rad(-60.0)) * size.x * .34
				draw_line(bout, bout + Vector2(-size.x * .2, -size.y * .04), c, w)
				draw_line(bout, bout + Vector2(size.x * .02, size.y * .2), c, w)
			"coche":
				draw_polyline(PackedVector2Array([_p(.14, .54), _p(.4, .8), _p(.88, .22)]), c, w * 1.2, true)
			"croix":
				draw_line(_p(.2, .2), _p(.8, .8), c, w * 1.2)
				draw_line(_p(.8, .2), _p(.2, .8), c, w * 1.2)
