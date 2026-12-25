extends RefCounted
## Lecteur de musique de l'interface (liste de lecture partagée, audio/music_deck.gd) : titre de la piste, précédent,
## lecture/pause, suivant, volume. Aucune phrase : des pictogrammes seulement. Forme retenue par Léo (20/12/2026) : le bloc « dock »,
## au pied du menu gauche, juste au-dessus de Carrière / Réglages / Sauvegarder (ui/immersive08/shell_rail.gd).
## Charte : fonds PANNEAU, texte crème/gris-vert, doré pour le seul détail de la piste en cours (jamais en aplat).
const C = preload("res://ui/charte.gd")
const Comp = preload("res://ui/immersive08/components.gd")

## Pictogramme dessiné (pas de police d'icônes) : "note", "lecture", "pause", "suivant", "precedent", "volume".
class Icone extends Control:
	var forme := "note"
	var couleur := Color.WHITE
	func _init(f: String, c: Color) -> void:
		forme = f
		couleur = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var m := minf(w, h)
		var o := Vector2((w - m) / 2.0, (h - m) / 2.0)
		match forme:
			"filet":
				draw_rect(Rect2(Vector2.ZERO, size), couleur)
			"lecture":
				draw_colored_polygon(PackedVector2Array([o + Vector2(m * .3, m * .2), o + Vector2(m * .3, m * .8), o + Vector2(m * .8, m * .5)]), couleur)
			"pause":
				draw_rect(Rect2(o + Vector2(m * .27, m * .2), Vector2(m * .16, m * .6)), couleur)
				draw_rect(Rect2(o + Vector2(m * .57, m * .2), Vector2(m * .16, m * .6)), couleur)
			"suivant":
				draw_colored_polygon(PackedVector2Array([o + Vector2(m * .2, m * .25), o + Vector2(m * .2, m * .75), o + Vector2(m * .62, m * .5)]), couleur)
				draw_rect(Rect2(o + Vector2(m * .66, m * .25), Vector2(m * .13, m * .5)), couleur)
			"precedent":
				draw_colored_polygon(PackedVector2Array([o + Vector2(m * .8, m * .25), o + Vector2(m * .8, m * .75), o + Vector2(m * .38, m * .5)]), couleur)
				draw_rect(Rect2(o + Vector2(m * .21, m * .25), Vector2(m * .13, m * .5)), couleur)
			"volume":
				draw_colored_polygon(PackedVector2Array([o + Vector2(m * .15, m * .4), o + Vector2(m * .35, m * .4), o + Vector2(m * .55, m * .22), o + Vector2(m * .55, m * .78), o + Vector2(m * .35, m * .6), o + Vector2(m * .15, m * .6)]), couleur)
				draw_arc(o + Vector2(m * .55, m * .5), m * .2, -0.9, 0.9, 12, couleur, maxf(1.0, m * .07))
				draw_arc(o + Vector2(m * .55, m * .5), m * .34, -0.9, 0.9, 12, couleur, maxf(1.0, m * .07))
			_:
				draw_circle(o + Vector2(m * .36, m * .72), m * .15, couleur)
				draw_rect(Rect2(o + Vector2(m * .46, m * .2), Vector2(m * .07, m * .52)), couleur)
				draw_colored_polygon(PackedVector2Array([o + Vector2(m * .46, m * .2), o + Vector2(m * .78, m * .38), o + Vector2(m * .78, m * .5), o + Vector2(m * .46, m * .34)]), couleur)

## Une commande : bouton plat carré, pictogramme au centre.
static func _bouton(nom: String, forme: String, cote: float, couleur: Color, fond: Color = Color.TRANSPARENT) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.custom_minimum_size = Vector2(cote, cote)
	bouton.accessibility_name = nom
	for etat in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = fond if etat == "normal" else (C.PANNEAU_2 if fond.a == 0.0 else fond.lightened(.12))
		if etat == "focus":
			style.bg_color = Color.TRANSPARENT
			style.set_border_width_all(2)
			style.border_color = C.DORE
		style.set_corner_radius_all(int(cote / 2.0) if fond.a > 0.0 else 6)
		bouton.add_theme_stylebox_override(etat, style)
	var icone := Icone.new(forme, couleur)
	icone.set_anchors_preset(Control.PRESET_FULL_RECT)
	icone.name = "Icone"
	bouton.add_child(icone)
	return bouton

