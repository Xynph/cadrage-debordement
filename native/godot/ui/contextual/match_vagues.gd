extends Node
## Banc de finisseurs pendant le match (maquette B, deuxième bande, choix de Léo du 07/12/2026) : bouton « Banc » de la
## bande des commandes et sa fenêtre anthracite des vagues (domination avec le repère de la première vague entrée,
## chiffres depuis cette vague, bulle de Gabi, une carte par vague). Données : `live.finisseurs` (finisseurs.cjs), rien
## d'inventé ; commande `finisseurs_direct`, un clic = une commande. Ouvrir la fenêtre met le match en pause, la fermer
## (✕, Échap, clic à côté) le relance s'il jouait. Pas de `live.finisseurs` : pas de bouton.
const Charte = preload("res://ui/charte.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const MenuJoueur = preload("res://ui/contextual/match_menu_joueur.gd")
const S = preload("res://ui/contextual/skin.gd")
const Fin = preload("res://ui/finisseurs_commun.gd")
const PORTRAIT_GABI = preload("res://guide/assets/coach-poses.png")
const MATTE = preload("res://guide/coach_matte.gdshader")
const PAL: Dictionary = MenuJoueur.PAL

const NOM := "MatchVagues"
## Meta de l'écran intermédiaire : la fenêtre revient après une reconstruction (taille, échelle).
const OUVERTE := "match_vagues_ouverte"
const PLANS := [["base", "Plan A"], ["mene", "B · mené"], ["devant", "C · devant"]]
const CREME_BULLE := Color("f2ecdc")
const ROUGE_BULLE := Color("9c2a2a")
const ROUGE_CROIX := Color("ff8670")
## Condition sous laquelle un joueur est « à bout » (finisseurs.cjs, BOUT).
const A_BOUT := 60.0

## Domination minute par minute (nous au-dessus de l'axe) et repère de la vague.
class Frise extends Control:
	var minutes: Array = []
	var camp := 0
	var couleurs: Array = [Color("d9475a"), Color("3f7ee8")]
	var repere := -1
	var couleur_repere := Color.WHITE
	var libelle := ""
	var minute := 0
	var corps := 14

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var police := Charte.TITRE_GRAS
		var bas := float(corps) + 6.0
		var h := size.y - bas
		if h <= 8.0 or size.x <= 8.0: return
		var total := maxi(80, minutes.size())
		var pas := size.x / float(total)
		var axe := h / 2.0
		for i in minutes.size():
			var v := clampf(float(minutes[i]) / 100.0, -1.0, 1.0) * (1.0 if camp == 0 else -1.0)
			var hauteur := absf(v) * (axe - 2.0)
			if hauteur < 1.0: continue
			var teinte: Color = couleurs[camp if v > 0.0 else 1 - camp]
			draw_rect(Rect2(i * pas, axe - hauteur if v > 0.0 else axe, maxf(1.0, pas - 2.0), hauteur), teinte)
		if repere >= 0:
			var x := clampf(repere * pas, 0.0, size.x - 3.0)
			draw_rect(Rect2(x, 0.0, 3.0, h), couleur_repere)
			var largeur := police.get_string_size(libelle, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
			draw_string(police, Vector2(x + 8.0 if x + 8.0 + largeur <= size.x else x - 6.0 - largeur, float(corps)), libelle, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, couleur_repere)
		draw_string(police, Vector2(0.0, size.y - 3.0), "0′", HORIZONTAL_ALIGNMENT_LEFT, -1, corps, PAL.encre2)
		var fin := "%d′" % minute
		var w := police.get_string_size(fin, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
		draw_string(police, Vector2(clampf(minutes.size() * pas - w, 24.0, maxf(24.0, size.x - w)), size.y - 3.0), fin, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, PAL.encre2)

## Jauge de condition avec son repère à 80 %.
class Condition extends Control:
	var valeur := 100.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	static func teinte(v: float) -> Color:
		return Charte.CONDITION if v >= 75.0 else (Charte.INTENSIF if v >= 60.0 else Charte.PERTE)

	func _draw() -> void:
		var h := minf(6.0, size.y)
		var y := (size.y - h) / 2.0
		draw_rect(Rect2(0.0, y, size.x, h), PAL.rail)
		draw_rect(Rect2(0.0, y, size.x * clampf(valeur / 100.0, 0.0, 1.0), h), teinte(valeur))
		draw_rect(Rect2(size.x * 0.8, y - 3.0, 2.0, h + 6.0), Color(PAL.encre, 0.55))

var between: Control
## Bouton « Banc » de la bande des commandes.
var bouton: Button
var _calque: Control
var _cle := ""
var _modele_vu: Variant
## Échelle de la maquette (1920 × 1080 = 1).
var _s := 1.0
## Habillage « lien » d'origine du bouton, rendu quand la fenêtre se ferme.
var _styles := {}
var _teintes := {}
const ETATS := ["normal", "hover", "pressed", "hover_pressed", "focus"]
const ENCRES := ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]

## Pose le bouton dans la bande des commandes, avant « Express » et « Cris ».
static func poser(hote: Control, barre: Control) -> Node:
	var ancien := hote.get_node_or_null(NOM)
	if ancien != null:
		hote.remove_child(ancien)
		ancien.queue_free()
	var vagues := new()
	vagues.name = NOM
	vagues.between = hote
	hote.add_child(vagues)
	var b: Button = hote._lien("Banc", vagues.basculer, "MatchVaguesBouton")
	b.add_theme_font_size_override("font_size", hote.fpx(22 * float(hote.get_script().get_script_constant_map().get("BARRE_HAUT", 1.28))))
	for etat: String in ETATS:
		if b.has_theme_stylebox_override(etat): vagues._styles[etat] = b.get_theme_stylebox(etat)
	for k: String in ENCRES:
		if b.has_theme_color_override(k): vagues._teintes[k] = b.get_theme_color(k)
	# Encore un bouton : la bande se resserre pour que l'état du jeu garde sa place.
	barre.add_theme_constant_override("separation", 8)
	b.visible = false
	b.set_meta("toujours_cliquable", true)
	vagues.bouton = b
	barre.add_child(b)
	for voisin: String in ["MatchExpressBouton", "MatchBetweenShouts"]:
		var n := barre.get_node_or_null(voisin)
		if n != null and not n.is_queued_for_deletion():
			barre.move_child(b, n.get_index())
			break
	vagues.rafraichir(true)
	if bool(hote.get_meta(OUVERTE, false)): vagues.call_deferred("ouvrir")
	return vagues

func _exit_tree() -> void:
	if is_instance_valid(_calque): _calque.queue_free()
	_calque = null

# ------------------------------------------------------------------ données

func _modele() -> Dictionary:
	var app: Object = between._app()
	var m: Variant = app.get("model") if app != null else null
	return m if m is Dictionary else {}

func _live() -> Dictionary:
	var l: Variant = _modele().get("live")
	return l if l is Dictionary else {}

func _donnees() -> Dictionary:
	var f: Variant = _live().get("finisseurs")
	return f if f is Dictionary else {}

func disponible() -> bool:
	return not _donnees().is_empty() and not bool(_live().get("finished", false))

func _camp() -> int:
	var live := _live()
	var direct: Dictionary = live.get("direct", {}) if live.get("direct") is Dictionary else {}
	var camp := int(direct.get("camp", -1))
	if camp < 0:
		var club: Variant = _modele().get("club")
		var paire: Array = live.get("pair", []) if live.get("pair") is Array else []
		if club is Dictionary and paire.size() > 1 and int(paire[1]) == int(club.get("id", -1)): camp = 1
	return clampi(camp, 0, 1)

## Fiche du joueur (visage, nom) complétée par son état dans le match (condition).
static func joueur(modele: Dictionary, live: Dictionary, id: String) -> Dictionary:
	var r := {}
	for p: Variant in (modele.get("squad", []) if modele.get("squad") is Array else []):
		if p is Dictionary and str(p.get("id", "")) == id: r = (p as Dictionary).duplicate()
	for cle: String in ["lineup", "reserves"]:
		for p: Variant in (live.get(cle, []) if live.get(cle) is Array else []):
			if p is Dictionary and str(p.get("id", "")) == id: r.merge(p, true)
	return r

static func nom_famille(nom: String) -> String:
	var m := nom.split(" ", false)
	return nom if m.size() < 2 else " ".join(m.slice(1))

## La vague `i` de `live.finisseurs`.
static func vague(live: Dictionary, i: int) -> Dictionary:
	var f: Variant = live.get("finisseurs")
	if not f is Dictionary: return {}
	for v: Variant in f.get("vagues", []):
		if v is Dictionary and int(v.get("i", -1)) == i: return v
	return {}

## Qui sort dans la vague proposée : « Untel · Untel à bout » (les joueurs à bout), sinon les noms des sortants.
static func resume(modele: Dictionary, live: Dictionary, v: Dictionary) -> String:
	var tous: Array[String] = []
	var a_bout: Array[String] = []
	for x: Variant in v.get("lignes", []):
		if not x is Dictionary or not bool(x.get("possible", false)): continue
		var j := joueur(modele, live, str(x.get("outId", "")))
		if j.is_empty(): continue
		var nom := nom_famille(str(j.get("name", "")))
		tous.append(nom)
		if float(j.get("condition", 100.0)) < A_BOUT: a_bout.append(nom)
	return " · ".join(a_bout) + " à bout" if not a_bout.is_empty() else " · ".join(tous)

# ------------------------------------------------------------------ commandes (un clic, une commande)

func _envoyer(charge: Dictionary) -> void:
	var app: Object = between._app()
	if app != null: app._command("finisseurs_direct", charge)

func lancer(i: int) -> void: _envoyer({"action": "lancer", "vague": i})
func retarder(i: int) -> void: _envoyer({"action": "retarder", "vague": i})
func annuler(i: int) -> void: _envoyer({"action": "annuler", "vague": i})

## Le plan déjà imposé, recliqué, rend le choix au staff (selon le score).
func choisir_plan(plan: String) -> void:
	_envoyer({"action": "plan", "plan": null if str(_donnees().get("force", "")) == plan else plan})

# ------------------------------------------------------------------ fenêtre

func ouverte() -> bool: return is_instance_valid(_calque)

func basculer() -> void:
	if ouverte(): fermer()
	else: ouvrir()

## La vue du direct : la fenêtre s'ouvre aussi pendant un temps fort 3D.
func _vue() -> Control:
	var n: Node = bouton
	while n != null:
		if n.name == "ContextualLiveMatch" and n is Control: return n
		n = n.get_parent()
	return null

func ouvrir() -> void:
	if ouverte() or not disponible() or not is_instance_valid(bouton): return
	var express := between.get_node_or_null("MatchExpress")
	if express != null and express.liste_ouverte(): express.fermer_liste()
	var cris := between.get_node_or_null("MatchFmBanc")
	if cris != null and cris.menu_ouvert(): cris.fermer_menu()
	var vue := _vue()
	if vue != null:
		var tiroir: Variant = vue.get("drawer")
		if tiroir is Control and (tiroir as Control).visible: vue._fermer_tiroir()
		if vue.has_method("_suspendre"): vue._suspendre()
	_calque = Control.new()
	_calque.name = "MatchVaguesMenu"
	_calque.mouse_filter = Control.MOUSE_FILTER_STOP
	_calque.z_index = 60
	_calque.gui_input.connect(func(e: InputEvent):
		var clic := e as InputEventMouseButton
		if clic != null and clic.pressed and clic.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]: fermer())
	var hote: Control = vue if vue != null else between
	hote.add_child(_calque)
	_calque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	PetiteFenetre.enregistrer(_calque, fermer)
	between.set_meta(OUVERTE, true)
	_cle = ""
	_habiller_bouton()
	_dessiner_quand_pose()

## `reprendre` faux : une autre fenêtre du direct passe devant (elle tient la pause) ou le match est fini.
func fermer(reprendre: bool = true) -> void:
	if not ouverte(): return
	between.set_meta(OUVERTE, false)
	_calque.queue_free()
	_calque = null
	_habiller_bouton()
	var vue := _vue()
	if reprendre and vue != null and bool(vue.get("_reprendre_apres")): vue._relancer()

func _process(_delta: float) -> void:
	if not is_instance_valid(between) or not between.is_node_ready(): return
	if not is_same(_modele_vu, _modele()):
		_modele_vu = _modele()
		rafraichir()
	if not ouverte(): return
	var couvert: Variant = between.get("couvert")
	if couvert is Callable and bool((couvert as Callable).call()): fermer(false)

## Espace, fenêtre ouverte : le contrôle visé au clavier, sinon « Reprendre » (avant le raccourci de l'écran).
func _input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed or touche.echo or touche.keycode != KEY_SPACE or not ouverte(): return
	var vise := _calque.get_viewport().gui_get_focus_owner()
	if vise is BaseButton and _calque.is_ancestor_of(vise):
		if not (vise as BaseButton).disabled: (vise as BaseButton).pressed.emit()
	else:
		var vue := _vue()
		fermer()
		if vue != null: vue.demander_pause(false)
	between.get_viewport().set_input_as_handled()

## Appelé à chaque réponse du moteur : bouton, puis fenêtre seulement si ce qu'elle montre a changé.
func rafraichir(force: bool = false) -> void:
	if not is_instance_valid(bouton): return
	var visible := disponible()
	if bouton.visible != visible or force:
		bouton.visible = visible
		_habiller_bouton()
	if not visible:
		if ouverte(): fermer(false)
		return
	if ouverte(): _dessiner_quand_pose()

func _habiller_bouton() -> void:
	if not is_instance_valid(bouton): return
	var ouvert := ouverte()
	bouton.set_meta("ouvert", ouvert)
	for etat: String in ETATS:
		if ouvert: bouton.add_theme_stylebox_override(etat, Charte.style_pilule(Charte.OR, Color.TRANSPARENT, between.px(16), 0))
		elif _styles.has(etat): bouton.add_theme_stylebox_override(etat, _styles[etat])
		else: bouton.remove_theme_stylebox_override(etat)
	for k: String in ENCRES:
		if ouvert: bouton.add_theme_color_override(k, Charte.ENCRE)
		elif _teintes.has(k): bouton.add_theme_color_override(k, _teintes[k])
		else: bouton.remove_theme_color_override(k)
	# La largeur change : l'état du jeu se recale dans la place restante.
	if between.has_method("_ajuster_phase"): between.call_deferred("_ajuster_phase")

## La fenêtre se place sous la bande des commandes : attendre que le bouton ait sa place.
func _dessiner_quand_pose(essais: int = 0) -> void:
	if not ouverte() or not is_inside_tree(): return
	if bouton.get_global_rect().size.x <= 0.0 and essais < 12:
		get_tree().process_frame.connect(_dessiner_quand_pose.bind(essais + 1), CONNECT_ONE_SHOT)
		return
	_dessiner()

func _signature() -> String:
	var live := _live()
	var conditions: Array = []
	for cle: String in ["lineup", "reserves"]:
		for p: Variant in (live.get(cle, []) if live.get(cle) is Array else []):
			if p is Dictionary: conditions.append([p.get("id"), roundi(float(p.get("condition", 0)))])
	var direct: Dictionary = live.get("direct", {}) if live.get("direct") is Dictionary else {}
	return JSON.stringify([_donnees(), live.get("minute"), conditions, direct.get("domination"), between.get_viewport_rect().size, bouton.get_global_rect().end.y])

# ------------------------------------------------------------------ dessin

func _u(v: float) -> int: return roundi(v * _s)
func _f(v: float) -> int: return maxi(11, roundi(v * _s))

func _texte(t: String, taille: float, couleur: Color, police: Font = null, coupe: bool = false) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_theme_font_size_override("font_size", _f(taille))
	l.add_theme_color_override("font_color", couleur)
	l.add_theme_constant_override("line_spacing", 0)
	if police != null: l.add_theme_font_override("font", police)
	if coupe:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _boite(horizontale: bool, ecart: float) -> BoxContainer:
	var b: BoxContainer = HBoxContainer.new() if horizontale else VBoxContainer.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_constant_override("separation", _u(ecart))
	return b

func _fond(couleur: Color, rayon: float, marge_x: float, marge_y: float) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = couleur
	st.set_corner_radius_all(_u(rayon))
	st.anti_aliasing = true
	st.content_margin_left = _u(marge_x)
	st.content_margin_right = _u(marge_x)
	st.content_margin_top = _u(marge_y)
	st.content_margin_bottom = _u(marge_y)
	return st

func _panneau(style: StyleBox) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.add_theme_stylebox_override("panel", style)
	return p

## Pilule cliquable ; `fond` transparent = contour seul.
func _bouton(nom: String, t: String, action: Callable, fond: Color, encre: Color, taille: float, hauteur: float, contour: Color = Color.TRANSPARENT) -> Button:
	var b := Button.new()
	b.name = nom
	b.text = t
	b.clip_text = true
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0, maxi(24, _u(hauteur)))
	b.add_theme_font_override("font", Charte.TITRE_EXTRA)
	b.add_theme_font_size_override("font_size", _f(taille))
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var survol := etat in ["hover", "pressed", "hover_pressed"]
		var teinte := fond
		if survol: teinte = fond.lightened(0.12) if fond.a > 0.5 else Color(1, 1, 1, 0.12)
		var st := Charte.style_pilule(teinte, contour, _u(10), 0)
		if etat == "focus":
			st.bg_color = Color(0, 0, 0, 0)
			st.border_color = Charte.OR
			st.set_border_width_all(2)
		b.add_theme_stylebox_override(etat, st)
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(k, encre)
	b.set_meta("contextual_enabled", true)
	b.pressed.connect(action)
	return b

