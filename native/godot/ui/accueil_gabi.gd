extends CanvasLayer
## Accueil de Gabi : écran du tout premier lancement (avant le menu), variante C « Le vestiaire de Gabi » choisie par Léo
## le 20/12/2026. Gabi, en bulle de BD, guide les réglages généraux (musique, sons du match, voix de Gabi, effets) avec un
## essai audible pour chacun ; « Commencer » est le seul aplat doré. Rejouable depuis Paramètres (« Revoir l'accueil de Gabi »).
## Les réglages sont les vrais (interface.json, sound.json) : valeurs actuelles reprises, enregistrées à chaque geste, jamais
## réécrites à l'ouverture. Le drapeau « déjà fait » est un petit fichier du dossier profil (accueil-gabi.json), écrit à « Commencer ».
## Jamais en test ni en CI : voir enabled(). Mesures en unités du gabarit 2560 × 1440 (C.px).
signal finished

const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Rg = preload("res://ui/reglages_images.gd")
const Portrait = preload("res://guide/coach_portrait.gd")
const SonPrefs = preload("res://audio/sound_preferences.gd")
const Essais = preload("res://audio/essais_accueil.gd")
const TEXTES := "res://guide/accueil_gabi.json"
const SUPPLEMENT := "res://guide/assets/voice/accueil-manifest.json"
const FLAG := "accueil-gabi.json"
const SVG_NOTE := "M9 18V6l10-2v12 M9 18a3 3 0 1 1-6 0 3 3 0 0 1 6 0z M19 16a3 3 0 1 1-6 0 3 3 0 0 1 6 0z"
const SVG_VOIX := "M4 5h16v11H11l-5 4v-4H4z"
const EFFETS_DEFAUT := 35
const NotationStaff = preload("res://ui/notation_staff.gd")
## Réglage « Niveau et potentiel » : "lettres" (défaut) ou "etoiles". La clé de profil appartient au chantier du potentiel
## caché (#1940) : tant qu'elle n'existe pas dans les préférences, le choix est seulement gardé en mémoire (simulé).
const CLE_NOTATION := "notation_affichage"
const CLE_ATTRIBUTS := "attributs_echelle"
const SVG_ATTRIBUTS := "M5 20V10 M12 20V4 M19 20v-7"
const SVG_ETOILE := "M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1L3.2 9.5l6.1-.9z"

var app: Control
## Rouvert depuis Paramètres : bouton « Terminé », aucun drapeau écrit, Échap referme.
var revue := false
var textes: Dictionary = {}
var essais: Node
var focus_id := "ouverture"
var visites: Dictionary = {}
var bulle_texte := ""
var sans_son := false
var _racine: Control
var _lignes: Dictionary = {}
var _bulle: Label
var _portrait: Portrait
var _erreur: Label
var _commencer: Button
var _effets_avant := EFFETS_DEFAUT
var _notation_simulee := "lettres"
var _echelle_simulee := "100"
var _ouverture_dite := false
var _ferme := false
var _etait_pret := false
var _fin_demandee := false
var _fin_delai := 0.0
var _taille := Vector2.ZERO

# --- Dossier profil, drapeau, activation --------------------------------------------------------------------------

## Même dossier que le moteur et l'introduction : <dossier>/PrototypeGodot, sauf s'il y est déjà.
static func dossier(racine: String) -> String:
	return racine if racine.get_file() == "PrototypeGodot" else racine.path_join("PrototypeGodot")

static func deja_fait(racine: String) -> bool:
	var chemin := dossier(racine).path_join(FLAG)
	if not FileAccess.file_exists(chemin): return false
	var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	return lu is Dictionary and lu.get("fait", false) == true

## Écriture atomique ; l'échec est rendu à l'appelant (l'accueil se remontrera simplement au prochain lancement).
static func marquer_fait(racine: String) -> bool:
	var base := dossier(racine)
	if DirAccess.make_dir_recursive_absolute(base) != OK: return false
	var chemin := base.path_join(FLAG)
	var provisoire := chemin + ".tmp"
	var fichier := FileAccess.open(provisoire, FileAccess.WRITE)
	if fichier == null: return false
	fichier.store_string(JSON.stringify({"version": 1, "fait": true}) + "\n")
	fichier.flush()
	fichier.close()
	return preload("res://atomic_file.gd").replace_staged(provisoire, chemin).is_empty()

