extends Control
## Réglages du match (menu Échap → Réglages), maquette « menu-match-reglages » A « Petite fenêtre ardoise » : fenêtre
## anthracite au-dessus du match flouté, bandeau du score lisible, quatre onglets, une ligne par réglage (icône, nom,
## commande), une couleur par groupe. Un clic choisit et enregistre. Les mêmes réglages que l'écran Réglages
## (ui/preferences_dialog.gd) ; ce qui ouvrirait un autre écran attend la fin du match.

signal retour

const SonPrefs := preload("res://audio/sound_preferences.gd")
const Charte = preload("res://ui/charte.gd")
const Match3D = preload("res://match_3d.gd")
const MenuJoueur = preload("res://ui/contextual/match_menu_joueur.gd")
const FocusLater = preload("res://ui/focus_later.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")
const PremiersPasGuide = preload("res://guide/gabi_premiers_pas.gd")
const LeagueDetail = preload("res://ui/league_detail_view.gd")
## Touches du direct (live_view.gd `_input`), pas celles de la carrière : [touche, action].
const TOUCHES := [["Espace", "Pause / Reprendre"], ["T", "Équipe"], ["Échap", "Menu du match / Fermer"], ["← →", "Choisir (en pause)"], ["↑ ↓", "Vitesse (en pause)"]]

const BLEU := Color("56a8f5")
const VIOLET := Color("b294f0")
const ORANGE := Color("f39a3d")
const SARCELLE := Color("3fcfb4")
const DORE := Charte.DORE
const ENCRE := Color("0f1416")
const GRIS := Color("b9c0c4")
const ONGLETS := [["Confort", "confort"], ["Son", "son"], ["Affichage", "ecran"], ["Touches", "clavier"]]
const TRACES := {
	"retour": "<path d='M19 12H5M11 6l-6 6 6 6'/>",
	"pause": "<path d='M9 5v14M15 5v14'/>",
	"confort": "<path d='M4 17v-5a2 2 0 0 1 4 0v1h8v-1a2 2 0 0 1 4 0v5zM6 10V8a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v2M6 17v2M18 17v2'/>",
	"son": "<path d='M11 5 6 9H3v6h3l5 4zM15 9a4 4 0 0 1 0 6M17.5 6.5a8 8 0 0 1 0 11'/>",
	"ecran": "<rect x='3' y='4' width='18' height='12' rx='2'/><path d='M8 20h8M12 16v4'/>",
	"clavier": "<rect x='2' y='6' width='20' height='12' rx='2'/><path d='M6 10h.01M10 10h.01M14 10h.01M18 10h.01M7 14h10'/>",
	"camera": "<rect x='3' y='7' width='13' height='10' rx='2'/><path d='m16 11 5-3v8l-5-3'/>",
	"oeil": "<path d='M2 12s4-7 10-7 10 7 10 7-4 7-10 7-10-7-10-7z'/><circle cx='12' cy='12' r='3'/>",
	"calme": "<path d='M4 17a9 9 0 1 1 16 0M12 14l4-4'/>",
	"monde": "<circle cx='12' cy='12' r='9'/><path d='M3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18'/>",
	"horloge": "<circle cx='12' cy='12' r='9'/><path d='M12 7v5l3 2'/>",
	"sauve": "<path d='M5 3h11l3 3v15H5zM8 3v6h7V3M8 21v-7h8v7'/>",
	"gabi": "<circle cx='12' cy='8' r='4'/><path d='M4 21c1-5 4-7 8-7s7 2 8 7'/>",
	"echelle": "<path d='M5 19V9M10 19V5M15 19v-7M20 19V8'/>",
	"salaire": "<circle cx='12' cy='12' r='9'/><path d='M15.5 8.5a5 5 0 1 0 0 7M6 10.5h7M6 13.5h7'/>",
	"lumiere": "<circle cx='12' cy='12' r='4'/><path d='M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2'/>",
	"message": "<rect x='3' y='5' width='18' height='14' rx='2'/><path d='m3 7 9 6 9-6'/>",
	"soin": "<path d='M9 4h6v5h5v6h-5v5H9v-5H4V9h5z'/>",
	"fenetre": "<rect x='3' y='4' width='18' height='16' rx='2'/><path d='M3 9h18'/>",
	"perso": "<path d='M4 20h4L19 9l-4-4L4 16zM13 7l4 4'/>",
	"aide": "<circle cx='12' cy='12' r='9'/><path d='M9.5 9a2.5 2.5 0 1 1 3.5 2.3c-.7.4-1 1-1 1.7M12 16.5h.01'/>",
	"cadenas": "<rect x='5' y='11' width='14' height='10' rx='2'/><path d='M8 11V7a4 4 0 0 1 8 0v4'/>",
	"defaut": "<path d='M4 12a8 8 0 1 0 3-6M4 4v5h5'/>",
}
const FLOU := "shader_type canvas_item;
uniform sampler2D ecran : hint_screen_texture, filter_linear_mipmap;
void fragment() {
	vec2 pas = SCREEN_PIXEL_SIZE * 6.0;
	vec3 somme = textureLod(ecran, SCREEN_UV, 2.5).rgb * 2.0;
	somme += textureLod(ecran, SCREEN_UV + pas, 2.5).rgb + textureLod(ecran, SCREEN_UV - pas, 2.5).rgb;
	somme += textureLod(ecran, SCREEN_UV + vec2(pas.x, -pas.y), 2.5).rgb + textureLod(ecran, SCREEN_UV + vec2(-pas.x, pas.y), 2.5).rgb;
	COLOR = vec4(somme / 6.0 * 0.55, 1.0);
}"