## Visage rond (photo du pack ou visage généré), cerclé à la couleur de la vague pour l'entrant.
func _visage(j: Dictionary, cote: int, cercle: Color = Color.TRANSPARENT) -> Control:
	var boite := Control.new()
	boite.custom_minimum_size = Vector2(cote, cote)
	boite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bord := 2.0 if cercle.a > 0.0 else 0.0
	if bord > 0.0:
		var anneau := Panel.new()
		anneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st := StyleBoxFlat.new()
		st.bg_color = cercle
		st.set_corner_radius_all(cote)
		anneau.add_theme_stylebox_override("panel", st)
		anneau.size = Vector2(cote, cote)
		boite.add_child(anneau)
	var d := float(cote) - 2.0 * bord
	var disque := Panel.new()
	disque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var forme := StyleBoxFlat.new()
	forme.bg_color = Charte.PANNEAU_3
	forme.set_corner_radius_all(int(ceilf(d / 2.0)))
	forme.anti_aliasing = true
	disque.add_theme_stylebox_override("panel", forme)
	disque.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	disque.position = Vector2(bord, bord)
	disque.size = Vector2(d, d)
	boite.add_child(disque)
	var agrandi := d * 1.18
	var image: TextureRect = S.G.portrait_lazy(int(j.get("portraitIndex", 0)), int(agrandi), j)
	image.tooltip_text = ""
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.custom_minimum_size = Vector2.ZERO
	image.position = Vector2((d - agrandi) / 2.0, (d - agrandi) / 2.0 + d * 0.08)
	image.size = Vector2(agrandi, agrandi)
	disque.add_child(image)
	return boite

