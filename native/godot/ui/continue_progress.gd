extends Control
## Fenêtre « TRAITEMENT » de « Continuer » (avance jusqu'au prochain événement, native/engine/continuer.cjs), « la
## semaine qui défile » (option C choisie par Léo le 08/12/2026) sur le temps qui défile façon Football Manager :
##  - en tête : la semaine, les comptes (séances faites, blessés, courriers), le moral du groupe (Gabi), l'heure, la croix ;
##  - les 7 jours de la semaine (ui/semaine_defile.gd) : jour en cours éclairé avec sa barre (avance vers l'arrêt prévu),
##    pastilles du jour (match, amical, séance, repos, blessure, sélections, courriers) ; un clic ouvre le Calendrier ;
##  - « Ce qui se passe », fil par jour des courriers du club (`progress.messages` des tranches, puis
##    `clubLife.clubMail` et `meta.horloge.courriers` à l'arrivée) et des séances terminées, avec filtres par service.
##    Un clic sur une ligne l'ouvre (courrier en Réception, séance à l'Entraînement) ; pendant l'avance, il l'arrête d'abord ;
##  - en pied : « Arrêter » (Espace), « Calendrier → », « Réception → », le prochain match (qui reçoit à gauche) et
##    l'intervalle parcouru.
## L'heure est celle de la barre du haut (ui/barre_temps.gd, présentation) ; les séances n'ont pas d'heure dans le jeu.
## Seuls des visuels du jeu de base : blasons (GameSkin.crest), drapeaux (InternationalView.nation_badge), portraits
## (GameSkin.portrait, banque d'images), pictogrammes du jeu.
## « Arrêter » ou Espace : l'avance s'arrête au plus tôt (tranche suivante du moteur, comme « Continuer » sur main), la fenêtre reste et montre l'arrivée.
## Croix (ou Échap) : la fenêtre se ferme, le temps continue dans la barre du haut (TRAITEMENT), et l'avance s'arrête
## au plus tôt ({stop:true} à la tranche suivante). Un clic sur TRAITEMENT la rouvre (rouvrir, décision de Léo du 04/12
## « comme FM ») sans rien envoyer au moteur.
## À l'arrêt : motif (libellé, détail du moteur). La fenêtre reste jusqu'à un geste du joueur (« Fermer », croix, Échap, bouton
## principal ou Espace, qui agissent aussitôt) : jamais de fermeture seule (audit « débutant » du 28/12/2026).
## Mode calme : la barre ne glisse pas, les lignes apparaissent sans fondu.
## Aucun texte d'explication : chiffres, étiquettes, icônes. Couleurs, polices, formes : ui/charte.gd.

signal stop_requested
## Ligne du fil cliquée : {courrier: id} ou {route: nom d'écran}.
signal ouverture_demandee(cible: Dictionary)

const Charte = preload("res://ui/charte.gd")
const Amicaux = preload("res://ui/amicaux.gd")
const Semaine = preload("res://ui/semaine_defile.gd")
const Selections = preload("res://ui/international_view.gd")
## Fond ou filet invisible.
const RIEN := Color(Charte.PANNEAU, 0.0)
const MONTHS := ["JANV.", "FÉVR.", "MARS", "AVRIL", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]
const WEEKDAYS := ["DIM.", "LUN.", "MAR.", "MER.", "JEU.", "VEN.", "SAM."]
const WEEKDAYS_SHORT := ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]
const JOURS_ENTIERS := ["Dimanche", "Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi"]
const MOIS_ENTIERS := ["Janvier", "Février", "Mars", "Avril", "Mai", "Juin", "Juillet", "Août", "Septembre", "Octobre", "Novembre", "Décembre"]
## Fenêtre de la maquette à 1920×1080 (px de la fenêtre, avant mise à l'échelle) ; 1280×720 : 1180×660 réels.
const GRANDE := Vector2(1400, 880)
const PART_LARGE := 0.922
const PART_HAUTE := 0.917
const PLUS_PETIT := 14
## Courriers montrés au plus (le moteur en rend 30 par tranche).
const MAX_MESSAGES := 30
## Blasons du prochain match (≥ 40 px réels à 1280×720), largeur du nom de l'adversaire, image d'une ligne.
const BLASON_AFFICHE := 48
const NOM_ADVERSAIRE := 168.0
const AVATAR := 38
## Services du fil et de ses filtres : clé → [libellé, couleur, pictogramme] ; ordre des filtres.
const SERVICES := {
	"med": ["Médical", Charte.PERTE, "cross"],
	"dir": ["Direction", Charte.OR, "shield"],
	"pre": ["Presse", Charte.CONFIANCE, "news"],
	"sel": ["Sélections", Charte.MORAL, "flag"],
	"rec": ["Recrutement", Charte.REPOS, "search"],
	"ent": ["Entraînement", Charte.CONDITION, "train"],
	"ves": ["Vestiaire", Charte.INTENSIF, "people"],
	"com": ["Compétitions", Charte.ATTRIBUT_55, "trophy"],
	"clu": ["Club", Charte.IVOIRE_2, "home"],
}
## Catégorie de courrier (club-mail.json) → service ; certains types parlent de la sélection nationale.
const SERVICE_CATEGORIE := {
	"infirmerie": "med", "commotion": "med", "tests": "med", "direction": "dir", "presse": "pre",
	"recrutement": "rec", "transferts": "rec", "contrats": "rec", "staff": "ent", "analyse": "ent", "vestiaire": "ves",
	"competition": "com", "meteo": "com", "formation": "clu", "moments": "clu",
}
const TYPES_SELECTION := Semaine.TYPES_SELECTION
## Arrêts qui gardent leur motif pour le sélectionneur seul : ceux de la sélection ou du jeu, pas ceux du club quitté.
const MOTIFS_SELECTION := ["international", "match", "limite", "arret", "blocage", "calendrier", "ouverture", "doublon"]
## Visage d'un courrier (médical : joueur concerné ou médecin ; joueur qui signe), règle commune avec la Réception et le Bureau.
const ExpediteurCourrier = preload("res://ui/immersive08/expediteur_courrier.gd")


var card := PanelContainer.new()
var kicker := Label.new()
var title := Label.new()
var detail := Label.new()
var _grille := Semaine.new("ContinueProgress")
var bar: Semaine.Barre = _grille.barre
## Croix pendant l'avance (ferme et arrête au plus tôt) et croix de l'arrivée.
var stop_button := Button.new()
var close_button := Button.new()
## « Arrêter » pendant l'avance (la fenêtre reste), « Fermer » à l'arrivée.
var halt_button := Button.new()
var running := false
var stopping := false
## Fenêtre fermée par le joueur pendant l'avance : elle ne revient pas à l'arrivée.
var ferme := false

var _marge := MarginContainer.new()
var _pile := VBoxContainer.new()
var _titre_semaine := Label.new()
var _jour_mois := Label.new()
var _heure := Label.new()
var _gabi := HBoxContainer.new()
var _gabi_cle := ""
## Moral du groupe au départ : ▲ ou ▼ à l'arrivée seulement s'il a bougé.
var _moral_depart := -1
var _range := Label.new()
var _comptes: Array = []
var _sheet := PanelContainer.new()
var _next_when := Label.new()
var _home_crest := CenterContainer.new()
var _away_crest := CenterContainer.new()
var _adversaire := Label.new()
var _next_line := Label.new()
var _halt_carre := Panel.new()
var _lien_calendrier := Button.new()
var _lien_reception := Button.new()
## Arrêt « Effectif au 1er juillet » (effectif_juillet_corps.gd) : corps à la place du fil, « Plus tard » à la place de « Fermer ».
var _lien_juillet := Button.new()
var _fil_corps: Control
var _corps_juillet := VBoxContainer.new()
var _juillet := false
## Palier de l'alerte « Effectif au 1er juillet » réellement montrée à l'arrivée (fenêtre ouverte) : confirmé au moteur à l'appui suivant
## sur Continuer (stops.alerteVue) ; -1 sinon. Une fenêtre fermée pendant l'avance ne la compte jamais.
var alerte_vue_palier := -1
var _affiche_pied: Control
var _halt_texte := Label.new()
var _halt_touche := Label.new()
var _nouveaux := PanelContainer.new()
var _nouveaux_texte := Label.new()
var _filtres := HFlowContainer.new()
var _filtre := ""
var _messages := VBoxContainer.new()
var _messages_box := PanelContainer.new()
## Index des clubs du monde (id → club) du modèle courant.
var _clubs: Dictionary = {}
var _clubs_de: Dictionary = {}
var _from := ""
var _target := ""
var _today := ""
var _plan: Dictionary = {}
var _model: Dictionary = {}
var _motion := true
var _tween: Tween
## Bouton principal du jeu (Callable rendant un Control) : à l'arrivée, le clic le traverse la fenêtre.
var bouton_principal := Callable()
var _verdict_on := false
## Courriers montrés : id → {id, date, heure, categorie, categorieLabel, expediteur, sujet, type, joueur, club, agent}.
var _courriers: Dictionary = {}
## Courrier qui a arrêté l'avance (stop.type « courrier ») : en tête du fil, rappel du motif retiré.
var _mail_arret := ""
## Lignes déjà apparues (pas de second fondu) et ligne à ouvrir à l'arrivée.
var _vus: Dictionary = {}
var _cible: Dictionary = {}
var _grille_lundi := ""
## Heure du moteur au départ (meta.horloge.heure) : les courriers du jour de départ arrivés plus tard sont de l'avance.
var _heure_depart := ""
## Fil vide : la colonne montre le prochain match, la dernière nouvelle du monde et ce qui vient (amicaux, matchs).
var _repos := HBoxContainer.new()
var _repos_cle := ""
var _repos_de: Dictionary = {}
var _serre := false
## Courriers déjà montrés dans une avance précédente (id → vrai) : ils ne reviennent pas dans le fil, même s'ils arrêtent
## l'avance suivante (le motif reste alors au-dessus du fil). Remis à zéro pour un autre club ou un retour en arrière (chargement).
var _deja_montres: Dictionary = {}
## Nouveautés de la Réception hors courriers du club, comptées à l'arrivée (ajouter_recus).
var _recus_hors_fil := 0
var _montres_club: Variant = null
var _montres_jour := ""


