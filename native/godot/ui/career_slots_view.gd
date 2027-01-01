extends Control
## Écran « Reprendre » (choix 24 C de Léo, 07/12/2026 ; maquette captures/audit-esthetique-20261207/maquettes/mes-carrieres/C)
## : remplace la fenêtre « Mes carrières ». La carrière en cours en grand sur la photo (rang, dernier score, prochain match,
## confiance du conseil, Reprendre), les autres carrières en lignes à droite (un clic ouvre, la corbeille demande une
## confirmation en place), Nouvelle carrière, parcours du manager, Retour. Plusieurs carrières : native/engine/career-slots.cjs
## (la carrière ouverte est enregistrée avant chaque changement). Entrée = Reprendre, Échap = Retour.
## Gabarit 2560 × 1440 (C.px) ; sans défilement de 1280 × 720 à 2560 × 1440, seule la liste de droite défile au-delà de 4.
## « Sauvegarder sous » (24/12/2026, comme FM) : la colonne de droite devient un nom à écrire et la liste des sauvegardes
## nommées à remplacer (confirmation en place) ; une sauvegarde nommée montre son nom, la date du jeu et la date réelle.
## L'Accueil montre le même écran dans sa page « Mes carrières » (accueil_pages.gd, `Carrieres` : sous-classe, `dans_accueil`) :
## sans carrière ouverte, la dernière carrière rangée prend la grande place.
## Exemple : `load("res://ui/career_slots_view.gd").open(app)`.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const EnPlace = preload("res://ui/confirmation_en_place.gd")
const Ferme = preload("res://ui/ferme.gd")
const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const PHOTO := "chargement-08"
const MARQUE = preload("res://branding/rugby-legacy-27-logo.png")
const LIGNES_MAX := 4
const COLONNE := 820.0
const HAUTEUR_LIGNE := 150.0
## Même limite que le moteur (career-slots.cjs, NOM_MAX).
const NOM_MAX := 60
## Couleur franche par division (palette commune), choisie d'après le nom.
const DIVISIONS := [Charte.CONFIANCE, Charte.MORAL, Charte.REPOS, Charte.INTENSIF, Charte.GAIN]
const CORBEILLE := "M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3"

var _app: Control
var _pending := ""
var _status: Label
var _status_texte := ""
var _status_alerte := false
var _liste: VBoxContainer
var _rendu_prevu := false
## Page « Sauvegarder sous » ouverte, et nom en cours de saisie (gardé quand l'écran se redessine).
var _sous := false
var _nom_saisi := ""
## Page de l'Accueil : ni voile ni piège de focus, « Retour » ramène au menu.
var dans_accueil := false

static func open(app: Control, start_new := false, sous := false) -> Control:
	app._clear_dialogs()
	var ancien := app.get_node_or_null("CareerSlots")
	if ancien != null:
		app.remove_child(ancien)
		ancien.queue_free()
	var vue: Control = load("res://ui/career_slots_view.gd").new()
	vue._app = app
	vue.name = "CareerSlots"
	if sous: vue._preparer_sous()
	app.add_child(vue)
	if start_new: vue._start_new()
	else: app._command("career_slots", {"action":"list"})
	return vue

## « Saison 2026-2027 · Journée 6 · Enregistrée le 06/12/2026 à 21:08 » (aussi lu par la page Mes carrières de l'Accueil).
static func describe(entry: Dictionary) -> String:
	var parts: Array[String] = []
	if est_nommee(entry): parts.append(str(entry.get("club", "Carrière")))
	if entry.get("season") != null: parts.append("Saison " + G.season_label(entry.season))
	if entry.get("round") != null: parts.append("Journée %d" % (int(entry.round) + 1))
	var jour := jour_jeu(entry)
	if not jour.is_empty(): parts.append(jour)
	var date := date_entree(entry)
	if not date.is_empty(): parts.append("Enregistrée le " + date.replace(" · ", " à "))
	return " · ".join(parts)

static func est_nommee(entry: Dictionary) -> bool:
	return entry.get("nom") != null and not str(entry.nom).is_empty()

## Partie mise de côté par un retour à la sauvegarde précédente (career-slots.cjs, `avantRetour`) : dit devant le club.
static func avant_retour(entry: Dictionary) -> String:
	return "Avant retour · " if entry.get("avantRetour") == true and not est_nommee(entry) else ""

## Titre d'une ligne : le nom choisi par le joueur, sinon le club.
static func titre_entree(entry: Dictionary) -> String:
	return str(entry.nom) if est_nommee(entry) else avant_retour(entry) + str(entry.get("club", "Carrière"))

## Date du jeu au moment de la sauvegarde : « 17 nov. 2026 » ; vide pour les carrières rangées avant le 24/12/2026.
static func jour_jeu(entry: Dictionary) -> String:
	var vue: Variant = entry.get("apercu")
	return date_jeu(str(vue.get("jour", ""))) if vue is Dictionary else ""

static func date_jeu(iso: String) -> String:
	var morceaux := iso.split("-")
	if morceaux.size() != 3 or not morceaux[1].is_valid_int() or not morceaux[2].is_valid_int(): return ""
	var mois := int(morceaux[1])
	return "%d %s %s" % [int(morceaux[2]), MOIS[mois - 1], morceaux[0]] if mois >= 1 and mois <= 12 else ""

## Date d'enregistrement d'une entrée du moteur : « savedAtLocal » (heure du PC au jour de l'enregistrement, été ou hiver,
## calculée par career-slots.cjs) ; sinon « savedAt » converti avec le décalage du jour.
static func date_entree(entry: Dictionary, avec_heure := true) -> String:
	var local := str(entry.get("savedAtLocal", "")) if entry.get("savedAtLocal") != null else ""
	if local.length() >= 16:
		return "%s/%s/%s" % [local.substr(8, 2), local.substr(5, 2), local.substr(0, 4)] + (" · " + local.substr(11, 5) if avec_heure else "")
	return date_locale(str(entry.get("savedAt", "")), avec_heure)