## Calqué sur IntroSequence.enabled() : jamais en test ni sans écran. CD_HARNAIS_ACCUEIL_GABI=0 le coupe, =1 le force
## (suite dédiée, qui pose son propre profil). Son entièrement coupé du projet : rien à régler, pas d'écran.
static func enabled(racine: String) -> bool:
	var force := OS.get_environment("CD_HARNAIS_ACCUEIL_GABI")
	if force == "0": return false
	if force == "1": return not deja_fait(racine) or OS.get_environment("CD_HARNAIS_ACCUEIL_GABI_REPRISE") == "1"
	if DisplayServer.get_name() == "headless": return false
	for variable in ["CD_GODOT_DATA_DIR", "CD_GODOT_SELF_TEST", "CD_GODOT_IMMERSIVE_SELF_TEST", "CD_GODOT_GUIDE_MODULE_TEST"]:
		if not OS.get_environment(variable).is_empty(): return false
	if SonPrefs.coupe(): return false
	return not deja_fait(racine)

static func charger_textes() -> Dictionary:
	var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEXTES))
	return lu if lu is Dictionary else {}

## Pas de sortie son : pilote muet ou aucun périphérique. En harnais (=1) le son est tenu pour présent.
static func sortie_son_absente() -> bool:
	if OS.get_environment("CD_HARNAIS_ACCUEIL_GABI") == "1": return OS.get_environment("CD_HARNAIS_ACCUEIL_SANS_SON") == "1"
	return AudioServer.get_driver_name() == "Dummy" or AudioServer.get_output_device_list().is_empty()

## « Revoir l'accueil de Gabi » (Paramètres) : rouvre l'écran par-dessus la page courante ; jamais pendant un match.
static func revoir(application: Control) -> void:
	if not is_instance_valid(application) or application.get_node_or_null("AccueilGabi") != null: return
	if application.route == "Match": return
	var ecran: CanvasLayer = load("res://ui/accueil_gabi.gd").new()
	application.add_child(ecran)
	ecran.setup(application, true)

# --- Montage -----------------------------------------------------------------------------------------------------

func setup(host: Control, rejouer: bool = false) -> void:
	app = host
	revue = rejouer
	name = "AccueilGabi"
	# Sous l'introduction (couche 90), au-dessus du menu : son fondu révèle l'accueil, jamais le menu.
	layer = 80 if not revue else 95
	textes = charger_textes()
	sans_son = sortie_son_absente()
	essais = Essais.new()
	add_child(essais)
	essais.setup(app.soundscape if is_instance_valid(app.get("soundscape")) else null)
	var parole = _parole()
	if parole != null and parole.has_method("charger_supplement"): parole.charger_supplement(SUPPLEMENT)
	_racine = Control.new()
	_racine.name = "AccueilGabiRacine"
	_racine.mouse_filter = Control.MOUSE_FILTER_STOP
	_racine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_racine)
	get_viewport().size_changed.connect(_reconstruire)
	_reconstruire()
	set_process(true)

func _parole() -> Variant:
	if is_instance_valid(app.get("coach")) and is_instance_valid(app.coach.get("speech")): return app.coach.speech
	return null

## Réglages chargés par le moteur (peu après le lancement) : d'ici là, les lignes sont grisées, « Commencer » reste actif.
func pret() -> bool:
	return bool(_prefs()._available) and bool(app.get("sound_profile_loaded"))

func _son() -> RefCounted:
	return app.soundscape.preferences if is_instance_valid(app.get("soundscape")) else null

func _prefs() -> RefCounted:
	return app.user_preferences

func _reconstruire() -> void:
	var fenetre := get_viewport().get_visible_rect().size
	if fenetre.x < 2 or (_taille == fenetre and not _lignes.is_empty()): return
	_taille = fenetre
	C.configure(minf(fenetre.y, 1440.0), minf(fenetre.x, 2560.0))
	for enfant in _racine.get_children():
		_racine.remove_child(enfant)
		enfant.queue_free()
	_lignes.clear()
	_construire()
	_rafraichir()

# --- Lecture et écriture des réglages -----------------------------------------------------------------------------

func musique_presente() -> bool:
	var son := _son()
	return son != null and son.data.has("music_volume") and son.data.has("music_on") and essais.musique_disponible()

