extends RefCounted
## Briques dessinées communes à la Base des joueurs et aux Recherches (maquettes du 16/12/2026). Unités du gabarit
## (2248 de large) comme partout dans immersive08.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Esp = preload("res://ui/espacements.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")

const ORANGE := Color("ffb257")
const VERT := Color("7fd08a")

static func texte(parent: Node, x: float, base: float, valeur: String, taille: int, couleur: Color = Charte.IVOIRE, gras: int = 700, largeur: float = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, base, valeur, taille, couleur, gras, largeur, align)
	l.tooltip_text = ""
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func largeur(valeur: String, taille: int) -> float:
	return Kit.largeur(valeur, taille)

## Bouton en pilule. `plein` : fond ivoire (choisi ou action principale, jamais doré). La cible garde 24 px affichés au
## moins (C.reach) autour de `zone`.
static func pilule(parent: Node, zone: Rect2, libelle: String, id: String, action: Callable, plein: bool = false, taille: int = 25, fond: Color = Charte.PANNEAU_2, encre: Color = Charte.IVOIRE, bord: Color = Color.TRANSPARENT) -> Button:
	var b := Button.new()
	b.name = id
	b.text = libelle
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = libelle
	b.clip_text = true
	b.add_theme_font_override("font", Charte.TITRE_GRAS)
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(taille)))
	var couleur_texte := Charte.PANNEAU if plein else encre
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(etat, couleur_texte)
	b.add_theme_color_override("font_disabled_color", Color(encre, .45))
	var base: Color = Charte.IVOIRE if plein else fond
	for etat: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var boite := C.box(base.lerp(Color.WHITE, .08) if etat in ["hover", "pressed", "hover_pressed"] else base, bord, Charte.RAYON_PILULE, 0)
		boite.content_margin_left = C.px(6)
		boite.content_margin_right = C.px(6)
		b.add_theme_stylebox_override(etat, boite)
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 0)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	b.add_theme_stylebox_override("focus", focus)
	b.set_meta("choisi", plein)
	b.pressed.connect(action)
	parent.add_child(b)
	var h := C.reach(zone.size.y)
	D.place(b, Rect2(zone.position.x, zone.position.y - (h - zone.size.y) / 2.0, zone.size.x, h))
	return b

## Rangée de pilules qui passe à la ligne. `choix` : [[libelle, id, actif, action]]. Rend le bas de la dernière rangée.
static func rangee(parent: Node, x: float, y: float, large: float, choix: Array, taille: int = 25, h: float = 56.0) -> float:
	var haut := C.reach(h)
	var cx := x
	var cy := y
	for c: Array in choix:
		var l := maxf(haut, largeur(str(c[0]), taille) + 32.0)
		if cx + l > x + large and cx > x:
			cx = x
			cy += haut + Esp.LIGNE
		pilule(parent, Rect2(cx, cy, l, haut), str(c[0]), str(c[1]), c[3], bool(c[2]), taille, Charte.PANNEAU_3)
		cx += l + Esp.LIGNE
	return cy + haut

static func intertitre(parent: Node, x: float, base: float, valeur: String) -> Label:
	return texte(parent, x, base, valeur.to_upper(), 23, Charte.IVOIRE_2, 800)

## Bouton transparent qui couvre une ligne (survol discret, focus = contour ivoire).
static func zone_ligne(parent: Node, zone: Rect2, id: String, libelle: String, action: Callable, fond: Color = Color.TRANSPARENT, rayon: int = 10) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = libelle
	b.add_theme_stylebox_override("normal", C.box(fond, Color.TRANSPARENT, rayon, 0))
	b.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_3, Color.TRANSPARENT, rayon, 0))
	b.add_theme_stylebox_override("pressed", C.box(Charte.PANNEAU_3, Color.TRANSPARENT, rayon, 0))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, rayon, 0)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus", focus)
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	return b

## Liste déroulante aux couleurs du jeu. `valeurs` : [[id, libellé]] ; `choisie` : id courant.
static func deroulante(parent: Node, zone: Rect2, id: String, valeurs: Array, choisie: String, action: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.name = id
	o.focus_mode = Control.FOCUS_ALL
	o.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	o.fit_to_longest_item = false
	o.clip_text = true
	o.add_theme_font_override("font", Charte.TITRE_GRAS)
	o.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(27)))
	for etat: String in ["normal", "hover", "pressed", "disabled"]:
		var boite := C.box(Charte.PANNEAU_2 if etat == "normal" else Charte.PANNEAU_3, Charte.FILET, 14, 0)
		boite.content_margin_left = C.px(18)
		boite.content_margin_right = C.px(18)
		o.add_theme_stylebox_override(etat, boite)
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, 14, 0)
	focus.set_border_width_all(2)
	o.add_theme_stylebox_override("focus", focus)
	var menu := o.get_popup()
	menu.add_theme_font_override("font", Charte.TITRE)
	menu.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(26)))
	menu.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU_2, Charte.FILET, 12, C.px(8)))
	menu.max_size = Vector2i(4000, maxi(240, C.px(700)))
	for i in valeurs.size():
		o.add_item(str(valeurs[i][1]), i)
		if str(valeurs[i][0]) == choisie: o.select(i)
	o.item_selected.connect(func(i: int): action.call(str(valeurs[i][0])))
	parent.add_child(o)
	var h := C.reach(zone.size.y)
	D.place(o, Rect2(zone.position.x, zone.position.y - (h - zone.size.y) / 2.0, zone.size.x, h))
	return o
