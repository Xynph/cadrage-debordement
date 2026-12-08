extends Control
## Crédits « Générique de film » (maquette credits A, choix de Léo du 07/12/2026) : une page plein cadre où les
## rubriques défilent sur la photo du terrain ; pause, vitesse × 2, saut aux mentions, retour. Aucune fenêtre.
## Texte tenu dans res://legal/credits.json (modifiable sans toucher au code) : « lignes » fait foi ; « paires » ne
## fait que présenter une ligne en deux colonnes avec sa licence en pastille. Une ligne sans paire s'affiche telle quelle.
## Les champs d'éditeur vides ne s'affichent pas ; ils sont à remplir avant une publication commerciale.
## Exemple : `Credits.ouvrir(app)` pose le générique par-dessus la carrière ; Échap ou « Retour » le referme.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const MARQUE = preload("res://branding/rugby-legacy-27-logo.png")
const SOURCE := "res://legal/credits.json"
const NOM := "CreditsPage"
const FOND := Color("050909")
const EDITEUR_LIBELLES := [["nom", "Éditeur"], ["forme", "Forme"], ["adresse", "Adresse"], ["contact", "Contact"], ["directeur_publication", "Directeur de la publication"]]
const REPLI := "Crédits et licences complets dans le dossier Licences du jeu."
## Défilement, en pixels de la maquette 1920 × 1080 par seconde.
const VITESSE := 36.0
## Habillage d'une rubrique, par identifiant « style » du fichier : [couleur, pictogramme].
const RUBRIQUES := {
	"jeu": [Charte.OR, "person"], "moteur": [Charte.MORAL, "code"], "polices": [Charte.CONFIANCE, "lettre"],
	"images": [Charte.REPOS, "cube"], "voix": [Charte.CONDITION, "voix"], "clubs": [Charte.INTENSIF, "shield"],
	"donnees": [Charte.V_DALTONIEN, "lock"], "marques": [Charte.IVOIRE_2, "info"],
}
const LICENCES := {"MIT": Charte.MORAL, "CC0": Charte.CONDITION, "SIL Open Font License 1.1": Charte.CONFIANCE, "Création du jeu": Charte.OR}
const TRAITS := {
	"code": "M8 7l-5 5 5 5M16 7l5 5-5 5M13.5 5l-3 14", "lettre": "M5 20l7-16 7 16M8 14h8",
	"cube": "M12 3l8 4.5v9L12 21l-8-4.5v-9zM4 7.5l8 4.5 8-4.5M12 12v9", "voix": "M9 6a3 3 0 0 1 6 0v5a3 3 0 0 1-6 0zM5 11a7 7 0 0 0 14 0M12 18v3",
	"pause": "M8 5v14M16 5v14", "lecture": "M7 5l12 7-12 7z", "vitesse": "M4 18a8 8 0 1 1 16 0M12 18l4-6", "retour": "M19 12H5M11 6l-6 6 6 6",
}

var retour: Callable
var nom_retour := "CreditsRetour"
var en_lecture := true
var rapide := false
var position_lue := 0.0
var _donnees: Dictionary
var _echelle := 1.0
var _cadre: Control
var _rouleau: VBoxContainer
var _rubriques: Array[Control] = []
var _points: Array[Button] = []
var _bouton_pause: Button
var _bouton_vitesse: Button
var _point_courant := -1

static func load_data() -> Dictionary:
	var file := FileAccess.open(SOURCE, FileAccess.READ)
	if file == null: return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}