## État d'une ligne : {actif, valeur} ; valeur -1 quand la ligne n'a pas de curseur.
func etat(id: String) -> Dictionary:
	var son := _son()
	match id:
		"general": return {"actif": true, "valeur": int(_prefs().data.volume)}
		"musique": return {"actif": son != null and son.get_flag("music_on"), "valeur": son.get_value("music_volume") if son != null else 0}
		"match": return {"actif": son != null and son.get_flag("match_sounds"), "valeur": son.get_value("stadium_volume") if son != null else 0}
		"voix": return {"actif": bool(_prefs().data.get("gabi_voice", true)), "valeur": -1}
		"effets":
			var v: int = son.get_value("interface_volume") if son != null else 0
			return {"actif": v > 0, "valeur": v}
		"notation": return {"actif": true, "valeur": -1, "mode": notation()}
		"attributs": return {"actif": true, "valeur": -1, "mode": echelle()}
	return {"actif": false, "valeur": -1}

## Vrais réglages de profil quand les chantiers du potentiel (#1940) et de l'échelle des attributs les ont ajoutés aux
## préférences, sinon valeurs simulées en mémoire (jamais écrites).
func notation_reelle() -> bool:
	return _prefs().data.has(CLE_NOTATION)

func echelle_reelle() -> bool:
	return _prefs() != null  ## clé facultative du profil (#1944) : absente = « 100 », écrite au premier choix

func notation() -> String:
	return str(_prefs().data.get(CLE_NOTATION, "lettres")) if notation_reelle() else _notation_simulee

func echelle() -> String:
	return str(_prefs().data.get(CLE_ATTRIBUTS, "100")) if echelle_reelle() else _echelle_simulee

func choisir_notation(mode: String) -> bool:
	return choisir("notation", mode)

func choisir_echelle(valeur: String) -> bool:
	return choisir("attributs", valeur)

func choisir(id: String, valeur: String) -> bool:
	var ok := true
	if id == "notation":
		if valeur not in ["lettres", "etoiles"]: return false
		if notation_reelle(): ok = _prefs().set_value(CLE_NOTATION, valeur)
		else: _notation_simulee = valeur
	elif id == "attributs":
		if valeur not in ["100", "20"]: return false
		if echelle_reelle(): ok = _prefs().set_value(CLE_ATTRIBUTS, valeur)
		else: _echelle_simulee = valeur
	else: return false
	toucher(id)
	_rafraichir()
	return ok

func regler(id: String, valeur: int) -> bool:
	var son := _son()
	var ok := true
	match id:
		"general": ok = _prefs().set_value("volume", clampi(valeur, 0, 100))
		"musique": ok = son != null and son.set_value("music_volume", clampi(valeur, 0, 100))
		"match": ok = son != null and son.set_value("stadium_volume", clampi(valeur, 0, 100))
		"effets": ok = son != null and son.set_value("interface_volume", clampi(valeur, 0, 100))
	_rafraichir()
	return ok

func basculer(id: String, actif: bool) -> bool:
	var son := _son()
	var ok := true
	match id:
		"musique": ok = son != null and son.set_value("music_on", actif)
		"match": ok = son != null and son.set_value("match_sounds", actif)
		"voix": ok = _prefs().set_value("gabi_voice", actif)
		"effets":
			# Pas de case « effets » dans le jeu : couper = volume 0 (le volume d'avant est retenu pour le rallumage).
			var v: int = son.get_value("interface_volume") if son != null else 0
			if not actif and v > 0: _effets_avant = v
			ok = son != null and son.set_value("interface_volume", 0 if not actif else maxi(_effets_avant, 1))
	if not actif: essais_arreter(id)
	toucher(id, actif)
	_rafraichir()
	return ok

func toucher(id: String, actif: bool = true) -> void:
	visites[id] = true
	var cle := id
	if id in ["musique", "match"] and not actif: cle = id + "_off"
	elif id == "voix": cle = "voix" if actif else "voix_off"
	elif id == "general": return
	elif id in ["notation", "attributs"]: cle = id
	dire(cle)
	if id == "voix" and actif: dire("voix_test", true)

# --- Gabi ---------------------------------------------------------------------------------------------------------

## Montre la ligne et la dit si elle est enregistrée (jamais lue par la voix du système).
func dire(cle: String, sans_texte: bool = false) -> void:
	var texte := str(textes.get("lignes", {}).get(cle, ""))
	if texte.is_empty(): return
	focus_id = cle
	if not sans_texte:
		bulle_texte = texte
		if is_instance_valid(_bulle): _bulle.text = texte
	var parole = _parole()
	if parole == null or sans_son or not parole.has_method("has_recording") or not parole.has_recording(texte): return
	parole.speak(texte)