## Date d'enregistrement (UTC dans la liste du moteur) à l'heure du PC : « 06/12/2026 · 21:08 » ; vide si illisible.
static func date_locale(iso: String, avec_heure := true) -> String:
	if iso.length() < 16: return ""
	var unix := Time.get_unix_time_from_datetime_string(iso.substr(0, 19))
	if unix <= 0: return "%s/%s/%s" % [iso.substr(8, 2), iso.substr(5, 2), iso.substr(0, 4)] + (" · " + iso.substr(11, 5) if avec_heure else "")
	var local := Time.get_datetime_dict_from_unix_time(unix + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
	var jour := "%02d/%02d/%04d" % [local.day, local.month, local.year]
	return jour + (" · %02d:%02d" % [local.hour, local.minute] if avec_heure else "")

## Aperçu de la carrière ouverte, joint à « new » / « open » pour la ligne de la carrière rangée (career-slots.cjs, apercu).
static func apercu(model: Dictionary) -> Dictionary:
	var club: Variant = model.get("club")
	if not club is Dictionary or club.is_empty(): return {}
	var ident := G.identity(club)
	var identite := {}
	for cle in ["name", "abbr", "slug", "color", "color2"]:
		if ident.get(cle) != null and not str(ident.get(cle)).is_empty(): identite[cle] = str(ident.get(cle))
	if not identite.has("name"): identite["name"] = G.club_name(club)
	var meta: Dictionary = model.get("meta", {})
	var division := {}
	for league: Variant in model.get("leagues", []):
		if league is Dictionary and league.get("id") == meta.get("leagueId"): division = league
	var rang: Variant = club.get("rank")
	var trust: Variant = meta.get("trust")
	return {
		"club": identite,
		"league": str(division.get("name")) if division.get("name") != null else null,
		"rank": int(rang) if P.standings_open(club) and (rang is int or rang is float) and rang >= 1 else null,
		"teams": (division.get("rows") as Array).size() if division.get("rows") is Array else null,
		"last": dernier_score(model),
		"trust": roundi(clampf(float(trust), 0.0, 100.0)) if trust is int or trust is float else null,
		"jour": str(meta.get("calendarToday")) if meta.get("calendarToday") != null else null,
	}

## Dernier score du club [pour, contre], ou null avant le premier match.
static func dernier_score(model: Dictionary) -> Variant:
	var club_id: Variant = model.get("club", {}).get("id")
	var trouve: Variant = null
	var semaine := -INF
	for fixture: Variant in model.get("calendar", []):
		if not fixture is Dictionary or not fixture.get("played", false): continue
		var score: Variant = fixture.get("score")
		if not score is Array or score.size() != 2 or float(fixture.get("week", 0)) < semaine: continue
		var domicile: bool = fixture.get("home", {}).get("id") == club_id
		if not domicile and fixture.get("away", {}).get("id") != club_id: continue
		semaine = float(fixture.get("week", 0))
		trouve = [int(score[0]), int(score[1])] if domicile else [int(score[1]), int(score[0])]
	return trouve

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_app.bridge.career_slots_changed.connect(_on_slots)
	_app.bridge.command_failed.connect(_on_failure)
	get_viewport().size_changed.connect(_rendre_plus_tard)
	if not dans_accueil: _couvrir()
	_render()

## Plein écran par-dessus la carrière.
func _couvrir() -> void:
	# Même plan que les scènes immersives et le voile d'attente du moteur (z 100) : ajouté après une scène ouverte, l'écran
	# la couvre ; le voile d'attente, replacé en dernier à chaque commande, reste au-dessus de lui.
	z_index = 100
	# Tient lieu de fenêtre : Continuer, raccourcis et navigation du bureau dessous ne réagissent pas (navigation_controller,
	# raccourcis_clavier) ; le focus quitte la page dessous.
	add_to_group(&"ecran_fenetre")
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and not is_ancestor_of(focus): focus.release_focus()

func _exit_tree() -> void:
	if not is_instance_valid(_app): return
	# « Page précédente / suivante » grisés pendant l'écran : recalculés une fois l'écran parti.
	var navigation: Variant = _app.get("navigation_controller")
	if is_instance_valid(navigation) and navigation.has_method("_refresh_controls"): navigation.call_deferred("_refresh_controls")
	if _app.bridge == null: return
	if _app.bridge.career_slots_changed.is_connected(_on_slots): _app.bridge.career_slots_changed.disconnect(_on_slots)
	if _app.bridge.command_failed.is_connected(_on_failure): _app.bridge.command_failed.disconnect(_on_failure)

func _rendre_plus_tard() -> void:
	if _rendu_prevu: return
	_rendu_prevu = true
	(func():
		_rendu_prevu = false
		if is_inside_tree(): _render()).call_deferred()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if not dans_accueil and _piege_focus(event): return
	if not event.is_pressed() or event.is_echo() or _app.waiting: return
	if event.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		var bloc: Node = find_child("CareerSlotsConfirm", true, false)
		if bloc != null and not bloc.is_queued_for_deletion():
			bloc.get_parent().remove_child(bloc)
			bloc.queue_free()
			_ajuster_liste()
			_focus_nom()
			return
		if _sous: _quitter_sous()
		else: _fermer()
	elif event is InputEventKey and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
		var focus := get_viewport().gui_get_focus_owner()
		# Nom en cours de saisie : Entrée l'enregistre (text_submitted du champ).
		if _sous: return
		if focus != null and focus is BaseButton and is_ancestor_of(focus) and focus.name != "CareerSlotsResume": return
		if find_child("CareerSlotsResume", true, false) == null: return
		if dans_accueil and focus != null: return
		get_viewport().set_input_as_handled()
		_reprendre()

## Le focus reste dans l'écran, comme dans une fenêtre : Tab, Maj+Tab et les flèches passent d'une commande de l'écran à
## l'autre (en boucle), Ctrl/Alt+touche et Espace hors de l'écran sont avalés ; rien n'atteint la page cachée dessous.
func _piege_focus(event: InputEvent) -> bool:
	var touche := event as InputEventKey
	if touche == null: return false
	var code: int = touche.keycode if touche.keycode != 0 else touche.physical_keycode
	var focus := get_viewport().gui_get_focus_owner()
	var dedans := focus != null and is_ancestor_of(focus)
	if dedans and focus is LineEdit and _touche_de_saisie(touche, code): return false
	var sens := 0
	if code == KEY_TAB: sens = -1 if touche.shift_pressed else 1
	elif code == KEY_BACKTAB: sens = -1
	elif not touche.ctrl_pressed and not touche.alt_pressed and code in [KEY_UP, KEY_LEFT]: sens = -1
	elif not touche.ctrl_pressed and not touche.alt_pressed and code in [KEY_DOWN, KEY_RIGHT]: sens = 1
	if sens != 0 and not touche.ctrl_pressed and not touche.alt_pressed:
		get_viewport().set_input_as_handled()
		if touche.pressed: _deplacer_focus(focus if dedans else null, sens)
		return true
	if touche.ctrl_pressed or touche.alt_pressed or touche.meta_pressed or (code == KEY_SPACE and not dedans):
		get_viewport().set_input_as_handled()
		return true
	return false

## Touches qui servent à écrire le nom : curseur, copier-coller, AltGr (é, @, # selon le clavier).
func _touche_de_saisie(touche: InputEventKey, code: int) -> bool:
	if code in [KEY_LEFT, KEY_RIGHT, KEY_HOME, KEY_END, KEY_BACKSPACE, KEY_DELETE] and not touche.alt_pressed: return true
	if touche.ctrl_pressed and touche.alt_pressed: return touche.unicode >= 32
	return (touche.ctrl_pressed or touche.meta_pressed) and not touche.alt_pressed and code in [KEY_A, KEY_C, KEY_V, KEY_X, KEY_Z]

func _focusables() -> Array[Control]:
	var liste: Array[Control] = []
	for noeud in find_children("*", "Control", true, false):
		var control := noeud as Control
		if control.focus_mode == Control.FOCUS_NONE or not control.is_visible_in_tree() or control.is_queued_for_deletion(): continue
		if control is BaseButton and (control as BaseButton).disabled: continue
		liste.append(control)
	return liste

func _deplacer_focus(depuis: Control, sens: int) -> void:
	var liste := _focusables()
	if liste.is_empty(): return
	var index := liste.find(depuis)
	var cible: Control = liste[0 if sens > 0 else liste.size() - 1] if index < 0 else liste[posmod(index + sens, liste.size())]
	cible.grab_focus()
	var defile := cible.get_parent()
	while defile != null and defile != self and not defile is ScrollContainer: defile = defile.get_parent()
	if defile is ScrollContainer: (defile as ScrollContainer).ensure_control_visible(cible)

func _unhandled_key_input(_event: InputEvent) -> void:
	if is_visible_in_tree() and not dans_accueil: get_viewport().set_input_as_handled()

func _fermer() -> void:
	if not _pending.is_empty(): return
	queue_free()

## « Reprendre » : la carrière en cours est dessous, l'écran se ferme.
func _reprendre() -> void:
	_fermer()

# --- Données ------------------------------------------------------------------------------------------------------------

func _actuelle() -> Dictionary:
	var active: Variant = _app.bridge.career_slots.get("active")
	if not active is Dictionary: return {}
	return active

## Carrière rangée montrée en grand quand aucune n'est ouverte (Accueil seulement) ; {} sinon.
func _en_vedette() -> Dictionary:
	return {}

## Les autres carrières, sans celle montrée en grand.
func _autres() -> Array:
	var vedette := str(_en_vedette().get("id", ""))
	return (_app.bridge.career_slots.get("saved", []) as Array).filter(func(e: Dictionary) -> bool: return str(e.get("id", "")) != vedette)

## Sélectionneur ou manager sans club : le club simulé derrière ne se montre jamais.
func _sans_club() -> bool:
	return _modele_ouvert() and _app.Immersive.Selections.nation_only(_app.model)

## Identité de la carrière en cours (club, ou nom du poste sans club).
func _club_ouvert() -> Dictionary:
	if _sans_club():
		var poste: String = _app.Immersive.Selections.nom_poste(_app.model)
		return {"name": poste, "abbr": _initiales(poste)}
	return _app.model.get("club", {}) if _modele_ouvert() else _club(_actuelle())

func _modele_ouvert() -> bool:
	return _app._has_career() and _app.model.get("club") is Dictionary and not (_app.model.club as Dictionary).is_empty()

static func _couleur_rang(rang: Variant, equipes: Variant) -> Color:
	if not (rang is int or rang is float): return Charte.IVOIRE
	if int(rang) == 1: return Charte.OR
	var n := int(equipes) if equipes is int or equipes is float else 0
	if n >= 3 and int(rang) <= ceili(n / 3.0): return Charte.GAIN
	if n >= 3 and int(rang) > n - ceili(n / 3.0): return Charte.PERTE
	return Charte.IVOIRE

static func _ordinal(rang: Variant) -> String:
	if not (rang is int or rang is float) or rang < 1: return "—"
	return "1er" if int(rang) == 1 else "%de" % int(rang)

static func _couleur_division(nom: String) -> Color:
	var somme := 0
	for i in nom.length(): somme += nom.unicode_at(i)
	return DIVISIONS[somme % DIVISIONS.size()]

static func _initiales(nom: String) -> String:
	var lettres := ""
	for mot in nom.split(" ", false):
		if mot.length() > 2 or mot == mot.to_upper(): lettres += mot.substr(0, 1).to_upper()
	return lettres.substr(0, 3) if not lettres.is_empty() else "XV"

## Club d'une ligne : identité de l'aperçu, sinon le seul nom (anciennes carrières rangées).
static func _club(entry: Dictionary) -> Dictionary:
	var vue: Variant = entry.get("apercu")
	var club: Dictionary = (vue.get("club") as Dictionary).duplicate() if vue is Dictionary and vue.get("club") is Dictionary else {}
	if not club.has("name"): club["name"] = str(entry.get("club", "Carrière"))
	if not club.has("abbr"): club["abbr"] = _initiales(str(club.name))
	return club

# --- Pièces -------------------------------------------------------------------------------------------------------------

func _texte(texte: Variant, taille: float, couleur: Color, police: Font = null) -> Label:
	var label := C.label(texte, int(taille), couleur, true, 700)
	if police != null: label.add_theme_font_override("font", police)
	return label

func _pastille(texte: String, couleur: Color, taille := 20.0, fond_alpha := .22) -> PanelContainer:
	var cadre := PanelContainer.new()
	cadre.set_meta("immersive_style_applied", true)
	var style := C.box(Color(couleur, fond_alpha), Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
	style.content_margin_left = C.px(12)
	style.content_margin_right = C.px(12)
	style.content_margin_top = C.px(2)
	style.content_margin_bottom = C.px(2)
	style.shadow_size = 0
	cadre.add_theme_stylebox_override("panel", style)
	cadre.add_child(_texte(texte.to_upper(), taille, couleur.lightened(.25)))
	cadre.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return cadre

func _touche(texte: String) -> PanelContainer:
	var cadre := _pastille(texte, Charte.IVOIRE_2, 17, .14)
	return cadre

func _resultat(score: Variant, taille := 30.0) -> HBoxContainer:
	var ligne := C.h(8)
	if not score is Array or score.size() != 2:
		ligne.add_child(_texte("—", taille, Charte.IVOIRE_2))
		return ligne
	var pour := int(score[0])
	var contre := int(score[1])
	var couleur := Charte.GAIN if pour > contre else Charte.PERTE if pour < contre else Charte.IVOIRE_2
	var pion := PanelContainer.new()
	pion.set_meta("immersive_style_applied", true)
	var rond := C.box(couleur, Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
	rond.shadow_size = 0
	pion.add_theme_stylebox_override("panel", rond)
	pion.custom_minimum_size = Vector2(C.px(taille * .95), C.px(taille * .95))
	pion.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lettre := _texte("V" if pour > contre else "D" if pour < contre else "N", taille * .6, Charte.PANNEAU)
	lettre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lettre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pion.add_child(lettre)
	ligne.add_child(pion)
	ligne.add_child(_texte("%d-%d" % [pour, contre], taille, Charte.IVOIRE, Charte.TITRE_EXTRA))
	return ligne

func _icone_corbeille(couleur: Color) -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#%s" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>' % [CORBEILLE, couleur.to_html(false)]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK: return null
	return ImageTexture.create_from_image(image)

func _bouton_corbeille(nom: String, appel: Callable) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.icon = _icone_corbeille(Charte.PERTE)
	bouton.expand_icon = true
	bouton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bouton.tooltip_text = "Supprimer"
	bouton.accessibility_name = "Supprimer cette carrière"
	bouton.custom_minimum_size = Vector2(C.px(56), C.px(56))
	bouton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for look in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := C.box(Color(Charte.PERTE, .3 if look in ["hover", "pressed"] else .16), Charte.OR if look == "focus" else Color.TRANSPARENT, 10, 12)
		style.shadow_size = 0
		bouton.add_theme_stylebox_override(look, style)
	bouton.set_meta("style_charte", true)
	bouton.disabled = _app.waiting or not _pending.is_empty()
	bouton.pressed.connect(appel)
	return bouton

## Tout ce qui n'est pas un bouton laisse passer le clic (lignes cliquables : bouton parent).
static func _transparent(noeud: Node) -> void:
	for enfant in noeud.get_children():
		if enfant is BaseButton: continue
		if enfant is Control: (enfant as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_transparent(enfant)

class Tirets extends Control:
	var couleur := Charte.OR
	func _draw() -> void:
		var r := Rect2(Vector2.ONE, size - Vector2(2, 2))
		var pas := maxf(6.0, C.px(10))
		for coin in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
			draw_dashed_line(coin[0], coin[1], Color(couleur, .7), maxf(1.0, C.px(2)), pas)

class Barre extends Control:
	var part := 0.0
	var couleur := Charte.OR
	func _draw() -> void:
		var h := size.y
		draw_rect(Rect2(0, 0, size.x, h), Charte.PANNEAU_3)
		if part > 0.0: draw_rect(Rect2(0, 0, size.x * clampf(part, 0.0, 1.0), h), couleur)

# --- Rendu --------------------------------------------------------------------------------------------------------------

func _render() -> void:
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	_liste = null
	var vue := get_viewport_rect().size
	# Même règle que l'Accueil et la création : la densité suit la taille de l'écran.
	C.configure(vue.y, vue.x)
	var fond := ColorRect.new()
	fond.color = Charte.PANNEAU
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var photo := C.photo(PHOTO, Vector2.ZERO, true, .4)
	photo.name = "CareerSlotsPhoto"
	add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Photo plus large que l'écran à gauche : le manager qui marche vers les poteaux (aux 4/5 de l'image) tombe au
	# milieu de la colonne de gauche, comme sur la maquette.
	photo.anchor_left = -.6
	photo.anchor_right = .68
	_voile(Vector2.RIGHT, Vector2(.38, 0), Color(Charte.PANNEAU, 0.0), Charte.PANNEAU, .68)
	_voile(Vector2.DOWN, Vector2(0, .45), Color(Charte.PANNEAU, 0.0), Color(Charte.PANNEAU, .82), .68)
	var marges := C.margin(86)
	marges.name = "CareerSlotsPage"
	marges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(marges)
	var rangee := C.h(140)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marges.add_child(rangee)
	var gauche := C.v(0)
	gauche.name = "CareerSlotsCurrent"
	C.fill(gauche, true)
	gauche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(gauche)
	var droite := C.v(0)
	droite.name = "CareerSlotsOthers"
	droite.custom_minimum_size.x = C.px(COLONNE)
	droite.size_flags_vertical = Control.SIZE_EXPAND_FILL
	droite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(droite)
	var largeur_gauche := vue.x - C.px(86) * 2 - C.px(140) - C.px(COLONNE)
	_gauche(gauche, largeur_gauche)
	if _sous: _droite_sous(droite)
	else: _droite(droite)
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null or not is_ancestor_of(focus) or focus.is_queued_for_deletion():
		var cible := find_child("CareerSlotsResume", true, false) as Control
		if cible == null: cible = find_child("CareerSlotsNew", true, false) as Control
		if _sous: _focus_nom.call_deferred()
		elif cible != null: cible.grab_focus.call_deferred()

func _voile(sens: Vector2, depart: Vector2, de: Color, vers: Color, droite: float) -> void:
	var degrade := Gradient.new()
	degrade.set_color(0, de)
	degrade.set_color(1, vers)
	var texture := GradientTexture2D.new()
	texture.gradient = degrade
	texture.fill_from = depart
	texture.fill_to = sens
	var voile := TextureRect.new()
	voile.texture = texture
	voile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	voile.stretch_mode = TextureRect.STRETCH_SCALE
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voile.anchor_right = droite
	add_child(voile)

## Colonne de gauche : logo, puis la carrière en cours en grand, ses quatre repères et Reprendre.
func _gauche(colonne: VBoxContainer, largeur: float) -> void:
	# Logo officiel transparent (même fichier que l'Accueil), au ratio de la texture.
	var logo := TextureRect.new()
	logo.name = "CareerSlotsLogo"
	logo.texture = MARQUE
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var largeur_logo := C.px(330)
	logo.custom_minimum_size = Vector2(largeur_logo, roundf(largeur_logo * MARQUE.get_height() / maxf(1.0, MARQUE.get_width())))
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	colonne.add_child(logo)
	var vide := Control.new()
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonne.add_child(vide)
	var active := _actuelle()
	var vedette := _en_vedette() if active.is_empty() else {}
	if active.is_empty() and vedette.is_empty():
		_sans_carriere(colonne, largeur)
		return
	var ouvert := not active.is_empty() and _modele_ouvert()
	var national := _sans_club()
	if active.is_empty(): active = vedette
	var model: Dictionary = _app.model if ouvert else {}
	var vue: Dictionary = {}
	if ouvert and not national: vue = apercu(model)
	elif not ouvert and active.get("apercu") is Dictionary: vue = active.apercu
	var club: Dictionary = _club_ouvert() if vedette.is_empty() else _club(vedette)
	# Blason, surtitre, nom, division et saison.
	var tete := C.h(40)
	tete.name = "CareerSlotsHero"
	colonne.add_child(tete)
	var blason: Control = _app.Immersive.Selections.nation_badge(_app.Immersive.Selections.managed_team(model), C.px(210)) if national else G.crest(club, C.px(210))
	if national: blason.custom_minimum_size = Vector2(C.px(210), C.px(210))
	blason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(blason)
	var pile := C.v(6)
	pile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	C.fill(pile)
	tete.add_child(pile)
	var surtitre := "▶  Carrière en cours"
	if not vedette.is_empty(): surtitre = str(vedette.nom) if est_nommee(vedette) else avant_retour(vedette) + "Dernière carrière"
	pile.add_child(_pastille(surtitre, Charte.OR, 19, .2))
	var nom := G.club_name(club).to_upper()
	var taille := 146.0
	var budget := largeur - C.px(210) - C.px(40) - C.px(8)
	while taille > 56.0 and Charte.TITRE_FICHE.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, C.px(taille)).x > budget: taille -= 4.0
	var titre := _texte(nom, taille, Charte.IVOIRE, Charte.TITRE_FICHE)
	titre.name = "CareerSlotsCurrentName"
	pile.add_child(titre)
	var ligne := C.h(14)
	pile.add_child(ligne)
	var division: Variant = vue.get("league")
	if division != null: ligne.add_child(_pastille(str(division), _couleur_division(str(division)), 21))
	var saison: Array[String] = []
	if active.get("season") != null: saison.append("Saison " + G.season_label(active.season))
	if active.get("round") != null and not national: saison.append("Journée %d" % (int(active.round) + 1))
	var sous_titre := _texte(" · ".join(saison), 26, Charte.IVOIRE_2)
	sous_titre.name = "CareerSlotsCurrentSeason"
	ligne.add_child(sous_titre)
	colonne.add_child(_espace(42))
	if not vue.is_empty(): colonne.add_child(_reperes(model, vue))
	colonne.add_child(_espace(36))
	# Suppression de la carrière montrée en grand : la confirmation s'ouvre au-dessus des boutons.
	var place := C.v(0)
	place.name = "CareerSlotsHeroConfirm"
	colonne.add_child(place)
	# Reprendre, puis la date d'enregistrement.
	var bas := C.h(22)
	colonne.add_child(bas)
	var reprendre := _bouton_or("CareerSlotsResume", "▶   Reprendre", _reprendre if vedette.is_empty() else _open.bind(str(vedette.get("id", ""))))
	reprendre.disabled = not _pending.is_empty()
	bas.add_child(reprendre)
	var entree := _touche("Entrée")
	entree.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bas.add_child(entree)
	if not vedette.is_empty():
		bas.add_child(_bouton_corbeille("CareerSlotsRemove_" + str(vedette.id), func(): _confirmer_vedette(vedette, place)))
	elif not _sous and not dans_accueil:
		var sous := _contour("CareerSlotsSaveAs", "Sauvegarder sous", _ouvrir_sous)
		sous.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Ferme.si(sous, _app.match_in_progress(), "match")
		Ferme.occupe(sous, _app.waiting or not _pending.is_empty() or not _app._has_career())
		bas.add_child(sous)
	var milieu := Control.new()
	milieu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.fill(milieu)
	bas.add_child(milieu)
	var date := date_entree(active)
	if not date.is_empty():
		var sauve := C.h(10)
		sauve.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sauve.add_child(C.icon("save", 26, Charte.IVOIRE_2))
		var texte := _texte("Sauvegardée le " + date, 22, Charte.IVOIRE_2)
		texte.add_theme_font_override("font", Charte.TEXTE)
		texte.name = "CareerSlotsSavedAt"
		sauve.add_child(texte)
		bas.add_child(sauve)

## Le bouton doré de l'écran : reprendre, ou commencer quand il n'y a aucune carrière.
func _bouton_or(nom: String, texte: String, appel: Callable) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.text = texte
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.set_meta("style_charte", true)
	C.style_bouton_ivoire_plein(bouton, 42)
	bouton.add_theme_font_override("font", C.BOLD)
	for look in ["normal", "hover", "pressed", "focus"]:
		var style := bouton.get_theme_stylebox(look).duplicate() as StyleBoxFlat
		style.content_margin_left = C.px(54)
		style.content_margin_right = C.px(54)
		style.content_margin_top = C.px(16)
		style.content_margin_bottom = C.px(16)
		if look == "focus":
			style.border_color = Charte.IVOIRE
			style.set_border_width_all(maxi(2, C.px(3)))
		bouton.add_theme_stylebox_override(look, style)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.pressed.connect(appel)
	return bouton

## Aucune carrière : rien à montrer depuis une carrière ; l'Accueil y met le départ (accueil_pages.gd).
func _sans_carriere(_colonne: VBoxContainer, _largeur: float) -> void:
	pass

func _espace(hauteur: float) -> Control:
	var vide := Control.new()
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vide.custom_minimum_size.y = C.px(hauteur)
	return vide

## Les quatre repères de la carrière en cours : rang, dernier match, prochain match, confiance du conseil.
func _reperes(model: Dictionary, vue: Dictionary) -> PanelContainer:
	var cadre := PanelContainer.new()
	cadre.name = "CareerSlotsFigures"
	cadre.set_meta("immersive_style_applied", true)
	var style := C.box(Color(Charte.PANNEAU, .86), Color(Charte.IVOIRE, .14), 18, 0)
	style.content_margin_top = C.px(24)
	style.content_margin_bottom = C.px(24)
	cadre.add_theme_stylebox_override("panel", style)
	var ligne := C.h(0)
	cadre.add_child(ligne)
	# Rang.
	var rang := _cellule(ligne, "Rang", "CareerSlotsRank")
	var r := C.h(10)
	rang.add_child(r)
	r.add_child(_texte(_ordinal(vue.get("rank")), 50, _couleur_rang(vue.get("rank"), vue.get("teams")), Charte.TITRE_EXTRA))
	if vue.get("rank") != null and vue.get("teams") != null:
		var sur := _texte("/ %d" % int(vue.teams), 22, Charte.IVOIRE_2)
		sur.size_flags_vertical = Control.SIZE_SHRINK_END
		r.add_child(sur)
	# Dernier match.
	_cellule(ligne, "Dernier match", "CareerSlotsLast").add_child(_resultat(vue.get("last"), 40))
	# Carrière rangée : son calendrier n'est pas lu, la date du jeu dit où elle en est.
	if model.is_empty():
		var jour := date_jeu(str(vue.get("jour", "")))
		_cellule(ligne, "Date du jeu", "CareerSlotsDay").add_child(_texte(jour if not jour.is_empty() else "—", 40, Charte.IVOIRE, Charte.TITRE_EXTRA))
	else: _prochain_match(ligne, model)
	_confiance(ligne, vue.get("trust"))
	return cadre

func _prochain_match(ligne: HBoxContainer, model: Dictionary) -> void:
	var prochain := _cellule(ligne, "Prochain match", "CareerSlotsNext")
	var rencontre := P.next_fixture(model)
	if rencontre.is_empty(): prochain.add_child(_texte("—", 40, Charte.IVOIRE_2))
	else:
		var club_id: Variant = model.get("club", {}).get("id")
		var domicile: bool = rencontre.get("home", {}).get("id") == club_id
		var adversaire: Dictionary = rencontre.get("away", {}) if domicile else rencontre.get("home", {})
		var p := C.h(12)
		prochain.add_child(p)
		var petit := G.crest(adversaire, C.px(52))
		petit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.add_child(petit)
		var noms := C.v(0)
		p.add_child(noms)
		var nom := _texte(G.club_name(adversaire), 30, Charte.IVOIRE, C.BOLD)
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nom.custom_minimum_size.x = C.px(220)
		noms.add_child(nom)
		var quand: Array[String] = []
		var jour := P.fixture_date(rencontre)
		if not jour.is_empty(): quand.append(jour)
		quand.append("domicile" if domicile else "extérieur")
		var detail := _texte(" · ".join(quand), 19, Charte.IVOIRE_2)
		detail.add_theme_font_override("font", Charte.TEXTE)
		noms.add_child(detail)

func _confiance(ligne: HBoxContainer, valeur: Variant) -> void:
	var confiance := _cellule(ligne, "Confiance du conseil", "CareerSlotsTrust", false)
	if valeur == null: confiance.add_child(_texte("—", 50, Charte.IVOIRE_2))
	else:
		var couleur := Charte.GAIN if int(valeur) >= 65 else Charte.INTENSIF if int(valeur) >= 40 else Charte.PERTE
		var c := C.h(10)
		confiance.add_child(c)
		c.add_child(_texte(str(int(valeur)), 50, couleur, Charte.TITRE_EXTRA))
		var sur := _texte("/ 100", 22, Charte.IVOIRE_2)
		sur.size_flags_vertical = Control.SIZE_SHRINK_END
		c.add_child(sur)
		var barre := Barre.new()
		barre.part = float(valeur) / 100.0
		barre.couleur = couleur
		barre.custom_minimum_size = Vector2(0, maxf(4.0, C.px(9)))
		barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		confiance.add_child(barre)

func _cellule(ligne: HBoxContainer, titre: String, nom: String, filet := true) -> VBoxContainer:
	var marge := MarginContainer.new()
	marge.name = nom
	for bord in ["left", "right"]: marge.add_theme_constant_override("margin_" + bord, C.px(38))
	C.fill(marge)
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(marge)
	var pile := C.v(8)
	marge.add_child(pile)
	pile.add_child(_texte(titre.to_upper(), 19, Charte.IVOIRE_2))
	if filet:
		var filet_trait := VSeparator.new()
		var style := StyleBoxLine.new()
		style.color = Color(Charte.IVOIRE, .12)
		style.vertical = true
		filet_trait.add_theme_stylebox_override("separator", style)
		ligne.add_child(filet_trait)
	return pile

## Colonne de droite : les autres carrières, Nouvelle carrière, parcours du manager, Retour.
func _droite(colonne: VBoxContainer) -> void:
	var rangees := _autres()
	var tete := C.h(16)
	colonne.add_child(tete)
	var icone := C.icon("folder", 32, Charte.IVOIRE)
	icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(icone)
	var titre := _texte(_titre_autres(rangees), 50, Charte.IVOIRE, Charte.TITRE_FICHE)
	C.fill(titre)
	tete.add_child(titre)
	var compte := _pastille(str(rangees.size()), Charte.IVOIRE_2, 19, .16)
	compte.name = "CareerSlotsCount"
	compte.visible = not dans_accueil or not rangees.is_empty()
	tete.add_child(compte)
	colonne.add_child(_espace(16))
	colonne.add_child(C.rule())
	if rangees.is_empty(): _sans_autres(colonne)
	else:
		_liste_defilante(colonne, rangees, LIGNES_MAX)
	colonne.add_child(_espace(34))
	colonne.add_child(_nouvelle())
	colonne.add_child(_espace(34))
	colonne.add_child(C.rule())
	colonne.add_child(_espace(26))
	colonne.add_child(_parcours(_app.bridge.career_slots.get("saved", [])))
	_pied(colonne)

func _titre_autres(_rangees: Array) -> String: return "AUTRES SAUVEGARDES"

## Aucune autre carrière : deux emplacements libres.
func _sans_autres(colonne: VBoxContainer) -> void:
	for i in 2: colonne.add_child(_silhouette(i))

## Bas de la colonne de droite : message, puis Retour (Annuler dans « Sauvegarder sous »).
func _pied(colonne: VBoxContainer) -> void:
	var vide := Control.new()
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonne.add_child(vide)
	_status = C.wrap(_status_texte, 20, Charte.PERTE if _status_alerte else Charte.IVOIRE_2)
	_status.name = "CareerSlotsStatus"
	colonne.add_child(_status)
	colonne.add_child(_espace(10))
	var retour := _contour(_nom_retour(), "←  Annuler" if _sous else _mot_retour(), _quitter_sous if _sous else _fermer)
	retour.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	retour.disabled = not _pending.is_empty()
	var bas := C.h(12)
	bas.add_child(retour)
	var echap := _touche("Échap")
	echap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bas.add_child(echap)
	colonne.add_child(bas)

func _nom_retour() -> String: return "CareerSlotsBack"
func _mot_retour() -> String: return "←  Retour"

func _liste_defilante(colonne: VBoxContainer, rangees: Array, lignes: int) -> void:
	var defile := ScrollContainer.new()
	defile.name = "CareerSlotsScroll"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.custom_minimum_size.y = mini(rangees.size(), lignes) * (C.px(HAUTEUR_LIGNE) + 1)
	colonne.add_child(defile)
	_liste = C.v(0)
	_liste.name = "CareerSlotsList"
	C.fill(_liste)
	defile.add_child(_liste)
	for entry: Dictionary in rangees: _ligne(entry)
	_ajuster_liste.call_deferred()

func _contour(nom: String, texte: String, appel: Callable) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.text = texte
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.set_meta("style_charte", true)
	C.style_bouton_contour(bouton, 24)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.pressed.connect(appel)
	return bouton

# --- Sauvegarder sous ---------------------------------------------------------------------------------------------------

func _nommees() -> Array:
	return (_app.bridge.career_slots.get("saved", []) as Array).filter(est_nommee)

## Nom proposé, comme dans FM : le club et la date du jeu.
func _nom_propose() -> String:
	var club := G.club_name(_app.model.club) if _modele_ouvert() else str(_actuelle().get("club", "Ma carrière"))
	var jour := date_jeu(str(_app.model.get("meta", {}).get("calendarToday", "")))
	return (club.substr(0, NOM_MAX - jour.length() - 1) + " " + jour).strip_edges()

func _preparer_sous() -> void:
	_sous = true
	_nom_saisi = _nom_propose()

func _ouvrir_sous() -> void:
	if _app.waiting or not _pending.is_empty(): return
	_preparer_sous()
	_status_texte = ""
	_render()
	_focus_nom.call_deferred()

func _quitter_sous() -> void:
	if not _pending.is_empty(): return
	_sous = false
	_status_texte = ""
	_status_alerte = false
	_render()

func _champ_nom() -> LineEdit:
	return find_child("CareerSlotsNom", true, false) as LineEdit

func _focus_nom() -> void:
	var champ := _champ_nom()
	if champ == null or not champ.is_inside_tree(): return
	champ.grab_focus()
	if champ.text == _nom_propose(): champ.select_all()
	else: champ.caret_column = champ.text.length()

## Colonne de droite de « Sauvegarder sous » : le nom, Enregistrer, puis les sauvegardes nommées (un clic reprend leur nom).
func _droite_sous(colonne: VBoxContainer) -> void:
	var tete := C.h(16)
	colonne.add_child(tete)
	var icone := C.icon("save", 32, Charte.IVOIRE)
	icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(icone)
	tete.add_child(_texte("SAUVEGARDER SOUS", 50, Charte.IVOIRE, Charte.TITRE_FICHE))
	colonne.add_child(_espace(16))
	colonne.add_child(C.rule())
	colonne.add_child(_espace(26))
	colonne.add_child(_texte("NOM DE LA SAUVEGARDE", 19, Charte.IVOIRE_2))
	colonne.add_child(_espace(10))
	var rangee := C.h(16)
	colonne.add_child(rangee)
	var champ := LineEdit.new()
	champ.name = "CareerSlotsNom"
	champ.text = _nom_saisi
	champ.max_length = NOM_MAX
	champ.accessibility_name = "Nom de la sauvegarde"
	champ.editable = _pending.is_empty()
	champ.add_theme_font_override("font", C.BODY)
	champ.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(26)))
	champ.add_theme_constant_override("minimum_character_width", 1)
	champ.add_theme_color_override("font_color", Charte.IVOIRE)
	for look in ["normal", "focus", "read_only"]:
		var style := C.box(Charte.PANNEAU_3 if look == "focus" else Charte.PANNEAU_2, Charte.IVOIRE if look == "focus" else Charte.FILET, Charte.RAYON_CARTE, 18)
		style.content_margin_top = C.px(12)
		style.content_margin_bottom = C.px(12)
		style.shadow_size = 0
		champ.add_theme_stylebox_override(look, style)
	C.fill(champ)
	champ.text_changed.connect(func(texte: String): _nom_saisi = texte)
	champ.text_submitted.connect(func(_texte_saisi: String): _enregistrer_sous())
	rangee.add_child(champ)
	var bouton := Button.new()
	bouton.name = "CareerSlotsSaveAsOk"
	bouton.text = "Enregistrer"
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.set_meta("style_charte", true)
	C.style_bouton_ivoire_plein(bouton, 26)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Ferme.occupe(bouton, _app.waiting or not _pending.is_empty())
	bouton.pressed.connect(_enregistrer_sous)
	rangee.add_child(bouton)
	var confirmation := C.v(0)
	confirmation.name = "CareerSlotsReplace"
	colonne.add_child(_espace(16))
	colonne.add_child(confirmation)
	colonne.add_child(_espace(10))
	colonne.add_child(C.wrap("Ta carrière continue ensuite de s’enregistrer toute seule ; cette sauvegarde, elle, ne bouge plus.", 20, Charte.IVOIRE_2))
	var nommees := _nommees()
	if not nommees.is_empty():
		colonne.add_child(_espace(34))
		colonne.add_child(_texte("OU REMPLACER UNE SAUVEGARDE", 21, Charte.OR))
		colonne.add_child(_espace(10))
		_liste_defilante(colonne, nommees, LIGNES_MAX - 1)
	_pied(colonne)

