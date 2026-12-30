extends RefCounted
## Tableaux de joueurs (choix A de Léo du 28/12/2026, « Effectif prolongé ») : Effectif, Contrats et Recrutement
## partagent ici leur titre, leur rangée d'onglets, leur bande de filtres verte, leurs en-têtes, la hauteur de leurs
## lignes et les cartes de la colonne de gauche. Mesures en unités du gabarit (2248 de large) ; aucun chiffre écrit ici.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Bandeau = preload("res://ui/bandeau_filtres.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")

const LARGEUR := 2248.0
## Titre de page (Anton) et rangée d'onglets juste dessous.
const TITRE := 58
const BASE_TITRE := 64.0
const Y_ONGLETS := 96.0
const HAUT_ONGLET := 44.0
const CORPS_ONGLET := 21
## Bande des filtres : son contour, la ligne de ses commandes, puis l'en-tête des colonnes, dans le même panneau.
const Y_BANDE := 152.0
const Y_FILTRES := 162.0
const HAUT_FILTRE := 42.0
const Y_ENTETE := 216.0
const HAUT_ENTETE := 36.0
const CORPS_ENTETE := 17
## Colonne de gauche (cartes) et tableau à sa droite.
const COLONNE := 470.0
const GOUTTIERE := 24.0
## Lignes de joueurs ; grand écran (1440 de haut et plus) : plus serrées, pour en montrer davantage au lieu de les grossir.
const LIGNE := 34.0
const LIGNE_GRAND := 30.0
const ECART_LIGNE := 2.0
const CORPS_NOM := 20
const CORPS_TEXTE := 19

static func ligne() -> float:
	return C.reach(LIGNE_GRAND if C.density >= 1.0 else LIGNE)

static func titre(parent: Control, texte: String, nom: String) -> Label:
	var t := D.text(parent, 0, BASE_TITRE, texte.to_upper(), TITRE, Charte.IVOIRE, 800, 700)
	t.add_theme_font_override("font", Charte.TITRE_FICHE)
	t.name = nom
	t.tooltip_text = ""
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

static func largeur_titre(texte: String) -> float:
	return (Charte.TITRE_FICHE as Font).get_string_size(texte.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(TITRE))).x / C.density

## Largeur d'un mot dans la police grasse des onglets, des pastilles et des en-têtes.
static func largeur(texte: String, taille: int = CORPS_ONGLET) -> float:
	return (Charte.TITRE_GRAS as Font).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

## À quoi se compare la lettre du Niveau, toujours visible dans la rangée d'onglets, juste au-dessus du tableau : calée à
## droite sur `droite`, sans passer avant `gauche` (phrase courte si la place manque, rien si elle ne tient pas non plus).
static func explication_niveau(parent: Control, model: Dictionary, gauche: float, droite: float, y: float = Y_ONGLETS + HAUT_ONGLET / 2.0) -> Label:
	var phrases: Array[String] = load("res://ui/notation_staff.gd").explication(model)
	var police := C.BODY as Font
	var corps := maxi(C.plancher, C.px(17))
	var mesure := func(t: String) -> float: return police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x / C.density + 6.0
	var texte := phrases[0] if float(mesure.call(phrases[0])) <= droite - gauche else phrases[1]
	if float(mesure.call(texte)) > droite - gauche: return null
	var l := D.text(parent, droite, y + 6.0, texte, 17, Charte.IVOIRE_2, 500, mesure.call(texte), HORIZONTAL_ALIGNMENT_RIGHT, true)
	l.name = "NiveauExplication"
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func anneau() -> StyleBoxFlat:
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 0)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	return focus

## Habille un bouton en onglet de page : police, pilule crème s'il est choisi, contour au clavier.
static func habiller_onglet(bouton: Button, zone: Vector2, choisi: bool, taille: int = CORPS_ONGLET) -> void:
	bouton.add_theme_font_override("font", Charte.TITRE_GRAS if choisi else Charte.TITRE)
	bouton.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(taille)))
	D.tab_state(bouton, zone, choisi, "")
	bouton.icon = null
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var boite := bouton.get_theme_stylebox(etat) as StyleBoxFlat
		if boite == null: continue
		boite.content_margin_left = C.px(8)
		boite.content_margin_right = C.px(8)
	bouton.add_theme_stylebox_override("focus", anneau())