func _pose(cle: String) -> String:
	if cle.begins_with("musique") or cle == "fin": return "approbation"
	if cle.begins_with("voix"): return "question"
	if cle.begins_with("effets"): return "consigne"
	return "accueil"

# --- Essais -------------------------------------------------------------------------------------------------------

func essai(id: String) -> void:
	if sans_son or not pret(): return
	toucher(id)
	match id:
		"musique":
			if essais.courant == "musique": essais.arreter()
			else: essais.essai_musique()
		"match":
			if essais.courant == "match": essais.arreter()
			else: essais.essai_match()
		"effets":
			if essais.courant == "effets": essais.arreter()
			else: essais.essai_effets()
		"voix":
			var parole = _parole()
			if parole != null and parole.speaking: parole.stop()
			elif bool(etat("voix").actif): dire("voix_test", true)

func essais_arreter(id: String) -> void:
	if essais.courant == id: essais.arreter()
	if id == "voix":
		var parole = _parole()
		if parole != null: parole.stop()

func joue(id: String) -> bool:
	if id == "voix":
		var parole = _parole()
		return parole != null and bool(parole.speaking) and focus_id.begins_with("voix")
	return essais.courant == id

# --- Fin ----------------------------------------------------------------------------------------------------------

func terminer() -> void:
	if _ferme or _fin_demandee: return
	_fin_demandee = true
	if not revue:
		# Écriture avant tout : quitter pendant la phrase finale ne remontre pas l'accueil.
		var racine: String = app._profile_path()
		if not marquer_fait(racine) and is_instance_valid(_erreur):
			_erreur.text = "Réglages non mémorisés."
			_erreur.visible = true
	essais.arreter()
	dire("fin")
	# La phrase de fin se dit, puis l'écran s'efface (un second clic le ferme aussitôt) ; sans voix ni son, tout de suite.
	var parole = _parole()
	var longue: bool = parole != null and not sans_son and parole.has_method("has_recording") and parole.has_recording(str(textes.get("lignes", {}).get("fin", ""))) and not parole.muted
	_fin_delai = 3.2 if longue and OS.get_environment("CD_HARNAIS_ACCUEIL_GABI") != "1" else 0.0
	if _fin_delai <= 0.0: fermer()

func fermer() -> void:
	if _ferme: return
	_ferme = true
	essais.arreter()
	finished.emit()
	if is_instance_valid(app): app.call_deferred("_refresh_coach")
	queue_free()

func _process(delta: float) -> void:
	if _ferme: return
	# Gabi n'ouvre pas la bouche sous l'introduction : son ouverture attend l'écran révélé.
	if not _ouverture_dite:
		var intro := app.get_node_or_null("IntroSequence")
		if intro == null or intro.is_queued_for_deletion():
			_ouverture_dite = true
			dire("sans_son" if sans_son else "ouverture")
	if _fin_demandee:
		_fin_delai -= delta
		var parole = _parole()
		if _fin_delai <= 0.0 or (parole != null and not parole.speaking and _fin_delai < 2.6): fermer()
		return
	if not _etait_pret and pret():
		_etait_pret = true
		_rafraichir()
	_synchroniser()

func _input(evenement: InputEvent) -> void:
	if _ferme: return
	if evenement is InputEventKey and evenement.pressed and evenement.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if revue: terminer()
	elif evenement is InputEventMouseButton and evenement.pressed and _fin_demandee: fermer()

# --- Dessin -------------------------------------------------------------------------------------------------------

class Bulle extends MarginContainer:
	var papier := StyleBoxFlat.new()
	var pointe := 0.0
	var bout := 0.52
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		pointe = float(C.px(34))
		var m := C.px(34)
		add_theme_constant_override("margin_left", m)
		add_theme_constant_override("margin_right", m)
		add_theme_constant_override("margin_top", m - C.px(8))
		add_theme_constant_override("margin_bottom", m - C.px(8) + int(pointe))
		papier.bg_color = Charte.PAPIER
		papier.set_corner_radius_all(maxi(6, C.px(Charte.RAYON_PANNEAU + 10)))
		papier.anti_aliasing = true
		Charte.ombrer(papier, Charte.RAYON_PANNEAU)
	func _draw() -> void:
		if size.x < 20: return
		var x := size.x * bout
		papier.draw(get_canvas_item(), Rect2(0, 0, size.x, size.y - pointe))
		draw_colored_polygon(PackedVector2Array([Vector2(x - pointe * .6, size.y - pointe - 2), Vector2(x + pointe * .2, size.y), Vector2(x + pointe * .6, size.y - pointe - 2)]), Charte.PAPIER)