func _ready() -> void:
	name = "ContinueProgress"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	card.name = "ContinueProgressCard"
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var fond := Charte.style_panneau(Charte.PANNEAU, 22, 0)
	fond.border_color = Charte.FILET
	fond.set_border_width_all(1)
	fond.set_content_margin_all(1)
	card.add_theme_stylebox_override("panel", fond)
	add_child(card)
	_marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(_marge)
	_pile.add_theme_constant_override("separation", 8)
	_pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marge.add_child(_pile)
	_pile.add_child(_tete())
	_pile.add_child(_semaine())
	_pile.add_child(_motif())
	_fil_corps = _fil()
	_pile.add_child(_fil_corps)
	_corps_juillet.name = "ContinueProgressJuillet"
	_corps_juillet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_corps_juillet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corps_juillet.hide()
	_pile.add_child(_corps_juillet)
	_pile.add_child(_pied())
	resized.connect(_layout)
	set_process(false)
	hide()


## En tête : surtitre, semaine et mois, comptes de la période, Gabi, heure, croix.
func _tete() -> Control:
	var tete := HBoxContainer.new()
	tete.name = "ContinueProgressHead"
	tete.add_theme_constant_override("separation", 12)
	tete.add_child(_picto("calendar", Charte.OR, 20))
	_style_label(kicker, "TRAITEMENT", 15, Charte.OR, Charte.TITRE_GRAS)
	kicker.name = "ContinueProgressKicker"
	tete.add_child(kicker)
	_style_label(_titre_semaine, "", 30, Charte.IVOIRE, Charte.TITRE_EXTRA)
	_titre_semaine.name = "ContinueProgressWeek"
	tete.add_child(_titre_semaine)
	_style_label(_jour_mois, "", 18, Charte.IVOIRE_2, Charte.TITRE_GRAS)
	_jour_mois.name = "ContinueProgressClockMonth"
	tete.add_child(_jour_mois)
	var vide := Control.new()
	vide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tete.add_child(vide)
	var comptes := HBoxContainer.new()
	comptes.name = "ContinueProgressCounts"
	comptes.add_theme_constant_override("separation", 12)
	tete.add_child(comptes)
	for compte: Array in [["ContinueProgressCountSessions", Charte.CONDITION, "Séance", "Séances"],
		["ContinueProgressCountInjured", Charte.PERTE, "Blessé", "Blessés"],
		["ContinueProgressCountMails", Charte.CONFIANCE, "Courrier", "Courriers"]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		comptes.add_child(h)
		var n := Label.new()
		_style_label(n, "0", 28, compte[1], Charte.TITRE_EXTRA)
		n.name = compte[0]
		h.add_child(n)
		var mot := Label.new()
		_style_label(mot, str(compte[3]).to_upper(), 14, Charte.IVOIRE_3, Charte.TITRE_GRAS)
		mot.name = str(compte[0]) + "Label"
		h.add_child(mot)
		_comptes.append([n, mot, compte[2], compte[3]])
	_gabi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tete.add_child(_gabi)
	_style_label(_heure, "", 40, Charte.OR, Charte.TITRE_EXTRA, HORIZONTAL_ALIGNMENT_RIGHT)
	_heure.name = "ContinueProgressClockHour"
	_heure.custom_minimum_size = Vector2(92, 0)
	tete.add_child(_heure)
	_croix(tete)
	return tete


## Les 7 jours de la semaine.
func _semaine() -> Control:
	var calendrier := PanelContainer.new()
	calendrier.name = "ContinueProgressCalendar"
	calendrier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calendrier.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_grille.au_clic = func() -> void: _ouvrir({"route": "Calendrier"})
	calendrier.add_child(_grille)
	return calendrier


## Motif de l'arrêt, à l'arrivée seulement.
func _motif() -> Control:
	var motif := VBoxContainer.new()
	motif.name = "ContinueProgressMotif"
	motif.add_theme_constant_override("separation", 0)
	motif.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(title, "", 22, Charte.IVOIRE, Charte.TITRE_EXTRA)
	title.name = "ContinueProgressTitle"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(600, 0)
	title.accessibility_live = AccessibilityServer.LIVE_POLITE
	motif.add_child(title)
	_style_label(detail, "", 15, Charte.IVOIRE_2, Charte.TEXTE)
	detail.name = "ContinueProgressDetail"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(600, 0)
	motif.add_child(detail)
	return motif


## En pied : « Arrêter », liens vers le Calendrier et la Réception, prochain match, intervalle parcouru.
func _pied() -> Control:
	var pied := HBoxContainer.new()
	pied.name = "ContinueProgressFooter"
	pied.add_theme_constant_override("separation", 12)
	pied.add_child(_bouton_arret())
	_lien_juillet.name = "ContinueProgressJuilletLink"
	_lien_juillet.text = "Après le 1er juillet →"
	_lien_juillet.custom_minimum_size = Vector2(0, 40)
	_lien_juillet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_lien_juillet.focus_mode = Control.FOCUS_ALL
	_lien_juillet.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_lien_juillet.add_theme_font_override("font", Charte.TITRE_GRAS)
	_lien_juillet.add_theme_font_size_override("font_size", 18)
	# Action principale de l'arrêt (maquette A') : le seul aplat doré de la fenêtre, texte sombre.
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: _lien_juillet.add_theme_color_override(k, Charte.PANNEAU)
	_lien_juillet.add_theme_stylebox_override("normal", Charte.style_pilule(Charte.OR, Charte.OR, 20, 4))
	_lien_juillet.add_theme_stylebox_override("hover", Charte.style_pilule(Charte.OR.lightened(0.18), Charte.OR.lightened(0.18), 20, 4))
	_lien_juillet.add_theme_stylebox_override("pressed", Charte.style_pilule(Charte.OR.darkened(0.12), Charte.OR, 20, 4))
	_lien_juillet.add_theme_stylebox_override("focus", Charte.style_pilule(Charte.OR, Charte.IVOIRE, 20, 4))
	_lien_juillet.pressed.connect(func() -> void: _ouvrir({"route": "Effectif", "planificateur": 1}))
	_lien_juillet.hide()
	pied.add_child(_lien_juillet)
	for lien: Array in [[_lien_calendrier, "ContinueProgressCalendarLink", "Calendrier →", "Calendrier"], [_lien_reception, "ContinueProgressInboxLink", "Réception →", "Réception"]]:
		var b: Button = lien[0]
		b.name = lien[1]
		b.text = lien[2]
		b.custom_minimum_size = Vector2(0, 40)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", Charte.TITRE_GRAS)
		b.add_theme_font_size_override("font_size", 16)
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, Charte.IVOIRE)
		b.add_theme_stylebox_override("normal", Charte.style_pilule(RIEN, Charte.FILET, 14, 4))
		b.add_theme_stylebox_override("hover", Charte.style_pilule(Charte.PANNEAU_3, Charte.IVOIRE_3, 14, 4))
		b.add_theme_stylebox_override("pressed", Charte.style_pilule(Charte.PANNEAU_3, Charte.IVOIRE_3, 14, 4))
		b.add_theme_stylebox_override("focus", Charte.style_pilule(RIEN, Charte.IVOIRE, 14, 4))
		var route := str(lien[3])
		b.pressed.connect(func() -> void: _ouvrir({"route": route}))
		pied.add_child(b)
	var vide := Control.new()
	vide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pied.add_child(vide)
	_affiche_pied = _affiche()
	pied.add_child(_affiche_pied)
	_style_label(_range, "", 30, Charte.IVOIRE, Charte.TITRE_EXTRA, HORIZONTAL_ALIGNMENT_RIGHT)
	_range.name = "ContinueProgressRange"
	_range.custom_minimum_size = Vector2(230, 0)
	pied.add_child(_range)
	return pied


## Prochain match : blasons (qui reçoit à gauche), délai au milieu, adversaire, jour, lieu et heure.
func _affiche() -> Control:
	_sheet.name = "ContinueProgressSheet"
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Hauteur réservée au nom sur deux lignes et à sa ligne de lieu : sans elle, à 1920, le texte sortait du cadre.
	_sheet.custom_minimum_size = Vector2(0, 86)
	var fond := Charte.sans_ombre(Charte.style_panneau(Color(Charte.PERTE, 0.10), 16, 8))
	fond.border_color = Color(Charte.PERTE, 0.45)
	fond.set_border_width_all(1)
	_sheet.add_theme_stylebox_override("panel", fond)
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 12)
	_sheet.add_child(rangee)
	_style_label(_next_when, "", 30, Charte.PERTE, Charte.TITRE_EXTRA, HORIZONTAL_ALIGNMENT_CENTER)
	_next_when.name = "ContinueProgressNextWhen"
	for place: Array in [[_home_crest, "ContinueProgressHomeCrestBox"], [null, ""], [_away_crest, "ContinueProgressAwayCrestBox"]]:
		if place[0] == null:
			rangee.add_child(_next_when)
			continue
		var boite: CenterContainer = place[0]
		boite.name = place[1]
		boite.custom_minimum_size = Vector2(BLASON_AFFICHE, BLASON_AFFICHE)
		boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rangee.add_child(boite)
	var textes := VBoxContainer.new()
	textes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textes.alignment = BoxContainer.ALIGNMENT_CENTER
	textes.add_theme_constant_override("separation", 0)
	rangee.add_child(textes)
	_style_label(_adversaire, "", 22, Charte.IVOIRE, Charte.TITRE_EXTRA)
	_adversaire.name = "ContinueProgressOpponentName"
	_adversaire.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_adversaire.max_lines_visible = 2
	_adversaire.add_theme_constant_override("line_spacing", -4)
	_adversaire.custom_minimum_size = Vector2(NOM_ADVERSAIRE, 0)
	textes.add_child(_adversaire)
	_style_label(_next_line, "", 14, Charte.IVOIRE_2, Charte.TEXTE)
	_next_line.name = "ContinueProgressNextLine"
	_next_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next_line.custom_minimum_size = Vector2(NOM_ADVERSAIRE, 0)
	textes.add_child(_next_line)
	return _sheet


