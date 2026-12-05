extends Control
## Fenêtre « TRAITEMENT » de « Continuer » (avance jusqu'au prochain événement, native/engine/continuer.cjs ; lot L3
## « le temps qui défile », maquette validée par Léo le 04/12/2026, choix A). Fenêtre posée sur l'écran courant :
##  - carte dorée du prochain match, en affiche (refus de Léo du 04/12 : plus de grande date du jour, davantage de
##    blasons) : blasons et noms des deux clubs (qui reçoit à gauche), délai, jour et heure, trophée de la compétition,
##    rond qui tourne (arc de l'avance vers l'arrêt prévu) ; la date du jour reste dans la barre du haut et le calendrier ;
##  - nouveaux messages : courriers du club arrivés depuis le début de l'avance, par jour, avec leur heure et le visage
##    ou l'icône de l'expéditeur (`progress.messages` des tranches, puis `clubLife.clubMail` et
##    `meta.horloge.courriers` à l'arrivée) ;
##  - une actualité illustrée avec les blasons de ses clubs (Dans le monde : ui/immersive08/dans_le_monde_actus.gd) ;
##  - calendrier de deux semaines : séances du programme (calendarPlanning.sessions) et matchs du club à leur heure,
##    blason de l'adversaire dans la case.
## Seuls des visuels du jeu de base : blasons (GameSkin.crest), drapeaux (InternationalView.nation_badge), trophées
## (entry_screens), portraits (GameSkin.portrait, banque d'images), pictogrammes du jeu.
## Croix (ou Échap) : la fenêtre se ferme, le temps continue dans la barre du haut (TRAITEMENT), et l'avance s'arrête
## au plus tôt : la journée en cours se termine, aucune autre ne commence ({stop:true} à la tranche suivante). Un clic sur
## TRAITEMENT la rouvre (rouvrir, décision de Léo du 04/12 « comme FM ») sans rien envoyer au moteur.
## À l'arrêt : motif (libellé, détail du moteur) sous la carte dorée, puis effacement (ou croix).
## Mode calme : le rond ne tourne pas, les messages apparaissent sans glisser, ni fondu.
## Aucun texte d'explication : chiffres, étiquettes, icônes. Couleurs, polices, formes : ui/charte.gd.

signal stop_requested

const Charte = preload("res://ui/charte.gd")
const MONTHS := ["JANV.", "FÉVR.", "MARS", "AVRIL", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]
const MONTHS_SHORT := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const WEEKDAYS := ["DIM.", "LUN.", "MAR.", "MER.", "JEU.", "VEN.", "SAM."]
const WEEKDAYS_SHORT := ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]
const JOURS_GRILLE := ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"]
## Durée d'affichage du motif d'arrêt avant l'effacement (secondes).
const VERDICT_SECONDS := 2.4
## Taille de référence de la fenêtre (mise à l'échelle de l'écran ; plancher de lecture 12 px réels à 1280×720).
const BASE := Vector2(935, 561)
const GAUCHE := 280.0
const PLUS_PETIT := 14
const MAX_MESSAGES := 12
## Affiche du prochain match : blasons (px de la fenêtre, ≥ 40 px réels à 1280×720) et largeur d'une colonne de club.
const BLASON_AFFICHE := 68
const COLONNE_AFFICHE := 84
## Visage ou icône de l'expéditeur d'un courrier ; blasons de l'actualité et des cases de match du calendrier.
const AVATAR := 34
const BLASON_ACTU := 34
const BLASON_CASE := 24
## Catégorie de courrier → pictogramme du jeu (mêmes icônes que les services de la Réception).
const ICONES_CATEGORIE := {
	"infirmerie": "heart", "commotion": "heart", "tests": "heart", "staff": "train", "analyse": "train",
	"recrutement": "search", "transferts": "search", "contrats": "search", "presse": "globe", "direction": "shield",
	"competition": "trophy", "formation": "school", "vestiaire": "people", "meteo": "cloud", "moments": "home",
}
## Visage de Gabi (repli 2D du guide : planche de poses, pose de repos), cadré sur la tête.
const GABI_POSES := "res://guide/assets/coach-poses.png"
const GABI_VISAGE := Rect2(1022, 8, 150, 150)
## Catégorie de courrier (club-mail.json) → couleur de l'étiquette.
const COULEURS_CATEGORIE := {
	"infirmerie": Charte.PERTE, "commotion": Charte.PERTE, "tests": Charte.PERTE, "staff": Charte.CONDITION,
	"analyse": Charte.CONDITION, "recrutement": Charte.INTENSIF, "transferts": Charte.INTENSIF, "contrats": Charte.INTENSIF,
	"presse": Charte.MORAL, "direction": Charte.CONFIANCE, "competition": Charte.OR, "formation": Charte.REPOS,
	"vestiaire": Charte.ATTRIBUT_65, "meteo": Charte.IVOIRE_2, "moments": Charte.IVOIRE_2,
}
## Visage d'un courrier (médical : joueur concerné ou médecin), règle commune avec la Réception et le Bureau.
const ExpediteurCourrier = preload("res://ui/immersive08/expediteur_courrier.gd")
## Thème d'une actualité → catégorie affichée.
const CATEGORIES_ACTU := {
	"victoire-large": "Résultats", "victoire-serree": "Résultats", "defaite-lourde": "Résultats", "defaite-courte": "Résultats",
	"essai": "Résultats", "melee": "Résultats", "touche": "Résultats", "penalite": "Résultats", "plaquage": "Résultats",
	"ballon-porte": "Résultats", "supporters": "Affluence", "stade": "Affiche", "presse": "Classement",
	"transfert": "Transferts", "blessure": "Blessures", "entrainement": "Série",
}


## Rond de la carte dorée : piste, arc de l'avance vers l'arrêt prévu (`value`, si `determinate`), et un court arc
## qui tourne pendant l'avance (fixe si mouvements réduits).
class Anneau extends Control:
	const Charte = preload("res://ui/charte.gd")
	var value := 0.0:
		set(v):
			value = clampf(v, 0.0, 1.0)
			queue_redraw()
	var determinate := false:
		set(v):
			determinate = v
			queue_redraw()
	var motion := true
	var _clock := 0.0

	func _init() -> void:
		name = "ContinueProgressBar"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(34, 34)

	func _process(delta: float) -> void:
		if motion:
			_clock += delta
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 3.0
		draw_arc(c, r, 0.0, TAU, 48, Color(Charte.ENCRE, 0.22), 3.0, true)
		if determinate and value > 0.0: draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * value, 48, Charte.ENCRE, 3.0, true)
		var debut := -PI * 0.5 + (_clock * 4.0 if motion else 0.0)
		draw_arc(c, r * 0.55, debut, debut + TAU * 0.3, 16, Charte.ENCRE, 2.5, true)


var card := PanelContainer.new()
var kicker := Label.new()
var title := Label.new()
var detail := Label.new()
var bar := Anneau.new()
var stop_button := Button.new()
var close_button := Button.new()
var running := false
var stopping := false
## Fenêtre fermée par le joueur pendant l'avance : elle ne revient pas à l'arrivée.
var ferme := false