class Barres extends Control:
	var teinte := Color.WHITE
	var anime := false
	var _t := 0.0
	func _process(delta: float) -> void:
		if anime:
			_t += delta
			queue_redraw()
	func _draw() -> void:
		var n := 44
		var pas := size.x / float(n)
		for i in n:
			var h := maxf(size.y * .08, size.y * .12)
			var a := .22
			if anime:
				var f := .25 + .75 * absf(sin(float(i) * .62 + _t * 7.0)) * (.55 + .45 * sin(float(i) * 1.7 - _t * 3.0))
				h = maxf(size.y * .12, size.y * clampf(f, .08, 1.0))
				a = .9
			draw_rect(Rect2(float(i) * pas + pas * .25, (size.y - h) / 2.0, pas * .5, h), Color(teinte, a))

func _bascule(actif: bool) -> CheckButton:
	var b := Rg._interrupteur("Bascule", "Réglage")
	b.tooltip_text = ""
	b.set_pressed_no_signal(actif)
	return b

func _curseur(valeur: int, teinte: Color, haut: float = 56.0) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 1
	s.value = valeur
	s.focus_mode = Control.FOCUS_ALL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(C.px(200), maxi(25, C.px(haut)))
	s.set_meta("immersive_style_applied", true)
	var rail := Rg._pastille(Color(0, 0, 0, .4), 0)
	rail.content_margin_top = C.px(8)
	rail.content_margin_bottom = C.px(8)
	s.add_theme_stylebox_override("slider", rail)
	var plein := Rg._pastille(teinte, 0)
	plein.content_margin_top = C.px(8)
	plein.content_margin_bottom = C.px(8)
	s.add_theme_stylebox_override("grabber_area", plein)
	s.add_theme_stylebox_override("grabber_area_highlight", plein)
	var d := maxi(18, C.px(44))
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><circle cx="%d" cy="%d" r="%d" fill="#%s"/></svg>' % [d, d, d / 2, d / 2, d / 2 - 2, Charte.CREME.to_html(false)]
	var image := Image.new()
	image.load_svg_from_string(svg)
	var rond := ImageTexture.create_from_image(image)
	for cle in ["grabber", "grabber_highlight", "grabber_disabled"]: s.add_theme_icon_override(cle, rond)
	return s

func _pilule(texte: String) -> Button:
	var b := Button.new()
	b.text = texte
	b.set_meta("immersive_style_applied", true)
	Rg._police(b, 28)
	b.custom_minimum_size = Vector2(C.px(210), maxi(25, C.px(60)))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(e, Charte.CREME)
	b.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	_style_pilule(b, false)
	return b

func _style_pilule(b: Button, jouee: bool) -> void:
	var fond := Charte.SELECTION if jouee else Color(Charte.CREME, .06)
	var bord := Charte.VERT_CLAIR if jouee else Color(Charte.CREME, .4)
	for s in ["normal", "pressed", "disabled"]: b.add_theme_stylebox_override(s, Rg._contour(Rg._pastille(fond, 26), bord))
	b.add_theme_stylebox_override("hover", Rg._contour(Rg._pastille(Color(Charte.CREME, .14) if not jouee else fond, 26), Charte.CREME if not jouee else bord))
	b.add_theme_stylebox_override("focus", Rg._contour(Rg._pastille(fond, 26), Charte.DORE))
	for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(e, Charte.VERT_CLAIR if jouee else Charte.CREME)

## Choix à deux options : même langage que Paramètres (aplat crème et texte sombre pour le choix actif, détourage sinon).
func _style_choix(b: Button, actif: bool) -> void:
	var fond := Charte.CREME if actif else Color(Charte.CREME, .0)
	var bord := Charte.CREME if actif else Color(Charte.CREME, .4)
	for e in ["normal", "pressed", "disabled"]: b.add_theme_stylebox_override(e, Rg._contour(Rg._pastille(fond, 26), bord))
	b.add_theme_stylebox_override("hover", Rg._contour(Rg._pastille(Charte.CREME if actif else Charte.PANNEAU_3, 26), Charte.CREME))
	b.add_theme_stylebox_override("focus", Rg._contour(Rg._pastille(fond, 26), Charte.DORE))
	var encre := Charte.ENCRE if actif else Charte.IVOIRE_2
	var h := b.get_child(0) if b.get_child_count() > 0 else null
	if h != null:
		for e in h.get_children():
			if e is Label: (e as Label).add_theme_color_override("font_color", encre)