## « Arrêter » en contour rouge (maquette C), « Fermer » en contour clair à l'arrivée (_habiller_bas).
func _bouton_arret() -> Control:
	halt_button.name = "ContinueProgressHalt"
	halt_button.custom_minimum_size = Vector2(220, 52)
	halt_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	halt_button.focus_mode = Control.FOCUS_ALL
	halt_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	halt_button.add_theme_stylebox_override("focus", Charte.style_pilule(RIEN, Charte.IVOIRE))
	halt_button.pressed.connect(_appui_bas)
	var dedans := HBoxContainer.new()
	dedans.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dedans.alignment = BoxContainer.ALIGNMENT_CENTER
	dedans.add_theme_constant_override("separation", 8)
	dedans.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halt_button.add_child(dedans)
	_halt_carre.custom_minimum_size = Vector2(13, 13)
	_halt_carre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_halt_carre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var carre := StyleBoxFlat.new()
	carre.bg_color = Charte.PERTE
	_halt_carre.add_theme_stylebox_override("panel", carre)
	dedans.add_child(_halt_carre)
	_style_label(_halt_texte, "Arrêter", 22, Charte.PERTE, Charte.TITRE_GRAS)
	_halt_texte.name = "ContinueProgressHaltText"
	dedans.add_child(_halt_texte)
	_style_label(_halt_touche, "Espace", 14, Charte.IVOIRE_3, Charte.TITRE)
	_halt_touche.name = "ContinueProgressHaltKey"
	dedans.add_child(_halt_touche)
	return halt_button


func _croix(tete: HBoxContainer) -> void:
	for b: Button in [stop_button, close_button]:
		b.text = "✕"
		b.custom_minimum_size = Vector2(40, 40)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", Charte.TEXTE)
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_stylebox_override("normal", Charte.style_pilule(RIEN, Charte.FILET, 8, 2))
		b.add_theme_stylebox_override("hover", Charte.style_pilule(Charte.PANNEAU_3, Charte.IVOIRE_3, 8, 2))
		b.add_theme_stylebox_override("pressed", Charte.style_pilule(Charte.PANNEAU_3, Charte.IVOIRE_3, 8, 2))
		b.add_theme_stylebox_override("focus", Charte.style_pilule(RIEN, Charte.IVOIRE, 8, 2))
		b.add_theme_stylebox_override("disabled", Charte.style_pilule(RIEN, Charte.FILET, 8, 2))
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, Charte.IVOIRE)
		b.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
		tete.add_child(b)
	stop_button.name = "ContinueProgressStop"
	stop_button.tooltip_text = "Fermer (Échap)"
	stop_button.pressed.connect(request_stop)
	close_button.name = "ContinueProgressClose"
	close_button.tooltip_text = "Fermer (Échap)"
	close_button.pressed.connect(dismiss)
	close_button.hide()


## « Ce qui se passe » : titre, nombre de courriers arrivés et filtres sur une ligne, puis le fil (seule liste qui défile).
func _fil() -> Control:
	var corps := VBoxContainer.new()
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps.add_theme_constant_override("separation", 8)
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tete := HBoxContainer.new()
	tete.add_theme_constant_override("separation", 12)
	corps.add_child(tete)
	var titre := Label.new()
	_style_label(titre, "CE QUI SE PASSE", 26, Charte.IVOIRE, Charte.TITRE_EXTRA)
	titre.name = "ContinueProgressFeedTitle"
	tete.add_child(titre)
	_nouveaux.name = "ContinueProgressNewCount"
	_nouveaux.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_nouveaux.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nouveaux.add_theme_stylebox_override("panel", Charte.style_pilule(Charte.VOILE_DORE, RIEN, 10, 2))
	_style_label(_nouveaux_texte, "", 14, Charte.OR, Charte.TITRE_GRAS)
	_nouveaux.add_child(_nouveaux_texte)
	tete.add_child(_nouveaux)
	_filtres.name = "ContinueProgressFilters"
	_filtres.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filtres.alignment = FlowContainer.ALIGNMENT_END
	_filtres.add_theme_constant_override("h_separation", 8)
	_filtres.add_theme_constant_override("v_separation", 8)
	tete.add_child(_filtres)
	_messages_box.name = "ContinueProgressMessages"
	_messages_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_messages_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	corps.add_child(_messages_box)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_messages_box.add_child(scroll)
	_messages.name = "ContinueProgressMessagesList"
	_messages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_messages.add_theme_constant_override("separation", 2)
	scroll.add_child(_messages)
	_repos.name = "ContinueProgressIdle"
	_repos.add_theme_constant_override("separation", 16)
	_repos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_repos.hide()
	_messages_box.add_child(_repos)
	return corps


func _style_label(label: Label, value: String, size_px: int, color: Color, font: Font, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	label.text = value
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", maxi(size_px, PLUS_PETIT))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _picto(icone: String, couleur: Color, taille: int) -> TextureRect:
	var r := _image(load("res://ui/immersive08/components.gd").icon_texture(icone, couleur), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	r.custom_minimum_size = Vector2(taille, taille)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


func _image(texture: Texture2D, etirement: TextureRect.StretchMode) -> TextureRect:
	var r := TextureRect.new()
	r.name = "ContinueProgressMessageImage"
	r.texture = texture
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = etirement
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Charte.NUIT, 0.62))


func _input(event: InputEvent) -> void:
	if not visible: return
	# Fenêtre affichée après l'arrêt : Échap la ferme (pendant l'avance, main.gd appelle request_stop). En _input, avant
	# les raccourcis de la coque (Échap = retour, raccourcis_clavier.gd) qui le prenaient parfois avant elle.
	if _verdict_on and event is InputEventKey and event.is_action_pressed("ui_cancel"):
		dismiss()
		get_viewport().set_input_as_handled()
		return
	# « Continuer », resté ciblé après un clic, ne doit pas prendre Espace pour lui : Espace = Arrêter.
	if _est_arret(event):
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null and focus.name == &"ImmersiveContinue":
			arreter()
			get_viewport().set_input_as_handled()
		return


## À l'arrivée, le bouton principal resté allumé répond : la fenêtre ne prend pas son clic.
func _has_point(point: Vector2) -> bool:
	if _verdict_on and bouton_principal.is_valid():
		var bouton := bouton_principal.call() as Control
		if is_instance_valid(bouton) and bouton.is_visible_in_tree() and bouton.get_global_rect().has_point(get_global_transform() * point): return false
	return Rect2(Vector2.ZERO, size).has_point(point)


## Fenêtre d'arrivée encore ouverte : le geste du joueur la ferme (bouton principal, Espace, menu au clavier).
func fermer_arrivee() -> void:
	if visible and _verdict_on: dismiss()


## Espace pendant l'avance = Arrêter, après les contrôles : un bouton ciblé garde Espace (comme raccourcis_clavier.gd).
func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not _est_arret(event): return
	arreter()
	get_viewport().set_input_as_handled()


func _est_arret(event: InputEvent) -> bool:
	var touche := event as InputEventKey
	return touche != null and running and not ferme and touche.pressed and not touche.echo and touche.keycode == KEY_SPACE \
			and not (touche.ctrl_pressed or touche.alt_pressed or touche.meta_pressed or touche.shift_pressed)


## Échelle de la fenêtre : celle de l'écran (maquette à 1920×1080), jamais sous 12 px réels pour les plus petits textes,
## toujours entière dans l'écran. Sous 1920, la fenêtre garde plus de place que la simple réduction (1180×660 à 1280×720)
## et se resserre (jours et marges).
func _layout() -> void:
	if not is_node_ready() or size.x < 10.0: return
	var s := maxf(minf(size.x / 1920.0, size.y / 1080.0), 12.0 / float(PLUS_PETIT) + 0.002)
	var base := Vector2(minf(GRANDE.x, size.x * PART_LARGE / s), minf(GRANDE.y, size.y * PART_HAUTE / s))
	_resserrer(base.y < 840.0)
	card.size = Vector2.ZERO
	var besoin := card.get_combined_minimum_size()
	var dims := Vector2(maxf(base.x, besoin.x), maxf(base.y, besoin.y))
	s = minf(s, minf(size.x * 0.97 / dims.x, size.y * 0.95 / dims.y))
	card.scale = Vector2(s, s)
	card.size = dims
	card.position = ((size - dims * s) * 0.5).round()


func _resserrer(serre: bool) -> void:
	if serre != _serre:
		_serre = serre
		_grille.serre = serre
		_show_calendar()
		if _repos.visible:
			_repos_cle = ""
			_remplir_repos()
	var marge := 18 if serre else 24
	for bord: String in ["margin_top", "margin_bottom"]: _marge.add_theme_constant_override(bord, marge)
	for bord: String in ["margin_left", "margin_right"]: _marge.add_theme_constant_override(bord, 28)


## Début d'une avance. `context` : date du jour, prochaine rencontre ({date, opponent}), modèle.
func begin(context: Dictionary, animate: bool = true) -> void:
	_kill_tween()
	running = true
	stopping = false
	ferme = false
	_verdict_on = false
	_motion = animate
	_model = context.get("model", {}) if context.get("model") is Dictionary else {}
	_from = str(context.get("date", ""))
	_today = _from
	var next: Variant = context.get("next")
	_target = str(next.get("date", "")) if next is Dictionary else ""
	_plan = {}
	if next is Dictionary and not _target.is_empty(): _plan = {"kind": "match", "date": _target, "opponent": str(next.get("opponent", ""))}
	bar.motion = animate
	bar.set_process(animate)
	bar.queue_redraw()
	stop_button.disabled = false
	stop_button.show()
	close_button.hide()
	_habiller_bas()
	_mode_juillet(false)
	title.text = ""
	title.hide()
	# Pendant l'avance : plus de ligne « Arrêt prévu » (choix de Léo, 04/12) ; l'arrêt visé guide seulement la barre du jour.
	# La ligne ne sert plus qu'au motif de l'arrêt, une fois arrêté (finish).
	detail.text = ""
	detail.hide()
	_courriers.clear()
	_recus_hors_fil = 0
	_vus.clear()
	_cible = {}
	_filtre = ""
	_mail_arret = ""
	_grille_lundi = ""
	_repos_cle = ""
	_moral_depart = Semaine.moral(_model)
	var horloge: Variant = _model.get("meta", {}).get("horloge") if _model.get("meta") is Dictionary else null
	_heure_depart = str(horloge.get("heure", "")) if horloge is Dictionary else ""
	var club_id: Variant = _model.get("club", {}).get("id") if _model.get("club") is Dictionary else null
	if club_id != _montres_club or _from < _montres_jour:
		_deja_montres.clear()
		_montres_club = club_id
		_montres_jour = ""
	_poser_heure_du_modele()
	_show_date(_from)
	_rebuild_messages()
	show()
	_layout()
	call_deferred("_layout")
	modulate.a = 1.0
	if animate:
		modulate.a = 0.0
		_tween = create_tween()
		_tween.tween_property(self, "modulate:a", 1.0, 0.16)