static var _icones := {}

## Interrupteur dessiné : rail coloré et pastille à droite quand il est mis.
class Bascule extends Button:
	var teinte := Color.WHITE
	func _draw() -> void:
		var h := size.y
		var rail := StyleBoxFlat.new()
		rail.bg_color = teinte if button_pressed else Color(1, 1, 1, .14)
		rail.set_corner_radius_all(int(h * .5))
		if has_focus():
			rail.border_color = Color.WHITE
			rail.set_border_width_all(2)
		draw_style_box(rail, Rect2(Vector2.ZERO, size))
		var x := size.x - h * .5 if button_pressed else h * .5
		draw_circle(Vector2(x, h * .5), h * .36, Color.WHITE if button_pressed else Color("9aa3a6"), true, -1.0, true)

var app: Control
var profile: Variant
var son: Variant
var echelle := 1.0
var minute := 1
## Bandeau du score (il reste au-dessus du voile) : la fenêtre commence dessous.
var score: Control
var onglet := 0
var panneau: PanelContainer
var _corps: VBoxContainer
var _erreur: Label
var _barre: HBoxContainer

## Cote : valeur de la maquette en 1920 × 1080, valeur serrée en 1280 × 720, proportionnelle au-delà de 1080p.
func m(grand: float, petit: float) -> int:
	if echelle >= 1.0: return roundi(grand * echelle)
	return roundi(lerpf(petit, grand, clampf((echelle - 2.0 / 3.0) * 3.0, 0.0, 1.0)))

func monter(application: Control, echelle_hud: float, minute_arret: int, bandeau_score: Control) -> void:
	app = application
	echelle = echelle_hud
	minute = minute_arret
	score = bandeau_score
	profile = app.get("user_preferences")
	son = app.soundscape.preferences if is_instance_valid(app.soundscape) else null
	onglet = clampi(int(app.management_ui.get("reglages_onglet", 0)), 0, ONGLETS.size() - 1)
	if ONGLETS[onglet][1] == "son" and SonPrefs.coupe(): onglet = 0
	_voile()
	panneau = PanelContainer.new()
	panneau.name = "MatchReglagesPanel"
	var fond := MenuJoueur.style_ardoise(0)
	fond.content_margin_left = m(30, 22)
	fond.content_margin_right = m(30, 22)
	fond.content_margin_top = m(24, 14)
	fond.content_margin_bottom = m(20, 10)
	panneau.add_theme_stylebox_override("panel", fond)
	add_child(panneau)
	var colonne := _v(0)
	colonne.name = "PreferencesPage"
	panneau.add_child(colonne)
	_tete(colonne)
	colonne.add_child(_espace(m(16, 8)))
	_barre = _h(m(6, 4))
	_barre.name = "MatchReglagesOnglets"
	colonne.add_child(_capsule(_barre, Color(0, 0, 0, .28), 4))
	_corps = _v(0)
	_corps.name = "MatchReglagesCorps"
	_corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonne.add_child(_corps)
	_erreur = _texte("", Charte.TEXTE, m(13, 12), Charte.PERTE)
	_erreur.name = "PreferencesError"
	_erreur.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_erreur.max_lines_visible = 2
	colonne.add_child(_erreur)
	_pied(colonne)
	if profile != null and _monde().size() > 0: LeagueDetail.request_benchmark(app)
	_remplir()
	panneau.resized.connect(_placer)
	resized.connect(_placer)
	if is_instance_valid(score): score.item_rect_changed.connect(_placer)
	_placer.call_deferred()

func _voile() -> void:
	var voile := ColorRect.new()
	voile.name = "MatchReglagesVoile"
	var matiere := ShaderMaterial.new()
	matiere.shader = Shader.new()
	matiere.shader.code = FLOU
	voile.material = matiere
	voile.mouse_filter = Control.MOUSE_FILTER_STOP
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Un clic hors de la fenêtre revient au menu du match, comme Échap.
	voile.gui_input.connect(func(evenement: InputEvent):
		var clic := evenement as InputEventMouseButton
		if clic != null and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			retour.emit())
	add_child(voile)

func _placer() -> void:
	if not is_inside_tree() or not is_instance_valid(panneau): return
	var marge := float(m(10, 6))
	var bas := score.get_global_rect().end.y - get_global_rect().position.y if is_instance_valid(score) else 0.0
	var haut := bas + marge
	var hauteur := minf(float(m(868, 640)), size.y - haut - marge)
	var taille := Vector2(m(680, 560), hauteur)
	if not panneau.size.is_equal_approx(taille): panneau.size = taille
	panneau.position = Vector2(roundf((size.x - panneau.size.x) * .5), roundf(clampf((size.y - panneau.size.y) * .6, haut, maxf(haut, size.y - panneau.size.y - marge))))