func _dessiner() -> void:
	var cle := _signature()
	if cle == _cle: return
	_cle = cle
	var focus := ""
	var vise := _calque.get_viewport().gui_get_focus_owner()
	if vise != null and _calque.is_ancestor_of(vise): focus = str(vise.name)
	for n: Node in _calque.get_children():
		_calque.remove_child(n)
		n.queue_free()
	var ecran := between.get_viewport_rect().size
	_s = clampf(minf(ecran.x / 1920.0, ecran.y / 1080.0), 2.0 / 3.0, 4.0 / 3.0)
	var haut := maxf(0.0, bouton.get_global_rect().end.y - _calque.get_global_rect().position.y) + _u(10)
	var voile := ColorRect.new()
	voile.color = Color(Charte.NUIT, 0.8)
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_calque.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voile.offset_top = haut
	var page := _boite(false, 12)
	_calque.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_left = _u(24)
	page.offset_right = -_u(24)
	page.offset_top = haut + _u(8)
	page.offset_bottom = -_u(18)
	var f := _donnees()
	var rangee := _boite(true, 20)
	rangee.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(rangee)
	_tuile_domination(rangee, f)
	if f.get("depuis") is Dictionary: _tuile_depuis(rangee, f.depuis)
	if f.get("propose") != null: _bulle_gabi(page, int(f.propose))
	_fenetre(page, f)
	if not focus.is_empty():
		var retrouve := _calque.find_child(focus, true, false) as Control
		if retrouve != null: retrouve.grab_focus.call_deferred()
	var vue := _vue()
	var director: Variant = vue.get("director") if vue != null else null
	if director is Object and director.has_method("_refresh_controls"): director._refresh_controls()