var _sheet := PanelContainer.new()
var _next_title := Label.new()
var _next_comp := Label.new()
var _next_logo := PanelContainer.new()
var _next_when := Label.new()
var _next_day := Label.new()
var _next_kickoff := Label.new()
var _home_crest := CenterContainer.new()
var _away_crest := CenterContainer.new()
var _home_name := Label.new()
var _away_name := Label.new()
var _next_box := VBoxContainer.new()
## Index des clubs du monde (id → club) du modèle courant, pour les blasons des courriers et de l'actualité.
var _clubs: Dictionary = {}
var _clubs_de: Dictionary = {}
var _verdict := VBoxContainer.new()
var _messages := VBoxContainer.new()
var _messages_box := PanelContainer.new()
var _actu := PanelContainer.new()
var _actu_image := TextureRect.new()
var _actu_title := Label.new()
var _actu_chapeau := Label.new()
var _actu_age := Label.new()
var _actu_cat := Label.new()
var _actu_club := Label.new()
var _actu_club_2 := Label.new()
var _actu_clubs: Array[Control] = []
var _grille := GridContainer.new()
var _accent := Charte.CLUB_TRAIT
var _from := ""
var _target := ""
var _today := ""
var _plan: Dictionary = {}
var _model: Dictionary = {}
var _motion := true
var _tween: Tween
var _closing := Timer.new()
var _verdict_on := false
## Courriers montrés : id → {id, date, heure, categorie, categorieLabel, expediteur, sujet, type, joueur, club, agent}.
var _courriers: Dictionary = {}
## Courrier qui a arrêté l'avance (stop.type « courrier ») : en tête de « Nouveaux messages », rappel du motif retiré.
var _mail_arret := ""
var _grille_lundi := ""
var _actu_article: Dictionary = {}


func _ready() -> void:
	name = "ContinueProgress"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	card.name = "ContinueProgressCard"
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.PANNEAU, Charte.RAYON_PANNEAU, 10))
	add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	# En-tête : TRAITEMENT et la croix.
	var head := HBoxContainer.new()
	col.add_child(head)
	_style_label(kicker, "TRAITEMENT", 20, Charte.IVOIRE, Charte.TITRE_GRAS)
	kicker.name = "ContinueProgressKicker"
	kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(kicker)
	for b: Button in [stop_button, close_button]:
		b.text = "✕"
		b.custom_minimum_size = Vector2(30, 30)
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", Charte.TEXTE)
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_stylebox_override("normal", Charte.style_pilule(Charte.PANNEAU_2, Charte.FILET, 8, 2))
		b.add_theme_stylebox_override("hover", Charte.style_pilule(Charte.PANNEAU_3, Charte.IVOIRE_3, 8, 2))
		b.add_theme_stylebox_override("pressed", Charte.style_pilule(Charte.PANNEAU_3, Charte.IVOIRE_3, 8, 2))
		b.add_theme_stylebox_override("focus", Charte.style_pilule(Charte.PANNEAU_3, Charte.IVOIRE, 8, 2))
		b.add_theme_stylebox_override("disabled", Charte.style_pilule(Charte.PANNEAU_2, Charte.FILET, 8, 2))
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, Charte.IVOIRE)
		b.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
		head.add_child(b)
	stop_button.name = "ContinueProgressStop"
	stop_button.tooltip_text = "Fermer (Échap)"
	stop_button.pressed.connect(request_stop)
	close_button.name = "ContinueProgressClose"
	close_button.tooltip_text = "Fermer (Échap)"
	close_button.pressed.connect(dismiss)
	close_button.hide()
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	body.add_child(_colonne_gauche())
	body.add_child(_colonne_droite())
	_closing.one_shot = true
	add_child(_closing)
	_closing.timeout.connect(_fade_out)
	resized.connect(_layout)
	set_process(false)
	hide()


func _colonne_gauche() -> Control:
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(GAUCHE, 0)
	left.add_theme_constant_override("separation", 6)
	# Carte dorée du prochain match (le seul aplat doré de la fenêtre).
	_sheet.name = "ContinueProgressSheet"
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.OR, Charte.RAYON_CARTE, 10))
	left.add_child(_sheet)
	var sheet := VBoxContainer.new()
	sheet.add_theme_constant_override("separation", 6)
	_sheet.add_child(sheet)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	sheet.add_child(top)
	_style_label(_next_title, "PROCHAIN MATCH", 18, Charte.ENCRE, Charte.TITRE_EXTRA)
	_next_title.name = "ContinueProgressNextTitle"
	_next_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_next_title)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(bar)
	# Affiche : blason du club qui reçoit à gauche, du visiteur à droite, jour, heure et délai au milieu.
	_next_box.add_theme_constant_override("separation", 6)
	sheet.add_child(_next_box)
	var affiche := HBoxContainer.new()
	affiche.name = "ContinueProgressPoster"
	affiche.add_theme_constant_override("separation", 2)
	_next_box.add_child(affiche)
	for cote: String in ["Home", "", "Away"]:
		if cote.is_empty():
			var milieu := VBoxContainer.new()
			milieu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			milieu.alignment = BoxContainer.ALIGNMENT_CENTER
			milieu.add_theme_constant_override("separation", 0)
			affiche.add_child(milieu)
			_style_label(_next_when, "", 22, Charte.ENCRE, Charte.TITRE_EXTRA, HORIZONTAL_ALIGNMENT_CENTER)
			_next_when.name = "ContinueProgressNextWhen"
			_style_label(_next_day, "", 15, Charte.ENCRE, Charte.TEXTE, HORIZONTAL_ALIGNMENT_CENTER)
			_next_day.name = "ContinueProgressNextDay"
			_style_label(_next_kickoff, "", 18, Charte.ENCRE, Charte.TITRE_GRAS, HORIZONTAL_ALIGNMENT_CENTER)
			_next_kickoff.name = "ContinueProgressNextKickoff"
			for l: Label in [_next_when, _next_day, _next_kickoff]: milieu.add_child(l)
			continue
		var colonne := VBoxContainer.new()
		colonne.custom_minimum_size = Vector2(COLONNE_AFFICHE, 0)
		colonne.add_theme_constant_override("separation", 4)
		affiche.add_child(colonne)
		var place: CenterContainer = _home_crest if cote == "Home" else _away_crest
		place.name = "ContinueProgress%sCrestBox" % cote
		place.custom_minimum_size = Vector2(BLASON_AFFICHE, BLASON_AFFICHE)
		place.mouse_filter = Control.MOUSE_FILTER_IGNORE
		colonne.add_child(place)
		var nom: Label = _home_name if cote == "Home" else _away_name
		_style_label(nom, "", 15, Charte.ENCRE, Charte.TITRE_GRAS, HORIZONTAL_ALIGNMENT_CENTER)
		nom.name = "ContinueProgress%sName" % cote
		nom.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nom.max_lines_visible = 2
		nom.custom_minimum_size = Vector2(COLONNE_AFFICHE, 0)
		colonne.add_child(nom)
	# Compétition : son trophée (atlas du jeu) devant « Nom · J1 ».
	var comp := HBoxContainer.new()
	comp.add_theme_constant_override("separation", 8)
	_next_box.add_child(comp)
	_next_logo.name = "ContinueProgressNextCompetitionLogo"
	_next_logo.custom_minimum_size = Vector2(30, 30)
	_next_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_logo.add_theme_stylebox_override("panel", Charte.style_pilule(Charte.ENCRE, Charte.ENCRE, 3, 3))
	comp.add_child(_next_logo)
	var trophee := TextureRect.new()
	trophee.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	trophee.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	trophee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_logo.add_child(trophee)
	_style_label(_next_comp, "", 15, Charte.ENCRE, Charte.TEXTE)
	_next_comp.name = "ContinueProgressNextCompetition"
	_next_comp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next_comp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_comp.custom_minimum_size = Vector2(60, 0)
	comp.add_child(_next_comp)
	# Arrêt prévu pendant l'avance ; motif d'arrêt à l'arrivée.
	_verdict.add_theme_constant_override("separation", 4)
	left.add_child(_verdict)
	_style_label(title, "", 22, Charte.IVOIRE, Charte.TITRE_EXTRA)
	title.name = "ContinueProgressTitle"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(GAUCHE, 0)
	title.accessibility_live = AccessibilityServer.LIVE_POLITE
	_verdict.add_child(title)
	_style_label(detail, "", 15, Charte.IVOIRE_2, Charte.TEXTE)
	detail.name = "ContinueProgressDetail"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(GAUCHE, 0)
	_verdict.add_child(detail)
	# Nouveaux messages.
	_messages_box.name = "ContinueProgressMessages"
	_messages_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_messages_box.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.PANNEAU_2, Charte.RAYON_CARTE, 8))
	left.add_child(_messages_box)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_messages_box.add_child(box)
	var head := Label.new()
	_style_label(head, "Nouveaux messages", 18, Charte.IVOIRE, Charte.TITRE_GRAS)
	box.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_messages.name = "ContinueProgressMessagesList"
	_messages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_messages.add_theme_constant_override("separation", 2)
	scroll.add_child(_messages)
	return left