func _tete(colonne: VBoxContainer) -> void:
	var tete := _h(m(12, 10))
	colonne.add_child(tete)
	var fleche := _bouton("MatchPageBack", func(): retour.emit())
	fleche.icon = _icone("retour", Charte.IVOIRE, m(20, 17))
	fleche.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fleche.tooltip_text = "Retour au menu du match"
	fleche.accessibility_name = fleche.tooltip_text
	fleche.set_meta("contextual_enabled", true)
	fleche.custom_minimum_size = Vector2(m(40, 34), m(40, 34))
	_habiller(fleche, Color(0, 0, 0, 0), Color(1, 1, 1, .08), Color(1, 1, 1, .16))
	tete.add_child(fleche)
	var titre := _texte("RÉGLAGES", Charte.TITRE_EXTRA, m(34, 28), Charte.IVOIRE)
	titre.name = "MatchReglagesTitre"
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tete.add_child(titre)
	var pause := _h(m(6, 5))
	pause.add_child(_image("pause", GRIS, m(14, 12)))
	var mot := _texte("Pause · %d’" % minute, Charte.TITRE, m(16, 14), GRIS)
	mot.name = "Mot"
	pause.add_child(mot)
	var pastille := _capsule(pause, Color(1, 1, 1, .07), m(5, 3), m(12, 10))
	pastille.name = "MatchPageNote"
	pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(pastille)

func _pied(colonne: VBoxContainer) -> void:
	colonne.add_child(_filet())
	colonne.add_child(_espace(m(12, 7)))
	var pied := _h(12)
	colonne.add_child(pied)
	var menu := _bouton("MatchReglagesMenu", func(): retour.emit())
	_habiller(menu, Color(0, 0, 0, 0), Color(1, 1, 1, .08), Color(1, 1, 1, .18))
	var puce := _capsule(_texte("Échap", Charte.TEXTE, m(12, 12), GRIS), Color(1, 1, 1, .09), 1, 7, 6)
	puce.name = "Touche"
	puce.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pied.add_child(menu)
	var contenu := _garnir(menu, "retour", "Menu du match", Charte.IVOIRE)
	contenu.add_child(puce)
	# La pilule prend la largeur de son contenu, connue une fois les polices posées.
	var elargir := func(): menu.custom_minimum_size = Vector2(contenu.get_combined_minimum_size().x + m(30, 24), m(36, 32))
	contenu.minimum_size_changed.connect(elargir)
	elargir.call()
	var vide := Control.new()
	vide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pied.add_child(vide)
	if profile == null: return
	var defaut := _bouton("PreferencesReset", func():
		profile.reset_defaults()
		_redessiner())
	defaut.text = "Par défaut"
	defaut.icon = _icone("defaut", GRIS, m(18, 16))
	_police(defaut, Charte.TITRE_GRAS, m(18, 16), GRIS)
	_habiller(defaut, Color(0, 0, 0, 0), Color(1, 1, 1, .08), Color(0, 0, 0, 0), m(10, 8))
	pied.add_child(defaut)

## Championnats de la carrière Monde (vide : rubrique absente).
func _monde() -> Array:
	var leagues: Variant = app.model.get("clubLife", {}).get("leagueDetail", {})
	if not (leagues is Dictionary and bool(leagues.get("available", false))): return []
	return leagues.get("leagues", [])

## Contenu reconstruit après chaque choix ; le focus clavier reste sur la même commande.
func _redessiner() -> void:
	_remplir.call_deferred()

func _remplir() -> void:
	# Un choix qui redimensionne le jeu (mode de fenêtre, écran) reconstruit la fenêtre avant ce redessin différé :
	# l'ancienne, sortie de l'arbre, n'a plus rien à redessiner.
	if not is_inside_tree(): return
	var focalise := get_viewport().gui_get_focus_owner()
	var garde := ""
	if focalise != null and (_corps.is_ancestor_of(focalise) or _barre.is_ancestor_of(focalise)): garde = str(focalise.name)
	for boite: Node in [_barre, _corps]:
		for enfant in boite.get_children():
			boite.remove_child(enfant)
			enfant.queue_free()
	for i in ONGLETS.size():
		var choisi := i == onglet
		var bouton := _bouton("MatchReglagesOnglet%s" % ONGLETS[i][0], func():
			onglet = i
			app.management_ui["reglages_onglet"] = i
			_redessiner())
		bouton.accessibility_name = ONGLETS[i][0]
		bouton.set_meta("choisi", choisi)
		bouton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bouton.custom_minimum_size.y = m(38, 31)
		_garnir(bouton, ONGLETS[i][1], ONGLETS[i][0], ENCRE if choisi else GRIS)
		_habiller(bouton, Charte.CREME if choisi else Color(0, 0, 0, 0), Charte.CREME if choisi else Color(1, 1, 1, .08), Color(0, 0, 0, 0))
		_barre.add_child(bouton)
		if ONGLETS[i][1] == "son" and SonPrefs.coupe(): bouton.visible = false
	if profile == null:
		_corps.add_child(_texte("Réglages indisponibles", Charte.TITRE_GRAS, m(20, 18), Charte.PERTE))
	else:
		[_confort, _sons, _affichage, _touches][onglet].call()
	_poser_erreur()
	if not garde.is_empty():
		var retrouve := panneau.find_child(garde, true, false) as Control
		if retrouve != null: FocusLater.grab(retrouve)