func _choisir_nom(nom: String) -> void:
	_nom_saisi = nom
	var champ := _champ_nom()
	if champ == null: return
	champ.text = nom
	_enregistrer_sous()

func _enregistrer_sous() -> void:
	if _app.waiting or not _pending.is_empty(): return
	var nom := " ".join(_nom_saisi.strip_edges().split(" ", false))
	if nom.is_empty():
		_message("Donne un nom à ta sauvegarde.", true)
		_focus_nom()
		return
	_message("", false)
	for entry: Dictionary in _nommees():
		if str(entry.nom).to_lower() != nom.to_lower(): continue
		var id := str(entry.id)
		EnPlace.ouvrir(_app, find_child("CareerSlotsReplace", true, false), "CareerSlotsConfirm", "Remplacer cette sauvegarde ?",
			["« %s » · %s" % [str(entry.nom), describe(entry)], "L’ancienne version sera perdue."], "Remplacer",
			func(): _send("save_as", {"nom": nom, "id": id, "confirmed": true}, "Enregistrement…"))
		return
	_send("save_as", {"nom": nom}, "Enregistrement…")

func _silhouette(rang: int) -> Control:
	var ligne := C.h(22)
	ligne.custom_minimum_size.y = C.px(HAUTEUR_LIGNE)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blason := Tirets.new()
	blason.couleur = Charte.IVOIRE_3
	blason.custom_minimum_size = Vector2(C.px(80), C.px(90))
	blason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(blason)
	var traits := C.v(14)
	traits.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(traits)
	for largeur in [400.0, 240.0]:
		var filet_trait := Barre.new()
		filet_trait.custom_minimum_size = Vector2(C.px(largeur), C.px(20))
		filet_trait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		traits.add_child(filet_trait)
	ligne.name = "CareerSlotsPlaceholder%d" % rang
	return ligne