func _colonne_droite() -> Control:
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	# Actualité illustrée.
	_actu.name = "ContinueProgressNews"
	_actu.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.PANNEAU_2, Charte.RAYON_CARTE, 0))
	right.add_child(_actu)
	var actu := HBoxContainer.new()
	actu.add_theme_constant_override("separation", 12)
	_actu.add_child(actu)
	_actu_image.name = "ContinueProgressNewsImage"
	_actu_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_actu_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_actu_image.custom_minimum_size = Vector2(240, 185)
	_actu_image.clip_contents = true
	_actu_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actu.add_child(_actu_image)
	var texte := VBoxContainer.new()
	texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texte.add_theme_constant_override("separation", 6)
	actu.add_child(texte)
	var marge := Control.new()
	marge.custom_minimum_size = Vector2(0, 6)
	texte.add_child(marge)
	_style_label(_actu_title, "", 28, Charte.IVOIRE, Charte.TITRE_EXTRA)
	_actu_title.name = "ContinueProgressNewsTitle"
	_actu_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_actu_title.max_lines_visible = 3
	_actu_title.custom_minimum_size = Vector2(340, 0)
	texte.add_child(_actu_title)
	_style_label(_actu_chapeau, "", 16, Charte.IVOIRE_2, Charte.TEXTE)
	_actu_chapeau.name = "ContinueProgressNewsLead"
	_actu_chapeau.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_actu_chapeau.max_lines_visible = 2
	_actu_chapeau.custom_minimum_size = Vector2(340, 0)
	texte.add_child(_actu_chapeau)
	var vide := Control.new()
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	texte.add_child(vide)
	# Clubs de l'article : blason et nom (les deux clubs d'une rencontre).
	var clubs := HBoxContainer.new()
	clubs.name = "ContinueProgressNewsClubs"
	clubs.add_theme_constant_override("separation", 8)
	texte.add_child(clubs)
	for i in 2:
		var place := CenterContainer.new()
		place.custom_minimum_size = Vector2(BLASON_ACTU, BLASON_ACTU)
		place.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_actu_clubs.append(place)
		if i == 1:
			var ecart := Control.new()
			ecart.custom_minimum_size = Vector2(6, 0)
			clubs.add_child(ecart)
		clubs.add_child(place)
		var nom: Label = _actu_club if i == 0 else _actu_club_2
		_style_label(nom, "", 15, Charte.IVOIRE, Charte.TITRE_GRAS)
		nom.name = "ContinueProgressNewsClub" if i == 0 else "ContinueProgressNewsClub2"
		# Nom long : sur deux lignes plutôt que coupé par « … ».
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nom.add_theme_constant_override("line_spacing", -2)
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nom.custom_minimum_size = Vector2(40, 0)
		clubs.add_child(nom)
	var pied := HBoxContainer.new()
	pied.add_theme_constant_override("separation", 14)
	texte.add_child(pied)
	_style_label(_actu_age, "", 14, Charte.IVOIRE_2, Charte.TEXTE)
	_actu_age.name = "ContinueProgressNewsAge"
	pied.add_child(_actu_age)
	_style_label(_actu_cat, "", 14, Charte.IVOIRE, Charte.TEXTE)
	_actu_cat.name = "ContinueProgressNewsCategory"
	pied.add_child(_actu_cat)
	var fin := Control.new()
	fin.custom_minimum_size = Vector2(0, 4)
	texte.add_child(fin)
	# Marge droite égale à l'écart image → texte (séparation de la rangée) : le texte ne touche plus le bord du panneau.
	var marge_droite := Control.new()
	marge_droite.name = "ContinueProgressNewsRightMargin"
	marge_droite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actu.add_child(marge_droite)
	# Calendrier de deux semaines.
	var cal := PanelContainer.new()
	cal.name = "ContinueProgressCalendar"
	cal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cal.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.PANNEAU_2, Charte.RAYON_CARTE, 8))
	right.add_child(cal)
	var cbox := VBoxContainer.new()
	cbox.add_theme_constant_override("separation", 6)
	cal.add_child(cbox)
	var ctitre := Label.new()
	_style_label(ctitre, "CALENDRIER", 18, Charte.IVOIRE, Charte.TITRE_GRAS)
	cbox.add_child(ctitre)
	_grille.name = "ContinueProgressCalendarGrid"
	_grille.columns = 7
	_grille.add_theme_constant_override("h_separation", 2)
	_grille.add_theme_constant_override("v_separation", 2)
	_grille.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cbox.add_child(_grille)
	return right