func _poser_erreur() -> void:
	var raisons: Array[String] = []
	if profile != null and not profile.last_error.is_empty(): raisons.append(profile.last_error)
	if son != null and not son.last_error.is_empty(): raisons.append(son.last_error)
	if is_instance_valid(app.soundscape) and not app.soundscape.last_error.is_empty() and not app.soundscape.last_error in raisons: raisons.append(app.soundscape.last_error)
	_erreur.text = "\n".join(raisons)
	_erreur.tooltip_text = _erreur.text
	_erreur.visible = not raisons.is_empty()

func _regler(cle: String, valeur: Variant) -> void:
	profile.set_value(cle, valeur)
	_redessiner()

# --- Onglets -------------------------------------------------------------------------------------

func _confort() -> void:
	if not SonPrefs.coupe():
		_groupe("Son", "son", BLEU)
		_volume(_ligne("Volume général", "son", BLEU), "PreferencesVolume", int(profile.data.volume), BLEU, func(v: int): profile.set_value("volume", v))
	var en_3d := Match3D.actif()
	_groupe("Caméra et accessibilité" if en_3d else "Accessibilité", "camera" if en_3d else "calme", VIOLET)
	var calme := bool(profile.data.reduced_motion)
	if en_3d:
		var cameras := _segments(_ligne("Caméra", "camera", VIOLET), "PreferencesCamera", ["TV", "Vue de dessus", "Action"],
			["tv", "tactical", "action"].find(profile.data.camera), VIOLET, func(i: int): _regler("camera", ["tv", "tactical", "action"][i]))
		for bouton: Button in cameras:
			bouton.disabled = calme
			bouton.tooltip_text = "Choix différé : le mode calme utilise une caméra tactique fixe." if calme else "Caméra appliquée à la scène du match."
		_segments(_ligne("Qualité de la scène", "oeil", VIOLET), "PreferencesQuality", ["Économie", "Équilibrée", "Détaillée"],
			["economy", "balanced", "detail"].find(profile.data.quality), VIOLET, func(i: int): _regler("quality", ["economy", "balanced", "detail"][i]))
	var mouvements := _ligne("Mouvements réduits", "calme", VIOLET)
	var motion := _bascule(mouvements, "PreferencesMotion", calme, VIOLET, func(v: bool): _regler("reduced_motion", v))
	if en_3d:
		motion.tooltip_text = "Le mode calme garde une caméra tactique fixe. Les joueurs, les sons et les bulles restent disponibles."
		_infobulle(mouvements, motion.tooltip_text)
	motion.accessibility_name = "Mouvements réduits"
	var championnats := _monde()
	if not championnats.is_empty():
		var suivis: Array = []
		for league: Dictionary in championnats:
			if bool(league.get("next", league.get("detailed", true))): suivis.append(str(league.get("id", "")))
		_groupe("Vitesse du monde", "monde", ORANGE)
		var ligne := _ligne("Championnats suivis", "monde", ORANGE)
		_infobulle(ligne, "Les autres championnats sont suivis en consultation.")
		var nombre := _texte(str(suivis.size()), Charte.TITRE_EXTRA, m(24, 20), ORANGE)
		nombre.name = "PreferencesLeagueCount"
		ligne.add_child(nombre)
		_apres_le_match(ligne, "PreferencesLeagueDetail")
		_vitesse(_ligne("Vitesse estimée", "horloge", ORANGE), suivis)
	_groupe("Sauvegarde", "sauve", SARCELLE)
	var rangs := _segments(_ligne("Automatique", "sauve", SARCELLE), "PreferencesAutosave", ["Chaque jour", "Chaque semaine", "Chaque mois"],
		maxi(0, profile.AUTOSAVE.find(str(profile.data.get("autosave", "semaine")))), SARCELLE, func(i: int): _regler("autosave", profile.AUTOSAVE[i]))
	for bouton: Button in rangs: bouton.tooltip_text = "Sauvegarde complète à la fin d’une avance du calendrier. Chaque décision est notée aussitôt ; la fermeture et « Sauvegarder » enregistrent toujours tout."
	var guide: Variant = app.coach.profile if is_instance_valid(app.get("coach")) and app.coach.get("profile") != null else null
	if guide != null:
		_groupe("Gabi", "gabi", DORE)
		var pas := _bascule(_ligne("Premiers pas", "gabi", DORE), "PreferencesPremiersPas", str(PremiersPasGuide.etat(guide.data).fin) != "masque", DORE, func(v: bool):
			if v: PremiersPasGuide.remettre(guide)
			else: PremiersPasGuide.masquer(guide))
		pas.accessibility_name = "Premiers pas · Gabi"