func _ligne(entry: Dictionary) -> void:
	var id := str(entry.id)
	var vue: Dictionary = entry.get("apercu") if entry.get("apercu") is Dictionary else {}
	var club := _club(entry)
	var bouton := Button.new()
	bouton.name = "CareerSlotsOpen_" + id
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.custom_minimum_size.y = C.px(HAUTEUR_LIGNE)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var nommee := est_nommee(entry)
	bouton.accessibility_name = ("Remplacer " if _sous else "Ouvrir ") + titre_entree(entry)
	bouton.set_meta("style_charte", true)
	for look in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(Charte.IVOIRE, .06) if look in ["hover", "pressed"] else Color(0, 0, 0, 0)
		style.border_color = Charte.OR if look == "focus" else Color(Charte.IVOIRE, .1)
		style.border_width_bottom = 1
		if look == "focus": style.set_border_width_all(2)
		bouton.add_theme_stylebox_override(look, style)
	bouton.disabled = _app.waiting or not _pending.is_empty()
	bouton.pressed.connect(func():
		if _sous: _choisir_nom(str(entry.nom))
		else: _open(id))
	_liste.add_child(bouton)
	var marge := MarginContainer.new()
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marge.add_theme_constant_override("margin_left", C.px(4))
	marge.add_theme_constant_override("margin_right", C.px(4))
	bouton.add_child(marge)
	var ligne := C.h(22)
	marge.add_child(ligne)
	var blason := G.crest(club, C.px(86))
	blason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(blason)
	var pile := C.v(6)
	pile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	C.fill(pile)
	ligne.add_child(pile)
	var nom := _texte((avant_retour(entry) + str(club.name)).to_upper(), 34, Charte.IVOIRE, Charte.TITRE_FICHE)
	nom.name = "CareerSlotsName"
	# Nom choisi par le joueur : tel qu'il l'a écrit.
	if nommee: nom.text = str(entry.nom)
	# Retour à la ligne permis : le nom n'impose aucune largeur, la colonne de droite garde la sienne.
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pile.add_child(nom)
	# Jamais de « … » : un nom long rapetisse pour tenir dans la largeur de la ligne, puis passe sur deux lignes.
	pile.resized.connect(_ajuster_nom.bind(nom, pile, bouton, marge))
	if vue.get("league") != null and not nommee:
		var division := _pastille(str(vue.league), _couleur_division(str(vue.league)), 16)
		pile.add_child(division)
	var details := C.h(8)
	pile.add_child(details)
	var morceaux: Array[String] = []
	if entry.get("season") != null: morceaux.append("Saison " + G.season_label(entry.season))
	if entry.get("round") != null: morceaux.append("J%d" % (int(entry.round) + 1))
	if nommee: morceaux.push_front(str(club.name))
	if not jour_jeu(entry).is_empty(): morceaux.append(jour_jeu(entry))
	var saison := _texte(" · ".join(morceaux), 20, Charte.IVOIRE_2)
	saison.name = "CareerSlotsDetail"
	saison.add_theme_font_override("font", Charte.TEXTE)
	if nommee:
		# Club, saison, journée et date du jeu : sur deux lignes s'il le faut, jamais coupés.
		saison.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		C.fill(saison)
	details.add_child(saison)
	if vue.get("last") is Array and not nommee: details.add_child(_resultat(vue.last, 22))
	var fin := C.v(2)
	fin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(fin)
	if vue.get("rank") != null and not nommee:
		var rang := _texte(_ordinal(vue.rank), 46, _couleur_rang(vue.rank, vue.get("teams")), Charte.TITRE_EXTRA)
		rang.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fin.add_child(rang)
	# Plusieurs sauvegardes nommées le même jour : l'heure les départage.
	for date: String in date_entree(entry, nommee).split(" · ", false):
		var jour := _texte(date, 19, Charte.IVOIRE_2)
		jour.add_theme_font_override("font", Charte.TEXTE)
		jour.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fin.add_child(jour)
	_transparent(bouton)
	if not _sous: ligne.add_child(_bouton_corbeille("CareerSlotsRemove_" + id, func(): _confirm_remove(entry, bouton)))