## Case de chiffre en haut à droite de la page : petite légende, chiffre, clic direct.
static func case_chiffre(parent: Control, zone: Rect2, legende: String, valeur: String, couleur: Color, id: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = legende + " : " + valeur
	b.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_CARTE, 0))
	b.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_CARTE, 0))
	b.add_theme_stylebox_override("pressed", C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_CARTE, 0))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE, 0)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus", focus)
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	var l := D.text(b, 18, 29, legende, 17, Charte.IVOIRE_2, 700, zone.size.x - 24)
	l.name = id + "Legende"
	var v := D.text(b, 18, 72, valeur, 38, couleur, 800, zone.size.x - 24)
	v.name = id + "Valeur"
	for t: Label in [l, v]:
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.tooltip_text = ""
	return b

static func largeur_case(legende: String, valeur: String) -> float:
	return maxf(200.0, maxf(largeur(legende, 17), C.font(800).get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(38))).x / C.density) + 44.0)

## Rangée de cases calée à droite. `cases` : [[légende, valeur, couleur, id, action]].
static func cases_chiffres(parent: Control, cases: Array) -> void:
	var x := LARGEUR
	for i in range(cases.size() - 1, -1, -1):
		var c: Array = cases[i]
		var l := largeur_case(str(c[0]), str(c[1]))
		x -= l
		case_chiffre(parent, Rect2(x, 0, l, 86), str(c[0]), str(c[1]), c[2], str(c[3]), c[4])
		x -= 12.0

static func style_champ(fond: Color, bord: Color, gauche: float = 18.0, droite: float = 18.0) -> StyleBoxFlat:
	var s := C.box(fond, bord, Charte.RAYON_PILULE, 0)
	s.content_margin_left = C.px(gauche)
	s.content_margin_right = C.px(droite)
	return s

## Champ de recherche de la bande.
static func habiller_champ(champ: LineEdit, gauche: float = 18.0, droite: float = 18.0) -> void:
	champ.add_theme_font_override("font", C.BODY)
	champ.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(CORPS_TEXTE)))
	champ.add_theme_constant_override("minimum_character_width", 1)
	champ.add_theme_color_override("font_color", Charte.IVOIRE)
	champ.add_theme_color_override("font_placeholder_color", Charte.IVOIRE_2)
	champ.add_theme_stylebox_override("normal", style_champ(Charte.PANNEAU_2, Charte.FILET, gauche, droite))
	champ.add_theme_stylebox_override("focus", style_champ(Charte.PANNEAU_3, Charte.IVOIRE, gauche, droite))

## Menu déroulant de la bande.
static func habiller_menu(menu: OptionButton, marge: float = 18.0) -> void:
	menu.fit_to_longest_item = false
	menu.clip_text = true
	menu.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	menu.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	menu.add_theme_font_override("font", C.BODY)
	menu.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(CORPS_TEXTE)))
	for nom: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: menu.add_theme_color_override(nom, Charte.IVOIRE)
	menu.add_theme_stylebox_override("normal", style_champ(Charte.PANNEAU_2, Charte.FILET, marge, marge))
	for etat: String in ["hover", "pressed"]: menu.add_theme_stylebox_override(etat, style_champ(Charte.PANNEAU_3, Charte.IVOIRE_3, marge, marge))
	menu.add_theme_stylebox_override("focus", style_champ(Charte.PANNEAU_2, Charte.IVOIRE, marge, marge))

## Bouton de la bande : pilule crème quand il est actif, sombre à contour sinon.
static func habiller_puce(b: Button, actif: bool, encre: Color = Charte.IVOIRE, marge: float = 12.0) -> void:
	b.focus_mode = Control.FOCUS_ALL
	b.clip_text = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Charte.TITRE_GRAS)
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(CORPS_ONGLET)))
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(etat, Charte.PANNEAU if actif else encre)
	b.add_theme_color_override("font_disabled_color", Color(encre, .45))
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var fond: Color = Charte.IVOIRE if actif else (Charte.PANNEAU_3 if etat in ["hover", "pressed", "hover_pressed"] else Charte.PANNEAU)
		b.add_theme_stylebox_override(etat, style_champ(fond, Color.TRANSPARENT if actif else Charte.FILET, marge, marge))
	b.add_theme_stylebox_override("focus", anneau())
	b.set_meta("choisi", actif)

static func puce(parent: Control, x: float, y: float, texte: String, id: String, action: Callable, actif: bool = false, encre: Color = Charte.IVOIRE) -> float:
	var b := Button.new()
	b.name = id
	b.text = texte
	b.accessibility_name = texte
	habiller_puce(b, actif, encre)
	b.pressed.connect(action)
	parent.add_child(b)
	var l := largeur(texte) + 34.0
	D.place(b, C.reach_rect(Rect2(x, y, l, HAUT_FILTRE)))
	return l