func _style_label(label: Label, value: String, size_px: int, color: Color, font: Font, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	label.text = value
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", maxi(size_px, PLUS_PETIT))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Charte.NUIT, 0.45))


func _input(event: InputEvent) -> void:
	# Fenêtre affichée après l'arrêt : Échap la ferme (pendant l'avance, main.gd appelle request_stop). En _input, avant
	# les raccourcis de la coque (Échap = retour, raccourcis_clavier.gd) qui le prenaient parfois avant elle.
	if visible and _verdict_on and event is InputEventKey and event.is_action_pressed("ui_cancel"):
		dismiss()
		get_viewport().set_input_as_handled()


## Échelle de la fenêtre : celle de l'écran (référence 1920×1080, un peu plus grande), jamais sous 12 px réels pour les
## plus petits textes, toujours entière dans l'écran.
func _layout() -> void:
	if not is_node_ready() or size.x < 10.0: return
	card.size = Vector2.ZERO
	var besoin := card.get_combined_minimum_size()
	var dims := Vector2(maxf(BASE.x, besoin.x), maxf(BASE.y, besoin.y))
	var s := maxf(minf(size.x / 1920.0, size.y / 1080.0) * 1.12, 12.0 / float(PLUS_PETIT) + 0.002)
	s = minf(s, minf(size.x * 0.97 / dims.x, size.y * 0.95 / dims.y))
	card.scale = Vector2(s, s)
	card.size = dims
	card.position = ((size - dims * s) * 0.5).round()


## Début d'une avance. `context` : date du jour, couleur du club, prochaine rencontre ({date, opponent}), modèle.
func begin(context: Dictionary, animate: bool = true) -> void:
	_closing.stop()
	_kill_tween()
	running = true
	stopping = false
	ferme = false
	_verdict_on = false
	_motion = animate
	var accent: Variant = context.get("accent")
	_accent = Charte.club_trait(accent) if accent is Color else Charte.CLUB_TRAIT
	_model = context.get("model", {}) if context.get("model") is Dictionary else {}
	_from = str(context.get("date", ""))
	_today = _from
	var next: Variant = context.get("next")
	_target = str(next.get("date", "")) if next is Dictionary else ""
	_plan = {}
	if next is Dictionary and not _target.is_empty(): _plan = {"kind": "match", "date": _target, "opponent": str(next.get("opponent", ""))}
	bar.motion = animate
	bar.show()
	bar.set_process(animate)
	stop_button.disabled = false
	stop_button.show()
	close_button.hide()
	title.text = ""
	title.hide()
	# Pendant l'avance : plus de ligne « Arrêt prévu » (choix de Léo, 04/12) ; l'arrêt visé guide seulement le rond.
	# La ligne ne sert plus qu'au motif de l'arrêt, une fois arrêté (finish).
	detail.text = ""
	detail.hide()
	_courriers.clear()
	_mail_arret = ""
	_grille_lundi = ""
	_rebuild_messages()
	_show_actu()
	_show_date(_from)
	show()
	_layout()
	call_deferred("_layout")
	modulate.a = 1.0
	if animate:
		modulate.a = 0.0
		_tween = create_tween()
		_tween.tween_property(self, "modulate:a", 1.0, 0.16)


## Une tranche reçue du moteur : nouvelle date, jours écoulés, prochaine rencontre, arrêt prévu, nouveaux courriers.
func advance_to(progress: Dictionary) -> void:
	if not running: return
	var next: Variant = progress.get("next")
	if next is Dictionary and _target.is_empty(): _target = str(next.get("date", ""))
	var plan: Variant = progress.get("plan")
	if plan is Dictionary and not str(plan.get("date", "")).is_empty():
		_plan = plan
		_target = str(plan.date)
	elif next is Dictionary and _plan.is_empty() and not _target.is_empty():
		_plan = {"kind": "match", "date": _target, "opponent": str(next.get("opponent", ""))}
	_show_date(str(progress.get("today", _from)))
	var messages: Variant = progress.get("messages")
	if messages is Array: _ajouter_courriers(messages)


## Fermeture pendant l'avance (croix, Échap) : la fenêtre se cache, l'avance s'arrête à la fin du jour en cours. Une
## fenêtre rouverte (rouvrir) se referme de même, sans nouvelle demande : l'arrêt est déjà demandé.
func request_stop() -> void:
	if not running or ferme: return
	ferme = true
	stop_button.disabled = true
	_kill_tween()
	bar.set_process(false)
	hide()
	if stopping: return
	stopping = true
	stop_requested.emit()


## Clic sur TRAITEMENT dans la barre du haut pendant l'avance, fenêtre fermée (comme FM) : la fenêtre revient, à jour
## (date, messages, actualité reçus entre-temps) ; rien n'est envoyé au moteur et l'arrêt au plus tôt déjà demandé
## reste demandé : l'arrivée s'y affiche ensuite (motif, croix). Faux hors avance ou fenêtre déjà ouverte.
func rouvrir() -> bool:
	if not running or not ferme: return false
	ferme = false
	_kill_tween()
	stop_button.disabled = false
	modulate.a = 1.0
	show()
	bar.set_process(_motion)
	_layout()
	call_deferred("_layout")
	return true


## Fin de l'avance : motif d'arrêt (libellé, détail), puis effacement. `model` : modèle rendu à l'arrêt (courriers).
func finish(info: Dictionary, model: Dictionary = {}) -> void:
	running = false
	stopping = false
	_verdict_on = true
	_kill_tween()
	bar.set_process(false)
	bar.hide()
	var stop: Dictionary = info.get("stop", {}) if info.get("stop") is Dictionary else {}
	_mail_arret = str(stop.get("mail", "")) if str(stop.get("type", "")) == "courrier" and stop.get("mail") != null else ""
	if not model.is_empty():
		_model = model
		_courriers_du_modele(model, str(info.get("to", "")))
		_today = str(info.get("to", _today)) if _parts(str(info.get("to", ""))).size() > 0 else _today
		_show_actu()
	# Option A (Léo, 04/12) : l'arrêt sur un courrier déjà dans « Nouveaux messages » ne se répète pas au-dessus de la
	# liste ; le courrier passe en tête, visible sans défiler. Tout autre motif reste affiché.
	var motif_en_liste := not _mail_arret.is_empty() and _courriers.has(_mail_arret)
	if not _mail_arret.is_empty():
		_rebuild_messages()
		var defilement := _messages.get_parent() as ScrollContainer
		if defilement != null: defilement.scroll_vertical = 0
	_show_date(str(info.get("to", _today)))
	title.text = str(stop.get("label", "Avance arrêtée"))
	var queued := int(info.get("queued", 0))
	if queued > 0: title.text += "  +%d" % queued
	title.show()
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.clip_text = false
	detail.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	detail.max_lines_visible = -1
	detail.text = str(stop.get("detail", "")) if stop.get("detail") != null else ""
	detail.visible = not detail.text.is_empty() and not motif_en_liste
	title.visible = not motif_en_liste
	stop_button.hide()
	close_button.show()
	# Fenêtre fermée par le joueur : elle ne revient pas, l'écran d'arrivée suffit.
	if ferme:
		dismiss()
		return
	if not visible: show()
	modulate.a = 1.0
	_layout()
	call_deferred("_layout")
	_closing.start(VERDICT_SECONDS if _motion else VERDICT_SECONDS + 0.6)


func dismiss() -> void:
	running = false
	stopping = false
	_verdict_on = false
	_closing.stop()
	_kill_tween()
	set_process(false)
	bar.set_process(false)
	hide()


func _fade_out() -> void:
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.2 if _motion else 0.01)
	_tween.tween_callback(dismiss)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid(): _tween.kill()
	_tween = null


# ---------------------------------------------------------------- carte du prochain match

func _show_date(iso: String) -> void:
	if not _parts(iso).is_empty(): _today = iso
	var span := _day_number(_target) - _day_number(_from) if not _target.is_empty() and not _from.is_empty() else 0
	var pos := _day_number(_today) - _day_number(_from) if not _from.is_empty() else 0
	bar.determinate = span > 0
	bar.value = clampf(float(pos) / float(span), 0.0, 1.0) if span > 0 else 0.0
	if not _actu_article.is_empty():
		_actu_age.text = _age(_actu_article)
		_actu_age.visible = not _actu_age.text.is_empty()
	_show_next()
	_show_calendar()