func _ajuster_nom(nom: Label, pile: Control, bouton: Control, marge: Control) -> void:
	if not is_instance_valid(nom) or pile.size.x <= 0.0: return
	var budget := pile.size.x
	var taille := 34.0
	while taille > 20.0 and Charte.TITRE_FICHE.get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x > budget: taille -= 2.0
	nom.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(taille)))
	# Nom sur plusieurs lignes : la ligne grandit en hauteur (la liste défile au-delà de quatre), jamais en largeur.
	(func():
		if is_instance_valid(bouton) and is_instance_valid(marge):
			bouton.custom_minimum_size.y = maxf(C.px(HAUTEUR_LIGNE), marge.get_combined_minimum_size().y + C.px(24))
			_ajuster_liste()).call_deferred()

func _nouvelle() -> Button:
	var bouton := Button.new()
	bouton.name = "CareerSlotsNew"
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.custom_minimum_size.y = C.px(150)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.accessibility_name = "Nouvelle carrière"
	bouton.set_meta("style_charte", true)
	for look in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := C.box(Color(Charte.OR, .1 if look in ["hover", "pressed"] else .05), Charte.IVOIRE if look == "focus" else Color.TRANSPARENT, 16, 0)
		style.shadow_size = 0
		if look == "focus": style.set_border_width_all(2)
		bouton.add_theme_stylebox_override(look, style)
	bouton.disabled = _app.waiting or not _pending.is_empty()
	bouton.pressed.connect(_start_new)
	var tirets := Tirets.new()
	tirets.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bouton.add_child(tirets)
	var marge := C.margin(38)
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bouton.add_child(marge)
	var ligne := C.h(30)
	marge.add_child(ligne)
	var rond := PanelContainer.new()
	rond.set_meta("immersive_style_applied", true)
	var style_rond := C.box(Charte.OR, Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
	style_rond.shadow_size = 0
	rond.add_theme_stylebox_override("panel", style_rond)
	rond.custom_minimum_size = Vector2(C.px(86), C.px(86))
	rond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var plus := _texte("+", 60, Charte.PANNEAU)
	plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rond.add_child(plus)
	ligne.add_child(rond)
	var texte := _texte("NOUVELLE CARRIÈRE", 46, Charte.OR, Charte.TITRE_FICHE)
	texte.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	C.fill(texte)
	ligne.add_child(texte)
	var fleche := C.icon("arrow", 30, Charte.OR)
	fleche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(fleche)
	_transparent(bouton)
	return bouton

## Parcours du manager : nombre de carrières et une bande par club (couleur du club), la carrière en cours comprise.
func _parcours(rangees: Array) -> VBoxContainer:
	var pile := C.v(14)
	pile.name = "CareerSlotsJourney"
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tete := C.h(10)
	tete.add_child(C.icon("star", 26, Charte.OR))
	tete.add_child(_texte("PARCOURS DU MANAGER", 21, Charte.OR))
	pile.add_child(tete)
	var clubs: Array = []
	# Une sauvegarde nommée est une copie : elle ne compte que si sa carrière n'est nulle part ailleurs.
	var connus := [str(_actuelle().get("club", ""))]
	for entry: Dictionary in rangees:
		if not est_nommee(entry): connus.append(str(entry.get("club", "")))
	for entry: Dictionary in rangees:
		if est_nommee(entry):
			if str(entry.get("club", "")) in connus: continue
			connus.append(str(entry.get("club", "")))
		clubs.push_front(_club(entry))
	var active := _actuelle()
	if not active.is_empty(): clubs.append(_club_ouvert())
	var chiffres := C.h(10)
	var n := _texte(str(clubs.size()), 64, Charte.IVOIRE, Charte.TITRE_EXTRA)
	n.name = "CareerSlotsCareerCount"
	chiffres.add_child(n)
	var legende := _texte("CARRIÈRE" if clubs.size() <= 1 else "CARRIÈRES", 19, Charte.IVOIRE_2)
	legende.size_flags_vertical = Control.SIZE_SHRINK_END
	chiffres.add_child(legende)
	pile.add_child(chiffres)
	if clubs.is_empty(): return pile
	var bande := C.h(4)
	bande.name = "CareerSlotsJourneyBar"
	pile.add_child(bande)
	for club: Dictionary in clubs:
		var morceau := PanelContainer.new()
		morceau.set_meta("immersive_style_applied", true)
		var couleur := _couleur_club(club)
		var style := C.box(couleur, Color.TRANSPARENT, 8, 0)
		style.shadow_size = 0
		style.content_margin_left = C.px(12)
		style.content_margin_top = C.px(4)
		style.content_margin_bottom = C.px(4)
		morceau.add_theme_stylebox_override("panel", style)
		C.fill(morceau)
		var abbr := G.club_abbr(club) if G.identity(club).has("abbr") else _initiales(G.club_name(club))
		morceau.add_child(_texte(abbr, 18, Charte.PANNEAU if couleur.get_luminance() > .45 else Charte.IVOIRE))
		morceau.tooltip_text = G.club_name(club)
		bande.add_child(morceau)
	return pile

static func _couleur_club(club: Dictionary) -> Color:
	var brut := str(G.identity(club).get("color", ""))
	if not brut.is_empty() and Color.html_is_valid(brut): return Color.html(brut).lightened(.15)
	return _couleur_division(G.club_name(club))

# --- Actions (mêmes commandes qu'avant) ---------------------------------------------------------------------------------

func _send(action: String, payload: Dictionary, message: String, route := "") -> void:
	if _app.waiting or not _pending.is_empty(): return
	_pending = action
	for bouton in find_children("*", "BaseButton", true, false): (bouton as BaseButton).disabled = true
	if _champ_nom() != null: _champ_nom().editable = false
	_message(message, false)
	var request := payload.duplicate()
	request["action"] = action
	if action in ["new", "open", "save_as"] and _modele_ouvert():
		var vue := apercu(_app.model)
		if not vue.is_empty(): request["apercu"] = vue
	elif action == "save_as" and _app._has_career():
		# Sélectionneur ou manager sans club : pas de repères de club, la date du jeu quand même.
		request["apercu"] = {"jour": str(_app.model.get("meta", {}).get("calendarToday", ""))}
	if not _app._command("career_slots", request, route): _on_failure("Commande non transmise ; rien n’a changé.")

func _message(texte: String, alerte: bool) -> void:
	_status_texte = texte
	_status_alerte = alerte
	if is_instance_valid(_status):
		_status.text = texte
		_status.add_theme_color_override("font_color", Charte.PERTE if alerte else Charte.IVOIRE_2)

func _open(id: String) -> void:
	_send("open", {"id":id}, "Enregistrement, puis ouverture…", "Réception")

func _start_new() -> void:
	_send("new", {}, "Enregistrement…")

## Suppression protégée : la corbeille ouvre une confirmation en place sous la ligne ; rien n'est supprimé avant.
func _confirm_remove(entry: Dictionary, ligne: Control) -> void:
	if _app.waiting or not _pending.is_empty() or _liste == null: return
	var resume := titre_entree(entry)
	var detail := describe(entry)
	EnPlace.ouvrir(_app, _liste, "CareerSlotsConfirm", "Supprimer cette sauvegarde ?" if est_nommee(entry) else "Supprimer cette carrière ?", [resume + (" · " + detail if not detail.is_empty() else "")],
		"Supprimer", func(): _send("delete", {"id":str(entry.id), "confirmed":true}, "Suppression…"), ligne)
	var bloc := _liste.get_node_or_null("CareerSlotsConfirm") as Control
	if bloc != null: bloc.tree_exited.connect(_ajuster_liste)
	_ajuster_liste()
	var defile := _liste.get_parent() as ScrollContainer
	if bloc != null and defile != null: defile.ensure_control_visible.call_deferred(bloc)

func _confirmer_vedette(entry: Dictionary, place: VBoxContainer) -> void:
	if _app.waiting or not _pending.is_empty(): return
	EnPlace.ouvrir(_app, place, "CareerSlotsConfirm", "Supprimer cette sauvegarde ?" if est_nommee(entry) else "Supprimer cette carrière ?",
		[titre_entree(entry) + " · " + describe(entry)], "Supprimer", func(): _send("delete", {"id":str(entry.id), "confirmed":true}, "Suppression…"))

## Hauteur de la liste : son contenu (confirmation comprise), au plus LIGNES_MAX lignes ; au-delà, elle seule défile.
func _ajuster_liste() -> void:
	if _liste == null or not is_instance_valid(_liste) or not _liste.is_inside_tree(): return
	var defile := _liste.get_parent() as ScrollContainer
	if defile == null: return
	var plafond := (LIGNES_MAX - 1 if _sous else LIGNES_MAX) * (C.px(HAUTEUR_LIGNE) + 1)
	var contenu := 0.0
	for enfant in _liste.get_children():
		if enfant is Control and not enfant.is_queued_for_deletion(): contenu += (enfant as Control).get_combined_minimum_size().y
	defile.custom_minimum_size.y = minf(contenu, plafond)

func _on_slots(_slots: Dictionary) -> void:
	var done := _pending
	_pending = ""
	if done in ["open", "new"] and _app.bridge.last_response_ok:
		_partie_ouverte(done)
		return
	if done == "delete": _status_texte = "Sauvegarde supprimée."
	elif done == "save_as":
		_sous = false
		_status_texte = "Sauvegarde « %s » enregistrée." % " ".join(_nom_saisi.strip_edges().split(" ", false))
	elif done.is_empty() and not _status_alerte: _status_texte = ""
	_status_alerte = false
	_render()

## Carrière rouverte, ou rangée avant une nouvelle : l'écran laisse la place. `load` : accueil_pages.gd hérite de ce fichier.
func _partie_ouverte(action: String) -> void:
	queue_free()
	if action == "new": load("res://ui/entry_screens.gd").begin_creation(_app, true)

func _on_failure(message: String) -> void:
	if _pending.is_empty(): return
	_pending = ""
	_status_texte = message
	_status_alerte = true
	_render()
