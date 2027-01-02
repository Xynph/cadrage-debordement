extends Control
## Premier contact avec Gabi (maquette A, décision de Léo, 08/12/2026) : au vestiaire, Gabi salue le nouveau
## manager, annonce l'objectif réel du club, trois réponses en un clic, Gabi réagit, puis fin. Plein écran :
## on ne sort qu'en répondant. Ni son ni bulle au survol, aucune écriture de carrière ni de profil.
## Avec sa réaction, le choix de la vue du match en deux images (un clic) : `vue` le porte, l'appelant l'enregistre ;
## « Allons-y » garde la vue ordinaire.
##
## Entrée :
##     var scene = preload("res://guide/gabi_vestiaire.gd").ouvrir(app, app.model)
##     scene.termine.connect(func(reponse: String): ...)   # "voyons", "ambition" ou "connais"
## La scène se retire d'elle-même juste après le signal.

signal termine(reponse: String)

const Portrait = preload("res://guide/coach_portrait.gd")
const Charte = preload("res://ui/charte.gd")
const Mots = preload("res://guide/identite_mots.gd")
const FOND = preload("res://art/immersive08/lockerroom.png")
const CORPS = preload("res://fonts/DMSans.ttf")
const TITRE = preload("res://fonts/tabulaire/BarlowCondensed-SemiBold.tres")

## Repère de la maquette ; tout est placé à l'échelle de l'écran.
const REPERE := Vector2(1920, 1080)
const PANNEAU := Color(0.10, 0.085, 0.07, 0.96)
const DORE := Color("e2ae48")
const BORDEAUX := Color("7d2b32")
const PAS := 5
const PAS_ACTIF := Color("5a9bd8")
const PREFIXE_EFFECTIF := "Construire un effectif compétitif en "
const Objectif = preload("res://ui/objectif_club.gd")
## Attente du club (club.goal du modèle) → [groupe nominal dit par Gabi, chute de sa phrase].
const OBJECTIFS := {
	"Jouer le titre": ["le titre", "Rien que ça."],
	"Titre": ["le titre", "Rien que ça."],
	"Viser la montée": ["la montée", "Rien que ça."],
	"Viser le barrage d’accession": ["le barrage d’accession", "C’est jouable."],
	"Top 4": ["le top 4", "Pas moins."],
	"Top 6": ["le top 6", "Pas moins."],
	"Top 8": ["le top 8", "Pas moins."],
	"Phases finales": ["les phases finales", "Pas moins."],
	"Se mêler à la course aux phases finales": ["les phases finales", "Faut s’accrocher."],
	"Se mêler à la lutte pour les finales": ["les phases finales", "Faut s’accrocher."],
	"Maintien": ["le maintien", "Et ça se gagne."],
}
## Réponse → réaction de Gabi et catégorie du moment (sa pose).
const REACTIONS := {
	"voyons": {"texte": "Bon réflexe. On écoute, on regarde le groupe,\net après on décide.", "categorie": "approbation", "ton": "positif"},
	"ambition": {"texte": "Ah, ça me plaît !\nGarde cette tête-là, les gars en auront besoin.", "categorie": "bonne_nouvelle", "ton": "positif"},
	"connais": {"texte": "Alors je t’épargne la visite.\nTu sais où me trouver.", "categorie": "consigne", "ton": "neutre"},
}

var modele := {}
var reponse := ""
## Vue du match choisie ici (« complete » ou « terrain »), "" si le manager n'a pas touché aux images.
var vue := ""

var _vues: Array[Button] = []
var _vues_titre: Label

var _portrait: TextureRect
var _fond := TextureRect.new()
var _voile := ColorRect.new()
var _ombre := TextureRect.new()
var _panneau := Panel.new()
var _cartouche := Panel.new()
var _nom := Label.new()
var _role := Label.new()
var _texte := Label.new()
var _boutons: Array[Button] = []
var _pas: Array[ColorRect] = []

static func ouvrir(parent: Control, donnees: Dictionary) -> Control:
	var scene: Control = load("res://guide/gabi_vestiaire.gd").new()
	scene.modele = donnees
	parent.add_child(scene)
	return scene