func _valeur(texte: String) -> Label:
	var l := C.label(texte, 40, Charte.CREME, true, 800)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.custom_minimum_size.x = C.px(104)
	return l

func _petit_gabi() -> Control:
	var h := HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rond := Panel.new()
	rond.custom_minimum_size = Vector2(C.px(84), C.px(84))
	rond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	rond.add_theme_stylebox_override("panel", Rg._pastille(Charte.VERT_FRANC, 0))
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := Portrait.new()
	v.framing = "medaillon"
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.add_child(rond)
	return h

func _zone(parent: Control, enfant: Control, x0: float, y0: float, x1: float, y1: float) -> void:
	parent.add_child(enfant)
	enfant.anchor_left = x0
	enfant.anchor_top = y0
	enfant.anchor_right = x1
	enfant.anchor_bottom = y1
	enfant.offset_left = 0
	enfant.offset_top = 0
	enfant.offset_right = 0
	enfant.offset_bottom = 0

func _construire() -> void:
	var fond := ColorRect.new()
	fond.color = Charte.ARDOISE
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_racine.add_child(fond)
	if ResourceLoader.exists("res://art/immersive08/entry-ground.png"):
		var art := TextureRect.new()
		art.texture = load("res://art/immersive08/entry-ground.png")
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.modulate = Color(1, 1, 1, .22)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_racine.add_child(art)
	var voile := ColorRect.new()
	voile.color = Color(Charte.NOIR_PANNEAU, .35)
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_racine.add_child(voile)
	# Titre
	var tete := C.v(4)
	tete.add_child(C.label(str(textes.get("surtitre", "ACCUEIL")), 34, Charte.DORE, true, 700))
	tete.add_child(C.label(str(textes.get("titre", "Le vestiaire de Gabi")), 76, Charte.CREME, true, 800))
	_zone(_racine, tete, .42, .05, .97, .17)
	# Gabi et sa bulle
	_portrait = Portrait.new()
	_portrait.name = "AccueilGabiPortrait"
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.set_moment({"categorie": _pose(focus_id)})
	_zone(_racine, _portrait, .02, .38, .38, 1.0)
	var bulle := Bulle.new()
	bulle.name = "AccueilGabiBulle"
	_bulle = C.wrap(bulle_texte, 44, Charte.ENCRE, false, 600)
	_bulle.name = "AccueilGabiTexte"
	_bulle.custom_minimum_size.x = C.px(500)
	bulle.add_child(_bulle)
	_zone(_racine, bulle, .04, .16, .36, .35)
	# Liste de lignes
	var liste := C.v(14)
	liste.name = "AccueilGabiListe"
	_zone(_racine, liste, .42, .20, .97, .86)
	liste.add_child(_ligne("general", "Général", Rg.SVG_SON, Charte.CREME))
	if musique_presente(): liste.add_child(_ligne("musique", "Musique", SVG_NOTE, Rg.VIOLET, "Écouter"))
	liste.add_child(_ligne("match", "Sons du match", Rg.SVG_STADE, Rg.ORANGE, "Essayer"))
	liste.add_child(_ligne("voix", "Voix de Gabi", SVG_VOIX, Rg.TURQUOISE, "Essayer"))
	liste.add_child(_ligne("effets", "Effets", Rg.SVG_MAIN, Rg.BLEU, "Essayer"))
	liste.add_child(_ligne_choix("notation", "Niveau et potentiel", SVG_ETOILE, Charte.DORE, [
		{"valeur": "lettres", "libelle": "Lettres", "exemple": _ex_lettre},
		{"valeur": "etoiles", "libelle": "Étoiles", "exemple": _ex_etoiles}]))
	liste.add_child(_ligne_choix("attributs", "Attributs", SVG_ATTRIBUTS, Charte.GRIS_VERT, [
		{"valeur": "100", "libelle": "Sur 100", "exemple": func(): return _ex_nombre("75")},
		{"valeur": "20", "libelle": "Sur 20", "exemple": func(): return _ex_nombre("15")}]))
	_erreur = C.label("", 30, Charte.ROUGE, true, 700)
	_erreur.name = "AccueilGabiErreur"
	_erreur.visible = false
	_zone(_racine, _erreur, .42, .865, .97, .90)
	var bas := HBoxContainer.new()
	bas.alignment = BoxContainer.ALIGNMENT_END
	_commencer = C.button(str(textes.get("bouton_termine" if revue else "bouton_commencer", "Commencer")), terminer, true)
	_commencer.name = "AccueilGabiCommencer"
	_commencer.custom_minimum_size = Vector2(C.px(360), maxi(25, C.px(88)))
	_commencer.add_theme_font_size_override("font_size", maxi(14, C.px(38)))
	bas.add_child(_commencer)
	_zone(_racine, bas, .62, .895, .97, .985)
	_commencer.call_deferred("grab_focus")

