extends RefCounted
## Photo du manager importée (écran « Qui es-tu ? », demande de Léo du 07/12/2026) : choix du fichier sur l'ordinateur,
## petite fenêtre de recadrage, copie locale. Trois étapes séparées, chacune utilisable seule :
##   `charger(chemin)`   fichier → Image vérifiée (format, poids, dimensions, orientation EXIF des JPEG) ;
##   `recadrer(...)`     carré choisi → Image 512 × 512 ;
##   `enregistrer(...)`  WebP dans `user://visages-manager/<sha256>.webp`, que `visage_manager.gd` `photo(fichier)` relit.
## La carrière ne dépend plus du fichier d'origine ; rien n'est envoyé nulle part ; rien n'entre dans le dépôt.
## Un futur atelier de visage (traits, coiffure, couleurs) sera un module à part, résolu par visage_manager.gd.
## Exemple : `VisagePhoto.choisir(app, func(fichier: String): visage = {type = "photo", id = id_banque, fichier = fichier})`.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const VisageManager = preload("res://ui/visage_manager.gd")
## Anthracite satiné des petites fenêtres (choix B de Léo, 23/11/2026) : même fond, mêmes encres.
const MenuJoueur = preload("res://ui/contextual/match_menu_joueur.gd")
## Ce module lui-même, pour les classes internes (qui n atteignent pas les fonctions statiques du module sans lui).
const Photo = preload("res://ui/visage_manager_photo.gd")

const NOM := "VisagePhotoRecadrage"
const TAILLE := 512
const QUALITE := 0.85
const POIDS_MAX := 20 * 1024 * 1024
const COTE_MIN := 256
const COTE_MAX := 8192
## Texture affichée dans le cadre : réduite à ce côté au plus (le recadrage final part toujours de l'image entière).
const AFFICHAGE_MAX := 2048
const FILTRES := ["*.png, *.jpg, *.jpeg, *.webp ; Images"]
## Retours visuels (un ou deux mots, jamais de phrase).
const ILLISIBLE := "Fichier illisible"
const TROP_LOURD := "Fichier trop lourd"
const TROP_PETITE := "Image trop petite"
const TROP_GRANDE := "Image trop grande"
const ECRITURE := "Écriture impossible"

# --- Choix du fichier -------------------------------------------------------------------------------------------------

## Ouvre le choix d'une image sur l'ordinateur (dialogue natif si disponible), puis la fenêtre de recadrage. Validée :
## `quand_fini.call(fichier)` (nom `<sha256>.webp`). Annulée (dialogue ou fenêtre) : rien n'est appelé.
static func choisir(app: Control, quand_fini: Callable) -> void:
	_dialogue(app, func(chemin: String) -> void: _ouvrir_recadrage(app, chemin, quand_fini))

static func _ouvrir_recadrage(app: Control, chemin: String, quand_fini: Callable) -> void:
	if not is_instance_valid(app): return
	var lu := charger(chemin)
	var f := fenetre(app, lu.image if lu.ok else null, quand_fini) as Recadreur
	if not lu.ok: f.montrer_erreur(str(lu.erreur))
	f.rechoisir = func() -> void: _dialogue(app, func(autre: String) -> void: _remplacer(f, autre))

static func _remplacer(f: Recadreur, chemin: String) -> void:
	if is_instance_valid(f) and not f.fini: f.changer(charger(chemin))

static func _dialogue(app: Control, sur_choix: Callable) -> void:
	var d := FileDialog.new()
	d.name = "VisagePhotoDialogue"
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray(FILTRES)
	d.use_native_dialog = true
	d.title = "Photo"
	var images := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if not images.is_empty() and DirAccess.dir_exists_absolute(images): d.current_dir = images
	d.file_selected.connect(func(chemin: String) -> void:
		d.queue_free()
		sur_choix.call(chemin))
	d.canceled.connect(d.queue_free)
	app.add_child(d)
	d.popup_centered_ratio(0.7)

# --- Chargement -------------------------------------------------------------------------------------------------------