static func _pastille_curseur(rayon: int, couleur: Color) -> Texture2D:
	var image := Image.create(rayon * 2, rayon * 2, false, Image.FORMAT_RGBA8)
	for x in rayon * 2:
		for y in rayon * 2:
			var d := Vector2(x + .5 - rayon, y + .5 - rayon).length()
			image.set_pixel(x, y, Color(couleur, clampf(rayon - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)

## Zone cliquable haute de 28 px (clic direct n'importe où sur le rail), rail dessiné fin.
static func _curseur(largeur: float, epaisseur: int) -> HSlider:
	var curseur := HSlider.new()
	curseur.name = "LecteurVolume"
	curseur.min_value = 0
	curseur.max_value = 100
	curseur.step = 1
	curseur.custom_minimum_size = Vector2(largeur, 28)
	curseur.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rail := StyleBoxFlat.new()
	rail.bg_color = C.PANNEAU_3
	rail.set_corner_radius_all(epaisseur)
	rail.content_margin_top = epaisseur / 2.0
	rail.content_margin_bottom = epaisseur / 2.0
	var rempli := rail.duplicate() as StyleBoxFlat
	rempli.bg_color = C.CREME
	curseur.add_theme_stylebox_override("slider", rail)
	curseur.add_theme_stylebox_override("grabber_area", rempli)
	curseur.add_theme_stylebox_override("grabber_area_highlight", rempli)
	var pastille := _pastille_curseur(6, C.CREME)
	curseur.add_theme_icon_override("grabber", pastille)
	curseur.add_theme_icon_override("grabber_highlight", pastille)
	curseur.add_theme_icon_override("grabber_disabled", pastille)
	return curseur

static func _titre(taille: int) -> Label:
	var titre := Label.new()
	titre.name = "LecteurTitre"
	titre.add_theme_font_override("font", C.TEXTE)
	titre.add_theme_font_size_override("font_size", maxi(13, taille))
	titre.add_theme_color_override("font_color", C.CREME)
	titre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titre.clip_text = true
	return titre

## Hauteur du bloc, en unités de référence du rail (réservée par le rail : le groupe central défile au-dessus, jamais dessous).
const HAUTEUR_REF := 150.0

static func disponible(app: Control) -> bool:
	return is_instance_valid(app.get("soundscape")) and bool(app.get("soundscape_ready")) and app.soundscape.has_method("music")

const CORPS_TITRE_MIN := 12   ## les écrans exigent des textes d'au moins 12 px à 1280 (godot-calendrier-mutations)

## Le titre tient toujours en entier : la police descend (jamais sous CORPS_TITRE_MIN) jusqu'à ce que le titre le plus long de la
## liste tienne dans la largeur disponible, puis remonte à son corps d'origine quand la place revient. Aucun point de suspension.
static func ajuster_titre(titre: Label) -> void:
	if titre.size.x < 4.0: return
	var base: int = int(titre.get_meta("corps_base", titre.get_theme_font_size("font_size")))
	titre.set_meta("corps_base", base)
	var police: Font = titre.get_theme_font("font")
	# Plancher en pixels RÉELS : la coque réduit parfois le gabarit de quelques pour cent (0,977 à 1280 × 720), son plancher
	# (shell_outils._coque_floor) monte alors à 13 pour que le texte rendu reste à 12 px au moins.
	var plancher := maxi(CORPS_TITRE_MIN, int(load("res://ui/immersive08/shell_outils.gd")._coque_floor))
	var corps := maxi(base, plancher)
	while corps > plancher and police.get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > titre.size.x - 1.0: corps -= 1
	if corps != titre.get_theme_font_size("font_size"): titre.add_theme_font_size_override("font_size", corps)

## Le bloc vivant : suit la piste, la pause et le volume ; se détache des signaux en quittant l'arbre (le rail est reconstruit à chaque rendu).
class Bloc extends PanelContainer:
	var deck: Node
	var preferences: RefCounted
	var titre: Label
	var lecture: Button
	var curseur: HSlider
	var ajuster: Callable   ## ajuster_titre du script (une classe interne ne voit pas les fonctions de son script)
	func rafraichir() -> void:
		var piste: Dictionary = deck.current()
		titre.text = str(piste.title) if not str(piste.title).is_empty() else "—"
		if ajuster.is_valid(): ajuster.call(titre)
		var icone := lecture.get_node("Icone") as Icone
		icone.forme = "lecture" if deck.is_paused() else "pause"
		icone.queue_redraw()
		curseur.set_value_no_signal(preferences.get_value("music_volume"))
	func _ready() -> void:
		deck.state_changed.connect(rafraichir)
		preferences.changed.connect(rafraichir)
		rafraichir()
	func _exit_tree() -> void:
		if is_instance_valid(deck) and deck.state_changed.is_connected(rafraichir): deck.state_changed.disconnect(rafraichir)
		if preferences != null and preferences.changed.is_connected(rafraichir): preferences.changed.disconnect(rafraichir)

## Construit le bloc. `echelle` : 1.0 à 1080 px de haut.
static func construire(app: Control, echelle: float = 1.0) -> PanelContainer:
	var audio: Node = app.soundscape
	var s := maxf(echelle, 0.8)
	var panneau := Bloc.new()
	panneau.deck = audio.music()
	panneau.preferences = audio.preferences
	panneau.name = "LecteurMusique"
	var fond := StyleBoxFlat.new()
	fond.bg_color = C.PANNEAU
	fond.set_corner_radius_all(int(12 * s))
	fond.content_margin_left = 12 * s
	fond.content_margin_right = 12 * s
	fond.content_margin_top = 8 * s
	fond.content_margin_bottom = 6 * s
	panneau.add_theme_stylebox_override("panel", C.ombrer(fond, 12.0))
	var cote := 30.0 * s
	var note := Icone.new("note", C.IVOIRE_2)
	note.name = "LecteurNote"
	note.custom_minimum_size = Vector2(16 * s, 16 * s)
	var titre := _titre(int(15 * s))
	var precedent := _bouton("LecteurPrecedent", "precedent", cote, C.IVOIRE_2)
	var lecture := _bouton("LecteurLecture", "pause", cote + 4 * s, C.ARDOISE, C.CREME)
	var suivant := _bouton("LecteurSuivant", "suivant", cote, C.IVOIRE_2)
	# Largeur minimale seulement : le volume prend toute la place restante. 70 élargissait le bloc au-delà du menu à 1280×720
	# (cibles gardées à 80 %, menu à 67 %).
	var curseur := _curseur(44 * s, int(4 * s))
	panneau.titre = titre
	panneau.ajuster = ajuster_titre
	titre.resized.connect(ajuster_titre.bind(titre))
	panneau.lecture = lecture
	panneau.curseur = curseur
	var deck: Node = panneau.deck
	var preferences: RefCounted = panneau.preferences
	precedent.pressed.connect(deck.previous)
	suivant.pressed.connect(deck.next)
	lecture.pressed.connect(deck.toggle_pause)
	curseur.value_changed.connect(func(v: float): preferences.set_value("music_volume", int(v)))
	# Détail doré : filet fin sous le titre (pas d'aplat doré : Continuer reste seul).
	var filet := Icone.new("filet", C.GRIS_VERT)
	filet.name = "LecteurFilet"
	filet.custom_minimum_size = Vector2(28 * s, 2)
	filet.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", int(2 * s))
	panneau.add_child(colonne)
	var haut := HBoxContainer.new()
	haut.add_theme_constant_override("separation", int(6 * s))
	haut.add_child(note)
	haut.add_child(titre)
	colonne.add_child(haut)
	colonne.add_child(filet)
	var bas := HBoxContainer.new()
	bas.add_theme_constant_override("separation", int(2 * s))
	bas.add_child(precedent)
	bas.add_child(lecture)
	bas.add_child(suivant)
	var espace := Control.new()
	espace.custom_minimum_size.x = 4 * s
	bas.add_child(espace)
	curseur.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bas.add_child(curseur)
	colonne.add_child(bas)
	return panneau

## Ajoute le bloc au rail, au-dessus du pied (Carrière, Réglages, Sauvegarder) : ancré en bas, jamais sur le groupe central.
static func ajouter(rail: Control, app: Control, hauteur_pied: float) -> void:
	if not disponible(app): return
	var bloc := construire(app, Comp.density * 4.0 / 3.0)
	rail.add_child(bloc)
	bloc.anchor_left = 0.0
	bloc.anchor_right = 1.0
	bloc.anchor_top = 1.0
	bloc.anchor_bottom = 1.0
	bloc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bloc.offset_left = Comp.px(12.0)
	bloc.offset_right = -Comp.px(12.0)
	# Au moins l'ombre du bloc au-dessus du filet du pied (petites fenêtres : 3 px pour une ombre de 4).
	bloc.offset_bottom = -hauteur_pied - maxi(Comp.px(6.0), C.OMBRE_TAILLE + 1)
	bloc.offset_top = bloc.offset_bottom - 1.0
