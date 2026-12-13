extends Control
## Confirmation avant un match confié au staff (demande de Léo, 10/12/2026) : « Oui » le fait jouer hors écran et mène au
## résultat ; « Non », Échap ou un clic à côté laissent tout en place. Petite fenêtre ardoise sans phrase : les deux
## écussons, le visage de Gabi, la date. Ouverte par le grand bouton de l'avant-match, la page de délégation et Continuer.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Choix = preload("res://ui/choix_match.gd")
const Delegation = preload("res://ui/delegation_dialog.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Fond = preload("res://ui/contextual/match_menu_joueur.gd")
const Present = preload("res://ui/immersive08/projection.gd")
const Espoir = preload("res://ui/espoir_appel.gd")
const FeuilleMatch = preload("res://ui/feuille_match.gd")
const CareerProgression = preload("res://ui/career_progression.gd")
const ActionObligatoire = preload("res://ui/action_obligatoire.gd")
const Amicaux = preload("res://ui/amicaux.gd")

const NOM := "ConfirmationStaff"
## Souris ignorée à l'ouverture : le second clic d'un double clic ne répond pas à la question.
const GARDE_CLIC_MS := 400

var app: Control
var _payload := {}
var _rencontre := ""
var _route := ""
var _retour: Control
var _ouverte_a := 0

## Jour de match confié au staff et prêt à partir : « Continuer » mène alors à cette fenêtre. Feuille à 22 ou espoir à
## appeler : non, ce choix-là se fait d'abord sur la page de délégation de l'avant-match.
static func attend(app_: Control) -> bool:
	var model: Dictionary = app_.model
	if not app_._live().is_empty() or not model.get("next") is Dictionary or Choix.qui(app_) != "staff": return false
	var meta: Dictionary = model.get("meta", {})
	if meta.get("canAdvanceSeason", false) or not CareerProgression.kickoff_allowed(meta): return false
	if FeuilleMatch.incomplete(meta) or ActionObligatoire.conference_en_attente(model): return false
	if Amicaux.selection(model.get("next")): return true
	return Present.reduced_bench_number(model) == 0 and Espoir.offer(model).is_empty()

static func ouverte(app_: Node) -> Control:
	var noeud := app_.get_node_or_null(NOM) as Control
	return noeud if noeud != null and not noeud.is_queued_for_deletion() else null

## `payload` : ce que la page de délégation a choisi (espoir, match à 22) ; vide = le match confié tel quel.
static func ouvrir(app_: Control, payload: Dictionary = {}) -> void:
	if app_.waiting or not app_._live().is_empty() or not app_.model.get("next") is Dictionary or ouverte(app_) != null: return
	var fenetre: Control = load("res://ui/immersive08/confirmation_staff.gd").new()
	fenetre.name = NOM
	fenetre.app = app_
	fenetre._payload = payload if not payload.is_empty() else {"delegated": true, "composition": Delegation.composition_confiee(app_.model)}
	fenetre._rencontre = _cle(app_.model)
	fenetre._route = str(app_.route)
	fenetre._retour = app_.get_viewport().gui_get_focus_owner()
	app_.add_child(fenetre)
	fenetre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func _cle(model: Dictionary) -> String:
	var next: Variant = model.get("next")
	return "" if not next is Dictionary else "%s|%s" % [next.get("id", ""), next.get("date", "")]

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 110
	PetiteFenetre.enregistrer(self, fermer)
	PetiteFenetre.rendre_muet(self)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Time.get_ticks_msec() - _ouverte_a < GARDE_CLIC_MS:
		get_viewport().set_input_as_handled()

## La rencontre a changé ou l'écran dessous a été quitté au clavier : la question n'a plus d'objet.
func _process(_delta: float) -> void:
	if not is_instance_valid(app): return
	if str(app.route) != _route or _cle(app.model) != _rencontre or not app._live().is_empty(): fermer()

func fermer() -> void:
	if is_queued_for_deletion(): return
	var retour := _retour
	if get_parent() != null: get_parent().remove_child(self)
	queue_free()
	if is_instance_valid(retour) and retour.is_visible_in_tree() and retour.focus_mode != Control.FOCUS_NONE: retour.grab_focus()

func _confirmer() -> void:
	var cible := app
	var payload := _payload
	if cible.waiting: return
	fermer()
	Choix.choisir(cible, "staff")
	# Club comme sélection (double poste) : coup d'envoi délégué puis match joué par le staff jusqu'au bout, après-match et
	# compte rendu complet (score, marqueurs, homme du match) ; le moteur ouvre la bulle de la sélection.
	Delegation.valider(cible, payload)

func _ready() -> void:
	_ouverte_a = Time.get_ticks_msec()
	var next: Dictionary = app.model.next
	var voile := Button.new()
	voile.name = NOM + "Voile"
	voile.focus_mode = Control.FOCUS_NONE
	voile.set_meta("immersive_style_applied", true)
	var sombre := StyleBoxFlat.new()
	sombre.bg_color = Color(Charte.NUIT, .62)
	for etat: String in ["normal", "hover", "pressed"]: voile.add_theme_stylebox_override(etat, sombre)
	voile.pressed.connect(fermer)
	add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panneau := PanelContainer.new()
	panneau.name = NOM + "Panneau"
	panneau.mouse_filter = Control.MOUSE_FILTER_STOP
	panneau.set_meta("immersive_style_applied", true)
	panneau.add_theme_stylebox_override("panel", Fond.style_ardoise(C.px(40)))
	panneau.custom_minimum_size.x = C.px(860)
	centre.add_child(panneau)
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", C.px(26))
	panneau.add_child(pile)
	var titre := _texte("LE STAFF MÈNE LE MATCH ?", 40, Charte.IVOIRE, Charte.TITRE_EXTRA_ITALIQUE)
	titre.name = NOM + "Titre"
	pile.add_child(titre)
	var affiche := HBoxContainer.new()
	affiche.add_theme_constant_override("separation", C.px(24))
	affiche.alignment = BoxContainer.ALIGNMENT_CENTER
	pile.add_child(affiche)
	affiche.add_child(_equipe(next.get("home", {}), NOM + "Home"))
	affiche.add_child(_gabi())
	affiche.add_child(_equipe(next.get("away", {}), NOM + "Away"))
	var quand := _texte(str(load("res://ui/immersive08/barre_qui_mene.gd")._quand(next)), 23, Charte.IVOIRE_2, C.BODY)
	quand.name = NOM + "Date"
	pile.add_child(quand)
	var boutons := HBoxContainer.new()
	boutons.add_theme_constant_override("separation", C.px(22))
	boutons.alignment = BoxContainer.ALIGNMENT_CENTER
	pile.add_child(boutons)
	var non := _bouton(NOM + "Non", "NON")
	C.style_bouton_contour(non, 27)
	non.pressed.connect(fermer)
	boutons.add_child(non)
	var oui := _bouton(NOM + "Oui", "OUI")
	C.style_bouton_ivoire_plein(oui, 27)
	var anneau := Charte.style_pilule(Color.TRANSPARENT, Charte.IVOIRE, 0, 0)
	anneau.draw_center = false
	anneau.set_border_width_all(2)
	anneau.set_expand_margin_all(maxf(2.0, C.px(4)))
	oui.add_theme_stylebox_override("focus", anneau)
	oui.pressed.connect(_confirmer)
	boutons.add_child(oui)
	# Tabulation et flèches tournent entre les deux réponses, sans passer derrière le voile.
	for paire: Array in [[non, oui], [oui, non]]:
		var ici: Button = paire[0]
		var autre: NodePath = ici.get_path_to(paire[1])
		for cote in ["focus_neighbor_left", "focus_neighbor_right", "focus_next", "focus_previous"]: ici.set(cote, autre)
		for cote in ["focus_neighbor_top", "focus_neighbor_bottom"]: ici.set(cote, ici.get_path_to(ici))
	# Le focus part sur « Non » : une touche répétée (Continuer, Entrée) ne simule jamais un match.
	non.grab_focus.call_deferred()

func _equipe(club: Dictionary, nom: String) -> Control:
	var colonne := VBoxContainer.new()
	colonne.name = nom
	colonne.custom_minimum_size.x = C.px(300)
	colonne.add_theme_constant_override("separation", C.px(12))
	var ecusson := G.crest(club, C.px(120))
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ecusson.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	colonne.add_child(ecusson)
	var mot := _texte(G.club_name(club).to_upper(), 26, Charte.IVOIRE, Charte.TITRE_EXTRA)
	mot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mot.custom_minimum_size.x = C.px(300)
	colonne.add_child(mot)
	return colonne

func _gabi() -> Control:
	var Delegue: GDScript = load("res://ui/immersive08/avant_match_delegation.gd")
	var disque: Control = Delegue.Disque.new()
	disque.name = NOM + "Gabi"
	disque.couleur = Charte.MORAL
	disque.custom_minimum_size = Vector2.ONE * C.px(128)
	disque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Delegue._visage_gabi(disque.fond, float(C.px(128)))
	return disque

func _texte(valeur: String, taille: int, couleur: Color, police: Font) -> Label:
	var label := Label.new()
	label.text = valeur
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", police)
	label.add_theme_font_size_override("font_size", C.font_px(taille))
	label.add_theme_color_override("font_color", couleur)
	return label

func _bouton(nom: String, libelle: String) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.text = libelle
	bouton.set_meta("immersive_style_applied", true)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.custom_minimum_size = Vector2(C.px(300), C.px(68))
	return bouton