## Objectif réel de la carrière : {nom, chute}. L'attente du club d'abord (défi de départ compris), sinon la
## cible de saison du conseil. Libellé inconnu : cité tel quel.
static func objectif(donnees: Dictionary) -> Dictionary:
	var club: Dictionary = donnees.get("club", {}) if donnees.get("club") is Dictionary else {}
	var but := str(club.get("goal", "")).strip_edges()
	# La place que le conseil note passe avant la phrase générale du club.
	var rang := Objectif.rang(donnees)
	if rang > 0:
		var chute: String = OBJECTIFS[but][1] if OBJECTIFS.has(but) else "Rien que ça." if rang == 1 else "Faut s’accrocher."
		return {"nom": Objectif.groupe(rang), "chute": chute, "libelle": but}
	if but.is_empty():
		var vie: Variant = donnees.get("clubLife")
		var strategie: Variant = vie.get("clubStrategy") if vie is Dictionary else null
		var conseil: Variant = strategie.get("board") if strategie is Dictionary else null
		but = str(conseil.get("rankLabel", "")) if conseil is Dictionary else ""
	if OBJECTIFS.has(but): return {"nom": OBJECTIFS[but][0], "chute": OBJECTIFS[but][1], "libelle": but}
	if but.begins_with(PREFIXE_EFFECTIF): return {"nom": "un effectif compétitif", "chute": "Faut bâtir.", "libelle": but}
	return {"nom": "", "chute": "", "libelle": but}

static func accueil(donnees: Dictionary, dossier: String = "") -> String:
	var but := objectif(donnees)
	var suite := "Ici, il y a du travail."
	if not str(but.nom).is_empty(): suite = "Ici, on te demande %s. %s" % [but.nom, but.chute]
	elif not str(but.libelle).is_empty(): suite = "Le conseil attend ceci : %s." % str(but.libelle).trim_suffix(".")
	# Salut, choix de la création et entrée en matière changent d'une carrière à l'autre (identite_mots.gd).
	var toi := Mots.gabi(donnees, dossier)
	return Mots.salut(donnees, dossier) + "\n" + (toi + "\n" if not toi.is_empty() else "") + Mots.entree(donnees, dossier) + suite

## [id, libellé] des trois réponses, dans l'ordre de la maquette.
static func reponses(donnees: Dictionary) -> Array:
	var nom := str(objectif(donnees).nom)
	var ambition := "On va le faire."
	if not nom.is_empty(): ambition = nom.left(1).to_upper() + nom.substr(1) + " ? Parfait."
	return [["voyons", "Voyons ce qu’ils veulent"], ["ambition", ambition], ["connais", "Je connais la maison"]]

func _ready() -> void:
	name = "GabiVestiaire"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 200
	_image(_fond, FOND, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	_voile.color = Color(0.02, 0.025, 0.02, 0.22)
	_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_voile)
	var degrade := GradientTexture2D.new()
	degrade.gradient = Gradient.new()
	degrade.gradient.colors = PackedColorArray([Color(0.04, 0.03, 0.02, 0.0), Color(0.04, 0.03, 0.02, 0.92)])
	degrade.fill_to = Vector2(0, 1)
	_image(_ombre, degrade, TextureRect.STRETCH_SCALE)
	_portrait = Portrait.new()
	_portrait.name = "GabiVestiairePortrait"
	add_child(_portrait)
	for noeud: Control in [_panneau, _cartouche]:
		noeud.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(noeud)
	_ecrit(_nom, "GABI", TITRE, Charte.IVOIRE)
	_ecrit(_role, "ADJOINT", TITRE, Color(Charte.IVOIRE, 0.66))
	_ecrit(_texte, accueil(modele, _dossier()), CORPS, Charte.IVOIRE)
	_texte.name = "GabiVestiaireTexte"
	_texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for index in PAS:
		var trait_pas := ColorRect.new()
		trait_pas.color = PAS_ACTIF if index == 0 else Color(Charte.IVOIRE, 0.18)
		trait_pas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(trait_pas)
		_pas.append(trait_pas)
	for choix: Array in reponses(modele):
		_bouton(choix[0], choix[1], _repondre.bind(choix[0]))
	resized.connect(_poser)
	_poser()
	_boutons[0].grab_focus.call_deferred()