## Lit une image PNG, JPEG ou WebP : {ok, image, erreur}. Refuse sans planter un fichier absent ou illisible, de plus de
## 20 Mo, ou une image de moins de 256 px de côté ou de plus de 8192 px (dimensions lues dans l'en-tête, avant décodage).
static func charger(chemin: String) -> Dictionary:
	if chemin.is_empty() or not FileAccess.file_exists(chemin): return _refus(ILLISIBLE)
	var f := FileAccess.open(chemin, FileAccess.READ)
	if f == null: return _refus(ILLISIBLE)
	var poids := f.get_length()
	if poids > POIDS_MAX:
		f.close()
		return _refus(TROP_LOURD)
	var octets := f.get_buffer(poids)
	f.close()
	if octets.size() != poids: return _refus(ILLISIBLE)
	var entete := entete_image(octets)
	var dims: Vector2i = entete.taille
	if str(entete.format).is_empty() or dims.x <= 0 or dims.y <= 0: return _refus(ILLISIBLE)
	var trop := _refus_dimensions(dims)
	if not trop.is_empty(): return _refus(trop)
	var image := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	match str(entete.format):
		"png": err = image.load_png_from_buffer(octets)
		"jpg": err = image.load_jpg_from_buffer(octets)
		"webp": err = image.load_webp_from_buffer(octets)
	if err != OK or image.is_empty(): return _refus(ILLISIBLE)
	if image.is_compressed() and image.decompress() != OK: return _refus(ILLISIBLE)
	_orienter(image, int(entete.orientation))
	trop = _refus_dimensions(image.get_size())
	if not trop.is_empty(): return _refus(trop)
	if image.get_format() != Image.FORMAT_RGB8 and image.get_format() != Image.FORMAT_RGBA8: image.convert(Image.FORMAT_RGBA8)
	return {"ok": true, "image": image, "erreur": ""}

static func _refus(erreur: String) -> Dictionary:
	return {"ok": false, "image": null, "erreur": erreur}

static func _refus_dimensions(dims: Vector2i) -> String:
	if mini(dims.x, dims.y) < COTE_MIN: return TROP_PETITE
	if maxi(dims.x, dims.y) > COTE_MAX: return TROP_GRANDE
	return ""

## En-tête d'un fichier image : {format: "png"|"jpg"|"webp"|"", taille: Vector2i, orientation: 1..8 (EXIF des JPEG)}.
static func entete_image(o: PackedByteArray) -> Dictionary:
	var r := {"format": "", "taille": Vector2i.ZERO, "orientation": 1}
	var n := o.size()
	if n >= 24 and o.slice(0, 8) == PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]):
		r.format = "png"
		r.taille = Vector2i(_lire(o, 16, 4, false), _lire(o, 20, 4, false))
	elif n >= 4 and o[0] == 0xFF and o[1] == 0xD8 and o[2] == 0xFF:
		r.format = "jpg"
		_entete_jpg(o, r)
	elif n >= 30 and o.slice(0, 4).get_string_from_ascii() == "RIFF" and o.slice(8, 12).get_string_from_ascii() == "WEBP":
		r.format = "webp"
		match o.slice(12, 16).get_string_from_ascii():
			"VP8 ":
				if o[23] == 0x9D and o[24] == 0x01 and o[25] == 0x2A:
					r.taille = Vector2i(_lire(o, 26, 2, true) & 0x3FFF, _lire(o, 28, 2, true) & 0x3FFF)
			"VP8L":
				if o[20] == 0x2F:
					var b := _lire(o, 21, 4, true)
					r.taille = Vector2i((b & 0x3FFF) + 1, ((b >> 14) & 0x3FFF) + 1)
			"VP8X":
				r.taille = Vector2i(_lire(o, 24, 3, true) + 1, _lire(o, 27, 3, true) + 1)
	return r

## Segments d'un JPEG jusqu'au premier SOF (dimensions) ; APP1 « Exif » : orientation.
static func _entete_jpg(o: PackedByteArray, r: Dictionary) -> void:
	var n := o.size()
	var i := 2
	while i + 3 < n:
		if o[i] != 0xFF:
			i += 1
			continue
		var marque := o[i + 1]
		if marque == 0xFF:
			i += 1
			continue
		if marque == 0x01 or (marque >= 0xD0 and marque <= 0xD8):
			i += 2
			continue
		if marque == 0xD9 or marque == 0xDA: return
		var longueur := _lire(o, i + 2, 2, false)
		if longueur < 2: return
		if marque == 0xE1:
			r.orientation = _orientation_exif(o, i + 4, i + 2 + longueur)
		elif marque >= 0xC0 and marque <= 0xCF and not marque in [0xC4, 0xC8, 0xCC]:
			if i + 8 < n: r.taille = Vector2i(_lire(o, i + 7, 2, false), _lire(o, i + 5, 2, false))
			return
		i += 2 + longueur