## Lignes de l'éditeur réellement renseignées (vide tant que la publication n'est pas préparée).
static func editeur_lines(data: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	var editeur: Variant = data.get("editeur", {})
	if not editeur is Dictionary: return lines
	for pair in EDITEUR_LIBELLES:
		var value := str(editeur.get(pair[0], "")).strip_edges()
		if not value.is_empty(): lines.append("%s : %s" % [pair[1], value])
	return lines

## Par-dessus la carrière (lien « Crédits et licences » de la fiche du club) : le focus revient d'où il vient.
static func ouvrir(app: Control) -> Control:
	var deja := app.get_node_or_null(NOM) as Control
	if deja != null: return deja
	var focus := app.get_viewport().gui_get_focus_owner()
	var page: Control = load("res://ui/credits_view.gd").new()
	page.name = NOM
	page.retour = func():
		page.get_parent().remove_child(page)
		page.queue_free()
		if is_instance_valid(focus) and focus.is_inside_tree() and focus.is_visible_in_tree(): focus.grab_focus()
	if app.user_preferences != null: page.en_lecture = not app.user_preferences.data.reduced_motion
	app.add_child(page)
	PetiteFenetre.enregistrer(page, page.retour)
	PetiteFenetre.rendre_muet(page)
	return page

func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_meta("immersive_style_applied", true)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_donnees = load_data()
	resized.connect(_construire)
	_construire()

func _px(valeur: float) -> int:
	return roundi(valeur * _echelle)

func _police(valeur: float) -> int:
	return maxi(12, _px(valeur))

func _construire() -> void:
	if size.x < 1.0 or size.y < 1.0: return
	var echelle := minf(size.y / 1080.0, size.x / 1920.0)
	if _rouleau != null and is_equal_approx(echelle, _echelle):
		_placer()
		return
	_echelle = echelle
	var focus := get_viewport().gui_get_focus_owner()
	var garder := str(focus.name) if focus != null and is_ancestor_of(focus) else nom_retour
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	_rubriques.clear()
	_points.clear()
	_point_courant = -1
	var nuit := ColorRect.new()
	nuit.color = FOND
	_plein(nuit)
	var photo := C.photo("entry-ground")
	photo.tooltip_text = ""
	_plein(photo)
	var voile := ColorRect.new()
	voile.color = Color(FOND, .82)
	_plein(voile)
	_cadre = Control.new()
	_cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plein(_cadre)
	_rouleau = VBoxContainer.new()
	_rouleau.name = "CreditsRoll"
	_rouleau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rouleau.add_theme_constant_override("separation", _px(54))
	_cadre.add_child(_rouleau)
	_remplir_rouleau()
	_fondu(0.0, .12, 1.0, 0.0)
	_fondu(.8, .905, 0.0, 1.0)
	_commandes()
	_pagination()
	_placer()
	var cible := find_child(garder, true, false) as Control
	if cible != null: cible.grab_focus.call_deferred()

func _plein(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## Bande dégradée : le texte s'efface en haut et sous les commandes (opaque au-delà de `fin`).
func _fondu(debut: float, fin: float, alpha_debut: float, alpha_fin: float) -> void:
	var rampe := Gradient.new()
	rampe.set_color(0, Color(FOND, alpha_debut))
	rampe.set_color(1, Color(FOND, alpha_fin))
	var image := GradientTexture2D.new()
	image.gradient = rampe
	image.fill_to = Vector2.DOWN
	var bande := TextureRect.new()
	bande.texture = image
	bande.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bande)
	bande.anchor_right = 1.0
	bande.anchor_top = debut
	bande.anchor_bottom = fin
	if alpha_fin > .5:
		var socle := ColorRect.new()
		socle.color = FOND
		socle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(socle)
		socle.anchor_right = 1.0
		socle.anchor_top = fin
		socle.anchor_bottom = 1.0

func _texte(contenu: String, police: Font, taille: float, couleur: Color) -> Label:
	var etiquette := Label.new()
	etiquette.text = contenu
	etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etiquette.add_theme_font_override("font", police)
	etiquette.add_theme_font_size_override("font_size", _police(taille))
	etiquette.add_theme_color_override("font_color", couleur)
	return etiquette

## Texte borné à `largeur` : il passe à la ligne au lieu de déborder ou d'être coupé.
func _borne(etiquette: Label, largeur: int) -> Label:
	var mesure := etiquette.get_theme_font("font").get_string_size(etiquette.text, HORIZONTAL_ALIGNMENT_LEFT, -1, etiquette.get_theme_font_size("font_size")).x
	if mesure + 2.0 > largeur:
		etiquette.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		etiquette.custom_minimum_size.x = largeur
	etiquette.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return etiquette

func _boite(pile_separation: float) -> VBoxContainer:
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.add_theme_constant_override("separation", _px(pile_separation))
	_rouleau.add_child(pile)
	return pile

func _ligne(separation: float) -> HBoxContainer:
	var ligne := HBoxContainer.new()
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.alignment = BoxContainer.ALIGNMENT_CENTER
	ligne.add_theme_constant_override("separation", _px(separation))
	return ligne

func _image(texture: Texture2D, taille: Vector2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = taille
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image

static func _trait(id: String, couleur: Color) -> Texture2D:
	if not TRAITS.has(id): return C.icon_texture(id, couleur)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#%s" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>' % [TRAITS[id], couleur.to_html(false)]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK: return null
	return ImageTexture.create_from_image(image)

func _remplir_rouleau() -> void:
	var tete := _boite(10)
	var largeur_logo := _px(380)
	var logo := _image(MARQUE, Vector2(largeur_logo, roundi(largeur_logo * float(MARQUE.get_height()) / maxf(1.0, MARQUE.get_width()))))
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo.accessibility_name = "Rugby Legacy 27"
	tete.add_child(logo)
	var sections: Variant = _donnees.get("sections", [])
	if not sections is Array: sections = []
	for section in sections:
		if section is Dictionary: _rubrique(section)
	var editeur := editeur_lines(_donnees)
	if not editeur.is_empty():
		var paires := {}
		for i in editeur.size():
			var coupe := editeur[i].split(" : ", true, 1)
			paires[str(i)] = [[coupe[0], coupe[1], ""]]
		_rubrique({"titre": "Mentions légales", "style": "marques", "lignes": Array(editeur), "paires": paires})
	if _rubriques.is_empty(): tete.add_child(_paragraphe(REPLI))

func _paragraphe(contenu: String) -> Label:
	var etiquette := _texte(contenu, C.BODY, 19, Charte.IVOIRE)
	etiquette.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiquette.custom_minimum_size.x = _px(940)
	etiquette.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return etiquette

func _rubrique(section: Dictionary) -> void:
	var habillage: Array = RUBRIQUES.get(str(section.get("style", "")), RUBRIQUES.marques)
	var pile := _boite(14)
	pile.name = "CreditsRubrique%d" % _rubriques.size()
	var titre := str(section.get("affiche", section.get("titre", "")))
	pile.set_meta("titre", titre)
	_rubriques.append(pile)
	var entete := _ligne(12)
	entete.add_child(_image(_trait(habillage[1], habillage[0]), Vector2(_px(28), _px(28))))
	entete.add_child(_texte(titre.to_upper(), C.EXTRA_BOLD, 30, habillage[0]))
	pile.add_child(entete)
	var paires: Dictionary = section.get("paires", {})
	var lignes: Array = section.get("lignes", [])
	for i in lignes.size():
		if not paires.has(str(i)):
			pile.add_child(_paragraphe(str(lignes[i])))
			continue
		for paire in paires[str(i)]: pile.add_child(_paire(str(paire[0]), str(paire[1]), str(paire[2])))

func _paire(element: String, detail: String, licence: String) -> Control:
	var ligne := _ligne(0)
	var gauche := _texte(element.to_upper(), C.BOLD, 24, Charte.IVOIRE)
	gauche.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gauche.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gauche.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gauche.custom_minimum_size.x = _px(500)
	ligne.add_child(gauche)
	var milieu := CenterContainer.new()
	milieu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	milieu.custom_minimum_size.x = _px(40)
	var point := Panel.new()
	point.mouse_filter = Control.MOUSE_FILTER_IGNORE
	point.custom_minimum_size = Vector2(maxi(4, _px(6)), maxi(4, _px(6)))
	point.add_theme_stylebox_override("panel", _pilule(Color(Charte.IVOIRE, .25), 0, 0))
	milieu.add_child(point)
	ligne.add_child(milieu)
	var droite := _ligne(10)
	droite.alignment = BoxContainer.ALIGNMENT_BEGIN
	droite.custom_minimum_size.x = _px(580)
	if not detail.is_empty(): droite.add_child(_borne(_texte(detail, C.BODY, 19, Charte.IVOIRE_2), _px(580 if licence.is_empty() else 440)))
	if not licence.is_empty():
		var couleur: Color = LICENCES.get(licence, Charte.IVOIRE_2)
		var pastille := PanelContainer.new()
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pastille.set_meta("immersive_style_applied", true)
		pastille.add_theme_stylebox_override("panel", _pilule(Color(couleur, .17), _px(10), _px(2)))
		pastille.add_child(_texte(licence, C.BOLD, 16, couleur))
		droite.add_child(pastille)
	ligne.add_child(droite)
	return ligne

static func _pilule(couleur: Color, marge_x: int, marge_y: int, contour := Color.TRANSPARENT) -> StyleBoxFlat:
	var boite := StyleBoxFlat.new()
	boite.bg_color = couleur
	boite.set_corner_radius_all(999)
	if contour.a > 0.0:
		boite.set_border_width_all(1)
		boite.border_color = contour
	boite.content_margin_left = marge_x
	boite.content_margin_right = marge_x
	boite.content_margin_top = marge_y
	boite.content_margin_bottom = marge_y
	return boite

func _commandes() -> void:
	var barre := _ligne(12)
	barre.name = "CreditsCommandes"
	add_child(barre)
	barre.anchor_right = 1.0
	barre.anchor_top = 1.0
	barre.anchor_bottom = 1.0
	barre.offset_top = -_px(74) - _px(26)
	barre.offset_bottom = -_px(30)
	_bouton_pause = _bouton(barre, "CreditsPause", "Pause", "pause", basculer_lecture)
	_bouton_vitesse = _bouton(barre, "CreditsVitesse", "× 2", "vitesse", basculer_vitesse)
	_bouton_vitesse.toggle_mode = true
	_bouton_vitesse.set_pressed_no_signal(rapide)
	var mentions := _bouton(barre, "CreditsMentions", "Mentions et données", "lock", func(): aller_a_style("clubs"))
	mentions.visible = _rang_style("clubs") >= 0
	var sortie := _bouton(barre, nom_retour, "Retour · Échap", "retour", func(): retour.call(), true)
	sortie.accessibility_name = "Retour"
	_habiller_pause()

func _bouton(parent: Control, nom: String, texte: String, pictogramme: String, appel: Callable, principal := false) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.text = texte
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.set_meta("immersive_style_applied", true)
	bouton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bouton.custom_minimum_size.y = maxi(28, _px(42))
	var encre := Charte.ENCRE if principal else Charte.IVOIRE
	bouton.icon = _trait(pictogramme, encre)
	bouton.expand_icon = false
	bouton.add_theme_constant_override("icon_max_width", maxi(12, _px(18)))
	bouton.add_theme_constant_override("h_separation", _px(10))
	bouton.add_theme_font_override("font", C.BOLD)
	bouton.add_theme_font_size_override("font_size", maxi(13, _px(19)))
	for etat in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		bouton.add_theme_color_override(etat, encre)
	var fond := Charte.OR if principal else Color(Charte.PANNEAU, .9)
	var contour := Color.TRANSPARENT if principal else Color(Charte.IVOIRE, .16)
	bouton.add_theme_stylebox_override("normal", _pilule(fond, _px(24), _px(8), contour))
	bouton.add_theme_stylebox_override("hover", _pilule(Charte.OR_VIF if principal else Charte.PANNEAU_3, _px(24), _px(8), contour))
	bouton.add_theme_stylebox_override("pressed", _pilule(fond if principal else Charte.SELECTION, _px(24), _px(8), Color(Charte.V, .7)))
	bouton.add_theme_stylebox_override("hover_pressed", _pilule(Charte.SELECTION, _px(24), _px(8), Charte.V))
	var focus := _pilule(Color.TRANSPARENT, _px(24), _px(8), Charte.IVOIRE if principal else Charte.OR)
	focus.draw_center = false
	focus.set_border_width_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.pressed.connect(appel)
	parent.add_child(bouton)
	return bouton

func _pagination() -> void:
	var colonne := VBoxContainer.new()
	colonne.name = "CreditsPagination"
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_theme_constant_override("separation", 0)
	add_child(colonne)
	var largeur := maxi(24, _px(28))
	for rang in _rubriques.size():
		var point := Button.new()
		point.name = "CreditsPoint%d" % rang
		point.tooltip_text = str(_rubriques[rang].get_meta("titre"))
		point.accessibility_name = point.tooltip_text
		point.focus_mode = Control.FOCUS_ALL
		point.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		point.set_meta("immersive_style_applied", true)
		point.pressed.connect(aller_a.bind(rang))
		colonne.add_child(point)
		_points.append(point)
	colonne.anchor_left = 1.0
	colonne.anchor_right = 1.0
	colonne.anchor_top = .45
	colonne.anchor_bottom = .45
	colonne.offset_left = -_px(48) - largeur
	colonne.offset_right = -_px(48)
	colonne.grow_vertical = Control.GROW_DIRECTION_BOTH
	_marquer(0)

func _marquer(courant: int) -> void:
	if courant == _point_courant: return
	_point_courant = courant
	for rang in _points.size():
		var actif := rang == courant
		var haut := maxi(24, _px(44 if actif else 24))
		var trait_largeur := maxi(8, _px(12))
		var trait_hauteur := maxi(8, _px(36 if actif else 12))
		var boite := _pilule(Charte.OR if actif else Color(Charte.IVOIRE, .22), 0, 0)
		var marge_x := (maxi(24, _px(28)) - trait_largeur) / 2.0
		var marge_y := (haut - trait_hauteur) / 2.0
		boite.expand_margin_left = -marge_x
		boite.expand_margin_right = -marge_x
		boite.expand_margin_top = -marge_y
		boite.expand_margin_bottom = -marge_y
		var point := _points[rang]
		point.custom_minimum_size = Vector2(maxi(24, _px(28)), haut)
		for etat in ["normal", "hover", "pressed"]: point.add_theme_stylebox_override(etat, boite)
		var focus := _pilule(Color.TRANSPARENT, 0, 0, Charte.OR)
		focus.draw_center = false
		point.add_theme_stylebox_override("focus", focus)

## Début du générique : le logo se lit sous le fondu du haut.
func _depart() -> float:
	return size.y * .09

## Fin du défilement : la dernière rubrique s'arrête au-dessus des commandes.
func fin() -> float:
	return maxf(0.0, _depart() + _rouleau.size.y - size.y * .72)

func _rang_style(style: String) -> int:
	var sections: Array = _donnees.get("sections", [])
	for i in sections.size():
		if str(sections[i].get("style", "")) == style: return i
	return -1

func aller_a_style(style: String) -> void:
	var rang := _rang_style(style)
	if rang >= 0: aller_a(rang)

func aller_a(rang: int) -> void:
	if rang < 0 or rang >= _rubriques.size(): return
	position_lue = clampf(_depart() + _rubriques[rang].position.y - size.y * .16, 0.0, fin())
	# Une rubrique choisie se lit à l'arrêt.
	en_lecture = false
	_habiller_pause()
	_placer()
	_marquer(rang)

func avancer(pixels: float) -> void:
	position_lue = clampf(position_lue + pixels, 0.0, fin())
	_placer()

func basculer_lecture() -> void:
	if not en_lecture and position_lue >= fin() - 1.0: position_lue = 0.0
	en_lecture = not en_lecture
	_habiller_pause()
	_placer()

func basculer_vitesse() -> void:
	rapide = not rapide
	_bouton_vitesse.set_pressed_no_signal(rapide)

func _habiller_pause() -> void:
	if _bouton_pause == null: return
	_bouton_pause.text = "Pause" if en_lecture else "Lecture"
	_bouton_pause.icon = _trait("pause" if en_lecture else "lecture", Charte.IVOIRE)

func _placer() -> void:
	if _rouleau == null: return
	_rouleau.size = Vector2(size.x, _rouleau.get_combined_minimum_size().y)
	_rouleau.position = Vector2(0, roundf(_depart() - position_lue))
	var courant := 0
	for rang in _rubriques.size():
		if _depart() + _rubriques[rang].position.y - position_lue <= size.y * .17: courant = rang
	if position_lue > 0.0 and position_lue >= fin() - 1.0: courant = _rubriques.size() - 1
	_marquer(courant)

func _process(delta: float) -> void:
	if _rouleau == null: return
	if en_lecture:
		var limite := fin()
		position_lue = minf(limite, position_lue + VITESSE * _echelle * (2.0 if rapide else 1.0) * delta)
		_placer()
		# Fin du générique : il s'arrête sur la dernière rubrique ; « Lecture » le reprend au début.
		if limite > 0.0 and position_lue >= limite:
			en_lecture = false
			_habiller_pause()
	elif not is_equal_approx(_rouleau.size.y, _rouleau.get_combined_minimum_size().y):
		_placer()

func _gui_input(event: InputEvent) -> void:
	var molette := event as InputEventMouseButton
	if molette != null and molette.pressed and molette.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		avancer(_px(90) * (-1.0 if molette.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0))
		accept_event()
	var glisse := event as InputEventPanGesture
	if glisse != null:
		avancer(glisse.delta.y * _px(40))
		accept_event()

## Le clavier appartient au générique : aucun raccourci de la carrière derrière lui. Tab, Entrée et ← → gardent le focus.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		retour.call()
		return
	var touche := event as InputEventKey
	if touche == null:
		if event is InputEventJoypadButton and (event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down")):
			avancer(_px(90) * (-1.0 if event.is_action_pressed("ui_up") else 1.0))
			get_viewport().set_input_as_handled()
		return
	if not touche.alt_pressed and not touche.ctrl_pressed and touche.keycode in [KEY_TAB, KEY_BACKTAB, KEY_ENTER, KEY_KP_ENTER, KEY_LEFT, KEY_RIGHT, KEY_SHIFT]: return
	if touche.alt_pressed and touche.keycode == KEY_F4: return
	get_viewport().set_input_as_handled()
	if not touche.pressed: return
	if touche.keycode == KEY_SPACE and not touche.echo: basculer_lecture()
	elif touche.keycode in [KEY_UP, KEY_PAGEUP]: avancer(-_px(90 if touche.keycode == KEY_UP else 600))
	elif touche.keycode in [KEY_DOWN, KEY_PAGEDOWN]: avancer(_px(90 if touche.keycode == KEY_DOWN else 600))