## Bande verte (filtres puis en-têtes) derrière les commandes, à la largeur du tableau.
static func bande(parent: Control, x: float, l: float, en_plus: float = 0.0) -> Panel:
	return Bandeau.poser(parent, Rect2(x, Y_BANDE, l, Y_ENTETE + HAUT_ENTETE + en_plus - Y_BANDE), HAUT_ENTETE + 4.0)

## Fond sombre commun de la liste, sous les lignes rayées : grand panneau, donc avec l'ombre de la charte.
static func style_liste() -> StyleBoxFlat:
	return Charte.ombrer_droit(C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PETIT, 0))

## Pose ce fond sur une liste déjà placée dans sa page ; la liste rogne ce qui défile, l'ombre passe donc derrière elle.
static func fond_liste(defile: ScrollContainer) -> void:
	defile.add_theme_stylebox_override("panel", style_liste())
	Charte.ombre_derriere(defile)

## Carte de la colonne de gauche : titre Anton, contenu empilé dessous. Rend la pile où ajouter les lignes.
static func carte(parent: Node, texte: String, nom: String) -> VBoxContainer:
	var fond := PanelContainer.new()
	fond.name = nom
	fond.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
	style.content_margin_left = C.px(12)
	style.content_margin_right = C.px(12)
	style.content_margin_top = C.px(8)
	style.content_margin_bottom = C.px(12)
	fond.add_theme_stylebox_override("panel", Charte.ombrer(style, Charte.RAYON_CARTE))
	parent.add_child(fond)
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 0)
	fond.add_child(pile)
	var marge := MarginContainer.new()
	marge.add_theme_constant_override("margin_left", C.px(12))
	pile.add_child(marge)
	var t := Label.new()
	t.name = nom + "Titre"
	t.text = texte.to_upper()
	t.add_theme_font_override("font", Charte.TITRE_FICHE)
	t.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(32)))
	t.add_theme_color_override("font_color", Charte.IVOIRE)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.add_child(t)
	return pile

## Une ligne de carte : mot, barre facultative (`part` de 0 à 1), valeur. Sans action : simple lecture, pas un bouton.
static func ligne_carte(pile: Node, mot: String, valeur: String, couleur: Color, id: String, action: Callable = Callable(), part: float = -1.0) -> Control:
	var b: Control = Button.new() if action.is_valid() else Control.new()
	b.name = id
	b.custom_minimum_size.y = C.px(C.reach(36.0))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.accessibility_name = (mot + " " + valeur).strip_edges()
	if b is Button:
		b.add_theme_stylebox_override("normal", C.box(Color.TRANSPARENT, Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
		for etat: String in ["hover", "pressed"]: b.add_theme_stylebox_override(etat, C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
		var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 0)
		focus.set_border_width_all(2)
		b.add_theme_stylebox_override("focus", focus)
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		(b as Button).pressed.connect(action)
	else: b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Une ligne sur deux légèrement plus claire, comme dans toutes les listes du jeu.
	SurvolLigne.rayer_ligne(b, pile.get_children().filter(func(n: Node) -> bool: return n.has_meta("mot")).size())
	pile.add_child(b)
	var rang := HBoxContainer.new()
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_theme_constant_override("separation", C.px(12))
	b.add_child(rang)
	rang.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rang.offset_left = C.px(12)
	rang.offset_right = -C.px(12)
	var m := Label.new()
	m.name = id + "Mot"
	m.text = mot
	m.add_theme_font_override("font", C.BODY)
	m.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(CORPS_NOM)))
	m.add_theme_color_override("font_color", Charte.IVOIRE_2)
	m.clip_text = true
	m.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_child(m)
	if part >= 0.0:
		var barre := ProgressBar.new()
		barre.name = id + "Barre"
		barre.custom_minimum_size = Vector2(C.px(110), C.px(8))
		barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		barre.max_value = 1.0
		barre.step = 0.001
		barre.value = part
		barre.show_percentage = false
		barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		barre.add_theme_stylebox_override("background", C.box(Charte.PANNEAU_3, Color.TRANSPARENT, 4, 0))
		barre.add_theme_stylebox_override("fill", C.box(couleur, Color.TRANSPARENT, 4, 0))
		rang.add_child(barre)
	var v := Label.new()
	v.name = id + "Valeur"
	v.text = valeur
	v.add_theme_font_override("font", Charte.TITRE_GRAS)
	v.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(24)))
	v.add_theme_color_override("font_color", couleur)
	if part >= 0.0:
		# Barres d'une même carte : même début, même fin, quel que soit le chiffre.
		v.custom_minimum_size.x = C.px(58)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_child(v)
	b.set_meta("mot", m)
	b.set_meta("valeur", v)
	return b