## Cinq crans, comme les cinq étoiles de la jauge commune (ui/league_detail_view.gd), à la couleur de son niveau.
func _vitesse(ligne: HBoxContainer, suivis: Array) -> void:
	var crans := _h(5)
	crans.name = "PreferencesLeagueSpeed"
	crans.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in 5:
		var cran := Panel.new()
		cran.name = "Cran%d" % (i + 1)
		cran.custom_minimum_size = Vector2(m(26, 22), m(14, 12))
		cran.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crans.add_child(cran)
	ligne.add_child(crans)
	var rafraichir := func():
		var estimation := LeagueDetail.estimate(LeagueDetail.benchmark(app).get("costs", {}), suivis)
		var pleins := int(estimation.get("stars", 0))
		var teinte := LeagueDetail.state_color(estimation.get("level", {}), true)
		crans.set_meta("stars", pleins)
		for cran: Panel in crans.get_children():
			cran.add_theme_stylebox_override("panel", _boite(teinte if cran.get_index() < pleins else Color(1, 1, 1, .12), 4))
	rafraichir.call()
	LeagueDetail.watch_benchmark(app, crans, rafraichir)

func _sons() -> void:
	var titre := _groupe("Interface et stade", "son", BLEU)
	var info := PastillesClub.info("Les sons d’interface et l’ambiance du stade ont chacun leur volume. 0 coupe le canal. L’ambiance accompagne le direct visible. Le volume global garde son réglage.", "i", "PreferencesSoundInfo")
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	titre.add_child(info)
	var interface := _volume(_ligne("Sons d’interface", "son", BLEU), "PreferencesInterfaceVolume", int(son.get_value("interface_volume")) if son != null else 0, BLEU,
		func(v: int): if son != null: son.set_value("interface_volume", v))
	var stade := _volume(_ligne("Ambiance du stade", "son", BLEU), "PreferencesStadiumVolume", int(son.get_value("stadium_volume")) if son != null else 0, BLEU,
		func(v: int): if son != null: son.set_value("stadium_volume", v))
	var match_sons := _bascule(_ligne("Sons de match", "son", BLEU), "PreferencesMatchSounds", son != null and son.get_flag("match_sounds"), BLEU, func(v: bool):
		if son != null: son.set_value("match_sounds", v)
		_redessiner())
	match_sons.tooltip_text = "Public, sifflets, ambiance du stade"
	match_sons.accessibility_name = "Sons de match"
	var musique := _volume(_ligne("Musique", "son", BLEU), "PreferencesMusicVolume", int(son.get_value("music_volume")) if son != null else 0, BLEU,
		func(v: int): if son != null: son.set_value("music_volume", v))
	var musique_on := _bascule(_ligne("Musique activée", "son", BLEU), "PreferencesMusicOn", son != null and son.get_flag("music_on"), BLEU, func(v: bool):
		if son != null: son.set_value("music_on", v)
		_redessiner())
	musique.editable = son != null
	musique_on.disabled = son == null
	interface.editable = son != null
	stade.editable = son != null
	match_sons.disabled = son == null

func _affichage() -> void:
	_groupe("Affichage et unités", "ecran", BLEU)
	_ecrans(_ligne("Écran de jeu", "ecran", BLEU))
	var plein := app.get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	var modes := _segments(_ligne("Fenêtre", "fenetre", BLEU), "MatchReglagesFenetre", ["Plein écran", "Fenêtré maximisé"], 0 if plein else 1, BLEU, func(i: int):
		app._set_display_mode(Window.MODE_FULLSCREEN if i == 0 else Window.MODE_MAXIMIZED)
		_redessiner())
	modes[0].name = "PreferencesFullscreen"
	modes[0].tooltip_text = "Mode par défaut à chaque lancement du jeu. Le mode de fenêtre s’applique à cette session."
	modes[1].name = "PreferencesWindowed"
	modes[1].tooltip_text = "Occupe tout l’espace disponible sur l’écran choisi, avec la barre des tâches accessible."
	_segments(_ligne("Salaires", "salaire", BLEU), "PreferencesSalaryPeriod", ["Semaine", "Mois", "Année"],
		["weekly", "monthly", "annual"].find(profile.data.salary_period), BLEU, func(i: int):
			_regler("salary_period", ["weekly", "monthly", "annual"][i])
			app.call_deferred("_render", false))
	_segments(_ligne("Niveau et potentiel", "perso", BLEU), "PreferencesNotationAffichage", ["Lettres", "Étoiles"],
		1 if profile.data.get("notation_affichage", "lettres") == "etoiles" else 0, BLEU, func(i: int):
			_regler("notation_affichage", ["lettres", "etoiles"][i])
			app.call_deferred("_render", false))
	_segments(_ligne("Qualités", "echelle", BLEU), "PreferencesAttributeScale", ["Sur 100", "Sur 20"],
		["100", "20"].find(str(profile.data.get("attributs_echelle", "100"))), BLEU, func(i: int):
			_regler("attributs_echelle", ["100", "20"][i])
			app.call_deferred("_render", false))
	_segments(_ligne("Vue du match", "ecran", BLEU), "PreferencesMatchView", ["Complète", "Grand terrain"],
		1 if profile.data.get("vue_direct", "complete") == "terrain" else 0, BLEU, func(i: int): _regler("vue_direct", ["complete", "terrain"][i]))
	if Match3D.actif():
		var eclairage := _segments(_ligne("Éclairage du stade", "lumiere", BLEU), "PreferencesStadiumLighting", ["Jour", "Soirée"],
			1 if profile.data.stadium == "evening" else 0, BLEU, func(i: int): _regler("stadium", ["day", "evening"][i]))
		for bouton: Button in eclairage: bouton.tooltip_text = "Le réglage s’applique au stade 3D et est conservé pour les prochains matchs."
	_groupe("Continuer s’arrête sur", "message", SARCELLE)
	# Rythme d'avancée : Express et Complet décident seuls des arrêts, la rangée « Blessures » ne reste qu'en Équilibré.
	var rythme := str(profile.data.get("continue_rythme", "equilibre"))
	_segments(_ligne("Rythme", "calme", SARCELLE), "PreferencesContinueRythme", ["Express", "Équilibré", "Complet"],
		["express", "equilibre", "complet"].find(rythme), SARCELLE, func(i: int): _regler("continue_rythme", ["express", "equilibre", "complet"][i]))
	if rythme == "equilibre":
		var blessures := _segments(_ligne("Blessures", "soin", SARCELLE), "PreferencesContinueInjuries", ["Titulaires", "Tout l’effectif"],
			1 if profile.data.get("continue_injuries") == "effectif" else 0, SARCELLE, func(i: int): _regler("continue_injuries", ["titulaires", "effectif"][i]))
		for bouton: Button in blessures: bouton.tooltip_text = "Les matchs, rendez-vous et décisions obligatoires arrêtent toujours « Continuer », comme les moments à savoir (veille et lendemain de match, rapport médical, fin de phase, mi-saison, marché, recruteur), parfois plusieurs fois le même jour."
	_groupe("Ailleurs", "cadenas", DORE)
	_apres_le_match(_ligne("Personnalisation", "perso", DORE), "PreferencesPack")
	_apres_le_match(_ligne("Aide du coach", "aide", DORE), "PreferencesCoachHelp")
	# Onglet le plus haut : en petite fenêtre, ses lignes se resserrent pour que la fenêtre tienne sous le score.
	for rang: Node in _corps.get_children():
		if rang is HBoxContainer and (rang as HBoxContainer).custom_minimum_size.y > 0: (rang as HBoxContainer).custom_minimum_size.y = m(53, 35)