## Prochain match du club à partir du jour affiché, en affiche : blasons et noms (qui reçoit à gauche), délai, jour et
## heure, compétition (trophée) · journée.
func _show_next() -> void:
	var f := _prochain_match()
	_next_box.visible = not f.is_empty()
	if f.is_empty(): return
	var d := str(f.get("date", "")).left(10)
	var jours := _day_number(d) - _day_number(_today)
	_next_when.text = "Aujourd'hui" if jours <= 0 else ("Demain" if jours == 1 else "Dans %d j" % jours)
	var p := _parts(d)
	_next_day.text = "%s %s/%s" % [WEEKDAYS_SHORT[int(p.wd)], d.substr(8, 2), d.substr(5, 2)] if not p.is_empty() else ""
	var coup := str(f.get("kickoffLocal", ""))
	_next_kickoff.text = coup if coup.length() == 5 else ""
	_next_kickoff.visible = not _next_kickoff.text.is_empty()
	var cle := "%s|%s|%s" % [d, str(f.get("home", {}).get("id", "")) if f.get("home") is Dictionary else "", str(f.get("away", {}).get("id", "")) if f.get("away") is Dictionary else ""]
	if _next_box.get_meta("affiche", "") == cle: return
	_next_box.set_meta("affiche", cle)
	var G: Variant = load("res://ui/game_skin.gd")
	for cote: Array in [[f.get("home", {}), _home_crest, _home_name], [f.get("away", {}), _away_crest, _away_name]]:
		var club: Dictionary = cote[0] if cote[0] is Dictionary else {}
		var place: CenterContainer = cote[1]
		for child in place.get_children():
			place.remove_child(child)
			child.queue_free()
		place.add_child(_embleme(club, BLASON_AFFICHE, str(place.name).trim_suffix("Box")))
		(cote[2] as Label).text = _nom_sur_deux_lignes(G.club_name(club), G.club_abbr(club), cote[2])
	var cid := str(f.get("competitionId", ""))
	if cid.is_empty(): cid = str(_model.get("meta", {}).get("leagueId", "")) if _model.get("meta") is Dictionary else ""
	var comp: String = load("res://ui/club_views.gd").competition_name(cid, _model) if not cid.is_empty() else ""
	var phase: String = load("res://ui/agenda_calendrier.gd")._phase_club(f)
	_next_comp.text = " · ".join(PackedStringArray([comp, phase].filter(func(x: String): return not x.is_empty())))
	var trophee := _next_logo.get_child(0) as TextureRect
	trophee.texture = _logo_competition(cid)
	_next_logo.visible = trophee.texture != null


## Trophée de la compétition (atlas des trophées du jeu) ; rien pour une compétition sans trophée dessiné.
func _logo_competition(cid: String) -> Texture2D:
	var entree: Variant = load("res://ui/entry_screens.gd")
	if cid.is_empty() or not cid in entree.TROPHIES: return null
	return entree._trophy_texture(cid)


## Nom du club sur deux lignes au plus : entier s'il tient, sinon mots retirés par la fin, sinon sigle (même règle que
## la barre du haut).
func _nom_sur_deux_lignes(nom: String, sigle: String, label: Label) -> String:
	var police := label.get_theme_font("font")
	var px := label.get_theme_font_size("font_size")
	var largeur := float(COLONNE_AFFICHE)
	var tient := func(texte: String) -> bool:
		var lignes := 1
		var ligne := ""
		for mot: String in texte.split(" ", false):
			if police.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > largeur: return false
			var essai := mot if ligne.is_empty() else ligne + " " + mot
			if police.get_string_size(essai, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= largeur: ligne = essai
			else:
				lignes += 1
				ligne = mot
		return lignes <= 2
	var mots := nom.split(" ", false)
	for n in range(mots.size(), 0, -1):
		var essai := " ".join(mots.slice(0, n))
		if tient.call(essai): return essai
	return sigle


## Blason d'un club (jeu de base ; celui du pack s'il existe) ou drapeau d'une sélection nationale (`flagCode`).
func _embleme(equipe: Dictionary, largeur: int, nom: String) -> Control:
	var e: Control
	if not str(equipe.get("flagCode", "")).is_empty():
		e = load("res://ui/international_view.gd").nation_badge(equipe, largeur)
	else:
		e = load("res://ui/game_skin.gd").crest(equipe, largeur)
	e.name = nom
	e.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return e


## Club du monde par son id (index de Dans le monde, refait quand le modèle change).
func _club(id: Variant) -> Dictionary:
	if id == null or str(id).is_empty() or _model.is_empty(): return {}
	var actus: Variant = load("res://ui/immersive08/dans_le_monde_actus.gd")
	if not is_same(_clubs_de, _model):
		_clubs = actus.index_clubs(_model)
		_clubs_de = _model
	var club: Variant = _clubs.get(actus._cle_id(id), {})
	return club if club is Dictionary else {}


func _prochain_match() -> Dictionary:
	var meilleur: Dictionary = {}
	for f: Dictionary in _matchs_du_club():
		var d := str(f.get("date", "")).left(10)
		if bool(f.get("played", false)) or d < _today: continue
		if meilleur.is_empty() or d < str(meilleur.date).left(10): meilleur = f
	return meilleur


func _matchs_du_club() -> Array:
	var own: Variant = _model.get("club", {}).get("id") if _model.get("club") is Dictionary else null
	var out: Array = []
	var cal: Variant = _model.get("calendar")
	if own == null or not cal is Array: return out
	for f: Variant in cal:
		if not f is Dictionary or str(f.get("date", "")).length() < 10: continue
		var h: Dictionary = f.get("home", {}) if f.get("home") is Dictionary else {}
		var a: Dictionary = f.get("away", {}) if f.get("away") is Dictionary else {}
		if h.get("id") == own or a.get("id") == own: out.append(f)
	return out


func _domicile(f: Dictionary) -> bool:
	var own: Variant = _model.get("club", {}).get("id") if _model.get("club") is Dictionary else null
	var h: Dictionary = f.get("home", {}) if f.get("home") is Dictionary else {}
	return h.get("id") == own


# ---------------------------------------------------------------- nouveaux messages

func _ajouter_courriers(liste: Array) -> void:
	var neufs: Array[String] = []
	for c: Variant in liste:
		if not c is Dictionary or str(c.get("id", "")).is_empty(): continue
		var id := str(c.id)
		if not _courriers.has(id): neufs.append(id)
		_courriers[id] = c
	if not neufs.is_empty(): _rebuild_messages(neufs)


## À l'arrivée : courriers arrivés depuis le départ, lus dans le modèle rendu, avec l'heure du moteur ; ceux du jour
## d'arrêt postérieurs à l'heure atteinte ne sont pas encore arrivés.
func _courriers_du_modele(model: Dictionary, to: String) -> void:
	var mails: Variant = model.get("clubLife", {}).get("clubMail", {}).get("mails") if model.get("clubLife") is Dictionary and model.clubLife.get("clubMail") is Dictionary else null
	if not mails is Array: return
	var horloge: Dictionary = model.get("meta", {}).get("horloge", {}) if model.get("meta") is Dictionary and model.meta.get("horloge") is Dictionary else {}
	var heures: Dictionary = horloge.get("courriers", {}) if horloge.get("courriers") is Dictionary else {}
	var maintenant := str(horloge.get("heure", ""))
	var liste: Array = []
	for m: Variant in mails:
		if not m is Dictionary or str(m.get("date", "")) <= _from: continue
		var heure := str(heures.get(str(m.get("id", "")), ""))
		if str(m.date) == to and maintenant.length() == 5 and heure.length() == 5 and heure > maintenant: continue
		liste.append({"id": str(m.id), "date": str(m.date), "heure": heure, "categorie": str(m.get("categorie", "")),
			"categorieLabel": str(m.get("categorieLabel", "")), "expediteur": str(m.get("expediteur", "")), "sujet": str(m.get("sujet", "")),
			"type": m.get("type"), "joueur": m.get("joueur"), "club": m.get("club"), "agent": m.get("agent")})
	# Une tranche a pu montrer un courrier du jour d'arrêt plus tardif que l'heure atteinte : il n'est pas encore arrivé.
	var retires := false
	if maintenant.length() == 5:
		for id: String in _courriers.keys():
			var c: Dictionary = _courriers[id]
			if str(c.get("date", "")) == to and str(c.get("heure", "")).length() == 5 and str(c.heure) > maintenant:
				_courriers.erase(id)
				retires = true
	if retires: _rebuild_messages()
	_ajouter_courriers(liste)


func _rebuild_messages(neufs: Array[String] = []) -> void:
	for child in _messages.get_children():
		_messages.remove_child(child)
		child.queue_free()
	var liste: Array = _courriers.values()
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka := str(a.get("date", "")) + str(a.get("heure", ""))
		var kb := str(b.get("date", "")) + str(b.get("heure", ""))
		if str(a.id) == _mail_arret or str(b.id) == _mail_arret: return str(a.id) == _mail_arret and str(b.id) != _mail_arret
		return ka > kb if ka != kb else str(a.id) > str(b.id))
	_messages_box.visible = true
	var jour := ""
	var lignes := 0
	for c: Dictionary in liste:
		if lignes >= MAX_MESSAGES: break
		if str(c.get("date", "")) != jour:
			jour = str(c.get("date", ""))
			var titre := Label.new()
			_style_label(titre, _titre_jour(jour), 14, Charte.IVOIRE_2, Charte.TITRE_GRAS)
			titre.name = "ContinueProgressMessagesDay"
			_messages.add_child(titre)
		var ligne := _ligne_message(c)
		_messages.add_child(ligne)
		lignes += 1
		if _motion and str(c.id) in neufs:
			ligne.modulate.a = 0.0
			var t := ligne.create_tween()
			t.tween_property(ligne, "modulate:a", 1.0, 0.25)