static func _orientation_exif(o: PackedByteArray, debut: int, fin: int) -> int:
	fin = mini(fin, o.size())
	if debut + 14 > fin or o.slice(debut, debut + 6) != PackedByteArray([0x45, 0x78, 0x69, 0x66, 0, 0]): return 1
	var t := debut + 6
	var le := o[t] == 0x49 and o[t + 1] == 0x49
	if not le and not (o[t] == 0x4D and o[t + 1] == 0x4D): return 1
	var ifd := t + _lire(o, t + 4, 4, le)
	if ifd < t or ifd + 2 > fin: return 1
	for k in _lire(o, ifd, 2, le):
		var e := ifd + 2 + k * 12
		if e + 12 > fin: break
		if _lire(o, e, 2, le) == 0x0112:
			var v := _lire(o, e + 8, 2, le)
			return v if v >= 1 and v <= 8 else 1
	return 1

static func _lire(o: PackedByteArray, p: int, n: int, le: bool) -> int:
	var v := 0
	if p < 0 or p + n > o.size(): return 0
	for k in n: v |= int(o[p + k]) << (8 * (k if le else n - 1 - k))
	return v

## Remet droite une photo de téléphone (orientation EXIF 2 à 8).
static func _orienter(image: Image, orientation: int) -> void:
	match orientation:
		2: image.flip_x()
		3: image.rotate_180()
		4: image.flip_y()
		5:
			image.rotate_90(CLOCKWISE)
			image.flip_x()
		6: image.rotate_90(CLOCKWISE)
		7:
			image.rotate_90(CLOCKWISE)
			image.flip_y()
		8: image.rotate_90(COUNTERCLOCKWISE)

# --- Recadrage --------------------------------------------------------------------------------------------------------

## Carré de côté `cote` (pixels de l'image source) centré sur `centre`, borné à l'image, rendu en 512 × 512 (Lanczos).
## null si l'image est vide.
static func recadrer(image: Image, centre: Vector2, cote: float) -> Image:
	if image == null or image.is_empty(): return null
	var taille := image.get_size()
	var c := clampi(roundi(cote), 1, mini(taille.x, taille.y))
	var coin := borner(Vector2(taille), centre, float(c)) - Vector2(c, c) / 2.0
	var x := clampi(roundi(coin.x), 0, taille.x - c)
	var y := clampi(roundi(coin.y), 0, taille.y - c)
	var carre := image.get_region(Rect2i(x, y, c, c))
	if carre.is_compressed(): carre.decompress()
	if carre.get_format() != Image.FORMAT_RGB8 and carre.get_format() != Image.FORMAT_RGBA8: carre.convert(Image.FORMAT_RGBA8)
	carre.resize(TAILLE, TAILLE, Image.INTERPOLATE_LANCZOS)
	return carre

## Centre ramené pour que le carré de côté `cote` reste dans l'image de taille `taille`.
static func borner(taille: Vector2, centre: Vector2, cote: float) -> Vector2:
	var demi := minf(cote, minf(taille.x, taille.y)) / 2.0
	return Vector2(clampf(centre.x, demi, taille.x - demi), clampf(centre.y, demi, taille.y - demi))

# --- Enregistrement ---------------------------------------------------------------------------------------------------

## Copie locale en WebP (qualité 0,85) : `user://visages-manager/<sha256 des octets>.webp`. Rend le nom du fichier, ""
## en cas d'échec. Mêmes octets, même nom : un fichier déjà présent n'est pas réécrit.
static func enregistrer(image512: Image) -> String:
	if image512 == null or image512.is_empty(): return ""
	var image := image512
	if image.get_size() != Vector2i(TAILLE, TAILLE):
		image = image512.duplicate() as Image
		image.resize(TAILLE, TAILLE, Image.INTERPOLATE_LANCZOS)
	var octets := image.save_webp_to_buffer(true, QUALITE)
	if octets.is_empty(): return ""
	var h := HashingContext.new()
	if h.start(HashingContext.HASH_SHA256) != OK or h.update(octets) != OK: return ""
	var nom := h.finish().hex_encode() + ".webp"
	var dossier := VisageManager.DOSSIER_PHOTOS
	if not DirAccess.dir_exists_absolute(dossier) and DirAccess.make_dir_recursive_absolute(dossier) != OK: return ""
	var chemin := dossier + nom
	if FileAccess.file_exists(chemin) and FileAccess.get_file_as_bytes(chemin) == octets: return nom
	var f := FileAccess.open(chemin, FileAccess.WRITE)
	if f == null: return ""
	var ecrit := f.store_buffer(octets)
	f.close()
	if not ecrit or FileAccess.get_file_as_bytes(chemin) != octets:
		DirAccess.remove_absolute(chemin)
		return ""
	return nom