## Une tranche reçue du moteur : nouvelle date, prochaine rencontre, arrêt prévu, nouveaux courriers.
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
	var avant := _today
	_show_date(str(progress.get("today", _from)))
	var messages: Variant = progress.get("messages")
	if messages is Array: _ajouter_courriers(messages)
	if _today != avant: _rebuild_messages()


## Heure montrée en tête : celle qui défile dans la barre du haut pendant l'avance.
func heure(texte: String) -> void:
	if running: _ecrire_heure(texte)


func _ecrire_heure(texte: String) -> void:
	_heure.text = texte if texte.length() == 5 else ""
	_heure.visible = not _heure.text.is_empty()


func _poser_heure_du_modele() -> void:
	_ecrire_heure(load("res://ui/barre_temps.gd").heure_du_modele(_model) if _model.get("meta") is Dictionary else "")


## « Arrêter » ou Espace : l'avance s'arrête au plus tôt (tranche suivante du moteur, comme « Continuer » sur main) ; la fenêtre reste et montre l'arrivée.
func arreter() -> void:
	if not running or stopping: return
	stopping = true
	halt_button.disabled = true
	stop_requested.emit()


func _appui_bas() -> void:
	if running: arreter()
	else: dismiss()


func _habiller_bas() -> void:
	halt_button.disabled = running and stopping
	_halt_texte.text = "Arrêter" if running else ("Plus tard" if _juillet else "Fermer")
	_halt_texte.add_theme_color_override("font_color", Charte.PERTE if running else Charte.IVOIRE)
	_halt_carre.visible = running
	_halt_touche.text = "Espace" if running else "Échap"
	_halt_touche.visible = running or _juillet
	var trait_c: Color = Charte.PERTE if running else Charte.IVOIRE_3
	halt_button.add_theme_stylebox_override("normal", Charte.style_pilule(RIEN, trait_c))
	for etat: String in ["hover", "pressed"]: halt_button.add_theme_stylebox_override(etat, Charte.style_pilule(Color(trait_c, 0.16), trait_c))
	halt_button.add_theme_stylebox_override("disabled", Charte.style_pilule(RIEN, Color(trait_c, 0.45)))


## Fermeture pendant l'avance (croix, Échap) : la fenêtre se cache, l'avance s'arrête au plus tôt (tranche suivante du moteur, comme « Continuer » sur main). Une
## fenêtre rouverte (rouvrir) se referme de même, sans nouvelle demande : l'arrêt est déjà demandé.
func request_stop() -> void:
	if not running or ferme: return
	ferme = true
	_cible = {}
	stop_button.disabled = true
	_kill_tween()
	bar.set_process(false)
	hide()
	if stopping: return
	stopping = true
	halt_button.disabled = true
	stop_requested.emit()


## Clic sur TRAITEMENT dans la barre du haut pendant l'avance, fenêtre fermée (comme FM) : la fenêtre revient, à jour
## (date, fil reçu entre-temps) ; rien n'est envoyé au moteur et l'arrêt au plus tôt déjà demandé reste demandé :
## l'arrivée s'y affiche ensuite (motif, croix). Faux hors avance ou fenêtre déjà ouverte.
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


## Ligne du fil cliquée : à l'arrivée elle s'ouvre ; pendant l'avance, on arrête puis on l'ouvre.
func _ouvrir(cible: Dictionary) -> void:
	if running:
		_cible = cible
		arreter()
		return
	dismiss()
	ouverture_demandee.emit(cible)


## Fin de l'avance : motif d'arrêt (libellé, détail). `model` : modèle rendu à l'arrêt (courriers).
func finish(info: Dictionary, model: Dictionary = {}) -> void:
	alerte_vue_palier = -1
	running = false
	stopping = false
	_verdict_on = true
	_kill_tween()
	bar.motion = false
	bar.set_process(false)
	bar.queue_redraw()
	var stop: Dictionary = info.get("stop", {}) if info.get("stop") is Dictionary else {}
	_mail_arret = str(stop.get("mail", "")) if str(stop.get("type", "")) == "courrier" and stop.get("mail") != null else ""
	var jour := str(info.get("to", _today))
	if not model.is_empty():
		_model = model
		_grille_lundi = ""
		_courriers_du_modele(model, str(info.get("to", "")))
		_poser_heure_du_modele()
	_show_date(jour)
	# Option A (Léo, 04/12) : l'arrêt sur un courrier déjà dans le fil ne se répète pas ailleurs ; le courrier passe en
	# tête, visible sans défiler. Tout autre motif reste affiché.
	var motif_en_liste := not _mail_arret.is_empty() and _courriers.has(_mail_arret)
	# Sélectionneur seul : un arrêt qui parle du club quitté (blessé, séance, offre, courrier masqué) n'affiche pas de motif.
	var motif_du_club := _seul() and not str(stop.get("type", "")) in MOTIFS_SELECTION
	if motif_en_liste: _filtre = ""
	title.text = "" if motif_du_club else str(stop.get("label", "Avance arrêtée"))
	var queued := int(info.get("queued", 0))
	if queued > 0 and not motif_du_club: title.text += "  +%d" % queued
	detail.text = str(stop.get("detail", "")) if stop.get("detail") != null and not motif_du_club else ""
	detail.visible = not detail.text.is_empty() and not motif_en_liste
	title.visible = not motif_en_liste and not motif_du_club
	var projection: Variant = stop.get("projection")
	var juillet := str(stop.get("type", "")) == "effectif_juillet" and projection is Dictionary and not motif_du_club
	_mode_juillet(juillet, projection as Dictionary if juillet else {})
	_rebuild_messages()
	for id: String in _courriers.keys(): _deja_montres[id] = true
	_montres_jour = jour
	if not _mail_arret.is_empty():
		var defilement := _messages.get_parent() as ScrollContainer
		if defilement != null: defilement.scroll_vertical = 0
	stop_button.hide()
	close_button.show()
	_habiller_bas()
	# Fenêtre fermée par le joueur : elle ne revient pas, l'écran d'arrivée suffit.
	if ferme:
		dismiss()
		return
	# Ligne cliquée pendant l'avance : ouverte une fois l'arrivée traitée par le jeu.
	if not _cible.is_empty():
		var cible := _cible
		dismiss()
		ouverture_demandee.emit.call_deferred(cible)
		return
	if not visible: show()
	modulate.a = 1.0
	_layout()
	call_deferred("_layout")
	# Arrêt de l'effectif : la fenêtre reste jusqu'à « Plus tard » (focus d'ouverture), « Après le 1er juillet → » ou la croix.
	if _juillet:
		alerte_vue_palier = int(stop.get("palier", -1))
		halt_button.grab_focus.call_deferred()


## Après l'arrivée : les autres nouveautés de la Réception (presse, invitations, actualités, avis du calendrier), que le
## bouton principal compte aussi, entrent dans le compte quand aucun courrier du club n'est arrivé : jamais « 0 courrier »
## sous « Nouveau message ». Pas de ligne ajoutée au fil : il ne montre que des courriers à l'heure du moteur.
func ajouter_recus(messages: Array) -> void:
	if not _verdict_on or _seul() or not _courriers.is_empty(): return
	_recus_hors_fil = 0
	for m: Dictionary in messages:
		if not (m.has("club_mail") or m.has("international_event")) and not _deja_montres.has(str(m.get("id", ""))): _recus_hors_fil += 1
	_compter()


## Arrêt « Effectif au 1er juillet » : le corps de la maquette A' remplace le fil ; au pied « Plus tard » (Échap), puis
## « Après le 1er juillet → », « Calendrier → » et la croix (ordre du clavier et de la manette) ; plus de lien Réception.
func _mode_juillet(actif: bool, projection: Dictionary = {}) -> void:
	_juillet = actif
	for enfant: Node in _corps_juillet.get_children():
		_corps_juillet.remove_child(enfant)
		enfant.queue_free()
	_corps_juillet.visible = actif
	_fil_corps.visible = not actif
	_lien_juillet.visible = actif
	_lien_reception.visible = not actif
	_affiche_pied.visible = not actif
	# Le total « 36 → 31 » est en grand dans le corps : pas de second « 36 → 31 joueurs » sous le motif.
	if actif: detail.visible = false
	if actif:
		_corps_juillet.add_child(load("res://ui/effectif_juillet_corps.gd").construire(projection, _model))
		var chaine: Array[Control] = [halt_button, _lien_juillet, _lien_calendrier, close_button]
		for i in chaine.size():
			var suivant: Control = chaine[(i + 1) % chaine.size()]
			var precedent: Control = chaine[(i + chaine.size() - 1) % chaine.size()]
			chaine[i].focus_next = chaine[i].get_path_to(suivant)
			chaine[i].focus_previous = chaine[i].get_path_to(precedent)
			chaine[i].focus_neighbor_right = chaine[i].get_path_to(suivant)
			chaine[i].focus_neighbor_left = chaine[i].get_path_to(precedent)
	_habiller_bas()


func dismiss() -> void:
	running = false
	stopping = false
	_verdict_on = false
	_cible = {}
	_kill_tween()
	set_process(false)
	bar.set_process(false)
	hide()


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid(): _tween.kill()
	_tween = null


# ---------------------------------------------------------------- semaine, comptes, prochain match

func _show_date(iso: String) -> void:
	var p := _parts(iso)
	if not p.is_empty(): _today = iso
	p = _parts(_today)
	if not p.is_empty():
		_jour_mois.text = str(MOIS_ENTIERS[int(_today.substr(5, 2)) - 1]).to_upper()
		_titre_semaine.text = Semaine.titre(_model, _today)
		# Pendant l'avance, au moins le lendemain du départ ; à l'arrivée, le jour réellement atteint.
		var vers := _today
		if running and Semaine.date_valide(_from) and vers <= _from: vers = Semaine.decaler(_from, 1)
		_range.text = Semaine.intervalle(_from, vers)
	var span := _day_number(_target) - _day_number(_from) if not _target.is_empty() and not _from.is_empty() else 0
	var pos := _day_number(_today) - _day_number(_from) if not _from.is_empty() else 0
	bar.determinate = span > 0
	bar.value = clampf(float(pos) / float(span), 0.0, 1.0) if span > 0 else 0.0
	_show_gabi()
	_show_next()
	_show_calendar()
	_compter()