func _tuile_domination(rangee: Control, f: Dictionary) -> void:
	var tuile := _panneau(_fond(Charte.PANNEAU, 14, 24, 14))
	tuile.name = "MatchVaguesDomination"
	tuile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rangee.add_child(tuile)
	var col := _boite(false, 8)
	tuile.add_child(col)
	col.add_child(_texte("DOMINATION", 22, PAL.encre, Charte.TITRE_EXTRA))
	var live := _live()
	var direct: Dictionary = live.get("direct", {}) if live.get("direct") is Dictionary else {}
	var dom: Dictionary = direct.get("domination", {}) if direct.get("domination") is Dictionary else {}
	var frise := Frise.new()
	frise.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frise.minutes = dom.get("minutes", []) if dom.get("minutes") is Array else []
	frise.camp = _camp()
	frise.minute = int(live.get("minute", 0))
	frise.corps = _f(15)
	var terrain: Variant = between.get("terrain")
	if terrain != null and terrain.couleurs is Array and terrain.couleurs.size() > 1:
		frise.couleurs = [Charte.club_trait(terrain.couleurs[0]), Charte.club_trait(terrain.couleurs[1])]
	if f.get("depuis") is Dictionary:
		var d: Dictionary = f.depuis
		frise.repere = int(d.get("minute", 0))
		frise.couleur_repere = Fin.couleur(int(d.get("vague", 0)))
		frise.libelle = "VAGUE %d" % (int(d.get("vague", 0)) + 1)
	col.add_child(frise)