# --- Fenêtre de recadrage ---------------------------------------------------------------------------------------------

## Ouvre la petite fenêtre de recadrage de `image` sur `parent` (toute sa surface) et la rend. `image` null : fenêtre en
## refus (à compléter par `montrer_erreur`). Validée : enregistre puis `quand_fini.call(fichier)` ; annulée : rien.
static func fenetre(parent: Control, image: Image, quand_fini: Callable) -> Control:
	var ancienne := parent.get_node_or_null(NOM)
	if ancienne != null:
		ancienne.name = NOM + "Fermee"
		ancienne.remove_from_group(PetiteFenetre.GROUPE)
		ancienne.queue_free()
	var f := Recadreur.new()
	f.name = NOM
	f.quand_fini = quand_fini
	f.construire()
	parent.add_child(f)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.changer({"ok": image != null and not image.is_empty(), "image": image, "erreur": "" if image != null else ILLISIBLE})
	PetiteFenetre.enregistrer(f, f.annuler)
	f.cadre.grab_focus.call_deferred()
	return f

class Recadreur extends Control:
	var quand_fini := Callable()
	var rechoisir := Callable():
		set(valeur):
			rechoisir = valeur
			if autre != null: autre.visible = valeur.is_valid()
	var source: Image
	var fini := false
	var panneau: Panel
	var titre: Label
	var cadre: Cadre
	var apercu: Control
	var face: Face
	var moins: Label
	var plus: Label
	var curseur: HSlider
	var autre: Button
	var valider: Button
	var annuler_bouton: Button
	var refus: VBoxContainer
	var refus_texte: Label
	var _u := 1.0

	func construire() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP  # voile : bloque l'écran derrière, ne ferme pas (le cadrage n'est pas perdu)
		z_index = 20
		var voile := ColorRect.new()
		voile.name = "VisagePhotoVoile"
		voile.color = Color(Charte.NUIT, .55)
		voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(voile)
		voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panneau = Panel.new()
		panneau.name = "VisagePhotoPanneau"
		panneau.mouse_filter = Control.MOUSE_FILTER_STOP
		panneau.add_theme_stylebox_override("panel", MenuJoueur.style_satin(true))
		add_child(panneau)
		titre = _etiquette("PHOTO", MenuJoueur.PAL.accent, C.EXTRA_BOLD)
		titre.name = "VisagePhotoTitre"
		panneau.add_child(titre)
		cadre = Cadre.new()
		cadre.name = "VisagePhotoCadre"
		cadre.change.connect(_suivre)
		panneau.add_child(cadre)
		refus = VBoxContainer.new()
		refus.name = "VisagePhotoRefus"
		refus.alignment = BoxContainer.ALIGNMENT_CENTER
		refus.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var picto := TextureRect.new()
		picto.name = "VisagePhotoRefusIcone"
		picto.texture = C.icon_texture("warning", Charte.DORE)
		picto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		refus.add_child(picto)
		refus_texte = _etiquette("", MenuJoueur.PAL.encre, C.BOLD)
		refus_texte.name = "VisagePhotoRefusTexte"
		refus_texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		refus.add_child(refus_texte)
		cadre.add_child(refus)
		# Médaillon des écrans (visage_manager.gd), la photo dessinée par le cadre lui-même : même région, au pixel près.
		apercu = VisageManager.disque(null, 160, Charte.CREME, 3.0, "VisagePhotoApercu")
		var disc: Control = apercu.disc
		for vieux in disc.get_children(): vieux.free()
		face = Face.new()
		face.name = "VisagePhotoApercuFace"
		face.cadre = cadre
		disc.add_child(face)
		panneau.add_child(apercu)
		moins = _etiquette("−", MenuJoueur.PAL.encre2, C.BOLD)
		plus = _etiquette("+", MenuJoueur.PAL.encre2, C.BOLD)
		for l: Label in [moins, plus]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			panneau.add_child(l)
		curseur = HSlider.new()
		curseur.name = "VisagePhotoZoom"
		curseur.min_value = 0.0
		curseur.max_value = 1.0
		curseur.step = 0.001
		curseur.accessibility_name = "Zoom"
		curseur.focus_mode = Control.FOCUS_ALL
		curseur.value_changed.connect(func(t: float) -> void: cadre.regler_zoom(t))
		panneau.add_child(curseur)
		autre = _bouton("Autre", "folder", false)
		autre.name = "VisagePhotoAutre"
		autre.visible = false
		autre.pressed.connect(func() -> void: if rechoisir.is_valid(): rechoisir.call())
		panneau.add_child(autre)
		annuler_bouton = _bouton("✕", "", false)
		annuler_bouton.name = "VisagePhotoAnnuler"
		annuler_bouton.accessibility_name = "Annuler"
		annuler_bouton.pressed.connect(annuler)
		panneau.add_child(annuler_bouton)
		valider = _bouton("", "check", true)
		valider.name = "VisagePhotoValider"
		valider.accessibility_name = "Valider"
		valider.pressed.connect(confirmer)
		panneau.add_child(valider)
		resized.connect(disposer)

	func _etiquette(texte: String, couleur: Color, police: Font) -> Label:
		var l := Label.new()
		l.text = texte
		l.add_theme_font_override("font", police)
		l.add_theme_color_override("font_color", couleur)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return l

	func _bouton(texte: String, icone: String, principal: bool) -> Button:
		var b := Button.new()
		b.text = texte
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", C.BOLD)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if texte.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
		b.expand_icon = false
		var encre: Color = Charte.PANNEAU if principal else MenuJoueur.PAL.encre
		if not icone.is_empty(): b.icon = C.icon_texture(icone, encre)
		var fonds := {"normal": Charte.OR, "hover": Charte.OR_VIF, "pressed": Charte.OR.darkened(.15), "disabled": MenuJoueur.PAL.case} if principal \
			else {"normal": Color.TRANSPARENT, "hover": MenuJoueur.PAL.case, "pressed": MenuJoueur.PAL.choisi, "disabled": Color.TRANSPARENT}
		for etat: String in fonds:
			var s := StyleBoxFlat.new()
			s.bg_color = fonds[etat]
			s.set_corner_radius_all(Charte.RAYON_PILULE)
			if not principal:
				s.border_color = MenuJoueur.PAL.rail
				s.set_border_width_all(1)
			b.add_theme_stylebox_override(etat, s)
		var focus := StyleBoxFlat.new()
		focus.draw_center = false
		focus.border_color = Charte.OR
		focus.set_border_width_all(2)
		focus.set_expand_margin_all(2)
		focus.set_corner_radius_all(Charte.RAYON_PILULE)
		b.add_theme_stylebox_override("focus", focus)
		for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			b.add_theme_color_override(etat, encre)
		b.add_theme_color_override("font_disabled_color", MenuJoueur.PAL.encre3)
		b.add_theme_color_override("icon_disabled_color", Color(encre, .35))
		return b

	## Taille relative à la surface : même proportion de l'écran à 1280 × 720, 1920 × 1080 et 2560 × 1440.
	func disposer() -> void:
		if size.x < 1.0 or size.y < 1.0: return
		_u = clampf(minf(size.x / 1600.0, size.y / 900.0), 0.45, 2.0)
		var u := _u
		var m := 28.0 * u
		var q := 480.0 * u
		var droite := 260.0 * u
		var haut_titre := 34.0 * u
		var l := m * 3.0 + q + droite
		var h := m * 2.0 + haut_titre + 12.0 * u + q
		panneau.position = ((size - Vector2(l, h)) / 2.0).floor()
		panneau.size = Vector2(l, h).ceil()
		titre.add_theme_font_size_override("font_size", maxi(12, roundi(24.0 * u)))
		titre.position = Vector2(m, m - 4.0 * u)
		titre.size = Vector2(q, haut_titre)
		var y0 := m + haut_titre + 12.0 * u
		cadre.position = Vector2(m, y0)
		cadre.size = Vector2(q, q)
		refus.position = Vector2.ZERO
		refus.size = cadre.size
		(refus.get_child(0) as TextureRect).custom_minimum_size = Vector2.ONE * 56.0 * u
		refus_texte.add_theme_font_size_override("font_size", maxi(12, roundi(26.0 * u)))
		var x0 := m * 2.0 + q
		var d := 170.0 * u
		apercu.position = Vector2(x0 + (droite - d) / 2.0, y0)
		apercu.size = Vector2(d, d)
		var yz := y0 + d + 34.0 * u
		var pas := 26.0 * u
		for l2: Label in [moins, plus]: l2.add_theme_font_size_override("font_size", maxi(12, roundi(28.0 * u)))
		moins.position = Vector2(x0, yz)
		moins.size = Vector2(pas, pas)
		plus.position = Vector2(x0 + droite - pas, yz)
		plus.size = Vector2(pas, pas)
		curseur.position = Vector2(x0 + pas + 6.0 * u, yz)
		curseur.size = Vector2(droite - 2.0 * pas - 12.0 * u, pas)
		_habiller_curseur(u)
		var hb := maxf(26.0, 54.0 * u)
		var taille_police := maxi(12, roundi(24.0 * u))
		for b: Button in [autre, annuler_bouton, valider]:
			b.add_theme_font_size_override("font_size", taille_police)
			b.add_theme_constant_override("icon_max_width", roundi(26.0 * u))
			b.add_theme_constant_override("h_separation", roundi(8.0 * u))
			# Icône et texte décollés du bord de la pilule.
			for etat: String in ["normal", "hover", "pressed", "disabled", "focus"]:
				var s := b.get_theme_stylebox(etat) as StyleBoxFlat
				if s != null:
					s.content_margin_left = roundf(18.0 * u)
					s.content_margin_right = roundf(18.0 * u)
		autre.position = Vector2(x0, yz + pas + 26.0 * u)
		autre.size = Vector2(droite, hb)
		var yb := y0 + q - hb
		var lb := (droite - 12.0 * u) / 2.0
		annuler_bouton.position = Vector2(x0, yb)
		annuler_bouton.size = Vector2(lb, hb)
		valider.position = Vector2(x0 + lb + 12.0 * u, yb)
		valider.size = Vector2(lb, hb)

	func _habiller_curseur(u: float) -> void:
		var rail := StyleBoxFlat.new()
		rail.bg_color = MenuJoueur.PAL.rail
		rail.set_corner_radius_all(Charte.RAYON_PILULE)
		rail.content_margin_top = maxf(2.0, 3.0 * u)
		rail.content_margin_bottom = maxf(2.0, 3.0 * u)
		var plein := rail.duplicate() as StyleBoxFlat
		plein.bg_color = Charte.OR
		curseur.add_theme_stylebox_override("slider", rail)
		curseur.add_theme_stylebox_override("grabber_area", plein)
		curseur.add_theme_stylebox_override("grabber_area_highlight", plein)
		var r := maxi(5, roundi(9.0 * u))
		var img := Image.create(r * 2 + 2, r * 2 + 2, false, Image.FORMAT_RGBA8)
		for py in img.get_height():
			for px in img.get_width():
				var dist := Vector2(px + .5 - (r + 1), py + .5 - (r + 1)).length()
				img.set_pixel(px, py, Color(Charte.CREME, clampf(r + .5 - dist, 0.0, 1.0)))
		var poignee := ImageTexture.create_from_image(img)
		curseur.add_theme_icon_override("grabber", poignee)
		curseur.add_theme_icon_override("grabber_highlight", poignee)

	## Nouvelle image (ou refus) dans la même fenêtre : `lu` = résultat de `charger`.
	func changer(lu: Dictionary) -> void:
		var ok := bool(lu.get("ok", false)) and lu.get("image") is Image
		source = lu.image if ok else null
		cadre.poser(source)
		refus.visible = not ok
		refus_texte.text = "" if ok else str(lu.get("erreur", ILLISIBLE))
		apercu.visible = ok
		# Sans image (refus) : ni curseur de zoom ni « − + », il n'y a rien à cadrer.
		curseur.editable = ok
		for z: Control in [curseur, moins, plus]: z.visible = ok
		valider.disabled = not ok
		if ok: curseur.set_value_no_signal(cadre.zoom())
		_suivre()

	## Refus visible dans le cadre (icône + un ou deux mots) ; l'image reste si elle était chargée (échec d'écriture).
	func montrer_erreur(erreur: String) -> void:
		refus.visible = true
		refus_texte.text = erreur
		if source == null:
			apercu.visible = false
			for z: Control in [curseur, moins, plus]: z.visible = false
			valider.disabled = true

	func _suivre() -> void:
		if curseur != null and source != null: curseur.set_value_no_signal(cadre.zoom())
		face.queue_redraw()

	func confirmer() -> void:
		if fini or source == null or valider.disabled: return
		var nom: String = Photo.enregistrer(Photo.recadrer(source, cadre.centre, cadre.cote))
		if nom.is_empty():
			montrer_erreur(ECRITURE)
			return
		_fermer()
		if quand_fini.is_valid(): quand_fini.call(nom)

	func annuler() -> void:
		if fini: return
		_fermer()

	func _fermer() -> void:
		fini = true
		remove_from_group(PetiteFenetre.GROUPE)
		queue_free()

	## Échap annule, Entrée valide, tant que cette fenêtre est la petite fenêtre du dessus.
	func _input(event: InputEvent) -> void:
		if fini or not is_visible_in_tree() or not event is InputEventKey: return
		var touche := event as InputEventKey
		if not touche.pressed or touche.echo: return
		if is_in_group(PetiteFenetre.GROUPE) and PetiteFenetre.ouverte(get_tree()) != self: return
		match touche.keycode:
			KEY_ESCAPE: annuler()
			KEY_ENTER, KEY_KP_ENTER: confirmer()
			_: return
		get_viewport().set_input_as_handled()