func _ligne(id: String, nom: String, svg: String, teinte: Color, essai_texte: String = "") -> Control:
	var cadre := PanelContainer.new()
	cadre.name = "AccueilGabiLigne_" + id
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cadre.size_flags_stretch_ratio = .65 if id == "general" else 1.0
	var col := C.v(14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	cadre.add_child(col)
	var r := C.h(24)
	col.add_child(r)
	var ic := Rg._image(svg, teinte, 52)
	ic.custom_minimum_size = Vector2(C.px(64), C.px(64))
	r.add_child(ic)
	var nl := C.label(nom, 44, Charte.CREME, true, 700)
	nl.custom_minimum_size.x = C.px(400)
	r.add_child(nl)
	var cellule := CenterContainer.new()
	cellule.custom_minimum_size = Vector2(C.px(96), C.px(44))
	r.add_child(cellule)
	var ligne := {"cadre": cadre, "teinte": teinte}
	if id != "general":
		var b := _bascule(true)
		b.name = "Bascule_" + id
		cellule.add_child(b)
		b.toggled.connect(func(v: bool): basculer(id, v))
		ligne.bascule = b
	var avec_curseur := id != "voix"
	if avec_curseur:
		var s := _curseur(0, teinte)
		s.name = "Curseur_" + id
		r.add_child(s)
		var glisse := [false]
		s.drag_started.connect(func(): glisse[0] = true)
		s.drag_ended.connect(func(_c: bool):
			glisse[0] = false
			toucher(id)
			regler(id, int(s.value)))
		s.value_changed.connect(func(v: float):
			if not glisse[0] and int(v) != int(etat(id).valeur):
				toucher(id)
				regler(id, int(v)))
		ligne.curseur = s
		var val := _valeur("")
		val.name = "Valeur_" + id
		r.add_child(val)
		ligne.valeur = val
	else:
		r.add_child(_petit_gabi())
	if id != "general":
		var p := _pilule(essai_texte)
		p.name = "Essai_" + id
		p.pressed.connect(func(): essai(id))
		r.add_child(p)
		ligne.essai = p
		ligne.essai_texte = essai_texte
		var barres := Barres.new()
		barres.teinte = teinte
		barres.custom_minimum_size = Vector2(C.px(300), maxi(14, C.px(48)))
		barres.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		barres.mouse_filter = Control.MOUSE_FILTER_IGNORE
		barres.visible = false
		col.add_child(barres)
		ligne.barres = barres
	else:
		var vide := Control.new()
		vide.custom_minimum_size.x = C.px(210)
		r.add_child(vide)
	_lignes[id] = ligne
	return cadre

## Lignes à deux choix (« Niveau et potentiel », « Attributs ») : chaque bouton porte son propre exemple (même valeur
## montrée des deux façons), le choix courant en relief. Une seule ligne par réglage : la liste tient en 720p.
func _ligne_choix(id: String, nom: String, svg: String, teinte: Color, options: Array) -> Control:
	var cadre := PanelContainer.new()
	cadre.name = "AccueilGabiLigne_" + id
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cadre.size_flags_stretch_ratio = .8
	var r := C.h(24)
	cadre.add_child(r)
	var ic := Rg._image(svg, teinte, 52)
	ic.custom_minimum_size = Vector2(C.px(64), C.px(64))
	r.add_child(ic)
	var nl := C.label(nom, 44, Charte.CREME, true, 700)
	nl.custom_minimum_size.x = C.px(400)
	r.add_child(nl)
	var espace := Control.new()
	espace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(espace)
	var l := {"cadre": cadre, "teinte": teinte, "choix": {}}
	for option in options:
		var b := Button.new()
		b.name = "Choix_%s_%s" % [id, option.valeur]
		b.set_meta("immersive_style_applied", true)
		b.custom_minimum_size = Vector2(C.px(330), maxi(25, C.px(64)))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func(): choisir(id, str(option.valeur)))
		b.accessibility_name = "%s, %s" % [nom, option.libelle]
		var h := C.h(14)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.add_child(option.exemple.call())
		var t := C.label(str(option.libelle), 30, Charte.CREME, true, 700)
		h.add_child(t)
		for e in h.get_children(): e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		r.add_child(b)
		l.choix[str(option.valeur)] = b
	_lignes[id] = l
	return cadre