## Chiffre de Gabi : moral du groupe du modèle ; rien quand le modèle ne le donne pas.
func _show_gabi() -> void:
	# Le moral du modèle est celui du groupe du club : rien pour le sélectionneur seul.
	var valeur := -1 if _seul() else Semaine.moral(_model)
	var cle := "%d|%d" % [valeur, _moral_depart]
	if cle == _gabi_cle: return
	_gabi_cle = cle
	for child in _gabi.get_children():
		_gabi.remove_child(child)
		child.queue_free()
	_gabi.visible = valeur >= 0
	if valeur >= 0: _gabi.add_child(Semaine.puce_gabi(valeur, _moral_depart, "ContinueProgressGabi"))


func _show_calendar() -> void:
	if _parts(_today).is_empty(): return
	_grille_lundi = Semaine.lundi_de(_today)
	var semaine: Dictionary = _model_du_club()
	_grille.remplir(Semaine.donnees(semaine, _today, _courriers.values() + Semaine.courriers_du_modele(semaine)), _today)


func _compter() -> void:
	# Le courrier qui a arrêté l'avance compte, même absent du modèle rendu, sauf s'il a déjà été montré.
	var arret_hors_fil := 1 if not _seul() and not _mail_arret.is_empty() and not _courriers.has(_mail_arret) and not _deja_montres.has(_mail_arret) else 0
	var valeurs := [_seances_faites().size(), _blesses(), maxi(_courriers.size() + arret_hors_fil, _recus_hors_fil)]
	for i in _comptes.size():
		var c: Array = _comptes[i]
		(c[0] as Label).text = str(valeurs[i])
		(c[1] as Label).text = str(c[2] if valeurs[i] <= 1 else c[3]).to_upper()
	_nouveaux.visible = not _courriers.is_empty()
	_nouveaux_texte.text = ("%d NOUVEAU" if _courriers.size() == 1 else "%d NOUVEAUX") % _courriers.size()


## Séances du programme dont le jour est passé depuis le départ (règle du moteur : date antérieure au jour atteint).
func _seances_faites() -> Array:
	var planning: Variant = _model_du_club().get("calendarPlanning")
	if not planning is Dictionary or not planning.get("sessions") is Array or _from.is_empty(): return []
	return (planning.sessions as Array).filter(func(s: Variant) -> bool:
		return s is Dictionary and str(s.get("date", "")) >= _from and str(s.get("date", "")) < _today)


## Sélectionneur seul (ui/international_view.gd) : le modèle garde un club qu'il n'a plus.
func _seul() -> bool:
	return Selections.nation_only(_model)


## Part du modèle propre au club (séances, effectif, calendrier, courrier) : rien pour le sélectionneur seul.
func _model_du_club() -> Dictionary:
	return {"meta": _model.get("meta", {}), "international": _model.get("international", {})} if _seul() else _model


## Joueurs blessés pendant la période : bulletins « blessure » reçus, puis blessures datées de l'effectif à l'arrivée.
func _blesses() -> int:
	var ids := {}
	for c: Dictionary in _courriers.values():
		if str(c.get("type", "")) == "blessure" and c.get("joueur") != null: ids[str(c.joueur)] = true
	var effectif: Variant = _model_du_club().get("squad")
	if effectif is Array:
		for p: Variant in effectif:
			if not p is Dictionary or int(p.get("injury", 0)) <= 0: continue
			var d := str(p.get("injuryDate", ""))
			if d > _from and d <= _today: ids[str(p.get("id", ""))] = true
	return ids.size()


## Prochain match du club à partir du jour affiché : blasons (qui reçoit à gauche), délai, adversaire, jour, lieu, heure.
func _show_next() -> void:
	var f := _prochain_match()
	var amical := _prochain_amical(f)
	if not amical.is_empty(): f = amical
	_sheet.visible = not f.is_empty()
	if f.is_empty(): return
	var d := str(f.get("date", "")).left(10)
	var jours := _day_number(d) - _day_number(_today)
	_next_when.text = "Jour J" if jours <= 0 else "J-%d" % jours
	var p := _parts(d)
	var morceaux := PackedStringArray()
	if not p.is_empty(): morceaux.append("%s %s" % [_majuscule(WEEKDAYS_SHORT[int(p.wd)]), p.day])
	morceaux.append("terrain neutre" if bool(f.get("neutral", false)) else ("domicile" if _domicile(f) else "extérieur"))
	var coup := str(f.get("kickoffLocal", ""))
	if coup.length() == 5: morceaux.append(coup)
	_next_line.text = " · ".join(morceaux)
	var cle := "%s|%s|%s" % [d, str(f.get("home", {}).get("id", "")) if f.get("home") is Dictionary else "", str(f.get("away", {}).get("id", "")) if f.get("away") is Dictionary else ""]
	if _sheet.get_meta("affiche", "") == cle: return
	_sheet.set_meta("affiche", cle)
	for cote: Array in [[f.get("home", {}), _home_crest], [f.get("away", {}), _away_crest]]:
		var club: Dictionary = cote[0] if cote[0] is Dictionary else {}
		var place: CenterContainer = cote[1]
		for child in place.get_children():
			place.remove_child(child)
			child.queue_free()
		place.add_child(_embleme(club, BLASON_AFFICHE, str(place.name).trim_suffix("Box")))
	var G: Variant = load("res://ui/game_skin.gd")
	var adv: Variant = f.get("away", {}) if _domicile(f) else f.get("home", {})
	var rival: Dictionary = adv if adv is Dictionary else {}
	_adversaire.text = _nom_sur_deux_lignes(G.club_name(rival), G.club_abbr(rival), _adversaire).to_upper()


func _majuscule(texte: String) -> String:
	return texte.left(1).to_upper() + texte.substr(1)


## Nom du club sur deux lignes au plus : entier s'il tient, sinon mots retirés par la fin, sinon sigle (même règle que
## la barre du haut).
func _nom_sur_deux_lignes(nom: String, sigle: String, label: Label) -> String:
	var police := label.get_theme_font("font")
	var px := label.get_theme_font_size("font_size")
	var largeur := NOM_ADVERSAIRE
	var tient := func(texte: String) -> bool:
		var lignes := 1
		var ligne := ""
		for mot: String in texte.to_upper().split(" ", false):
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
	if own == null or _seul() or not cal is Array: return out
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


# ---------------------------------------------------------------- courriers

func _ajouter_courriers(liste: Array) -> void:
	var neufs: Array[String] = []
	for c: Variant in liste:
		if not c is Dictionary or str(c.get("id", "")).is_empty(): continue
		# Sans club : aucun courrier de club (la Réception n'en montre pas), seulement celui de la sélection et les lettres
		# adressées au manager (poste proposé par un club).
		if _seul() and not c.get("selection", false) and not load("res://ui/club_mail.gd").au_manager(c): continue
		var id := str(c.id)
		if not _courriers.has(id): neufs.append(id)
		_courriers[id] = c
	if not neufs.is_empty(): _rebuild_messages()


## À l'arrivée : courriers arrivés depuis le départ, lus dans le modèle rendu, avec l'heure du moteur ; ceux du jour
## d'arrêt postérieurs à l'heure atteinte ne sont pas encore arrivés.
func _courriers_du_modele(model: Dictionary, to: String) -> void:
	var mails: Variant = model.get("clubLife", {}).get("clubMail", {}).get("mails") if model.get("clubLife") is Dictionary and model.clubLife.get("clubMail") is Dictionary else null
	if not mails is Array: mails = []
	elif Selections.nation_only(model): mails = (mails as Array).filter(func(m: Variant): return load("res://ui/club_mail.gd").au_manager(m))
	var horloge: Dictionary = model.get("meta", {}).get("horloge", {}) if model.get("meta") is Dictionary and model.meta.get("horloge") is Dictionary else {}
	var heures: Dictionary = horloge.get("courriers", {}) if horloge.get("courriers") is Dictionary else {}
	var maintenant := str(horloge.get("heure", ""))
	var liste: Array = []
	for m: Variant in mails:
		if not m is Dictionary: continue
		var id := str(m.get("id", ""))
		var d := str(m.get("date", ""))
		var heure := str(heures.get(id, ""))
		if _deja_montres.has(id): continue
		# Le courrier qui a arrêté l'avance en est toujours ; ceux du jour de départ, s'ils sont arrivés après l'heure du
		# départ (les autres étaient déjà là, ou dans l'avance précédente).
		var arret := not id.is_empty() and id == _mail_arret
		if not arret:
			if d < _from: continue
			if d == _from and not (_heure_depart.length() == 5 and heure.length() == 5 and heure > _heure_depart): continue
			if d == to and maintenant.length() == 5 and heure.length() == 5 and heure > maintenant: continue
		liste.append({"id": str(m.id), "date": str(m.date), "heure": heure, "categorie": str(m.get("categorie", "")),
			"categorieLabel": str(m.get("categorieLabel", "")), "expediteur": str(m.get("expediteur", "")), "sujet": str(m.get("sujet", "")),
			"type": m.get("type"), "joueur": m.get("joueur"), "club": m.get("club"), "agent": m.get("agent")})
	liste.append_array(_courriers_internationaux(model, to))
	# Une tranche a pu montrer un courrier du jour d'arrêt plus tardif que l'heure atteinte : il n'est pas encore arrivé.
	var retires := false
	if maintenant.length() == 5:
		for id: String in _courriers.keys():
			var c: Dictionary = _courriers[id]
			if id != _mail_arret and str(c.get("date", "")) == to and str(c.get("heure", "")).length() == 5 and str(c.heure) > maintenant:
				_courriers.erase(id)
				retires = true
	if retires: _rebuild_messages()
	_ajouter_courriers(liste)