func _tuile_depuis(rangee: Control, d: Dictionary) -> void:
	var tuile := _panneau(_fond(Charte.PANNEAU, 14, 24, 14))
	tuile.name = "MatchVaguesDepuis"
	tuile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rangee.add_child(tuile)
	var col := _boite(false, 4)
	tuile.add_child(col)
	var i := int(d.get("vague", 0))
	var teinte: Color = Fin.couleur(i)
	col.add_child(_texte("DEPUIS LA VAGUE %d" % (i + 1), 22, teinte, Charte.TITRE_EXTRA))
	var camp := _camp()
	var points: Array = d.get("points", [0, 0])
	var melees: Array = d.get("melees", [0, 0])
	for ligne: Array in [
		["POINTS", "%d – %d" % [int(points[camp]), int(points[1 - camp])], Color("ff8a97"), "Points"],
		["MÊLÉES GAGNÉES", "%d / %d" % [int(melees[0]), int(melees[1])], teinte, "Melees"],
		["PÉNALITÉS CONCÉDÉES", str(int(d.get("penalites", 0))), Charte.INTENSIF, "Penalites"],
		["OCCUPATION", "%d %%" % int(d.get("occupation", 50)), Color("3fd0c0"), "Occupation"]]:
		var h := _boite(true, 12)
		h.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(h)
		h.add_child(_texte(ligne[0], 22, PAL.encre2, Charte.TITRE_GRAS, true))
		var valeur := _texte(ligne[1], 38, ligne[2], Charte.TITRE_EXTRA)
		valeur.name = "MatchVaguesDepuis" + str(ligne[3])
		h.add_child(valeur)