## Photo du médaillon d'aperçu : la région du cadre, coupée au disque par le médaillon.
class Face extends Control:
	var cadre: Cadre
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if cadre != null and cadre.texture != null:
			draw_texture_rect_region(cadre.texture, Rect2(Vector2.ZERO, size), cadre.region_affichee())

## Cadre carré : l'image le couvre toujours (aucun bord vide) ; glisser à la souris, molette = zoom (autour du pointeur),
## flèches et +/- au clavier. `centre` et `cote` en pixels de l'image source.
class Cadre extends Control:
	signal change
	var texture: Texture2D
	var echelle := 1.0          # pixels de la texture affichée par pixel de la source
	var taille_source := Vector2.ZERO
	var centre := Vector2.ZERO
	var cote := 0.0
	var cote_min := 1.0
	var cote_max := 1.0
	var glisse := false

	func _init() -> void:
		clip_contents = true
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_MOVE
		accessibility_name = "Cadrage"

	func poser(image: Image) -> void:
		glisse = false
		if image == null or image.is_empty():
			texture = null
			queue_redraw()
			return
		taille_source = Vector2(image.get_size())
		var affichee := image
		var plus_grand := maxf(taille_source.x, taille_source.y)
		if plus_grand > AFFICHAGE_MAX:
			affichee = image.duplicate() as Image
			var k := AFFICHAGE_MAX / plus_grand
			affichee.resize(maxi(1, roundi(taille_source.x * k)), maxi(1, roundi(taille_source.y * k)), Image.INTERPOLATE_BILINEAR)
		texture = ImageTexture.create_from_image(affichee)
		echelle = float(affichee.get_width()) / taille_source.x
		cote_max = minf(taille_source.x, taille_source.y)
		cote_min = maxf(cote_max / 5.0, minf(128.0, cote_max))
		cote = cote_max
		# Portrait : le visage est le plus souvent dans le haut de la photo.
		centre = Photo.borner(taille_source, Vector2(taille_source.x / 2.0, minf(taille_source.y / 2.0, taille_source.y * 0.4)), cote)
		queue_redraw()
		change.emit()

	## Zoom de 0 (image entière) à 1 (au plus près), en échelle logarithmique.
	func zoom() -> float:
		if cote_max <= cote_min: return 0.0
		return clampf(log(cote_max / cote) / log(cote_max / cote_min), 0.0, 1.0)

	func regler_zoom(t: float) -> void:
		if texture == null: return
		zoomer(cote_max * pow(cote_min / cote_max, clampf(t, 0.0, 1.0)), size / 2.0)

	## Nouveau côté, en gardant fixe le point de la photo sous `point` (coordonnées du cadre).
	func zoomer(nouveau: float, point: Vector2) -> void:
		if texture == null or size.x <= 0.0: return
		nouveau = clampf(nouveau, cote_min, cote_max)
		var relatif := point / size.x
		var vise := centre - Vector2(cote, cote) / 2.0 + relatif * cote
		cote = nouveau
		centre = Photo.borner(taille_source, vise - relatif * cote + Vector2(cote, cote) / 2.0, cote)
		queue_redraw()
		change.emit()

	## Glisser de `delta` pixels du cadre : la photo suit la souris.
	func deplacer(delta: Vector2) -> void:
		if texture == null or size.x <= 0.0: return
		centre = Photo.borner(taille_source, centre - delta * cote / size.x, cote)
		queue_redraw()
		change.emit()

	func region_affichee() -> Rect2:
		return Rect2((centre - Vector2(cote, cote) / 2.0) * echelle, Vector2(cote, cote) * echelle)

	func _gui_input(event: InputEvent) -> void:
		if texture == null: return
		if event is InputEventMouseButton:
			var b := event as InputEventMouseButton
			if b.button_index == MOUSE_BUTTON_LEFT:
				glisse = b.pressed
				if b.pressed: grab_focus()
				accept_event()
			elif b.pressed and (b.button_index == MOUSE_BUTTON_WHEEL_UP or b.button_index == MOUSE_BUTTON_WHEEL_DOWN):
				var facteur := 1.0 / 1.12 if b.button_index == MOUSE_BUTTON_WHEEL_UP else 1.12
				zoomer(cote * facteur, b.position)
				accept_event()
		elif event is InputEventMouseMotion:
			var mv := event as InputEventMouseMotion
			if glisse or mv.button_mask & MOUSE_BUTTON_MASK_LEFT:
				deplacer(mv.relative)
				accept_event()
		elif event is InputEventMagnifyGesture:
			var g := event as InputEventMagnifyGesture
			if g.factor > 0.0: zoomer(cote / g.factor, g.position)
			accept_event()
		elif event is InputEventPanGesture:
			deplacer(-(event as InputEventPanGesture).delta * 8.0)
			accept_event()
		elif event is InputEventKey and (event as InputEventKey).pressed:
			var pas := size.x * 0.04
			match (event as InputEventKey).keycode:
				KEY_LEFT: deplacer(Vector2(pas, 0))
				KEY_RIGHT: deplacer(Vector2(-pas, 0))
				KEY_UP: deplacer(Vector2(0, pas))
				KEY_DOWN: deplacer(Vector2(0, -pas))
				KEY_PLUS, KEY_KP_ADD, KEY_EQUAL: zoomer(cote / 1.12, size / 2.0)
				KEY_MINUS, KEY_KP_SUBTRACT: zoomer(cote * 1.12, size / 2.0)
				_: return
			accept_event()

	func _draw() -> void:
		var fond := StyleBoxFlat.new()
		fond.bg_color = Color("181b1e")
		draw_style_box(fond, Rect2(Vector2.ZERO, size))
		if texture != null:
			draw_texture_rect_region(texture, Rect2(Vector2.ZERO, size), region_affichee())
			# Hors du rond du médaillon : assombri, le rond reste net (ce que montreront les écrans).
			var r := size.x / 2.0
			var o := size / 2.0
			for coin in 4:
				var a0 := PI + coin * PI / 2.0
				var pts := PackedVector2Array([o + Vector2(cos(a0 + PI / 4.0), sin(a0 + PI / 4.0)) * r * sqrt(2.0)])
				for k in 25: pts.append(o + Vector2(cos(a0 + k * PI / 48.0), sin(a0 + k * PI / 48.0)) * r)
				draw_colored_polygon(pts, Color(0, 0, 0, .45))
			draw_arc(o, r - 1.0, 0.0, TAU, 128, Color(Charte.CREME, .7), 2.0, true)
		var bord := StyleBoxFlat.new()
		bord.draw_center = false
		bord.border_color = MenuJoueur.PAL.rail
		bord.set_border_width_all(1)
		draw_style_box(bord, Rect2(Vector2.ZERO, size))