## Sélectionneur seul : courrier des sélections (`international.mail`, hors `clubMail`) arrivé pendant l'avance, avec
## l'identifiant, l'objet, l'expéditeur et l'heure de la Réception (reception_canvas.gd : début de journée du moteur, jamais
## après l'horloge le jour même), service Sélections. Ceux du jour de départ y étaient déjà. Club et double poste : inchangé.
func _courriers_internationaux(model: Dictionary, to: String) -> Array:
	var liste: Array = []
	if not Selections.nation_only(model): return liste
	var Reception: Script = load("res://ui/immersive08/reception_canvas.gd")
	var horloge: Variant = model.get("meta", {}).get("horloge") if model.get("meta") is Dictionary else null
	var maintenant := str(horloge.get("heure", "")) if horloge is Dictionary else ""
	var debut := "%02d:%02d" % [Reception.DEBUT_JOURNEE / 60, Reception.DEBUT_JOURNEE % 60]
	for event: Dictionary in Reception.international_mail(model):
		var id := "international:" + str(event.id)
		var d := str(event.get("date", ""))
		if _deja_montres.has(id) or d.length() < 10 or d <= _from or (to.length() >= 10 and d > to): continue
		var heure := maintenant if d == to and maintenant.length() == 5 and maintenant < debut else debut
		liste.append({"id": id, "date": d, "heure": heure, "categorie": "", "categorieLabel": "", "expediteur": "Fédération",
			"sujet": str(event.get("title", "Sélections internationales")), "type": null, "joueur": null, "club": null, "agent": null, "selection": true})
	return liste


# ---------------------------------------------------------------- fil et filtres

static func service(c: Dictionary) -> String:
	if str(c.get("type", "")) in TYPES_SELECTION or c.get("selection", false): return "sel"
	return str(SERVICE_CATEGORIE.get(str(c.get("categorie", "")), "clu"))


func _rebuild_messages() -> void:
	for child in _messages.get_children():
		_messages.remove_child(child)
		child.queue_free()
	var liste: Array = []
	var courriers: Array = _courriers.values()
	courriers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka := str(a.get("date", "")) + str(a.get("heure", ""))
		var kb := str(b.get("date", "")) + str(b.get("heure", ""))
		if str(a.id) == _mail_arret or str(b.id) == _mail_arret: return str(a.id) == _mail_arret and str(b.id) != _mail_arret
		return ka > kb if ka != kb else str(a.id) > str(b.id))
	for c: Dictionary in courriers.slice(0, MAX_MESSAGES):
		liste.append({"cle": str(c.id), "date": str(c.get("date", "")), "service": service(c), "courrier": c})
	for s: Dictionary in _seances_faites():
		liste.append({"cle": "seance:" + str(s.get("id", "%s:%s" % [s.get("date", ""), s.get("label", "")])), "date": str(s.get("date", "")), "service": "ent", "seance": s})
	_batir_filtres(liste)
	if not _filtre.is_empty(): liste = liste.filter(func(e: Dictionary) -> bool: return e.service == _filtre)
	# Courrier de l'arrêt d'abord, puis du jour le plus récent au plus ancien ; dans un jour, courriers à leur heure,
	# puis séances (sans heure dans le jeu). Tri stable : les rangs de départ départagent.
	for i in liste.size(): liste[i].rang = i
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta := not _mail_arret.is_empty() and str(a.cle) == _mail_arret
		var tb := not _mail_arret.is_empty() and str(b.cle) == _mail_arret
		if ta or tb: return ta and not tb
		if a.date != b.date: return str(a.date) > str(b.date)
		return int(a.rang) < int(b.rang))
	var jour := ""
	for e: Dictionary in liste:
		if str(e.date) != jour:
			jour = str(e.date)
			_messages.add_child(_titre_jour(jour))
		var ligne := _ligne(e)
		_messages.add_child(ligne)
		if _motion and not _vus.has(e.cle):
			ligne.modulate.a = 0.0
			var t := ligne.create_tween()
			t.tween_property(ligne, "modulate:a", 1.0, 0.25)
		_vus[e.cle] = true
	# Rien dans le fil : la colonne garde du contenu (prochain match, dernière nouvelle, ce qui vient), comme sur main.
	var vide := liste.is_empty() and _filtre.is_empty()
	(_messages.get_parent() as Control).visible = not vide
	_repos.visible = vide
	if vide: _remplir_repos()
	_show_calendar()
	_compter()


## Un filtre par service présent, avec son nombre ; un clic choisit, un second clic rend tout le fil.
func _batir_filtres(liste: Array) -> void:
	var nombres := {}
	for e: Dictionary in liste: nombres[e.service] = int(nombres.get(e.service, 0)) + 1
	if not _filtre.is_empty() and not nombres.has(_filtre): _filtre = ""
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var repris := str(focus.name) if focus != null and _filtres.is_ancestor_of(focus) else ""
	for child in _filtres.get_children():
		_filtres.remove_child(child)
		child.queue_free()
	for cle: String in SERVICES:
		if not nombres.has(cle): continue
		var s: Array = SERVICES[cle]
		var couleur: Color = s[1]
		var b := Button.new()
		b.name = "ContinueProgressFilter_" + cle
		b.text = "%s  %d" % [str(s[0]).to_upper(), int(nombres[cle])]
		b.icon = load("res://ui/immersive08/components.gd").icon_texture(str(s[2]), couleur)
		b.toggle_mode = true
		b.button_pressed = cle == _filtre
		b.custom_minimum_size = Vector2(0, 34)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_constant_override("icon_max_width", 16)
		b.add_theme_constant_override("h_separation", 6)
		b.add_theme_font_override("font", Charte.TITRE_GRAS)
		b.add_theme_font_size_override("font_size", 15)
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, couleur)
		b.add_theme_stylebox_override("normal", Charte.style_pilule(RIEN, Color(couleur, 0.45), 12, 3))
		b.add_theme_stylebox_override("hover", Charte.style_pilule(Color(couleur, 0.12), couleur, 12, 3))
		b.add_theme_stylebox_override("pressed", Charte.style_pilule(Color(couleur, 0.24), couleur, 12, 3))
		b.add_theme_stylebox_override("hover_pressed", Charte.style_pilule(Color(couleur, 0.24), couleur, 12, 3))
		b.add_theme_stylebox_override("focus", Charte.style_pilule(RIEN, Charte.IVOIRE, 12, 3))
		b.pressed.connect(func() -> void:
			_filtre = "" if _filtre == cle else cle
			_rebuild_messages.call_deferred())
		_filtres.add_child(b)
		if str(b.name) == repris: b.grab_focus.call_deferred()
	_filtres.visible = _filtres.get_child_count() > 0


## « JEUDI 24 » et un filet jusqu'au bord.
func _titre_jour(iso: String) -> Label:
	var p := _parts(iso)
	var l := Label.new()
	_style_label(l, ("%s %s" % [JOURS_ENTIERS[int(p.wd)], p.day]).to_upper() if not p.is_empty() else iso, 14, Charte.IVOIRE_3, Charte.TITRE_GRAS)
	l.name = "ContinueProgressMessagesDay"
	l.custom_minimum_size = Vector2(0, 30)
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var filet := ColorRect.new()
	filet.color = Charte.FILET
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	filet.offset_left = Charte.TITRE_GRAS.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 10.0
	filet.offset_top = -8.0
	filet.offset_bottom = -7.0
	l.add_child(filet)
	return l


# ---------------------------------------------------------------- fil vide

## Thème d'une actualité (Dans le monde) → catégorie affichée (comme sur main).
const CATEGORIES_ACTU := {
	"victoire-large": "Résultats", "victoire-serree": "Résultats", "defaite-lourde": "Résultats", "defaite-courte": "Résultats",
	"essai": "Résultats", "melee": "Résultats", "touche": "Résultats", "penalite": "Résultats", "plaquage": "Résultats",
	"ballon-porte": "Résultats", "supporters": "Affluence", "stade": "Affiche", "presse": "Classement",
	"transfert": "Transferts", "blessure": "Blessures", "entrainement": "Série",
}
const BLASON_REPOS := 84
const BLASON_ACTU := 34

## Fil vide : prochain match en grand, dernière nouvelle du monde, puis ce qui vient (amicaux, matchs). Données du jeu
## seulement ; refait au changement de jour, de modèle ou de taille.
func _remplir_repos() -> void:
	var cle := "%s|%s|%s" % [_today, str(_serre), str(title.visible)]
	if cle == _repos_cle and is_same(_repos_de, _model): return
	_repos_cle = cle
	_repos_de = _model
	for child in _repos.get_children():
		_repos.remove_child(child)
		child.queue_free()
	var officiel := _prochain_match()
	var amical := _prochain_amical(officiel)
	var f := officiel if amical.is_empty() else amical
	var a := _derniere_nouvelle()
	if a.is_empty() and not _seul(): a = _affiche_du_club(officiel)
	var gauche := _colonne_repos()
	if not f.is_empty(): gauche.add_child(_repos_match(f))
	var suite := _a_venir(f)
	# Le motif de l'arrêt prend une ligne : une rencontre à venir de moins.
	var places := (2 if _serre else 3) - (1 if title.visible else 0)
	if not suite.is_empty():
		gauche.add_child(_intertitre("À venir", "ContinueProgressIdleNextHead"))
		for e: Dictionary in suite.slice(0, places): gauche.add_child(_repos_ligne(e))
	if not a.is_empty():
		var droite := _colonne_repos()
		droite.add_child(_intertitre("À la une", "ContinueProgressIdleNewsHead"))
		droite.add_child(_repos_une(a))


func _colonne_repos() -> VBoxContainer:
	var colonne := VBoxContainer.new()
	colonne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonne.add_theme_constant_override("separation", 12)
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_repos.add_child(colonne)
	return colonne


func _intertitre(texte: String, nom: String) -> Label:
	var l := Label.new()
	_style_label(l, texte.to_upper(), 14, Charte.IVOIRE_3, Charte.TITRE_GRAS)
	l.name = nom
	l.custom_minimum_size = Vector2(0, 24)
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var filet := ColorRect.new()
	filet.color = Charte.FILET
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	filet.offset_left = Charte.TITRE_GRAS.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 10.0
	filet.offset_top = -8.0
	filet.offset_bottom = -7.0
	l.add_child(filet)
	return l