## « Sam. 5 sept. »
func _titre_jour(iso: String) -> String:
	var t := _long_day(iso)
	return t.left(1).to_upper() + t.substr(1)


func _ligne_message(c: Dictionary) -> Control:
	var ligne := PanelContainer.new()
	ligne.name = "ContinueProgressMessage"
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := StyleBoxFlat.new()
	fond.bg_color = Charte.PANNEAU_3
	fond.content_margin_left = 8
	fond.content_margin_right = 8
	fond.content_margin_top = 5
	fond.content_margin_bottom = 5
	ligne.add_theme_stylebox_override("panel", fond)
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 8)
	ligne.add_child(rangee)
	rangee.add_child(_avatar(c))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 1)
	rangee.add_child(v)
	var haut := HBoxContainer.new()
	haut.add_theme_constant_override("separation", 6)
	v.add_child(haut)
	var expe := Label.new()
	_style_label(expe, str(c.get("expediteur", "")), 14, Charte.IVOIRE_2, Charte.TEXTE)
	expe.name = "ContinueProgressMessageSender"
	expe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	expe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	expe.custom_minimum_size = Vector2(60, 0)
	# Pastille de catégorie et heure en haut ; expéditeur et sujet sur toute la largeur, à la ligne plutôt que « … ».
	var cat := str(c.get("categorieLabel", ""))
	if not cat.is_empty():
		var couleur: Color = COULEURS_CATEGORIE.get(str(c.get("categorie", "")), Charte.IVOIRE_2)
		var pastille := PanelContainer.new()
		pastille.name = "ContinueProgressMessageCategory"
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pastille.add_theme_stylebox_override("panel", Charte.style_pilule(Color(couleur, 0.14), couleur, 7, 0))
		var l := Label.new()
		_style_label(l, cat, 14, couleur, Charte.TEXTE)
		pastille.add_child(l)
		haut.add_child(pastille)
		var vide := Control.new()
		vide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
		haut.add_child(vide)
		v.add_child(expe)
	else: haut.add_child(expe)
	var h := str(c.get("heure", ""))
	var heure := Label.new()
	_style_label(heure, h if h.length() == 5 else "", 15, Charte.IVOIRE, Charte.TITRE_GRAS)
	heure.name = "ContinueProgressMessageHour"
	haut.add_child(heure)
	var sujet := Label.new()
	_style_label(sujet, str(c.get("sujet", "")), 16, Charte.IVOIRE, Charte.TEXTE)
	sujet.name = "ContinueProgressMessageTitle"
	sujet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sujet.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	sujet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sujet.custom_minimum_size = Vector2(60, 0)
	v.add_child(sujet)
	return ligne