## Bulle de Gabi (« Me demander ») : un clic lance la vague au prochain arrêt de jeu.
func _bulle_gabi(page: Control, i: int) -> void:
	var v := vague(_live(), i)
	if v.is_empty(): return
	var h := _boite(true, 12)
	page.add_child(h)
	var cote := maxi(44, _u(76))
	var rond := _panneau(Charte.style_pilule(Charte.PANNEAU_3, Charte.GAIN, 0, 0))
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.custom_minimum_size = Vector2(cote, cote)
	rond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(rond)
	var portrait := TextureRect.new()
	var image := AtlasTexture.new()
	image.atlas = PORTRAIT_GABI
	image.region = Rect2(0, 0, 313.5, 313.5)
	image.filter_clip = true
	portrait.texture = image
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var matte := ShaderMaterial.new()
	matte.shader = MATTE
	portrait.material = matte
	rond.add_child(portrait)
	var b := Button.new()
	b.name = "MatchVaguesGabi"
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(_u(520), maxi(46, _u(74)))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var st := _fond(CREME_BULLE.lightened(0.4) if etat in ["hover", "pressed", "hover_pressed"] else CREME_BULLE, 18, 0, 0)
		if etat == "focus":
			st.bg_color = Color(0, 0, 0, 0)
			st.border_color = Charte.OR
			st.set_border_width_all(3)
		b.add_theme_stylebox_override(etat, st)
	b.set_meta("contextual_enabled", true)
	b.pressed.connect(lancer.bind(i))
	h.add_child(b)
	var col := _boite(false, 0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = _u(20)
	col.offset_right = -_u(14)
	col.add_child(_texte("VAGUE %d DANS L’ARRÊT ?" % (i + 1), 24, Charte.ENCRE, Charte.TITRE_EXTRA, true))
	col.add_child(_texte(resume(_modele(), _live(), v).to_upper(), 16, ROUGE_BULLE, Charte.TITRE_GRAS, true))

func _fenetre(page: Control, f: Dictionary) -> void:
	var fenetre := _panneau(MenuJoueur.style_ardoise(_u(14)))
	fenetre.name = "MatchVaguesFenetre"
	page.add_child(fenetre)
	var col := _boite(false, 12)
	fenetre.add_child(col)
	_entete(col, f)
	var liste: Array = f.get("vagues", [])
	if liste.is_empty(): return
	var maximum := 0
	for v: Dictionary in liste: maximum = maxi(maximum, (v.get("lignes", []) as Array).size())
	# La première vague à venir porte « Lancer maintenant » (et toute vague qui attend l'accord).
	var suivante := -1
	var minute_suivante := 999
	for v: Dictionary in liste:
		if str(v.etat) == "propose": suivante = int(v.i)
	if suivante < 0:
		for v: Dictionary in liste:
			if str(v.etat) in ["prete", "attend"] and int(v.minute) < minute_suivante:
				suivante = int(v.i)
				minute_suivante = int(v.minute)
	var rang := _boite(true, 16)
	col.add_child(rang)
	var n := liste.size()
	var largeur := mini(_u(532), floori((between.get_viewport_rect().size.x - _u(48) - _u(28) - _u(16) * (n - 1)) / float(n)))
	for v: Dictionary in liste:
		_carte(rang, v, largeur, maximum, int(v.i) == suivante or str(v.etat) == "propose")

func _entete(col: Control, f: Dictionary) -> void:
	var tete := _boite(true, 10)
	col.add_child(tete)
	var titre := _texte("VAGUES", 26, PAL.encre, Charte.TITRE_EXTRA)
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tete.add_child(titre)
	var plans: Dictionary = f.get("plans", {})
	var actuel := str(f.get("plan", "base"))
	for p: Array in PLANS:
		if not bool(plans.get(p[0], false)): continue
		var allume: bool = actuel == str(p[0])
		var impose := str(f.get("force", "")) == str(p[0])
		var b := _bouton("MatchVaguesPlan_" + str(p[0]), str(p[1]).to_upper(), choisir_plan.bind(str(p[0])),
			PAL.encre if allume else Color(0, 0, 0, 0), Charte.ENCRE if allume else PAL.encre, 15, 30, Charte.OR if impose else PAL.rail)
		b.clip_text = false
		b.set_meta("allume", allume)
		b.set_meta("impose", impose)
		tete.add_child(b)
	var changements: Array = f.get("changements", [0, 8])
	var teinte: Color = Charte.GAIN if int(changements[0]) < int(changements[1]) else Charte.PERTE
	var compteur := PanelContainer.new()
	compteur.name = "MatchVaguesCompteur"
	compteur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compteur.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	compteur.add_theme_stylebox_override("panel", Charte.style_pilule(Color(0, 0, 0, 0), teinte, _u(12), _u(3)))
	compteur.add_child(_texte("%d / %d" % [int(changements[0]), int(changements[1])], 15, teinte, Charte.TITRE_EXTRA))
	tete.add_child(compteur)
	var croix := _bouton("MatchVaguesFermer", "✕", func(): fermer(), Color(0, 0, 0, 0), PAL.encre2, 20, 30)
	croix.clip_text = false
	croix.accessibility_name = "Fermer"
	croix.set_meta("toujours_cliquable", true)
	tete.add_child(croix)

func _carte(rang: Control, v: Dictionary, largeur: int, maximum: int, vive: bool) -> void:
	var i := int(v.i)
	var etat := str(v.etat)
	var couleur: Color = Fin.couleur(i)
	var style := _fond(Color(1, 1, 1, 0.05), 14, 12, 10)
	style.border_color = couleur
	if vive: style.set_border_width_all(3)
	else: style.border_width_top = maxi(3, _u(7))
	var carte := _panneau(style)
	carte.name = "MatchVaguesCarte_%d" % i
	carte.set_meta("etat", etat)
	carte.custom_minimum_size.x = largeur
	rang.add_child(carte)
	var col := _boite(false, 6)
	carte.add_child(col)
	var tete := _boite(true, 8)
	col.add_child(tete)
	tete.add_child(_texte(str(Fin.titre(v)).to_upper(), 24, couleur, Charte.TITRE_EXTRA, true))
	tete.add_child(_texte(("✓ %d′" if etat == "faite" else "%d′") % int(v.minute), 30, Charte.GAIN if etat == "faite" else PAL.encre, Charte.TITRE_EXTRA))
	var lignes := _boite(false, 6)
	lignes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(lignes)
	# Vague très fournie : une seule ligne de texte par changement, la fenêtre tient sans défiler.
	var serre := maximum > 4
	for x: Dictionary in v.get("lignes", []): _ligne(lignes, x, etat, couleur, serre)
	for k in maximum - (v.get("lignes", []) as Array).size():
		var vide := Control.new()
		vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vide.custom_minimum_size.y = _hauteur_ligne(serre)
		lignes.add_child(vide)
	_pied(col, v, couleur, vive)
	if etat == "annulee": carte.modulate.a = 0.7

func _hauteur_ligne(serre: bool) -> int:
	return maxi(26, _u(42)) if serre else maxi(38, _u(64))

func _ligne(parent: Control, x: Dictionary, etat: String, couleur: Color, serre: bool) -> void:
	var live := _live()
	var sortant := joueur(_modele(), live, str(x.get("outId", "")))
	var entrant := joueur(_modele(), live, str(x.get("inId", "")))
	var fond := PanelContainer.new()
	fond.name = "MatchVaguesLigne_%d" % int(x.get("slot", 0))
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.custom_minimum_size.y = _hauteur_ligne(serre)
	fond.add_theme_stylebox_override("panel", _fond(Color(0, 0, 0, 0.32), 10, 8, 2))
	parent.add_child(fond)
	var h := _boite(true, 8)
	fond.add_child(h)
	var entre: Variant = x.get("entre")
	var possible := bool(x.get("possible", false))
	var fait: bool = entre != null
	# Sortant : visage, numéro et nom, puis sa condition (ou sa sortie).
	var gauche := _boite(true, 8)
	gauche.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if fait: gauche.modulate.a = 0.55
	h.add_child(gauche)
	gauche.add_child(_visage(sortant, maxi(22, _u(28 if serre else 40))))
	var texte_g := _boite(serre, 4 if serre else 0)
	texte_g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texte_g.alignment = BoxContainer.ALIGNMENT_CENTER
	gauche.add_child(texte_g)
	var n_out := MenuJoueur.numero_feuille(live, str(x.get("outId", "")), int(x.get("slot", 0)) + 1)
	texte_g.add_child(_texte("%d · %s" % [n_out, nom_famille(str(sortant.get("name", "—")))], 14, PAL.encre2, null, true))
	if fait:
		texte_g.add_child(_texte("SORTI %d′" % int(entre), 14, PAL.encre2, Charte.TITRE_GRAS))
	elif sortant.has("condition"):
		var cond := float(sortant.condition)
		var ligne_c := _boite(true, 6)
		texte_g.add_child(ligne_c)
		if not serre:
			var jauge := Condition.new()
			jauge.valeur = cond
			jauge.custom_minimum_size = Vector2(_u(66), 12)
			jauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ligne_c.add_child(jauge)
		ligne_c.add_child(_texte("%d%%" % roundi(cond), 15, Condition.teinte(cond), Charte.TITRE_GRAS))
	h.add_child(_texte("→", 22, couleur, Charte.TITRE_EXTRA))
	var droite := _boite(true, 8)
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	droite.size_flags_stretch_ratio = 0.85
	if not fait and not possible: droite.modulate.a = 0.45
	h.add_child(droite)
	droite.add_child(_visage(entrant, maxi(24, _u(30 if serre else 48)), couleur))
	var texte_d := _boite(false, 0)
	texte_d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texte_d.alignment = BoxContainer.ALIGNMENT_CENTER
	droite.add_child(texte_d)
	var n_in := MenuJoueur.numero_feuille(live, str(x.get("inId", "")), 16 + int(x.get("banc", 0)))
	texte_d.add_child(_texte("%d · %s" % [n_in, nom_famille(str(entrant.get("name", "—")))], 14, PAL.encre, null, true))
	if not serre:
		var statut := "PRÊT"
		if fait: statut = "EN JEU %d′" % maxi(0, int(live.get("minute", 0)) - int(entre))
		elif not possible or etat in ["faite", "annulee", "impossible"]: statut = "—"
		texte_d.add_child(_texte(statut, 13, PAL.encre2, Charte.TITRE_GRAS))

func _pied(col: Control, v: Dictionary, couleur: Color, vive: bool) -> void:
	var i := int(v.i)
	var etat := str(v.etat)
	var pied := _boite(true, 8)
	col.add_child(pied)
	var condition: String = {"devant": "SI DEVANT", "mene": "SI MENÉ", "bout": "SI À BOUT"}.get(str(v.get("quand", "")), "")
	if vive and etat in ["propose", "prete", "attend"]:
		var go := _bouton("MatchVaguesLancer_%d" % i, "LANCER MAINTENANT", lancer.bind(i), couleur, Charte.ENCRE, 22, 48)
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pied.add_child(go)
		var plus := _bouton("MatchVaguesRetarder_%d" % i, "+5′", retarder.bind(i), Color(1, 1, 1, 0.10), PAL.encre, 16, 48)
		plus.custom_minimum_size.x = _u(66)
		pied.add_child(plus)
	else:
		var libelle := ""
		match etat:
			"faite": libelle = "EN JEU"
			"file": libelle = "AU PROCHAIN ARRÊT ⧗"
			"annulee": libelle = "ANNULÉE"
			"impossible": libelle = "IMPOSSIBLE"
			_: libelle = condition + " · ATTEND" if not condition.is_empty() else "PRÊTE"
		var info := PanelContainer.new()
		info.name = "MatchVaguesEtat_%d" % i
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.custom_minimum_size.y = maxi(24, _u(48))
		info.add_theme_stylebox_override("panel", Charte.style_pilule(Color(1, 1, 1, 0.10), Color.TRANSPARENT, _u(10), 0))
		var l := _texte(libelle, 16, PAL.encre, Charte.TITRE_EXTRA, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_child(l)
		pied.add_child(info)
		# Une vague annulée d'un clic se relance d'un clic.
		if etat == "annulee" and (v.get("lignes", []) as Array).any(func(x: Dictionary) -> bool: return bool(x.get("possible", false))):
			var revenir := _bouton("MatchVaguesLancer_%d" % i, "LANCER", lancer.bind(i), Color(1, 1, 1, 0.10), couleur, 16, 48)
			revenir.custom_minimum_size.x = _u(96)
			pied.add_child(revenir)
	if etat in ["propose", "prete", "attend", "file"]:
		var non := _bouton("MatchVaguesAnnuler_%d" % i, "✕", annuler.bind(i), Color(1, 1, 1, 0.10), ROUGE_CROIX, 18, 48)
		non.custom_minimum_size.x = _u(64)
		non.accessibility_name = "Annuler la vague"
		pied.add_child(non)