## Prochain match en grand : blason et nom de chaque club (qui reçoit à gauche), délai, jour, heure, lieu.
func _repos_match(f: Dictionary) -> Control:
	var carte := PanelContainer.new()
	carte.name = "ContinueProgressIdleMatch"
	carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := Charte.sans_ombre(Charte.style_panneau(Color(Charte.PERTE, 0.10), 16, 14 if _serre else 20))
	fond.border_color = Color(Charte.PERTE, 0.45)
	fond.set_border_width_all(1)
	carte.add_theme_stylebox_override("panel", fond)
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 16)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(rangee)
	var G: Variant = load("res://ui/game_skin.gd")
	var d := str(f.get("date", "")).left(10)
	var jours := _day_number(d) - _day_number(_today)
	var cotes: Array = [[f.get("home", {}), "Home"], [null, ""], [f.get("away", {}), "Away"]]
	for cote: Array in cotes:
		if cote[0] == null:
			var centre := VBoxContainer.new()
			centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			centre.alignment = BoxContainer.ALIGNMENT_CENTER
			centre.add_theme_constant_override("separation", -2)
			centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rangee.add_child(centre)
			var quand := Label.new()
			_style_label(quand, "Jour J" if jours <= 0 else "J-%d" % jours, 48 if _serre else 60, Charte.PERTE, Charte.TITRE_EXTRA, HORIZONTAL_ALIGNMENT_CENTER)
			quand.name = "ContinueProgressIdleWhen"
			centre.add_child(quand)
			var p := _parts(d)
			var morceaux := PackedStringArray()
			if not p.is_empty(): morceaux.append("%s %s %s" % [_majuscule(WEEKDAYS_SHORT[int(p.wd)]), p.day, str(MOIS_ENTIERS[int(d.substr(5, 2)) - 1]).to_lower()])
			var coup := str(f.get("kickoffLocal", ""))
			if coup.length() == 5: morceaux.append(coup)
			var ligne := Label.new()
			_style_label(ligne, " · ".join(morceaux), 17, Charte.IVOIRE, Charte.TITRE_GRAS, HORIZONTAL_ALIGNMENT_CENTER)
			ligne.name = "ContinueProgressIdleDate"
			centre.add_child(ligne)
			var lieu := Label.new()
			_style_label(lieu, ("terrain neutre" if bool(f.get("neutral", false)) else ("domicile" if _domicile(f) else "extérieur")).to_upper(), 14, Charte.IVOIRE_3, Charte.TITRE_GRAS, HORIZONTAL_ALIGNMENT_CENTER)
			if str(f.get("competitionId", "")) == "amical": lieu.text = "AMICAL · " + lieu.text
			lieu.name = "ContinueProgressIdlePlace"
			centre.add_child(lieu)
			continue
		var club: Dictionary = cote[0] if cote[0] is Dictionary else {}
		var colonne := VBoxContainer.new()
		colonne.custom_minimum_size = Vector2(210, 0)
		colonne.alignment = BoxContainer.ALIGNMENT_CENTER
		colonne.add_theme_constant_override("separation", 6)
		colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rangee.add_child(colonne)
		var taille := BLASON_REPOS - (16 if _serre else 0)
		var boite := CenterContainer.new()
		boite.custom_minimum_size = Vector2(taille, taille)
		boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boite.add_child(_embleme(club, taille, "ContinueProgressIdle%sCrest" % cote[1]))
		colonne.add_child(boite)
		var nom := Label.new()
		_style_label(nom, str(G.club_name(club)).to_upper(), 18, Charte.IVOIRE, Charte.TITRE_EXTRA, HORIZONTAL_ALIGNMENT_CENTER)
		nom.name = "ContinueProgressIdle%sName" % cote[1]
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nom.add_theme_constant_override("line_spacing", -4)
		nom.custom_minimum_size = Vector2(210, 0)
		colonne.add_child(nom)
	var ouvrir := _zone_cliquable("ContinueProgressIdleMatchOpen", {"route": "Calendrier"}, "Calendrier")
	carte.add_child(ouvrir)
	return carte


## Dernière nouvelle du monde (Dans le monde) à la date atteinte : la plus récente, sinon la une.
func _derniere_nouvelle() -> Dictionary:
	if _model.is_empty() or _today.is_empty(): return {}
	var page: Dictionary = load("res://ui/immersive08/dans_le_monde_actus.gd").page(_model)
	var meilleur: Dictionary = {}
	var meilleure := ""
	for a: Variant in page.get("tous", []):
		if not a is Dictionary: continue
		var d := date_article(a)
		if d.length() == 10 and d <= _today and d > meilleure:
			meilleur = a
			meilleure = d
	for k: String in ["une", "derniere"]:
		if meilleur.is_empty() and page.get(k) is Dictionary: meilleur = page[k]
	return meilleur


## Sans article du monde (avant-saison) : l'affiche de notre prochain match, au ton d'un média de la compétition (mêmes
## titres et images que Dans le monde, comme sur main).
func _affiche_du_club(f: Dictionary) -> Dictionary:
	if f.is_empty() or _model.is_empty(): return {}
	var actus: Variant = load("res://ui/immersive08/dans_le_monde_actus.gd")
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


static func date_article(a: Dictionary) -> String:
	var r: Dictionary = a.get("resultat", {}) if a.get("resultat") is Dictionary else {}
	return str(r.get("date", a.get("date", ""))).left(10)


## Pastilles de l'article sur une ligne (typographie de la revue de presse).
static func chapeau(a: Dictionary) -> String:
	var morceaux: Array[String] = []
	for p: Variant in a.get("pastilles", []):
		if p is Array and not p.is_empty(): morceaux.append(str(p[0]))
	return load("res://ui/immersive08/revue_de_presse_donnees.gd")._typo(" · ".join(morceaux))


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


## Article illustré : image, catégorie, titre, pastilles, clubs (blason et nom), âge.
func _repos_une(a: Dictionary) -> Control:
	var actus: Variant = load("res://ui/immersive08/dans_le_monde_actus.gd")
	var carte := PanelContainer.new()
	carte.name = "ContinueProgressIdleNews"
	carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.clip_contents = true
	carte.add_theme_stylebox_override("panel", Charte.sans_ombre(Charte.style_panneau(Charte.PANNEAU_2, 16, 0)))
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 16)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(rangee)
	var image := _image(actus.texture(str(a.get("image", ""))), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	image.name = "ContinueProgressIdleNewsImage"
	image.custom_minimum_size = Vector2(190, 170) if _serre else Vector2(240, 210)
	image.clip_contents = true
	rangee.add_child(image)
	var texte := VBoxContainer.new()
	texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texte.add_theme_constant_override("separation", 6)
	texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(texte)
	var haut := Control.new()
	haut.custom_minimum_size = Vector2(0, 6)
	texte.add_child(haut)
	var cat := str(CATEGORIES_ACTU.get(str(a.get("theme", "")), ""))
	if not cat.is_empty():
		var l := Label.new()
		_style_label(l, cat.to_upper(), 14, Charte.OR, Charte.TITRE_GRAS)
		l.name = "ContinueProgressIdleNewsCategory"
		texte.add_child(l)
	var titre := Label.new()
	_style_label(titre, str(a.get("titre", "")), 22 if _serre else 26, Charte.IVOIRE, Charte.TITRE_EXTRA)
	titre.name = "ContinueProgressIdleNewsTitle"
	titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titre.custom_minimum_size = Vector2(240, 0)
	texte.add_child(titre)
	var ch := chapeau(a)
	if not ch.is_empty() and not _serre:
		var l := Label.new()
		_style_label(l, ch, 15, Charte.IVOIRE_2, Charte.TEXTE)
		l.name = "ContinueProgressIdleNewsLead"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(240, 0)
		texte.add_child(l)
	var vide := Control.new()
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	texte.add_child(vide)
	var pied := HBoxContainer.new()
	pied.add_theme_constant_override("separation", 8)
	pied.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texte.add_child(pied)
	var G: Variant = load("res://ui/game_skin.gd")
	var clubs: Array = a.get("clubs", []) if a.get("clubs") is Array else []
	for i in mini(clubs.size(), 2):
		var club := _club(clubs[i])
		if club.is_empty(): continue
		var boite := CenterContainer.new()
		boite.custom_minimum_size = Vector2(BLASON_ACTU, BLASON_ACTU)
		boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boite.add_child(_embleme(club, BLASON_ACTU, "ContinueProgressIdleNewsCrest%d" % i))
		pied.add_child(boite)
		var nom := Label.new()
		_style_label(nom, str(G.club_name(club)), 15, Charte.IVOIRE, Charte.TITRE_GRAS)
		nom.name = "ContinueProgressIdleNewsClub%d" % i
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nom.custom_minimum_size = Vector2(40, 0)
		pied.add_child(nom)
	var age := _age(a)
	if not age.is_empty():
		var l := Label.new()
		_style_label(l, age, 14, Charte.IVOIRE_3, Charte.TEXTE)
		l.name = "ContinueProgressIdleNewsAge"
		texte.add_child(l)
	var bas := Control.new()
	bas.custom_minimum_size = Vector2(0, 8)
	texte.add_child(bas)
	var marge := Control.new()
	marge.custom_minimum_size = Vector2(6, 0)
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(marge)
	return carte


## Prochain amical (adversaire connu) quand il précède le prochain match officiel ; {} sinon.
func _prochain_amical(officiel: Dictionary) -> Dictionary:
	for f: Dictionary in Amicaux.liste(_model):
		var d := str(f.get("date", ""))
		if bool(f.get("played", false)) or d < _today: continue
		return f if officiel.is_empty() or d < str(officiel.date).left(10) else {}
	return {}


## Dates des amicaux de la préparation en cours (voir ui/semaine_defile.gd).
func _amicaux() -> Array:
	return Semaine.dates_amicaux(_model)


## Ce qui vient après aujourd'hui, hors prochain match déjà en grand : amicaux et matchs du club, par date.
func _a_venir(prochain: Dictionary) -> Array:
	var out: Array = []
	var deja := str(prochain.get("date", "")).left(10)
	for f: Dictionary in _matchs_du_club():
		var d := str(f.get("date", "")).left(10)
		if bool(f.get("played", false)) or d < _today or d == deja: continue
		out.append({"date": d, "match": f})
	var figes := {}
	for f: Dictionary in Amicaux.liste(_model): figes[str(f.get("date", ""))] = f
	for d: String in _amicaux():
		if d >= _today and d != deja and not bool(figes.get(d, {}).get("played", false)): out.append({"date": d, "match": figes.get(d, {})})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.date) < str(b.date))
	return out