func _ecrans(ligne: HBoxContainer) -> void:
	var nombre := 0 if DisplayServer.get_name() == "headless" else DisplayServer.get_screen_count()
	var liste := OptionButton.new()
	liste.name = "PreferencesDisplayScreen"
	liste.add_item("Automatique")
	for i in nombre:
		var taille := DisplayServer.screen_get_size(i)
		liste.add_item("Écran %d%s · %d × %d" % [i + 1, " (principal)" if i == DisplayServer.get_primary_screen() else "", taille.x, taille.y])
	var choisi: int = profile.data.display_screen
	if choisi >= nombre:
		liste.add_item("Écran %d · indisponible" % (choisi + 1))
		liste.select(liste.item_count - 1)
		liste.set_item_disabled(liste.selected, true)
	else:
		liste.select(choisi + 1)
	liste.disabled = nombre == 0
	liste.tooltip_text = "Automatique conserve l’écran choisi au lancement. Un écran sélectionné est mémorisé."
	liste.custom_minimum_size = Vector2(m(300, 250), m(34, 30))
	liste.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	liste.clip_text = true
	_police(liste, Charte.TITRE_GRAS, m(16, 14), Charte.IVOIRE)
	_habiller(liste, Color(0, 0, 0, .3), Color(1, 1, 1, .10), Color(0, 0, 0, 0), m(14, 12))
	_habiller_liste(liste.get_popup())
	liste.item_selected.connect(func(i: int): _regler("display_screen", i - 1))
	ligne.add_child(liste)

## La liste déroulée suit la fenêtre : même police, même taille à toute résolution, fond anthracite.
func _habiller_liste(deroulant: PopupMenu) -> void:
	deroulant.add_theme_font_override("font", Charte.TITRE_GRAS)
	deroulant.add_theme_font_size_override("font_size", m(18, 15))
	deroulant.add_theme_constant_override("v_separation", m(14, 10))
	deroulant.add_theme_constant_override("h_separation", m(10, 8))
	for cle in ["font_color", "font_hover_color"]: deroulant.add_theme_color_override(cle, Charte.IVOIRE)
	deroulant.add_theme_color_override("font_disabled_color", GRIS)
	var fond := _boite(MenuJoueur.PAL.fond, m(12, 10))
	fond.set_content_margin_all(m(8, 6))
	fond.border_color = Color(1, 1, 1, .18)
	fond.set_border_width_all(1)
	deroulant.add_theme_stylebox_override("panel", fond)
	deroulant.add_theme_stylebox_override("hover", _boite(MenuJoueur.PAL.case, m(8, 6)))
	var mis := _rond(BLEU, m(14, 12))
	var vide := _rond(Color("5a6266"), m(14, 12))
	for cle in ["radio_checked", "radio_checked_disabled"]: deroulant.add_theme_icon_override(cle, mis)
	for cle in ["radio_unchecked", "radio_unchecked_disabled"]: deroulant.add_theme_icon_override(cle, vide)

## Touches : une puce et le nom de l'action.
func _touches() -> void:
	var titre := _groupe("Raccourcis clavier", "clavier", VIOLET)
	titre.name = "PreferencesShortcuts"
	for raccourci: Array in TOUCHES:
		var ligne := _ligne(str(raccourci[1]), "clavier", VIOLET)
		var puce := _capsule(_texte(str(raccourci[0]), Charte.TITRE_GRAS, m(17, 15), Charte.IVOIRE), Color(1, 1, 1, .10), 3, 12, 6)
		puce.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		puce.accessibility_name = "%s : %s" % [raccourci[0], raccourci[1]]
		ligne.add_child(puce)