## Dossier du profil (mémoire des tournures) ; "" hors de l'application.
func _dossier() -> String:
	var app := get_parent()
	return str(app.call("_profile_path")) if app != null and app.has_method("_profile_path") else ""

func _image(noeud: TextureRect, texture: Texture2D, etirement: TextureRect.StretchMode) -> void:
	noeud.texture = texture
	noeud.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	noeud.stretch_mode = etirement
	noeud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(noeud)

func _ecrit(noeud: Label, texte: String, police: Font, couleur: Color) -> void:
	noeud.text = texte
	noeud.add_theme_font_override("font", police)
	noeud.add_theme_color_override("font_color", couleur)
	noeud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(noeud)

func _bouton(id: String, libelle: String, action: Callable) -> void:
	var bouton := Button.new()
	bouton.name = "GabiVestiaire_" + id
	bouton.text = libelle.to_upper()
	bouton.add_theme_font_override("font", TITRE)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.pressed.connect(action)
	add_child(bouton)
	_boutons.append(bouton)

func _boite(fond: Color, rayon: float, bord := Color.TRANSPARENT, epaisseur := 0.0) -> StyleBoxFlat:
	var boite := StyleBoxFlat.new()
	boite.bg_color = fond
	boite.set_corner_radius_all(roundi(rayon))
	boite.border_color = bord
	boite.set_border_width_all(ceili(epaisseur))
	return boite