func _ex_lettre() -> Control:
	var i := 11
	var rond := PanelContainer.new()
	rond.add_theme_stylebox_override("panel", C.box(NotationStaff.couleur(i), Color.TRANSPARENT, 999, 8))
	var t := C.label(NotationStaff.texte_lettre(i), 30, NotationStaff.couleur_texte(i), true, 800)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rond.custom_minimum_size = Vector2(C.px(78), C.px(52))
	rond.add_child(t)
	return rond

func _ex_etoiles() -> Control:
	return C.label("★★★★☆", 34, Charte.DORE, false, 700)

func _ex_nombre(texte: String) -> Control:
	return C.label(texte, 40, Charte.CREME, true, 800)

func _style_ligne(id: String, active: bool) -> void:
	var l: Dictionary = _lignes[id]
	var st := C.box(Color(Charte.PANNEAU_3, .95) if active else Color(Charte.NOIR_PANNEAU, .9), Color(Charte.CREME, .45) if active else Charte.FILET, Charte.RAYON_PANNEAU, 22)
	st.border_width_left = maxi(4, C.px(10)) if active else 1
	if active: st.border_color = l.teinte
	(l.cadre as PanelContainer).add_theme_stylebox_override("panel", st)
	(l.cadre as Control).size_flags_stretch_ratio = .65 if id == "general" else (1.3 if active else 1.0)

## Remet chaque contrôle à l'état réel des réglages (sans écrire) : appelé après chaque geste.
func _rafraichir() -> void:
	for id in _lignes:
		var l: Dictionary = _lignes[id]
		var e := etat(id)
		var coupe: bool = sans_son or not pret()
		if l.has("bascule"):
			(l.bascule as CheckButton).set_pressed_no_signal(bool(e.actif))
			(l.bascule as CheckButton).disabled = coupe
		if l.has("curseur"):
			(l.curseur as HSlider).set_value_no_signal(float(e.valeur))
			(l.curseur as HSlider).editable = not coupe and (bool(e.actif) or id == "general")
			(l.valeur as Label).text = "%d %%" % int(e.valeur)
			(l.valeur as Label).add_theme_color_override("font_color", Charte.ROUGE if int(e.valeur) == 0 else Charte.CREME)
		if l.has("essai"):
			(l.essai as Button).disabled = coupe or not bool(e.actif)
		_style_ligne(id, id == _id_actif())
	for id in ["notation", "attributs"]:
		if not _lignes.has(id): continue
		var courant: String = str(etat(id).mode)
		for v in _lignes[id].choix:
			_style_choix(_lignes[id].choix[v] as Button, v == courant)
	var raisons: Array[String] = []
	if not _prefs().last_error.is_empty(): raisons.append(_prefs().last_error)
	var son := _son()
	if son != null and not son.last_error.is_empty(): raisons.append(son.last_error)
	if is_instance_valid(_erreur) and not _fin_demandee:
		_erreur.text = " ".join(raisons)
		_erreur.visible = not raisons.is_empty()
	if is_instance_valid(_portrait): _portrait.set_moment({"categorie": _pose(focus_id)})

## Ligne dépliée : celle qui joue, sinon celle que le joueur a touchée en dernier.
func _id_actif() -> String:
	for id in ["musique", "match", "voix", "effets"]:
		if _lignes.has(id) and joue(id): return id
	var cle := focus_id.replace("_off", "").replace("_test", "")
	return cle if _lignes.has(cle) else ""

func _synchroniser() -> void:
	for id in ["musique", "match", "voix", "effets"]:
		if not _lignes.has(id): continue
		var l: Dictionary = _lignes[id]
		var en_jeu := joue(id)
		var p := l.essai as Button
		var texte := ("■  Arrêter" if en_jeu else "▶  " + str(l.essai_texte))
		if p.text != texte:
			p.text = texte
			_style_pilule(p, en_jeu)
		(l.barres as Barres).visible = en_jeu or id == _id_actif()
		(l.barres as Barres).anime = en_jeu
	var actif := _id_actif()
	for id in _lignes:
		if (_lignes[id].cadre as Control).size_flags_stretch_ratio != (.65 if id == "general" else (1.3 if id == actif else 1.0)): _style_ligne(id, id == actif)