# --- Pièces ---------------------------------------------------------------------------------------

func _groupe(titre: String, icone: String, teinte: Color) -> HBoxContainer:
	_corps.add_child(_espace(m(14, 7)))
	var rang := _h(m(10, 8))
	rang.add_child(_image(icone, teinte, m(18, 14)))
	rang.add_child(_texte(titre.to_upper(), Charte.TITRE_GRAS, m(15, 13), teinte))
	_corps.add_child(rang)
	_corps.add_child(_espace(m(4, 2)))
	return rang

## Ligne « icône, nom, commande collée à droite » ; rend la rangée où poser la commande.
func _ligne(nom: String, icone: String, teinte: Color) -> HBoxContainer:
	_corps.add_child(_filet())
	var ligne := _h(m(14, 10))
	ligne.custom_minimum_size.y = m(53, 41)
	_corps.add_child(ligne)
	var case := _capsule(_image(icone, teinte, m(19, 16)), Color(teinte, .16), m(8, 7), m(8, 7), 10)
	case.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(case)
	var libelle := _texte(nom, Charte.TITRE, m(20, 17), Charte.IVOIRE)
	libelle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ligne.add_child(libelle)
	return ligne

## Infobulle sur toute la ligne (libellé compris).
func _infobulle(ligne: Control, texte: String) -> void:
	ligne.tooltip_text = texte
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS

## Choix en pilule : un bouton par valeur, un clic choisit et enregistre.
func _segments(ligne: HBoxContainer, nom: String, libelles: Array, choisi: int, teinte: Color, action: Callable) -> Array[Button]:
	var rang := _h(0)
	var boutons: Array[Button] = []
	for i in libelles.size():
		var actif := i == choisi
		var bouton := _bouton("%s_%d" % [nom, i], action.bind(i))
		bouton.text = libelles[i]
		bouton.set_meta("choisi", actif)
		_police(bouton, Charte.TITRE_GRAS, m(16, 14), ENCRE if actif else GRIS)
		_habiller(bouton, teinte if actif else Color(0, 0, 0, 0), teinte if actif else Color(1, 1, 1, .08), Color(0, 0, 0, 0), m(14, 9))
		bouton.custom_minimum_size.y = m(32, 28)
		rang.add_child(bouton)
		boutons.append(bouton)
	var cadre := _capsule(rang, Color(0, 0, 0, .3), 3, 3)
	cadre.name = nom
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(cadre)
	return boutons

func _bascule(ligne: HBoxContainer, nom: String, mis: bool, teinte: Color, action: Callable) -> Button:
	var bascule := Bascule.new()
	bascule.name = nom
	bascule.teinte = teinte
	bascule.toggle_mode = true
	bascule.set_pressed_no_signal(mis)
	bascule.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bascule.custom_minimum_size = Vector2(m(56, 48), m(30, 26))
	bascule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for etat in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]: bascule.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	bascule.toggled.connect(action)
	ligne.add_child(bascule)
	return bascule

## Volume : glissière et valeur. Au glissé, l'enregistrement attend le relâchement.
func _volume(ligne: HBoxContainer, nom: String, valeur: int, teinte: Color, action: Callable) -> HSlider:
	var glissiere := HSlider.new()
	glissiere.name = nom
	glissiere.min_value = 0
	glissiere.max_value = 100
	glissiere.step = 1
	glissiere.set_value_no_signal(valeur)
	glissiere.custom_minimum_size = Vector2(m(250, 200), m(22, 20))
	glissiere.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rail := _boite(Color(1, 1, 1, .10), 99)
	rail.content_margin_top = m(5, 4)
	rail.content_margin_bottom = m(5, 4)
	glissiere.add_theme_stylebox_override("slider", rail)
	glissiere.add_theme_stylebox_override("grabber_area", _boite(teinte, 99))
	glissiere.add_theme_stylebox_override("grabber_area_highlight", _boite(teinte.lightened(.2), 99))
	var rond := _rond(Charte.CREME, m(22, 19))
	for icone in ["grabber", "grabber_disabled"]: glissiere.add_theme_icon_override(icone, rond)
	glissiere.add_theme_icon_override("grabber_highlight", _rond(Color.WHITE, m(22, 19)))
	ligne.add_child(glissiere)
	var chiffre := _texte("%d %%" % valeur, Charte.TITRE_EXTRA, m(20, 18), teinte)
	chiffre.name = nom + "Valeur"
	chiffre.custom_minimum_size.x = m(52, 46)
	chiffre.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ligne.add_child(chiffre)
	var glisse := [false]
	glissiere.drag_started.connect(func(): glisse[0] = true)
	glissiere.drag_ended.connect(func(_change: bool):
		glisse[0] = false
		action.call(int(glissiere.value))
		_poser_erreur())
	glissiere.value_changed.connect(func(v: float):
		chiffre.text = "%d %%" % int(v)
		if glisse[0]: return
		action.call(int(v))
		_poser_erreur())
	return glissiere

