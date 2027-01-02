extends RefCounted
## Réception : barre du haut de la liste, sobre comme la boîte de Football Manager (Léo, 22/12/2026 : « il faut beaucoup
## moins de catégories »). Trois vues (Tous, Non lus, À traiter), la recherche et le classeur des courriers archivés.
## Le service de chaque courrier se lit à l'étiquette de sa ligne (reception_ligne.gd) ; un favori garde son étoile.
## La recherche porte sur l'expéditeur, l'objet, le texte, le service et le mot « favori », dans la vue ouverte.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const U = preload("res://ui/management_state.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")
const Champs = preload("res://ui/immersive08/champs_charte.gd")
const MARGE := 12.0
const ECART := 8.0

## Pose la barre en haut du panneau de la liste ; rend sa hauteur (unités du gabarit).
static func barre(card: Panel, app: Control, state: Dictionary, actifs: Array) -> float:
	var hauteur := C.reach(42)
	var y := 12.0
	var a_traiter := actifs.filter(func(item: Dictionary): return Reading.status(item, app.model).key != "info").size()
	var non_lus := Canvas.unread(app)
	var x := MARGE
	# [légende, nom, dossier, état]
	for vue: Array in [["Tous", "InboxFolder0", 0, "all"], ["Non lus %d" % non_lus, "InboxFolder1", 1, "all"], ["À traiter %d" % a_traiter, "InboxActivity_todo", 0, "todo"]]:
		var choisie: bool = state.folder == vue[2] and state.activity_filter == vue[3]
		var bouton := _bouton(card, app, state, str(vue[0]), str(vue[1]), int(vue[2]), str(vue[3]), choisie)
		var largeur := C.BOLD.get_string_size(bouton.text, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(19)).x / C.density + 30.0
		_poser(bouton, Rect2(x, y, largeur, hauteur))
		x += largeur + ECART
	# À droite : recherche, puis classeur des archives (seul chemin vers un courrier archivé, pour le relire ou le ressortir).
	# Ouvert, le classeur porte son nom : la vue se nomme elle-même, sans titre ajouté.
	var aux_archives: bool = state.folder == 3
	var large := hauteur
	if aux_archives: large = hauteur + C.BOLD.get_string_size("Archives", HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(19)).x / C.density + 12.0
	var droite := Canvas.LIST_WIDTH - MARGE - large
	var archives := _bouton(card, app, state, "Archives" if aux_archives else "", "InboxFolder3", 3, "all", aux_archives)
	archives.accessibility_name = "Archives %d" % Canvas.messages_archived(app)
	if aux_archives:
		archives.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for look in ["normal", "hover", "pressed", "focus"]: archives.get_theme_stylebox(look).content_margin_left = C.px(hauteur)
	_icone(archives, "folder", aux_archives, hauteur)
	_poser(archives, Rect2(droite, y, large, hauteur))
	var ouverte: bool = state.get("recherche_ouverte", false)
	var loupe := C.button("", func():
		state.recherche_ouverte = not ouverte
		state.recherche = ""
		Canvas._redraw(app, "InboxRechercheBouton" if ouverte else "InboxRecherche"), false, app.accent)
	loupe.name = "InboxRechercheBouton"
	loupe.accessibility_name = "Rechercher dans le courrier"
	_habiller(loupe, ouverte)
	card.add_child(loupe)
	_icone(loupe, "search", ouverte, hauteur)
	_poser(loupe, Rect2(droite - hauteur - ECART, y, hauteur, hauteur))
	y += hauteur + 12.0
	if ouverte:
		var champ := LineEdit.new()
		champ.name = "InboxRecherche"
		champ.placeholder_text = "Rechercher"
		champ.text = str(state.get("recherche", ""))
		champ.clear_button_enabled = true
		Champs.champ(champ)
		champ.add_theme_font_size_override("font_size", C.font_px(19))
		card.add_child(champ)
		_poser(champ, Rect2(MARGE, y, Canvas.LIST_WIDTH - 2.0 * MARGE, hauteur))
		champ.text_changed.connect(func(texte: String):
			state.recherche = texte
			state.scroll = 0
			Canvas._refaire_liste(app))
		champ.gui_input.connect(func(event: InputEvent):
			if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
				champ.accept_event()
				loupe.pressed.emit())
		y += hauteur + 12.0
	D.rect(card, Rect2(0, y - 1, Canvas.LIST_WIDTH, 1), Color(C.LINE, .8)).name = "InboxBarreFilet"
	return y

## Le courrier répond-il à la recherche en cours ? (tous les mots, sans accents ni majuscules)
static func trouve(app: Control, state: Dictionary, message: Dictionary) -> bool:
	var cherche := U.fold(str(state.get("recherche", ""))).strip_edges()
	if cherche.is_empty(): return true
	var favori := " favori conservée étoile" if state.marks.get(message.id, {}).get("favorite", false) else ""
	var texte := U.fold("%s %s %s %s%s" % [Canvas._sender(app, message), message.get("subject", ""), message.text, Canvas._service(message), favori])
	for mot: String in cherche.split(" ", false):
		if not mot in texte: return false
	return true

static func _bouton(card: Panel, app: Control, state: Dictionary, legende: String, nom: String, dossier: int, etat: String, choisi: bool) -> Button:
	var bouton := C.button(legende, func():
		state.folder = dossier
		state.activity_filter = etat
		if etat != "all": state.selected = ""
		state.scroll = 0
		Canvas._redraw(app, nom), false, app.accent)
	bouton.name = nom
	_habiller(bouton, choisi)
	card.add_child(bouton)
	return bouton

## Vue ouverte : aplat crème, texte sombre ; les autres : simple contour, sans couleur de famille.
static func _habiller(bouton: Button, choisi: bool) -> void:
	bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
	bouton.custom_minimum_size = Vector2.ZERO
	bouton.add_theme_font_size_override("font_size", C.font_px(19))
	for look in ["normal", "hover", "pressed", "focus"]:
		var fond: Color = C.IVORY if choisi else C.Charte.PANNEAU_3 if look in ["hover", "pressed"] else Color.TRANSPARENT
		var style := C.box(fond, C.Charte.OR if look == "focus" else Color.TRANSPARENT if choisi else C.Charte.FILET, C.Charte.RAYON_PETIT, 0)
		C.Charte.sans_ombre(style)
		bouton.add_theme_stylebox_override(look, style)
	for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		bouton.add_theme_color_override(cle, C.Charte.PANNEAU if choisi else C.IVORY)

static func _icone(bouton: Button, id: String, choisi: bool, cote: float) -> void:
	var picto := C.icon(id, 22, C.Charte.PANNEAU if choisi else C.IVORY)
	bouton.add_child(picto)
	var marge := (cote - 22.0) / 2.0
	D.place(picto, Rect2(marge, marge, 22, 22))

## Un contrôle construit hors de l'écran mesure sa taille minimale avec la police par défaut : la place est redonnée
## dès qu'il y entre.
static func _poser(controle: Control, zone: Rect2) -> void:
	D.place(controle, zone)
	controle.ready.connect(func(): D.place(controle, zone), CONNECT_ONE_SHOT)