## Ligne « à venir » au style du fil : jour, blason ou ballon, adversaire et lieu, délai.
func _repos_ligne(e: Dictionary) -> Control:
	var f: Dictionary = e.get("match", {})
	var d := str(e.date)
	var ligne := PanelContainer.new()
	var amical := f.is_empty() or str(f.get("competitionId", "")) == "amical"
	ligne.name = "ContinueProgressIdleFriendly" if amical else "ContinueProgressIdleUpcoming"
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.custom_minimum_size = Vector2(0, 58)
	var fond := StyleBoxFlat.new()
	fond.bg_color = RIEN
	fond.content_margin_left = 12
	fond.content_margin_right = 12
	fond.content_margin_top = 4
	fond.content_margin_bottom = 4
	ligne.add_theme_stylebox_override("panel", fond)
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 12)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(rangee)
	var p := _parts(d)
	var jour := Label.new()
	_style_label(jour, ("%s %s/%s" % [WEEKDAYS[int(p.wd)], p.day, d.substr(5, 2)]) if not p.is_empty() else d, 15, Charte.IVOIRE_2, Charte.TITRE_GRAS)
	jour.name = "ContinueProgressIdleUpcomingDay"
	jour.custom_minimum_size = Vector2(92, 0)
	rangee.add_child(jour)
	var cadre := PanelContainer.new()
	cadre.custom_minimum_size = Vector2(AVATAR, AVATAR)
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_theme_stylebox_override("panel", Charte.sans_ombre(Charte.style_panneau(Charte.PANNEAU.lerp(Charte.PERTE, 0.16), 11, 0 if not f.is_empty() else 9)))
	rangee.add_child(cadre)
	var G: Variant = load("res://ui/game_skin.gd")
	var titre := "Match amical"
	var sous := ""
	if not f.is_empty():
		var adv: Variant = f.get("away", {}) if _domicile(f) else f.get("home", {})
		var rival: Dictionary = adv if adv is Dictionary else {}
		cadre.add_child(_embleme(rival, AVATAR - 6, "ContinueProgressIdleUpcomingCrest"))
		titre = str(G.club_name(rival))
		var morceaux := PackedStringArray(["terrain neutre" if bool(f.get("neutral", false)) else ("domicile" if _domicile(f) else "extérieur")])
		if str(f.get("kickoffLocal", "")).length() == 5: morceaux.append(str(f.kickoffLocal))
		if amical: morceaux.insert(0, "amical")
		sous = _majuscule(" · ".join(morceaux))
	else:
		cadre.add_child(_picto("ball", Charte.PERTE, 20))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(v)
	for texte: Array in [["ContinueProgressIdleUpcomingName", titre.to_upper(), 18, Charte.IVOIRE, Charte.TITRE_GRAS], ["ContinueProgressIdleUpcomingLine", sous, 14, Charte.IVOIRE_2, Charte.TEXTE]]:
		if str(texte[1]).is_empty(): continue
		var l := Label.new()
		_style_label(l, texte[1], texte[2], texte[3], texte[4])
		l.name = texte[0]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(60, 0)
		v.add_child(l)
	var jours := _day_number(d) - _day_number(_today)
	var delai := Label.new()
	_style_label(delai, "Jour J" if jours <= 0 else "J-%d" % jours, 18, Charte.PERTE, Charte.TITRE_EXTRA)
	delai.name = "ContinueProgressIdleUpcomingWhen"
	rangee.add_child(delai)
	ligne.add_child(_zone_cliquable("ContinueProgressIdleUpcomingOpen", {"route": "Calendrier"}, titre))
	return ligne


## Toute la zone se clique (voile au survol) : ouvre la cible, après arrêt pendant l'avance.
func _zone_cliquable(nom: String, cible: Dictionary, accessible: String) -> Button:
	var ouvrir := Button.new()
	ouvrir.name = nom
	ouvrir.focus_mode = Control.FOCUS_ALL
	ouvrir.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ouvrir.mouse_filter = Control.MOUSE_FILTER_PASS
	ouvrir.accessibility_name = accessible
	for etat: Array in [["normal", RIEN], ["hover", Color(Charte.IVOIRE, 0.06)], ["pressed", Color(Charte.IVOIRE, 0.10)], ["focus", Color(Charte.IVOIRE, 0.06)]]:
		var voile := StyleBoxFlat.new()
		voile.bg_color = etat[1]
		ouvrir.add_theme_stylebox_override(etat[0], voile)
	ouvrir.pressed.connect(func() -> void: _ouvrir(cible))
	return ouvrir


## Ligne du fil : heure, image, expéditeur et sujet, flèche ; les lignes du jour affiché sont marquées d'or. Toute la
## ligne se clique.
func _ligne(e: Dictionary) -> Control:
	var c: Dictionary = e.get("courrier", {})
	var s: Dictionary = e.get("seance", {})
	var seance := not s.is_empty()
	var ligne := PanelContainer.new()
	ligne.name = "ContinueProgressSessionEvent" if seance else "ContinueProgressMessage"
	if seance: ligne.set_meta("seance", true)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.custom_minimum_size = Vector2(0, 60)
	var fond := StyleBoxFlat.new()
	var du_jour := str(e.date) == _today or str(e.cle) == _mail_arret
	fond.bg_color = Color(Charte.OR, 0.10) if du_jour else RIEN
	fond.border_color = Charte.OR
	fond.border_width_left = 3 if du_jour else 0
	fond.content_margin_left = 12
	fond.content_margin_right = 12
	fond.content_margin_top = 4
	fond.content_margin_bottom = 4
	ligne.add_theme_stylebox_override("panel", fond)
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 12)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(rangee)
	var h := str(c.get("heure", ""))
	var heure_ligne := Label.new()
	_style_label(heure_ligne, h if h.length() == 5 else "", 17, Charte.IVOIRE_2, Charte.TITRE_GRAS)
	heure_ligne.name = "ContinueProgressMessageHour"
	heure_ligne.custom_minimum_size = Vector2(52, 0)
	rangee.add_child(heure_ligne)
	rangee.add_child(_avatar(c, str(e.service)))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -1)
	rangee.add_child(v)
	var sujet_texte := str(c.get("sujet", ""))
	if seance:
		# Le nom de la séance, puis ce qu'elle a donné (bilan-seance.cjs) ; rien n'a bougé : ce qui a été travaillé, ou rien.
		sujet_texte = str(s.get("bilan", ""))
		if sujet_texte.is_empty() and not str(s.get("forwards", "")).is_empty(): sujet_texte = "%s / %s" % [s.forwards, s.get("backs", "")]
	for texte: Array in [["ContinueProgressMessageSender", str(s.get("label", "Séance")) if seance else str(c.get("expediteur", "")), 19, Charte.IVOIRE, Charte.TITRE_GRAS],
		["ContinueProgressMessageTitle", sujet_texte, 14, Charte.IVOIRE_2, Charte.TEXTE]]:
		var l := Label.new()
		_style_label(l, texte[1], texte[2], texte[3], texte[4])
		l.name = texte[0]
		l.uppercase = texte[0] == "ContinueProgressMessageSender"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(60, 0)
		l.visible = not (seance and str(texte[1]).is_empty())
		v.add_child(l)
	var fleche := _picto("arrow", Charte.IVOIRE_3, 20)
	fleche.name = "ContinueProgressMessageArrow"
	rangee.add_child(fleche)
	var ouvrir := Button.new()
	ouvrir.name = "ContinueProgressMessageOpen"
	ouvrir.focus_mode = Control.FOCUS_ALL
	ouvrir.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ouvrir.mouse_filter = Control.MOUSE_FILTER_PASS
	ouvrir.accessibility_name = ("%s · %s" % [s.get("label", "Séance"), sujet_texte] if seance and not sujet_texte.is_empty() else str(s.get("label", "Séance"))) if seance else sujet_texte
	for etat: Array in [["normal", RIEN], ["hover", Color(Charte.IVOIRE, 0.06)], ["pressed", Color(Charte.IVOIRE, 0.10)], ["focus", Color(Charte.IVOIRE, 0.06)]]:
		var voile := StyleBoxFlat.new()
		voile.bg_color = etat[1]
		ouvrir.add_theme_stylebox_override(etat[0], voile)
	var cible := {"route": "Entraînement"} if seance else {"courrier": str(c.get("id", ""))}
	ouvrir.pressed.connect(func() -> void: _ouvrir(cible))
	ligne.add_child(ouvrir)
	return ligne


## Image de la ligne : le visage voulu par la règle commune (médical : joueur concerné ou médecin ; joueur qui signe),
## sinon le pictogramme du service. `source` (méta) dit lequel.
func _avatar(c: Dictionary, cle: String) -> Control:
	var s: Array = SERVICES[cle]
	var couleur: Color = s[1]
	var cadre := PanelContainer.new()
	cadre.name = "ContinueProgressMessageAvatar"
	cadre.custom_minimum_size = Vector2(AVATAR, AVATAR)
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image: Control = null
	var source := ""
	var fonction := ""
	var regle: Dictionary = ExpediteurCourrier.visage(c, _model.get("squad", [])) if not c.is_empty() else {}
	var joueur: Dictionary = regle.get("joueur", {})
	if not joueur.is_empty():
		image = load("res://ui/game_skin.gd").portrait(int(joueur.get("portraitIndex", 0)), AVATAR, joueur)
		source = "joueur"
	elif regle.has("portrait"):
		fonction = str(regle.portrait)
		image = _image(load("res://ui/banque_images.gd").texture(fonction), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		var homme: Dictionary = load("res://ui/visages.gd").fonction("doctor") if fonction == ExpediteurCourrier.MEDECIN else {}
		if not homme.is_empty(): load("res://ui/game_skin.gd").fill_portrait(image, 0, homme)
		source = "portrait"
	var marge := 0
	if image == null:
		image = _image(load("res://ui/immersive08/components.gd").icon_texture(str(s[2]), couleur), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		marge = 9
		source = "icone"
	# Fond opaque (teinte du service sur le panneau) : il sert aussi de masque arrondi au visage, sans le voiler.
	var fond := Charte.style_panneau(Charte.PANNEAU.lerp(couleur, 0.16), 11, marge)
	cadre.add_theme_stylebox_override("panel", Charte.sans_ombre(fond))
	if marge == 0: cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre.set_meta("source", source)
	cadre.set_meta("fonction", fonction if source == "portrait" else "")
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(image)
	return cadre


# ---------------------------------------------------------------- dates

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