## Ce qui ouvre un autre écran attend la fin du match : grisé, cadenas, aucun clic.
func _apres_le_match(ligne: HBoxContainer, nom: String) -> void:
	var bouton := Button.new()
	bouton.name = nom
	bouton.text = "Après le match"
	bouton.disabled = true
	bouton.icon = _icone("cadenas", GRIS, m(15, 13))
	bouton.tooltip_text = "Disponible après le match."
	bouton.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_police(bouton, Charte.TITRE_GRAS, m(15, 13), GRIS)
	_habiller(bouton, Color(1, 1, 1, .06), Color(1, 1, 1, .06), Color(0, 0, 0, 0), m(12, 10))
	ligne.add_child(bouton)

func _bouton(nom: String, action: Callable) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.pressed.connect(action)
	return bouton

func _police(bouton: Button, police: Font, taille: int, couleur: Color) -> void:
	bouton.add_theme_font_override("font", police)
	bouton.add_theme_font_size_override("font_size", taille)
	for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color",
		"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color", "icon_disabled_color"]:
		bouton.add_theme_color_override(cle, couleur if cle.begins_with("font") else Color.WHITE)
	bouton.add_theme_constant_override("h_separation", m(8, 6))

## Icône collée au mot, l'ensemble centré dans le bouton.
func _garnir(bouton: Button, icone: String, mot: String, couleur: Color) -> HBoxContainer:
	var contenu := _h(m(8, 6))
	contenu.alignment = BoxContainer.ALIGNMENT_CENTER
	contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contenu.add_child(_image(icone, couleur, m(18, 16)))
	var texte := _texte(mot, Charte.TITRE_GRAS, m(18, 16), couleur)
	texte.name = "Mot"
	contenu.add_child(texte)
	bouton.add_child(contenu)
	return contenu

## Pilule : repos, survol, contour ; anneau au focus clavier.
func _habiller(bouton: Button, repos: Color, survol: Color, contour: Color, marge: int = 0) -> void:
	for etat in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style := _boite(survol if etat in ["hover", "pressed", "hover_pressed"] else repos, 99)
		style.content_margin_left = marge
		style.content_margin_right = marge
		if contour.a > 0.0:
			style.border_color = contour
			style.set_border_width_all(1)
		if etat == "focus":
			style.draw_center = false
			style.border_color = Charte.OR if repos != DORE else Color.WHITE
			style.set_border_width_all(2)
			style.set_expand_margin_all(2)
		bouton.add_theme_stylebox_override(etat, style)

static func _boite(couleur: Color, rayon: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = couleur
	style.set_corner_radius_all(rayon)
	style.anti_aliasing = true
	return style

func _capsule(contenu: Control, couleur: Color, marge_v: int, marge_h: int = 4, rayon: int = 99) -> PanelContainer:
	var cadre := PanelContainer.new()
	var style := _boite(couleur, rayon)
	style.content_margin_left = marge_h
	style.content_margin_right = marge_h
	style.content_margin_top = marge_v
	style.content_margin_bottom = marge_v
	cadre.add_theme_stylebox_override("panel", style)
	cadre.mouse_filter = Control.MOUSE_FILTER_PASS
	cadre.add_child(contenu)
	return cadre

static func _texte(valeur: String, police: Font, taille: int, couleur: Color) -> Label:
	var etiquette := Label.new()
	etiquette.text = valeur
	etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etiquette.add_theme_font_override("font", police)
	etiquette.add_theme_font_size_override("font_size", maxi(12, taille))
	etiquette.add_theme_color_override("font_color", couleur)
	etiquette.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return etiquette

static func _h(ecart: int) -> HBoxContainer:
	var boite := HBoxContainer.new()
	boite.add_theme_constant_override("separation", ecart)
	return boite

static func _v(ecart: int) -> VBoxContainer:
	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", ecart)
	return boite

static func _espace(hauteur: int) -> Control:
	var vide := Control.new()
	vide.custom_minimum_size.y = hauteur
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return vide

static func _filet() -> ColorRect:
	var filet := ColorRect.new()
	filet.color = Color(1, 1, 1, .08)
	filet.custom_minimum_size.y = 1
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return filet

static func _svg(cle: String, svg: String) -> Texture2D:
	if _icones.has(cle): return _icones[cle]
	var image := Image.new()
	var texture: Texture2D = null
	if image.load_svg_from_string(svg) == OK: texture = ImageTexture.create_from_image(image)
	_icones[cle] = texture
	return texture

static func _icone(id: String, couleur: Color, cote: int) -> Texture2D:
	return _svg("%s|%s|%d" % [id, couleur.to_html(false), cote], "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 24 24' fill='none' stroke='#%s' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'>%s</svg>" % [cote, cote, couleur.to_html(false), TRACES[id]])

static func _rond(couleur: Color, cote: int) -> Texture2D:
	return _svg("rond|%s|%d" % [couleur.to_html(false), cote], "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 22 22'><circle cx='11' cy='11' r='11' fill='#%s'/></svg>" % [cote, cote, couleur.to_html(false)])

func _image(id: String, couleur: Color, cote: int) -> TextureRect:
	var image := TextureRect.new()
	image.texture = _icone(id, couleur, cote)
	image.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	image.custom_minimum_size = Vector2(cote, cote)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return image