## Visage ou icône de l'expéditeur (comme la Réception) : joueur qui signe, Gabi, blason du club, agent, portrait de la
## banque d'images par fonction, sinon pictogramme de la catégorie. `source` (méta) dit lequel.
func _avatar(c: Dictionary) -> Control:
	var couleur: Color = COULEURS_CATEGORIE.get(str(c.get("categorie", "")), Charte.IVOIRE_2)
	var expediteur := str(c.get("expediteur", ""))
	var cadre := PanelContainer.new()
	cadre.name = "ContinueProgressMessageAvatar"
	cadre.custom_minimum_size = Vector2(AVATAR, AVATAR)
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marge := 0
	var image: Control = null
	var source := ""
	var club := _club(c.get("club"))
	var banque: Variant = load("res://ui/banque_images.gd")
	var fonction: String = load("res://ui/immersive08/reception_canvas.gd").portrait_expediteur(expediteur)
	if c.get("agent") != null and not str(c.get("agent")).is_empty() and banque.texture("agent-joueur") != null: fonction = "agent-joueur"
	# Règle commune avec la Réception et le Bureau (ui/immersive08/expediteur_courrier.gd, choix de Léo du 04/12) :
	# courrier médical d'un seul joueur = son visage, sinon le médecin ; autre courrier = le joueur qui signe.
	var regle: Dictionary = ExpediteurCourrier.visage(c, _model.get("squad", []))
	var medical: bool = ExpediteurCourrier.medical(c)
	var joueur: Dictionary = regle.get("joueur", {})
	if regle.has("portrait"): fonction = str(regle.portrait)
	if not joueur.is_empty():
		image = load("res://ui/game_skin.gd").portrait(int(joueur.get("portraitIndex", 0)), AVATAR, joueur)
		source = "joueur"
	elif not medical and expediteur.contains("Gabi") and ResourceLoader.exists(GABI_POSES):
		var visage := AtlasTexture.new()
		visage.atlas = load(GABI_POSES)
		visage.region = GABI_VISAGE
		var matte := ShaderMaterial.new()
		matte.shader = load("res://guide/coach_matte.gdshader")
		image = _image(visage, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		image.material = matte
		source = "gabi"
	elif not medical and not club.is_empty():
		image = _embleme(club, AVATAR - 6, "ContinueProgressMessageCrest")
		marge = 3
		source = "club"
	elif fonction != "mail-staff":
		image = _image(banque.texture(fonction), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		source = "portrait"
	else:
		var icone: String = ICONES_CATEGORIE.get(str(c.get("categorie", "")), "home")
		image = _image(load("res://ui/immersive08/components.gd").icon_texture(icone, couleur), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		marge = 7
		source = "icone"
	# Fond opaque (teinte de la catégorie sur le panneau) : il sert de masque rond au visage, sans le voiler.
	cadre.add_theme_stylebox_override("panel", Charte.style_pilule(Charte.PANNEAU_3.lerp(couleur, 0.16), couleur, marge, marge))
	if marge == 0: cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre.set_meta("source", source)
	cadre.set_meta("fonction", fonction if source == "portrait" else "")
	if image != null:
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cadre.add_child(image)
	return cadre


func _image(texture: Texture2D, etirement: TextureRect.StretchMode) -> TextureRect:
	var r := TextureRect.new()
	r.name = "ContinueProgressMessageImage"
	r.texture = texture
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = etirement
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# ---------------------------------------------------------------- actualité

## Pastilles de l'article sur une ligne ; nombres et unités d'un seul bloc (« 14 020 spectateurs » ne se coupe pas), même
## typographie que la revue de presse (espaces insécables).
static func chapeau(a: Dictionary) -> String:
	var morceaux: Array[String] = []
	for p: Variant in a.get("pastilles", []):
		if p is Array and not p.is_empty(): morceaux.append(str(p[0]))
	return load("res://ui/immersive08/revue_de_presse_donnees.gd")._typo(" · ".join(morceaux))


func _show_actu() -> void:
	var a: Dictionary = {}
	if not _model.is_empty():
		var page: Dictionary = load("res://ui/immersive08/dans_le_monde_actus.gd").page(_model)
		a = _plus_recente(page)
		for k: String in ["une", "derniere"]:
			if a.is_empty() and page.get(k) is Dictionary and not (page[k] as Dictionary).is_empty(): a = page[k]
	var actus: Variant = load("res://ui/immersive08/dans_le_monde_actus.gd")
	if a.is_empty() and not _model.is_empty(): a = _affiche_du_club(actus)
	_actu_article = a
	_actu.visible = not a.is_empty()
	if a.is_empty(): return
	_actu_image.texture = actus.texture(str(a.get("image", "")))
	_actu_title.text = str(a.get("titre", ""))
	_actu_chapeau.text = chapeau(a)
	_actu_chapeau.visible = not _actu_chapeau.text.is_empty()
	_actu_age.text = _age(a)
	_actu_age.visible = not _actu_age.text.is_empty()
	_actu_cat.text = str(CATEGORIES_ACTU.get(str(a.get("theme", "")), ""))
	# Clubs de l'article : blason et nom du club concerné, et de l'autre club pour une rencontre.
	var clubs: Array = a.get("clubs", []) if a.get("clubs") is Array else []
	var G: Variant = load("res://ui/game_skin.gd")
	for i in 2:
		var place: Control = _actu_clubs[i]
		var nom: Label = _actu_club if i == 0 else _actu_club_2
		for child in place.get_children():
			place.remove_child(child)
			child.queue_free()
		var club := _club(clubs[i]) if i < clubs.size() else {}
		nom.text = G.club_name(club) if not club.is_empty() else ""
		# Noms des clubs en ivoire (décision de Léo, 04/12), plus la couleur du championnat.
		nom.add_theme_color_override("font_color", Charte.IVOIRE)
		place.visible = not club.is_empty()
		nom.visible = not club.is_empty()
		if not club.is_empty(): place.add_child(_embleme(club, BLASON_ACTU, "ContinueProgressNewsCrest" if i == 0 else "ContinueProgressNewsCrest2"))


## Article daté le plus récent à la date atteinte (résultat ou date de l'article), à égalité l'ordre de la page.
func _plus_recente(page: Dictionary) -> Dictionary:
	var meilleur: Dictionary = {}
	var meilleure := ""
	for a: Variant in page.get("tous", []):
		if not a is Dictionary: continue
		var d := date_article(a)
		if d.length() == 10 and d <= _today and d > meilleure:
			meilleur = a
			meilleure = d
	return meilleur


static func date_article(a: Dictionary) -> String:
	var r: Dictionary = a.get("resultat", {}) if a.get("resultat") is Dictionary else {}
	return str(r.get("date", a.get("date", ""))).left(10)


## Sans article du monde (avant-saison) : l'affiche de notre prochain match, au ton d'un média de la compétition
## (mêmes titres et images que Dans le monde).
func _affiche_du_club(actus: Variant) -> Dictionary:
	var f := _prochain_match()
	if f.is_empty(): return {}
	var h: Dictionary = f.get("home", {}) if f.get("home") is Dictionary else {}
	var w: Dictionary = f.get("away", {}) if f.get("away") is Dictionary else {}
	var lid := str(f.get("competitionId", ""))
	if lid.is_empty(): lid = str(_model.get("meta", {}).get("leagueId", "")) if _model.get("meta") is Dictionary else ""
	var d := str(f.get("date", "")).left(10)
	var cle := "affiche:%s:%s:%s" % [str(h.get("id", "")), str(w.get("id", "")), d]
	var jn: Dictionary = actus.journaliste(_model, lid, "stade", cle)
	var G: Variant = load("res://ui/game_skin.gd")
	var pastilles: Array = [[d.substr(8, 2) + "/" + d.substr(5, 2), "calendar"]]
	if str(f.get("kickoffLocal", "")).length() == 5: pastilles.append([str(f.kickoffLocal), "clock"])
	var a := {"cle": cle, "theme": "stade", "titre": actus._titre("stade", str(jn.get("style", "")), G.club_name(h), G.club_name(w), ""),
		"ligue": lid, "resultat": {}, "clubs": [h.get("id")], "journaliste": jn, "pastilles": pastilles}
	actus.images(_model, [a])
	return a


## « Il y a 3 h » (moins de deux jours) ou « Il y a 4 j » : depuis le résultat ou la date de l'article.
func _age(a: Dictionary) -> String:
	var r: Dictionary = a.get("resultat", {}) if a.get("resultat") is Dictionary else {}
	var d := str(r.get("date", a.get("date", ""))).left(10)
	if _parts(d).is_empty() or _today.is_empty() or d > _today: return ""
	var coup := str(r.get("kickoffLocal", "15:00"))
	var h_article := int(coup.left(2)) + 2 if coup.length() == 5 else 17
	var horloge: Variant = _model.get("meta", {}).get("horloge") if _model.get("meta") is Dictionary else null
	var maintenant := str(horloge.get("heure", "09:00")) if horloge is Dictionary else "09:00"
	var heures := (_day_number(_today) - _day_number(d)) * 24 + int(maintenant.left(2)) - h_article
	if heures < 1: return ""
	return "Il y a %d h" % heures if heures < 48 else "Il y a %d j" % (heures / 24)


# ---------------------------------------------------------------- calendrier de deux semaines

func _show_calendar() -> void:
	var p := _parts(_today)
	if p.is_empty(): return
	var lundi := _shift(_today, -posmod(int(p.wd) + 6, 7))
	if lundi == _grille_lundi:
		_surligner()
		return
	_grille_lundi = lundi
	for child in _grille.get_children():
		_grille.remove_child(child)
		child.queue_free()
	for j: String in JOURS_GRILLE:
		var l := Label.new()
		_style_label(l, j, 14, Charte.IVOIRE_3, Charte.TEXTE)
		_grille.add_child(l)
	var seances := {}
	var planning: Variant = _model.get("calendarPlanning")
	if planning is Dictionary and planning.get("sessions") is Array:
		for s: Variant in planning.sessions:
			if s is Dictionary: (seances.get_or_add(str(s.get("date", "")), []) as Array).append(s)
	var matchs := {}
	for f: Dictionary in _matchs_du_club(): matchs[str(f.date).left(10)] = f
	for i in 14:
		var iso := _shift(lundi, i)
		_grille.add_child(_case(iso, seances.get(iso, []), matchs.get(iso, {})))
	_surligner()


func _case(iso: String, seances: Array, f: Dictionary) -> Control:
	var cell := PanelContainer.new()
	cell.name = "ContinueProgressDay_" + iso
	cell.set_meta("iso", iso)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	cell.add_child(v)
	var num := Label.new()
	var p := _parts(iso)
	_style_label(num, ("%s %s" % [p.day, MONTHS_SHORT[int(iso.substr(5, 2)) - 1]]) if p.day == "1" or iso == _grille_lundi else str(p.day), 16, Charte.IVOIRE, Charte.TITRE_GRAS)
	num.name = "ContinueProgressDayNumber"
	v.add_child(num)
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 3)
	tags.add_theme_constant_override("v_separation", 3)
	v.add_child(tags)
	var vus := {}
	for s: Dictionary in seances:
		var e := _etiquette_seance(s)
		if vus.has(e[0]) or vus.size() >= 2: continue
		vus[e[0]] = true
		tags.add_child(_tag(e[0], e[1]))
	if vus.is_empty() and f.is_empty(): tags.add_child(_tag("Repos", Charte.IVOIRE_3))
	if not f.is_empty(): v.add_child(_puce_match(f))
	return cell


## Séance du programme → [étiquette courte, couleur] (familles d'Entraînement › Mois).
func _etiquette_seance(s: Dictionary) -> Array:
	var label := str(s.get("label", ""))
	match str(s.get("kind", "")):
		"strength", "speed": return ["Phys.", Charte.INTENSIF]
		"video": return ["Vidéo", Charte.CONFIANCE]
		"tactics": return ["Mise en pl." if label.begins_with("Mise en place") else "Tact.", Charte.MORAL]
		"recovery": return ["Récup.", Charte.REPOS]
	return ["Tech.", Charte.GAIN]


func _tag(texte: String, couleur: Color) -> Control:
	var tag := PanelContainer.new()
	tag.name = "ContinueProgressSession"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(couleur, 0.16)
	fond.content_margin_left = 4
	fond.content_margin_right = 4
	tag.add_theme_stylebox_override("panel", fond)
	var l := Label.new()
	_style_label(l, texte, 14, couleur, Charte.TEXTE)
	tag.add_child(l)
	return tag


func _puce_match(f: Dictionary) -> Control:
	var puce := PanelContainer.new()
	puce.name = "ContinueProgressMatch"
	puce.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := StyleBoxFlat.new()
	fond.bg_color = Charte.PANNEAU
	fond.border_width_left = 3
	fond.border_color = _accent
	fond.set_content_margin_all(4)
	puce.add_theme_stylebox_override("panel", fond)
	# Blason de l'adversaire et son sigle (dom./ext.), puis heure et journée.
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	puce.add_child(v)
	var dom := _domicile(f)
	var adv: Dictionary = f.get("away", {}) if dom else f.get("home", {})
	var haut := HBoxContainer.new()
	haut.add_theme_constant_override("separation", 4)
	v.add_child(haut)
	haut.add_child(_embleme(adv, BLASON_CASE, "ContinueProgressMatchCrest"))
	var l1 := Label.new()
	_style_label(l1, "%s\n%s" % [load("res://ui/game_skin.gd").club_abbr(adv), "dom." if dom else "ext."], 14, Charte.IVOIRE, Charte.TITRE_GRAS)
	l1.name = "ContinueProgressMatchLine"
	l1.add_theme_constant_override("line_spacing", -3)
	haut.add_child(l1)
	var coup := str(f.get("kickoffLocal", ""))
	var phase: String = load("res://ui/agenda_calendrier.gd")._phase_club(f)
	var bas := PackedStringArray()
	if coup.length() == 5: bas.append(coup)
	if phase.begins_with("J"): bas.append(phase.get_slice(" ", 0))
	var texte_bas := " · ".join(bas)
	if not texte_bas.is_empty():
		var l2 := Label.new()
		_style_label(l2, texte_bas, 14, Charte.IVOIRE_2, Charte.TEXTE)
		v.add_child(l2)
	return puce


## Jour courant surligné (bord doré en haut), jours passés atténués.
func _surligner() -> void:
	for cell in _grille.get_children():
		if not cell.has_meta("iso"): continue
		var iso := str(cell.get_meta("iso"))
		var fond := StyleBoxFlat.new()
		fond.bg_color = Color(Charte.OR, 0.14) if iso == _today else Charte.PANNEAU_3
		fond.border_width_top = 3 if iso == _today else 0
		fond.border_color = Charte.OR
		fond.set_content_margin_all(6)
		(cell as PanelContainer).add_theme_stylebox_override("panel", fond)
		(cell as Control).modulate.a = 0.6 if iso < _today else 1.0


# ---------------------------------------------------------------- dates

## « sam. 5 sept. » depuis une date ISO.
func _long_day(iso: String) -> String:
	var p := _parts(iso)
	if p.is_empty(): return iso
	return "%s %s %s" % [WEEKDAYS_SHORT[int(p.wd)], p.day, MONTHS_SHORT[int(iso.substr(5, 2)) - 1]]


func _parts(iso: String) -> Dictionary:
	var p := iso.split("-")
	if p.size() != 3 or not p[0].is_valid_int() or not p[1].is_valid_int() or not p[2].is_valid_int() or int(p[1]) < 1 or int(p[1]) > 12: return {}
	var unix := Time.get_unix_time_from_datetime_string(iso + "T12:00:00")
	var weekday := int(Time.get_datetime_dict_from_unix_time(unix).weekday)
	return {"day": str(int(p[2])), "month": MONTHS[int(p[1]) - 1], "weekday": WEEKDAYS[weekday], "wd": weekday}


func _shift(iso: String, days: int) -> String:
	if _parts(iso).is_empty(): return ""
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(iso + "T12:00:00") + days * 86400)


func _day_number(iso: String) -> int:
	if iso.length() != 10: return 0
	return int(Time.get_unix_time_from_datetime_string(iso + "T12:00:00") / 86400)