## Placement dans le repère de la maquette, recalculé à chaque changement de taille.
func _poser() -> void:
	var k := minf(size.x / REPERE.x, size.y / REPERE.y)
	if k <= 0.0: return
	var origine := Vector2((size.x - REPERE.x * k) / 2.0, size.y - REPERE.y * k)
	var pose := func(noeud: Control, x: float, y: float, l: float, h: float) -> void:
		noeud.position = origine + Vector2(x, y) * k
		noeud.size = Vector2(l, h) * k
	for plein: Control in [_fond, _voile]:
		plein.position = Vector2.ZERO
		plein.size = size
	_ombre.position = Vector2(0, size.y * 0.55)
	_ombre.size = Vector2(size.x, size.y * 0.45)
	pose.call(_portrait, 63, 62, 1200, 720)
	# Accueil de plus de deux lignes (un choix de la création redit) : le panneau monte d'autant.
	_texte.add_theme_font_size_override("font_size", roundi(42 * k))
	_texte.add_theme_constant_override("line_spacing", roundi(4 * k))
	_texte.size.x = 1500 * k
	var plus := maxf(0.0, _texte.get_line_count() - 2) * 56.0
	pose.call(_panneau, 150, 760 - plus, 1620, 262 + plus)
	var fond := _boite(PANNEAU, 18 * k)
	fond.border_color = DORE
	fond.border_width_top = ceili(4 * k)
	_panneau.add_theme_stylebox_override("panel", fond)
	pose.call(_cartouche, 200, 724 - plus, 233, 68)
	_cartouche.add_theme_stylebox_override("panel", _boite(BORDEAUX, 8 * k))
	_nom.add_theme_font_size_override("font_size", roundi(40 * k))
	_role.add_theme_font_size_override("font_size", roundi(24 * k))
	pose.call(_nom, 233, 734 - plus, 80, 50)
	pose.call(_role, 324, 750 - plus, 100, 32)
	_texte.add_theme_font_size_override("font_size", roundi(42 * k))
	_texte.add_theme_constant_override("line_spacing", roundi(4 * k))
	pose.call(_texte, 214, 800 - plus, 1500, 124 + plus)
	var x := 215.0
	for index in _boutons.size():
		var bouton := _boutons[index]
		var corps := roundi(27 * k)
		var largeur := maxf(260.0, TITRE.get_string_size(bouton.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 106.0)
		bouton.add_theme_font_size_override("font_size", corps)
		var rayon := 31 * k
		var principal := index == 0
		var encre: Color = Charte.ENCRE if principal else Charte.IVOIRE
		for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			bouton.add_theme_color_override(etat, encre)
		var repos := _boite(DORE, rayon) if principal else _boite(Color.TRANSPARENT, rayon, Color(Charte.IVOIRE, 0.45), 2 * k)
		var survol := _boite(DORE.lightened(0.18), rayon) if principal else _boite(Color(Charte.IVOIRE, 0.12), rayon, Charte.IVOIRE, 2 * k)
		bouton.add_theme_stylebox_override("normal", repos)
		bouton.add_theme_stylebox_override("hover", survol)
		bouton.add_theme_stylebox_override("pressed", survol)
		bouton.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		pose.call(bouton, x, 940, largeur, 62)
		x += largeur + 20.0
	# À droite de Gabi, l'une sous l'autre ; la vue ordinaire est cerclée d'or (celle que « Allons-y » garde).
	for index in _vues.size():
		var carte := _vues[index]
		var repos := _boite(PANNEAU, 10 * k, DORE if index == 0 else Color(Charte.IVOIRE, 0.35), (3 if index == 0 else 2) * k)
		var survol := _boite(PANNEAU, 10 * k, DORE.lightened(0.18), 4 * k)
		carte.add_theme_stylebox_override("normal", repos)
		carte.add_theme_stylebox_override("hover", survol)
		carte.add_theme_stylebox_override("pressed", survol)
		carte.add_theme_stylebox_override("focus", survol)
		pose.call(carte, 1320, 60 + 330 * index, 500, 318)
		var image := carte.get_node("Image") as Control
		image.position = Vector2(8, 8) * k
		image.size = Vector2(484, 272) * k
		var libelle := carte.get_node("Libelle") as Label
		libelle.position = Vector2(0, 278) * k
		libelle.size = Vector2(500, 36) * k
		libelle.add_theme_font_size_override("font_size", maxi(12, roundi(28 * k)))
	if _vues_titre != null:
		_vues_titre.add_theme_font_size_override("font_size", maxi(12, roundi(30 * k)))
		pose.call(_vues_titre, 1320, 14, 500, 40)
	for index in _pas.size():
		pose.call(_pas[index], 1470 + 56 * index, 962, 46, 8)

func _repondre(id: String) -> void:
	if not reponse.is_empty(): return
	reponse = id
	var reaction: Dictionary = REACTIONS[id]
	_texte.text = reaction.texte
	for bouton in _boutons:
		remove_child(bouton)
		bouton.queue_free()
	_boutons.clear()
	_bouton("suite", "Allons-y", _finir)
	_poser_vues()
	_poser()
	_boutons[0].grab_focus()
	_portrait.set_moment({"id": "vestiaire-" + id, "categorie": reaction.categorie, "ton": reaction.ton})

## Les deux vues du match, chacune en image (captures du jeu) : un clic choisit et ferme la scène.
func _poser_vues() -> void:
	_vues_titre = Label.new()
	_vues_titre.name = "GabiVestiaireVuesTitre"
	_ecrit(_vues_titre, "VUE DU MATCH", TITRE, Charte.IVOIRE)
	for choix: Array in [["complete", "Complète"], ["terrain", "Grand terrain"]]:
		var carte := Button.new()
		carte.name = "GabiVestiaireVue_" + choix[0]
		carte.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		carte.pressed.connect(_choisir_vue.bind(choix[0]))
		var image := TextureRect.new()
		image.name = "Image"
		image.texture = load("res://art/vues/vue-%s.webp" % choix[0])
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(image)
		var libelle := Label.new()
		libelle.name = "Libelle"
		libelle.text = str(choix[1]).to_upper()
		libelle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		libelle.add_theme_font_override("font", TITRE)
		libelle.add_theme_color_override("font_color", Charte.IVOIRE)
		libelle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(libelle)
		add_child(carte)
		_vues.append(carte)

func _choisir_vue(id: String) -> void:
	vue = id
	_finir()

func _finir() -> void:
	if is_queued_for_deletion(): return
	termine.emit(reponse)
	queue_free()

## Pendant la scène, les raccourcis de l'écran caché dessous restent sans effet.
func _unhandled_key_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
