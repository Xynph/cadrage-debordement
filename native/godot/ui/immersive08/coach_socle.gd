extends "res://guide/coach_guide.gd"
## Gabi adjoint, socle : constantes, état (bandeau, bulle, Bureau, contexte), portraits, habillage des boutons, placement du portrait,
## du voile et de la bulle (zones libres), fil de la remarque du bandeau (texte défilant, indice) et petites classes de dessin.
## Chaîne de l'écran : coach_guide.gd ← coach_socle.gd ← coach_bulle.gd ← coach_bandeau.gd ← coach_bureau.gd ← coach_canvas.gd (fichier public).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const ClubUI = preload("res://ui/immersive08/club_ui.gd")
const Link = preload("res://ui/entity_link.gd")
const Legacy = preload("res://ui/immersive08/legacy_style.gd")
const Avis = preload("res://guide/gabi_avis.gd")
const Semaine = preload("res://guide/gabi_semaine.gd")
const Medaillon = preload("res://guide/gabi_medaillon.gd")
const PremiersPas = preload("res://guide/gabi_premiers_pas.gd")
const Accueil = preload("res://guide/gabi_accueil.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const ACCENT = Charte.VERT_FRANC
const FOND = Charte.PANNEAU

## Bulle spontanée (première visite d'un écran, conseil de composition) : au plus une par jour de jeu.
## Les autres attendent sous l'indice du bandeau (point or et carnet, remarque dans le fil).
const SPONTANE_PAR_JOUR := 1

## La bulle du bandeau ne reste pas ouverte : elle se ferme d'elle-même après un temps de lecture
## (suspendu tant que la souris est dessus), plus long quand elle propose une action.
const BULLE_DUREE := 8.0

const BULLE_PAR_CARACTERE := 0.05
## Boutons qu'une bulle ne couvre jamais s'il reste une autre place : « Valider la feuille », « Proposition du staff ».
const ACTIONS_ECRAN := ["TacticsValidate", "LineupAutomatic"]
const BULLE_ACTION := 1.8

## Fil de la remarque : vitesse (pixels physiques par seconde) et pause au début de chaque passage.
const DEFILEMENT := 46.0

const DEFILEMENT_PAUSE := 2.4
const SEPARATEUR := "      ◆      "

## Textes des moments clés (mode grand). Une idée par bulle, phrases prononçables.
const MOMENTS_CLES := {
	"debut": ["bienvenue", "Te voilà dans la maison, coach. Moi, je suis là-haut, dans le bandeau : quand tu veux mon avis, clique sur ma tête. Et au Bureau, c'est chez moi."],
	"finale": ["bureau", "Demain, c'est une finale. Ne change rien qui marche, dors bien, et rappelle-leur qu'une mêlée qui tient, ça fait taire un stade."],
	"crise": ["bureau", "Ça ne va pas, et tout le monde le voit. On ne repeint pas une armoire bancale : on revient aux bases, la conquête, la défense, et on se serre les coudes."],
}

## Portrait de la grande bulle, rangé hors de l'écran quand elle est fermée.
var _coulisse: Control

## Bandeau du haut (reconstruit à chaque écran par shell.gd).
var _bandeau: Control

## Au Bureau, Gabi en pied tient déjà la colonne : le visage et la remarque du bandeau sont masqués.
var _bandeau_masque := false

## Coque commune (charte §7.1) : le bandeau n'est plus qu'un médaillon à côté de la touche « F1 » ; la remarque du
## moment et son titre ne sont plus affichés dans la barre (son avis reste au clic, l'indice sur le médaillon).
var _bandeau_compact := false

var _visage: Control
## Petite bulle à trois points près de sa tête : un mot attend (gabi_signe.gd ; choix de Léo du 30/12/2026).
var _signe: Control
var _pastille: Panel
var _bandeau_titre: Label
var _fil: Control
var _fil_texte: Label
var _fil_fondu: TextureRect
var _fil_fondu_gauche: TextureRect

## Marge intérieure gauche du fil : la première lettre n'est jamais collée au bord qui coupe.
var _fil_marge := 0.0

var _fil_largeur := 0.0
var _fil_decalage := 0.0
var _fil_pause := DEFILEMENT_PAUSE
var _remarque := ""
var _remarque_cle := ""
var _survol := false

## Bulle qui descend du bandeau.
var _bulle: Control

var _bulle_titre: Label
var _bulle_texte: Label
var _bulle_detail: Label
## Noms « sortant → entrant » du conseil de composition au Bureau (une ligne par remplacement, 3 au plus puis « +N »).
var _bulle_noms: VBoxContainer
var _bulle_actions: HBoxContainer
var _bulle_menu: HBoxContainer
var _bulle_suivre: Button
var _bulle_reste := 0.0
var _bulle_tween: Tween
var _voile: ColorRect

## Zone de Gabi au Bureau (reconstruite à chaque affichage du Bureau par office_canvas.gd).
var _bureau: Control
var _bureau_figure: TextureRect
var _bureau_suivre: Button
var _bureau_extra: Callable = Callable()
var _semaine: Dictionary = {}

## Contenu de la bulle affichée : {genre: avis|menu|contexte|humeur|fait, texte, action, route, cle}.
var _contenu: Dictionary = {}

## Message en attente sous l'indice du bandeau (même forme).
var _attente: Dictionary = {}

## Commandes du conseil suivi, envoyées une à une après chaque réponse du moteur.
var _file: Array = []

var _file_message := ""
var _humeur_cle := ""
var _jour_spontane := ""
var _spontanes := 0
## Dernière place connue du bouton de Continuer : la bulle ouverte se replace dès qu'elle change.
var _continuer_vu := Rect2()
## Hauteur de la bulle au dernier placement : le texte à retour de ligne peut grandir une image après, la bulle se replace alors.
var _hauteur_vue := 0.0
var _ecartes: Dictionary = {}

## Contexte de carrière déjà examiné une fois le bandeau de Gabi en place (moment clé au premier écran).
var _contexte_examine := ""

## Moment clé affiché (clé du profil) : rendu s'il est interrompu par une fenêtre ou un écran bloquant.
var _moment_courant := ""

## Deux premières semaines (gabi_accueil.gd) : réexamen périodique de l'écran quand la bulle est libre.
var _accueil_attente := 0.0

const PLAFOND_CANDIDATS := 28

func _portrait_extent(_short_layout: bool) -> Vector2:
	var height := app.get_window().size.y
	var side := 320.0 if height >= 1440 else (256.0 if height >= 1080 else 152.0)
	return Vector2(side, side)

func _allows_automatic_speech() -> bool:
	return false

func _label(parent: Node, text: String, size: int = 13) -> Label:
	var label := super._label(parent,text,size)
	label.add_theme_font_override("font",C.BODY)
	label.add_theme_color_override("font_color",C.IVORY)
	return label

func _button(parent: Node, text: String, id: String, action: Callable) -> Button:
	var button := super._button(parent,text,id,action)
	button.add_theme_font_override("font",C.DISPLAY)
	button.add_theme_font_size_override("font_size",16)
	_skin_button(button,false)
	return button

func _primary(button: Button, active: bool) -> void:
	_skin_button(button,active)

## Pilule de la charte, sans bordure (repos noir panneau, actif crème) : voir `_habiller` dans le guide.
func _skin_button(button: Button, active: bool) -> void:
	_habiller(button,active)

## Bandeau de Gabi en service : carrière ouverte, Gabi activé, zone du bandeau construite par shell.gd.
func _adjoint_actif() -> bool:
	if not is_instance_valid(app) or not is_instance_valid(_bulle) or not app._has_career(): return false
	if not profile.data.enabled: return false
	return is_instance_valid(_bandeau) and _bandeau.is_inside_tree() and _bandeau.is_visible_in_tree() and (_bandeau.size.x >= (20.0 if _bandeau_compact else 40.0) or _bandeau_masque)

## Mode grand (moments clés, aide, visite) ou écran sans bandeau : le portrait rejoint la grande bulle.
## Sinon il reste en coulisse (le bandeau a son propre visage).
func _place_portrait() -> void:
	if not is_instance_valid(portrait) or not is_instance_valid(_coulisse): return
	var grand := expanded or not _adjoint_actif()
	if grand and portrait.get_parent() != _body:
		if portrait.get_parent() != null: portrait.get_parent().remove_child(portrait)
		_body.add_child(portrait); _body.move_child(portrait, 0)
		_balloon.speaker = portrait
	elif not grand and portrait.get_parent() != _coulisse:
		if portrait.get_parent() != null: portrait.get_parent().remove_child(portrait)
		_coulisse.add_child(portrait)
		portrait.position = Vector2.ZERO
		portrait.size = Vector2(4, 4)

func _layout() -> void:
	if not is_instance_valid(_compact): return
	_place_portrait()
	super._layout()
	if not is_instance_valid(_bulle): return
	var actif := _adjoint_actif()
	_compact.visible = not expanded and not actif
	# Mode grand : une scène sous le bandeau ; changer de coin n'a plus de sens.
	var move: Control = find_child("GuideMove", true, false)
	if is_instance_valid(move): move.visible = not actif
	if not actif or expanded: _bulle.hide()
	_layout_voile()
	var reduced: bool = is_instance_valid(app.user_preferences) and bool(app.user_preferences.data.get("reduced_motion", false))
	if is_instance_valid(_visage): _visage.reduced_motion = reduced
	if _bulle.visible: _layout_bulle()

func _layout_voile() -> void:
	if not is_instance_valid(_voile): return
	if not is_instance_valid(app) or get_parent() != app: return
	if _voile.get_parent() != app: app.add_child(_voile)
	# Juste sous Gabi : même plan (z_index), dessiné avant lui.
	_voile.z_index = z_index
	var target := get_index()
	if _voile.get_index() > target: app.move_child(_voile, target)
	elif _voile.get_index() < target - 1: app.move_child(_voile, target - 1)
	_voile.position = Vector2.ZERO
	_voile.size = app.size
	_voile.visible = expanded and visible

func _blocked_adjoint() -> bool:
	return _blocked() or not _adjoint_actif()

## Joueur du marché dont le dossier est ouvert (écran Recrutement).
func _focus_recrutement() -> String:
	if str(app.route) != "Recrutement" or not is_instance_valid(app.root_content): return ""
	var dossier: Control = app.root_content.find_child("RecruitmentProfile", true, false)
	return str(dossier.get_meta("player_id", "")) if is_instance_valid(dossier) else ""

## Remarque du moment (fil du bandeau) : le message en attente, sinon l'avis de l'écran, sinon l'aide.
func _maj_remarque() -> void:
	if not is_instance_valid(_fil_texte) or not is_instance_valid(app): return
	var live: Dictionary = app._live()
	var running: bool = not live.is_empty() and not live.get("paused", false) and not live.get("finished", false)
	var focus := _focus_recrutement()
	var cle := "%s|%s|%s|%s|%s|%s|%s" % [app.route, _career_context(app.model), _attente.get("texte", ""), app.model.get("meta", {}).get("calendarToday", ""), running, focus, app.model.get("selection", {}).hash() if app.route in ["Composition", "Match"] else 0]
	if cle == _remarque_cle: return
	_remarque_cle = cle
	var texte := ""
	var titre := "GABI · TON ADJOINT"
	if not _attente.is_empty():
		texte = str(_attente.get("texte", ""))
		titre = "GABI · UN MOT POUR TOI"
	elif running:
		texte = "Je regarde le match avec toi. On en reparle après le coup de sifflet."
		titre = "GABI · EN TRIBUNE"
	else:
		texte = str(Avis.avis(str(app.route), app.model, focus).get("texte", ""))
		if texte.is_empty():
			var fragments: Array = Content.fragments(Content.for_route(str(app.route), app.model))
			if not fragments.is_empty(): texte = Content.accorder(app.model, str(fragments[mini(1, fragments.size() - 1)].get("text", "")))
	_bandeau_titre.text = titre
	_bandeau_titre.add_theme_color_override("font_color", C.GOLD if _attente.is_empty() else C.AMBER)
	if texte != _remarque:
		_remarque = texte
		_fil_regle(true)

## Prépare le fil : texte simple s'il tient, sinon texte + séparateur + texte pour défiler en boucle.
func _fil_regle(reset: bool) -> void:
	if not is_instance_valid(_fil_texte) or not is_instance_valid(_fil): return
	var px := _fil_texte.get_theme_font_size("font_size")
	var width := C.BODY.get_string_size(_remarque, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var reduced: bool = is_instance_valid(app.user_preferences) and bool(app.user_preferences.data.get("reduced_motion", false))
	var place := maxf(0.0, _fil.size.x - _fil_marge)
	var defile := width > place and not reduced
	_fil_largeur = C.BODY.get_string_size(_remarque + SEPARATEUR, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x if defile else 0.0
	_fil_texte.text = _remarque + SEPARATEUR + _remarque if defile else _remarque
	_fil_texte.tooltip_text = _remarque
	_fil_texte.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if defile else TextServer.OVERRUN_TRIM_ELLIPSIS
	_fil_texte.size.x = C.BODY.get_string_size(_fil_texte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 4.0 if defile else place
	_fil_fondu.visible = defile or width > place
	if reset:
		_fil_decalage = 0.0
		_fil_pause = DEFILEMENT_PAUSE
	_fil_texte.position.x = _fil_marge - _fil_decalage
	if is_instance_valid(_fil_fondu_gauche): _fil_fondu_gauche.visible = defile and _fil_decalage > 0.0

func _defiler(delta: float) -> void:
	if not is_instance_valid(_fil_texte) or _fil_largeur <= 0.0 or not _fil_texte.is_visible_in_tree(): return
	if _survol or (is_instance_valid(_bulle) and _bulle.visible): return
	if _fil_pause > 0.0:
		_fil_pause -= delta
		return
	var scale_ := maxf(0.01, _fil.get_global_transform_with_canvas().get_scale().x)
	_fil_decalage += DEFILEMENT * delta / scale_
	if _fil_decalage >= _fil_largeur:
		_fil_decalage = 0.0
		_fil_pause = DEFILEMENT_PAUSE
	_fil_texte.position.x = _fil_marge - roundf(_fil_decalage * scale_) / scale_
	# Le fondu gauche n'apparaît qu'en cours de passage : au départ, le début du texte est entier.
	if is_instance_valid(_fil_fondu_gauche): _fil_fondu_gauche.visible = _fil_decalage > 0.0

func _maj_indice() -> void:
	if not _attente.is_empty() and _attente.get("partout", false): _attente.route = str(app.route)
	if not _attente.is_empty() and _attente.get("route") != str(app.route) and not _attente.get("partout", false):
		# Le message d'un écran ne suit pas le coach ailleurs : il revient à la prochaine visite.
		_attente.clear()
	if is_instance_valid(_visage): _visage.indice = not _attente.is_empty() and not _bulle.visible
	# Médaillon ovale : plus de pastille ; un mot en attente est dit en toutes lettres (infobulle, nom accessible).
	if _bandeau_compact and not _bandeau_masque and is_instance_valid(_bandeau):
		var waiting := not _attente.is_empty() and not _bulle.visible
		_bandeau.accessibility_name = "Gabi, ton adjoint · F1" + (" · un mot pour toi" if waiting else "")
		_bandeau.tooltip_text = ("Gabi a un mot pour toi · clic pour le lire" if waiting else "Gabi, ton adjoint · clic : son avis sur cet écran") + " · F1 : l'aide"
	_maj_signe()
	_maj_remarque()

## Un clic sur Gabi ouvrirait maintenant un mot en attente (même condition que `_clic_bandeau`), hors match et tant qu'il
## ne parle pas déjà (bulle ouverte, aide ou visite en grand).
func _mot_attend() -> bool:
	return is_instance_valid(app) and not _attente.is_empty() and _attente.get("route") == str(app.route) \
		and not expanded and not _bulle.visible and app._live().is_empty()

## Signe allumé ou éteint : relu à chaque image, un mot périmé ou un coup d'envoi l'éteint aussitôt.
func _maj_signe() -> void:
	if not is_instance_valid(_signe): return
	_signe.reduced_motion = is_instance_valid(app) and is_instance_valid(app.user_preferences) and bool(app.user_preferences.data.get("reduced_motion", false))
	var attend := _mot_attend()
	if _signe.visible != attend: _signe.visible = attend

## Rectangle global du bouton de Continuer (vide s'il n'est pas à l'écran).
func _rect_continuer() -> Rect2:
	var bouton: Variant = app.get("primary_button")
	if bouton is Control and is_instance_valid(bouton) and (bouton as Control).is_visible_in_tree(): return (bouton as Control).get_global_rect()
	return Rect2()

func _layout_bulle() -> void:
	if not is_instance_valid(_bulle) or not _bulle.visible: return
	if not is_instance_valid(_bandeau) or not _bandeau.is_inside_tree(): return
	var zone := _bandeau.get_global_rect()
	var face := _visage.get_global_rect() if is_instance_valid(_visage) else zone
	var topbar := (_bandeau.get_parent() as Control).get_global_rect() if _bandeau.get_parent() is Control else zone
	# La bulle ne couvre jamais le bouton de Continuer (ni le bouton rouge « ACTION À FAIRE » à la même place) : elle se pose sous lui.
	var rect_continuer := _rect_continuer()
	var continuer_change := rect_continuer != _continuer_vu
	_continuer_vu = rect_continuer
	if rect_continuer.size.y > 0.0 and rect_continuer.end.y > topbar.end.y: topbar.size.y += rect_continuer.end.y - topbar.end.y
	var px := clampi(roundi(app.size.y / 1080.0 * 17.0), 14, 24)
	# Chaque mise en place repart de la bulle ordinaire ; le Bureau C2 peut la remettre à plat plus bas (`_essai_plat`).
	_bulle_plat(false)
	# Bureau : la bulle tient dans la zone de Gabi, à gauche de son buste (la page est pleine de commandes, aucune autre place libre).
	var colonne := Rect2()
	var dans_zone := _bandeau_masque and is_instance_valid(_bureau_figure) and _bureau_figure.is_inside_tree() and _bureau_figure.get_parent() is Control
	# Au Bureau, bulle serrée (interlignes, marges et pilules plus courts, sans rien retirer) : elle tient sous les tuiles Saison.
	(_bulle_texte.get_parent() as VBoxContainer).add_theme_constant_override("separation", 4 if dans_zone else 8)
	var peau := _bulle.get_theme_stylebox("panel") as StyleBoxFlat
	if peau != null:
		peau.set_content_margin(SIDE_TOP, 10 if dans_zone else 12)
		peau.set_content_margin(SIDE_BOTTOM, 10 if dans_zone else 14)
	_bulle_texte.add_theme_font_size_override("font_size", px)
	_bulle_titre.add_theme_font_size_override("font_size", px - 1)
	var bouton := (_bulle.find_child("GabiBulleFermer", true, false) as Button)
	bouton.add_theme_font_size_override("font_size", px + (1 if dans_zone else 4))
	bouton.custom_minimum_size = Vector2(32, 26) if dans_zone else Vector2(32, 30)
	# Les deux rangées de pilules se suivent sans filet au Bureau (l'écart les sépare).
	var filet := _bulle_texte.get_parent().get_node("GabiBulleTrait") as Control
	if dans_zone: filet.visible = false
	else: filet.visible = _bulle_menu.visible and _bulle_actions.visible
	for row in [_bulle_actions, _bulle_menu]:
		for button in row.get_children():
			if button is Button:
				# Pilules du menu : 14 px au moins (13 px réels dès 1280 × 720).
				button.add_theme_font_size_override("font_size", maxi(14, px - 2) if row == _bulle_menu else px)
				button.custom_minimum_size.y = maxf(26.0, roundf(px * 1.6)) if dans_zone else roundf(px * 2.0)
	var width := clampf(app.size.x * 0.3, 380.0, 660.0)
	if dans_zone:
		colonne = (_bureau_figure.get_parent() as Control).get_global_rect()
		width = minf(width, maxf(_bureau_figure.get_global_rect().position.x - colonne.position.x - 16.0, 300.0))
	width = maxf(width, _bulle_actions.get_combined_minimum_size().x + 40.0)
	width = maxf(width, _bulle_menu.get_combined_minimum_size().x + 40.0)
	_bulle_detail.add_theme_font_size_override("font_size", px - 2)
	# Tout revient d'abord à l'écran : l'effacement se décide à nouveau à chaque mise en place.
	_rendre_effaces()
	# Bureau C2 (page pleine de commandes) : d'abord une bulle large et plate dans la bande libre sous la barre du haut ;
	# elle ne couvre ni n'efface rien. Sans place (message long, noms), la bulle ordinaire suit, avec ses effacements.
	var plat: Dictionary = _essai_bulle_plat(face, topbar, px) if not dans_zone and str(app.get("route")) == "Bureau" else {}
	var height := _hauteur_bulle(width)
	var x := clampf(face.position.x - 22.0, 8.0, app.size.x - width - 8.0)
	var y := topbar.end.y + 12.0
	if not plat.is_empty():
		width = plat.w; x = plat.x; y = plat.y
		height = _hauteur_bulle(width)
	elif dans_zone:
		# Visage du bandeau masqué : la bulle parle depuis Gabi en pied, à côté de lui (jamais sur lui), pointe vers sa tête.
		var cadre := _cadre_bureau(width, topbar.end.y + 12.0)
		# Choix de Léo (02/12/2026) : si elle couvre encore une commande, les portraits et l'infirmerie du GROUPE
		# s'effacent pendant que Gabi parle (ils reviennent à la fermeture) et la bulle se repose dans la place rendue.
		if _recouvre(cadre.grow(-1.0), _zones_bureau()) and _effacer_groupe():
			cadre = _cadre_bureau(width, topbar.end.y + 12.0)
		# Choix de Léo (02/12/2026) : couvre-t-elle encore une commande (1280 × 720, message long), les tuiles Saison
		# (Objectif, Confiance…) s'effacent aussi le temps qu'il parle ; elles reviennent à la fermeture.
		if _recouvre(cadre.grow(-1.0), _zones_bureau()) and _effacer_groupe("gabi_efface_saison"):
			cadre = _cadre_bureau(width, topbar.end.y + 12.0)
		width = cadre.size.x
		height = _hauteur_bulle(width)
		x = cadre.position.x; y = cadre.position.y
	var hauteur_change := absf(height - _hauteur_vue) > 0.5
	_hauteur_vue = height
	var y_min := topbar.end.y + (8.0 if not plat.is_empty() else 12.0)
	# Gabi en bas de page (avant-match) : plus de place sous lui, la bulle s'ouvre au-dessus de lui.
	var au_dessus := not dans_zone and y + height > app.size.y - 8.0
	if au_dessus:
		y_min = 8.0
		y = maxf(y_min, zone.position.y - height - ECART_POINTE)
	if not dans_zone and plat.is_empty():
		# Générique : la bulle ne recouvre aucun contrôle interactif de l'écran (boutons, champs, curseurs), ni Gabi.
		var gabi: Array[Rect2] = []
		if au_dessus: gabi.append(zone)
		var libre := _position_libre(Vector2(x, y), Vector2(width, height), y_min, gabi)
		x = libre.x; y = libre.y
	# Quelle que soit la place libre trouvée, la bulle reste entière dans l'application.
	x = clampf(x, 8.0, maxf(8.0, app.size.x - width - 8.0))
	y = clampf(y, y_min, maxf(y_min, app.size.y - height - 8.0))
	# Bureau C2 (page pleine de commandes) : d'abord une bulle plus étroite posée là où elle ne couvre rien ; sinon,
	# seules les commandes qu'elle couvre vraiment s'effacent le temps qu'il parle et reviennent à la fermeture (même
	# règle que les tuiles du Bureau, choix de Léo du 02/12/2026). Le reste de la page ne bouge pas.
	if not dans_zone and plat.is_empty() and not au_dessus and str(app.get("route")) == "Bureau" and _recouvre(Rect2(x, y, width, height).grow(-1.0), _zones_interactives()):
		var plus_etroite := maxf(_bulle_actions.get_combined_minimum_size().x, _bulle_menu.get_combined_minimum_size().x) + 40.0
		for essai: float in [width * .85, width * .72, maxf(plus_etroite, 300.0)]:
			if essai >= width - 1.0 or essai < plus_etroite: continue
			var h_essai := _hauteur_bulle(essai)
			var libre_essai := _position_libre(Vector2(clampf(face.position.x - 22.0, 8.0, app.size.x - essai - 8.0), y_min), Vector2(essai, h_essai), y_min)
			if not _recouvre(Rect2(libre_essai, Vector2(essai, h_essai)).grow(-1.0), _zones_interactives()):
				width = essai; height = h_essai; x = libre_essai.x; y = libre_essai.y
				break
		x = _x_hors_saison(Rect2(x, y, width, height), face)
		if _bulle.size.x != width: _hauteur_bulle(width)
		var cadre_bulle := Rect2(x, y, width, height).grow(2.0)
		for z: Node in app.find_children("*", "BaseButton", true, false):
			var commande := z as Control
			if commande.is_visible_in_tree() and commande.mouse_filter != Control.MOUSE_FILTER_IGNORE and not _bulle.is_ancestor_of(commande) \
					and not (is_instance_valid(_bandeau) and _bandeau.is_ancestor_of(commande)) and commande.get_global_rect().intersects(cadre_bulle):
				commande.visible = false
				_effaces.append(commande)
	elif not dans_zone and plat.is_empty() and not au_dessus and str(app.get("route")) == "Bureau":
		x = _x_hors_saison(Rect2(x, y, width, height), face)
	# Bulle très haute remontée sur « Continuer » : sous le bouton si elle y tient, sinon à sa gauche (rien de tronqué).
	if au_dessus and Rect2(x, y, width, height).intersects(rect_continuer):
		if rect_continuer.end.y + 12.0 + height <= app.size.y - 8.0: y = rect_continuer.end.y + 12.0
		else: x = maxf(8.0, rect_continuer.position.x - width - 12.0)
	# Lettre d'arrivée : la bulle se pose en bas du courrier, sans couvrir le nom du club ni le mot du président.
	var en_bas := _bas_de_la_lettre(Vector2(width, height), y_min)
	if en_bas.is_finite(): x = en_bas.x; y = en_bas.y
	_bulle.sans_pointe = en_bas.is_finite()
	_bulle.cible = _tete_bureau() - Vector2(x, y) if dans_zone else (face.get_center() - Vector2(x, y) if au_dessus else Vector2.INF)
	# Le bouton a bougé ou changé de taille pendant la descente : la bulle se replace tout de suite, sans finir l'animation vers l'ancienne place.
	if (continuer_change or hauteur_change) and _bulle_tween != null and _bulle_tween.is_running():
		_bulle_tween.kill()
		_bulle.modulate.a = 1.0
	if _bulle_tween == null or not _bulle_tween.is_running(): _bulle.global_position = Vector2(x, y)
	else: _bulle.global_position.x = x
	_bulle.pointe_x = clampf(face.get_center().x - x, 24.0, width - 24.0)
	_bulle.queue_redraw()

## Place de la bulle en bas de la lettre d'arrivée (INF : la lettre n'est pas à l'écran).
func _bas_de_la_lettre(taille: Vector2, y_min: float) -> Vector2:
	if str(app.get("route")) != "Réception": return Vector2.INF
	var moment: Array[Rect2] = []
	for nom: String in ["ArriveeBandeau", "ArriveePresident", "ArriveeAttentes"]:
		var carte := app.find_child(nom, true, false) as Control
		if carte != null and carte.is_visible_in_tree(): moment.append(carte.get_global_rect())
	if moment.is_empty(): return Vector2.INF
	var droite := 0.0
	for r: Rect2 in moment: droite = maxf(droite, r.end.x)
	return _position_libre(Vector2(droite - taille.x, app.size.y - taille.y - 8.0), taille, y_min, moment)

## Bulle à plat (Bureau C2) : titre masqué, les deux rangs de pilules et la croix sur UN seul rang sous le texte.
var _bulle_rangee: HBoxContainer
var _bulle_a_plat := false

func _bulle_plat(oui: bool) -> void:
	if oui == _bulle_a_plat or not is_instance_valid(_bulle_texte) or not is_instance_valid(_bulle_menu): return
	var colonne := _bulle_texte.get_parent() as VBoxContainer
	var tete := colonne.get_child(0) as Control
	var filet := colonne.get_node("GabiBulleTrait") as Control
	var croix := _bulle.find_child("GabiBulleFermer", true, false) as Button
	if _bulle_rangee == null:
		_bulle_rangee = HBoxContainer.new()
		_bulle_rangee.name = "GabiBulleRangee"
		_bulle_rangee.add_theme_constant_override("separation", 8)
		_bulle_rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ressort := Control.new()
		ressort.name = "GabiBulleRessort"
		ressort.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ressort.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_bulle_rangee.add_child(ressort)
		colonne.add_child(_bulle_rangee)
	_bulle_a_plat = oui
	if oui:
		tete.hide(); filet.hide(); _bulle_rangee.show()
		_bulle_actions.reparent(_bulle_rangee, false); _bulle_menu.reparent(_bulle_rangee, false); croix.reparent(_bulle_rangee, false)
		_bulle_rangee.move_child(_bulle_actions, 0); _bulle_rangee.move_child(_bulle_menu, 1)
		_bulle_rangee.move_child(_bulle_rangee.get_node("GabiBulleRessort"), 2); _bulle_rangee.move_child(croix, 3)
		colonne.move_child(_bulle_rangee, -1)
	else:
		croix.reparent(tete, false)
		_bulle_actions.reparent(colonne, false); _bulle_menu.reparent(colonne, false)
		colonne.move_child(_bulle_actions, filet.get_index()); colonne.move_child(_bulle_menu, filet.get_index() + 1)
		tete.show(); _bulle_rangee.hide()

## Zones cliquables que la bulle à plat ne doit jamais couvrir : celles de `_zones_interactives` plus les zones à clic maison
## (contrôle qui capte la souris et écoute `gui_input`, comme la rangée d'accès du Bureau C2).
func _zones_plat() -> Array[Rect2]:
	var zones := _zones_interactives()
	for n: Node in app.find_children("*", "Control", true, false):
		var c := n as Control
		if c == _bulle or _bulle.is_ancestor_of(c) or not c.is_visible_in_tree(): continue
		if c.mouse_filter != Control.MOUSE_FILTER_STOP or c.gui_input.get_connections().is_empty(): continue
		if is_instance_valid(_bandeau) and _bandeau.is_ancestor_of(c): continue
		if is_instance_valid(_bureau_figure) and (_bureau_figure == c or _bureau_figure.is_ancestor_of(c)): continue
		var r := c.get_global_rect()
		if r.size.x > 4.0 and r.size.y > 4.0: zones.append(r)
	return zones

## Place libre pour la bulle à plat : sous la barre du haut, assez large pour le texte sur une ou deux lignes et pour un seul
## rang de pilules, le médaillon de Gabi dans sa largeur (la pointe le vise). Vide si rien n'est libre (la bulle ordinaire reprend).
func _essai_bulle_plat(face: Rect2, topbar: Rect2, px: int) -> Dictionary:
	if not is_instance_valid(_bulle_noms) or _bulle_noms.visible: return {}
	_bulle_plat(true)
	var colonne := _bulle_texte.get_parent() as VBoxContainer
	var peau := _bulle.get_theme_stylebox("panel") as StyleBoxFlat
	var serrer := func(oui: bool) -> void:
		if peau != null:
			peau.set_content_margin(SIDE_TOP, 8 if oui else 12)
			peau.set_content_margin(SIDE_BOTTOM, 8 if oui else 14)
		colonne.add_theme_constant_override("separation", 4 if oui else 8)
		for row in [_bulle_actions, _bulle_menu]:
			for button in row.get_children():
				if button is Button: button.custom_minimum_size.y = maxf(26.0, roundf(px * 1.7)) if oui else roundf(px * 2.0)
		var croix := _bulle.find_child("GabiBulleFermer", true, false) as Button
		if croix != null: croix.custom_minimum_size = Vector2(32, 26) if oui else Vector2(32, 30)
	serrer.call(true)
	var y0 := topbar.end.y + 8.0
	var zones := _zones_plat()
	var saison := _texte_saison()
	var repli := {}
	var mini_w := _bulle_rangee.get_combined_minimum_size().x + 36.0
	var centre := face.get_center().x
	for fraction: float in [.34, .42, .5, .62]:
		var w := maxf(app.size.x * fraction, mini_w)
		var h := _hauteur_bulle(w)
		for decalage: float in [.7, .5, .3, .85]:
			var x := clampf(centre - w * decalage, 8.0, app.size.x - w - 8.0)
			# La bulle à plat s'arrête avant la ligne « Saison · semaine » : elle glisse à gauche, si le médaillon reste
			# dans sa largeur et qu'elle n'y couvre rien ; sinon la place d'origine reste.
			for gauche: float in [minf(x, maxf(8.0, saison.position.x - w - 8.0)) if saison.size.x > 0.0 else x, x]:
				if centre < gauche + 28.0 or centre > gauche + w - 28.0: continue
				var cadre := Rect2(gauche, y0, w, h)
				if _recouvre(cadre.grow(2.0), zones): continue
				if not cadre.intersects(saison): return {"x": gauche, "y": y0, "w": w, "h": h}
				if repli.is_empty(): repli = {"x": gauche, "y": y0, "w": w, "h": h}
	if not repli.is_empty():
		_hauteur_bulle(repli.w)
		return repli
	serrer.call(false)
	_bulle_plat(false)
	return {}

## Rectangle global du TEXTE « Saison · semaine » du Bureau (calé à droite dans une étiquette plus large) ; vide ailleurs.
func _texte_saison() -> Rect2:
	var s := app.find_child("OfficeSeason", true, false) as Label
	if s == null or not s.is_visible_in_tree(): return Rect2()
	var r := s.get_global_rect()
	var large := s.get_theme_font("font").get_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.get_theme_font_size("font_size")).x * s.get_global_transform().get_scale().x
	return Rect2(r.end.x - large, r.position.y, large, r.size.y)

## Bulle ordinaire du Bureau : abscisse qui libère « Saison · semaine » en glissant à gauche, à la même hauteur, seulement si
## la pointe reste sur le médaillon et qu'aucune commande de plus qu'à la place d'origine n'est couverte ; sinon l'origine.
func _x_hors_saison(cadre: Rect2, face: Rect2) -> float:
	var saison := _texte_saison()
	if saison.size.x <= 0.0 or not cadre.intersects(saison): return cadre.position.x
	var glisse := Rect2(Vector2(saison.position.x - cadre.size.x - 8.0, cadre.position.y), cadre.size)
	var centre := face.get_center().x
	if glisse.position.x < 8.0 or centre < glisse.position.x + 24.0 or centre > glisse.end.x - 24.0: return cadre.position.x
	for z: Rect2 in _zones_plat():
		if glisse.grow(2.0).intersects(z) and not cadre.grow(2.0).intersects(z): return cadre.position.x
	return glisse.position.x

## Hauteur de la bulle ouverte à la largeur `width` (la bulle prend cette taille).
func _hauteur_bulle(width: float) -> float:
	_ajuster_noms(width - 36.0)
	# Un texte à retour de ligne mesure sa hauteur à sa largeur ACTUELLE : on la pose tout de suite (sinon la largeur
	# du dernier essai de `_cadre_bureau` faussait la hauteur et les pilules débordaient sous la bulle).
	_bulle_texte.custom_minimum_size.x = width - 36.0
	_bulle_texte.size.x = width - 36.0
	# La taille minimale gardée en cache ne suit pas un simple changement de largeur : on l'invalide jusqu'à la bulle.
	_bulle_texte.update_minimum_size()
	_bulle_detail.custom_minimum_size.x = width - 36.0
	_bulle.size = Vector2(width, 0)
	_bulle.reset_size()
	var height := _bulle.get_combined_minimum_size().y
	_bulle.size = Vector2(width, height)
	return height

## Noms entiers dans la largeur `largeur` de la bulle : le corps des lignes « sortant → entrant » part de celui du texte
## et baisse pour les noms longs (13 px au moins), jamais de coupure.
func _ajuster_noms(largeur: float) -> void:
	if not is_instance_valid(_bulle_noms) or not _bulle_noms.visible: return
	var base := _bulle_texte.get_theme_font_size("font_size")
	for ligne in _bulle_noms.get_children():
		var case_ := ligne.get_child(0) as PanelContainer
		if case_ == null: continue
		var morceaux: Array = case_.get_child(0).get_children()
		var plus := ligne.get_node_or_null("GabiBureauNomsPlus") as Label
		var taille := base
		while taille > 13:
			var w := 16.0 + (C.BOLD.get_string_size(plus.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x + 20.0 if plus != null else 0.0)
			for m: Label in morceaux: w += C.BOLD.get_string_size(m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
			if w <= largeur: break
			taille -= 1
		for m: Control in morceaux + ([plus] if plus != null else []):
			if m.get_theme_font_size("font_size") != taille: m.add_theme_font_size_override("font_size", taille)
	# La taille minimale des conteneurs ne remonte qu'en différé : on l'invalide tout de suite jusqu'à la bulle, pour que la
	# hauteur mesurée (`_hauteur_bulle`) compte déjà les lignes des noms (sinon les pilules débordaient sous la bulle).
	for n: Control in _bulle_noms.find_children("*", "Control", true, false): n.update_minimum_size()
	var noeud: Node = _bulle_noms
	while noeud is Control:
		(noeud as Control).update_minimum_size()
		if noeud == _bulle: break
		noeud = noeud.get_parent()

## Bureau : cadre de la bulle ouverte à partir de la largeur `largeur`. Trop haute pour la place libre sous les commandes
## au-dessus de Gabi, elle s'élargit (moins de lignes) tant que la place à gauche du buste le permet ; puis elle se pose
## à côté de lui (`_place_bureau`).
func _cadre_bureau(largeur: float, y_min: float) -> Rect2:
	var width := largeur
	var height := _hauteur_bulle(width)
	var libre := _cadre_libre_bureau()
	var essai := width
	while height > libre.size.y and essai + 12.0 <= libre.size.x:
		essai += 12.0
		var h := _hauteur_bulle(essai)
		if h < height: width = essai; height = h
	height = _hauteur_bulle(width)
	return Rect2(_place_bureau(Vector2(width, height), y_min), Vector2(width, height))

## Contrôles du Bureau effacés pendant que Gabi parle (portraits et infirmerie du GROUPE, méta « gabi_efface » ; tuiles
## Saison, méta « gabi_efface_saison »).
var _effaces: Array = []

## Efface les contrôles marqués `meta` visibles ; vrai si au moins un s'est effacé.
func _effacer_groupe(meta: String = "gabi_efface") -> bool:
	var avant := _effaces.size()
	for n in app.find_children("*", "Control", true, false):
		var c := n as Control
		if c.visible and c.get_meta(meta, false) and c.is_visible_in_tree():
			c.visible = false
			_effaces.append(c)
	return _effaces.size() > avant

## Rend à l'écran tout ce que la bulle avait effacé (bulle fermée, écran quitté, nouvelle mise en place).
func _rendre_effaces() -> void:
	for c: Variant in _effaces:
		if is_instance_valid(c): (c as Control).visible = true
	_effaces.clear()

## Un contrôle effacé a disparu (page du Bureau reconstruite) : la bulle doit se replacer.
func _effaces_perimes() -> bool:
	return _effaces.any(func(c: Variant) -> bool: return not is_instance_valid(c))

## Écart entre une bulle du Bureau et le buste de Gabi : la place de la pointe.
const ECART_POINTE := 26.0

## Bureau : place libre à gauche du buste de Gabi, sous les commandes posées au-dessus de lui dans sa zone (tuiles
## Saison, « Mon carnet ») et à droite des commandes voisines (portraits des cadres), jusqu'au bas de l'application.
func _cadre_libre_bureau() -> Rect2:
	var buste := _bureau_figure.get_global_rect()
	var colonne := (_bureau_figure.get_parent() as Control).get_global_rect()
	var zones := _zones_bureau()
	var haut := colonne.position.y
	for z: Rect2 in zones:
		if z.end.y <= buste.position.y + 2.0 and z.end.y > colonne.position.y and z.end.x > colonne.position.x and z.position.x < buste.end.x:
			haut = maxf(haut, z.end.y)
	var bas := app.get_global_rect().end.y - 8.0
	var gauche := 8.0
	for z: Rect2 in zones:
		if z.end.x <= buste.position.x and z.end.y > haut and z.position.y < bas: gauche = maxf(gauche, z.end.x)
	return Rect2(gauche + 6.0, haut + 6.0, maxf(0.0, buste.position.x - ECART_POINTE - gauche - 6.0), maxf(0.0, bas - haut - 6.0))

## Tête de Gabi en pied au Bureau (coordonnées globales) : là où visent les pointes de ses bulles.
func _tete_bureau() -> Vector2:
	var buste := _bureau_figure.get_global_rect()
	return buste.position + Vector2(buste.size.x * 0.5, buste.size.y * 0.3)

## Bureau : place de la bulle ouverte à côté de Gabi en pied, jamais sur lui (pointe comprise) : à gauche du buste
## (à sa hauteur) ou juste au-dessus ; celle qui couvre le moins de commandes, puis la plus proche de sa tête.
## La page est pleine de commandes (DA du 19/11/2026) : quand aucune place n'est libre, la moins couvrante gagne.
func _place_bureau(taille: Vector2, y_min: float) -> Vector2:
	var buste := _bureau_figure.get_global_rect()
	var tete := _tete_bureau()
	var y_max := maxf(y_min, app.size.y - taille.y - 8.0)
	var x_max := maxf(8.0, app.size.x - taille.x - 8.0)
	var candidats: Array[Vector2] = []
	var x_gauche := buste.position.x - ECART_POINTE - taille.x
	if x_gauche >= 8.0:
		var yy := clampf(buste.position.y - taille.y, y_min, y_max)
		var fin := clampf(buste.end.y, y_min, y_max)
		while yy <= fin:
			candidats.append(Vector2(x_gauche, yy)); yy += 6.0
		candidats.append(Vector2(x_gauche, fin))
	var y_haut := buste.position.y - ECART_POINTE - taille.y
	if y_haut >= y_min:
		var xx := clampf(buste.position.x - taille.x * 0.5, 8.0, x_max)
		while xx <= x_max:
			candidats.append(Vector2(xx, y_haut)); xx += 8.0
	if candidats.is_empty(): return Vector2(clampf(x_gauche, 8.0, x_max), clampf(y_haut, y_min, y_max))
	var region := Rect2(candidats[0], taille)
	for c: Vector2 in candidats: region = region.merge(Rect2(c, taille))
	var zones: Array[Rect2] = []
	for z: Rect2 in _zones_bureau():
		if z.intersects(region): zones.append(z)
	# Juste sous chaque commande voisine (tuiles Saison) : la place libre la plus haute, au pixel près.
	if x_gauche >= 8.0:
		for z: Rect2 in zones: candidats.append(Vector2(x_gauche, clampf(z.end.y + 5.0, y_min, y_max)))
	var meilleur := candidats[0]
	var meilleure_aire := INF
	var meilleure_distance := INF
	for c: Vector2 in candidats:
		var cadre := Rect2(c, taille).grow(4.0)
		if cadre.intersects(buste): continue
		var aire := 0.0
		for z: Rect2 in zones: aire += _aire_commune(cadre, z)
		var distance := (c + taille / 2.0).distance_to(tete)
		if aire < meilleure_aire - 0.5 or (absf(aire - meilleure_aire) <= 0.5 and distance < meilleure_distance):
			meilleur = c; meilleure_aire = aire; meilleure_distance = distance
	return meilleur

## Commandes du Bureau à ne pas couvrir : celles de `_zones_interactives` et les lignes cliquables (courriers, tuiles).
func _zones_bureau() -> Array[Rect2]:
	var zones := _zones_interactives()
	for node in app.find_children("*", "Control", true, false):
		var c := node as Control
		if c.mouse_filter != Control.MOUSE_FILTER_STOP or c.gui_input.get_connections().is_empty() or not c.is_visible_in_tree(): continue
		if c == _bulle or _bulle.is_ancestor_of(c) or c == _bureau_figure or is_ancestor_of(c): continue
		var r := c.get_global_rect()
		if r.size.x > 4.0 and r.size.y > 4.0: zones.append(r)
	return zones

## Contrôles interactifs visibles sous la bulle (hors bulle et hors Gabi) : zones à ne pas recouvrir.
func _zones_interactives() -> Array[Rect2]:
	var zones: Array[Rect2] = []
	var pile: Array[Node] = [app]
	while not pile.is_empty():
		var node: Node = pile.pop_back()
		if node == _bulle: continue
		if node is Control:
			var c := node as Control
			if not c.visible: continue
			var interactif := (c is BaseButton or c is LineEdit or c is TextEdit or c is Range) and c.mouse_filter != Control.MOUSE_FILTER_IGNORE
			if interactif and c.is_visible_in_tree():
				var r := c.get_global_rect()
				if r.size.x > 4.0 and r.size.y > 4.0 and not (is_instance_valid(_bandeau) and _bandeau.is_ancestor_of(c)) and not (is_instance_valid(_bureau_figure) and (_bureau_figure == c or _bureau_figure.is_ancestor_of(c))):
					zones.append(r)
		for child in node.get_children(): pile.append(child)
	return zones

static func _aire_commune(a: Rect2, b: Rect2) -> float:
	var r := a.intersection(b)
	return r.size.x * r.size.y if r.size.x > 0.0 and r.size.y > 0.0 else 0.0

## Position la plus proche de `voulue` où la bulle (taille `taille`) ne recouvre aucun contrôle interactif ;
## à défaut, celle qui en recouvre le moins. Le haut est borné par `y_min` (sous la barre du haut).
## Coût borné : les rectangles sont calculés une fois, les candidats sont dédoublonnés et plafonnés
## (les plus proches de `voulue`), et chaque test s'arrête au premier recouvrement (écran Effectif : 296 contrôles).
func _position_libre(voulue: Vector2, taille: Vector2, y_min: float, en_plus: Array[Rect2] = []) -> Vector2:
	var zones := _zones_interactives()
	zones.append_array(en_plus)
	if zones.is_empty(): return voulue
	var marge := 4.0
	if not _recouvre(Rect2(voulue, taille).grow(marge), zones): return voulue
	var x_max := maxf(8.0, app.size.x - taille.x - 8.0)
	var y_max := maxf(y_min, app.size.y - taille.y - 8.0)
	var xs := {}
	var ys := {}
	for cx: float in [voulue.x, 8.0, app.size.x - taille.x - 8.0]: xs[roundi(clampf(cx, 8.0, x_max))] = true
	ys[roundi(clampf(voulue.y, y_min, y_max))] = true
	for z: Rect2 in zones:
		xs[roundi(clampf(z.end.x + 8.0, 8.0, x_max))] = true
		xs[roundi(clampf(z.position.x - taille.x - 8.0, 8.0, x_max))] = true
		ys[roundi(clampf(z.end.y + 8.0, y_min, y_max))] = true
		ys[roundi(clampf(z.position.y - taille.y - 8.0, y_min, y_max))] = true
	var cxs := _plus_proches(xs.keys(), voulue.x, PLAFOND_CANDIDATS)
	var cys := _plus_proches(ys.keys(), voulue.y, PLAFOND_CANDIDATS)
	var meilleur := voulue
	var meilleure_distance := INF
	for cy: float in cys:
		for cx: float in cxs:
			var p := Vector2(cx, cy)
			var distance := p.distance_to(voulue)
			if distance >= meilleure_distance: continue
			if not _recouvre(Rect2(p, taille).grow(marge), zones):
				meilleur = p; meilleure_distance = distance
	if meilleure_distance < INF: return meilleur
	# Aucune place libre : le candidat qui recouvre le moins (jeu réduit, cas rare).
	# Les actions principales de l'écran (ACTIONS_ECRAN) restent découvertes tant qu'une autre place existe.
	var actions: Array[Rect2] = []
	for nom: String in ACTIONS_ECRAN:
		var action := app.find_child(nom, true, false) as Control
		if action != null and action.is_visible_in_tree(): actions.append(action.get_global_rect())
	var meilleur_aire := INF
	var proches_x := cxs.slice(0, 12)
	var proches_y := cys.slice(0, 12)
	for cy: float in proches_y:
		for cx: float in proches_x:
			var p := Vector2(cx, cy)
			var cadre := Rect2(p, taille).grow(marge)
			var aire := 0.0
			for z: Rect2 in zones: aire += _aire_commune(cadre, z)
			for z: Rect2 in actions: aire += _aire_commune(cadre, z) * 1000.0
			var distance := p.distance_to(voulue)
			if aire < meilleur_aire - 0.5 or (absf(aire - meilleur_aire) <= 0.5 and distance < meilleure_distance):
				meilleur = p; meilleur_aire = aire; meilleure_distance = distance
	return meilleur

static func _recouvre(cadre: Rect2, zones: Array[Rect2]) -> bool:
	for z: Rect2 in zones:
		if cadre.intersects(z): return true
	return false

## Les `n` valeurs les plus proches de `cible`, de la plus proche à la plus éloignée.
static func _plus_proches(valeurs: Array, cible: float, n: int) -> Array[float]:
	var tri: Array = valeurs.duplicate()
	tri.sort_custom(func(a, b): return absf(float(a) - cible) < absf(float(b) - cible))
	var sortie: Array[float] = []
	for v in tri.slice(0, n): sortie.append(float(v))
	return sortie

## Panneau du carnet : panneau de la charte (rayon 18 à 1920, sans bordure, ombre 4 px noir 50 %).
class Carnet extends Control:
	var pointe_x := 0.0
	var _fond := Charte.style_panneau(Charte.PANNEAU, 18, 0)
	func _draw() -> void:
		var rayon := maxi(6, C.px(24))
		_fond.set_corner_radius_all(rayon)
		_fond.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED: queue_redraw()

## Ombre au sol sous les pieds de Gabi.
class Sol extends Control:
	func _draw() -> void:
		var center := size / 2.0
		for i in 5:
			var k := 1.0 - i * 0.18
			draw_set_transform(center, 0.0, Vector2(1.0, size.y / maxf(1.0, size.x)))
			draw_circle(Vector2.ZERO, size.x * 0.5 * k, Color(0, 0, 0, 0.09))
		draw_set_transform(Vector2.ZERO)

## Bulle du bandeau : panneau de la charte (sans cerclage) et une seule pointe vers le visage de Gabi (en haut).
class Bulle extends PanelContainer:
	var pointe_x := 40.0
	## Au Bureau (visage du bandeau masqué), la bulle sort à côté de Gabi en pied : sa pointe vise sa tête (`cible`,
	## en coordonnées locales ; INF : pointe vers le visage du bandeau, en haut).
	var cible := Vector2.INF
	## Posée loin du visage (bas de la lettre d'arrivée) : pas de pointe, elle ne désignerait rien.
	var sans_pointe := false
	## Pointe [base, bout, base] en coordonnées locales (la même que celle peinte).
	func pointe() -> PackedVector2Array:
		var style := get_theme_stylebox("panel") as StyleBoxFlat
		var rayon := float(style.corner_radius_top_left) if style != null else 18.0
		if cible.is_finite(): return Pointe.vers(size, cible, rayon)
		var w := 16.0
		# La base de la pointe reste hors de l'arrondi (rayon 18) : bulle et pointe ne font qu'une forme.
		var marge := rayon + w
		var x := clampf(pointe_x, marge, maxf(marge, size.x - marge))
		return PackedVector2Array([Vector2(x - w, 2), Vector2(x, -20), Vector2(x + w, 2)])
	func _draw() -> void:
		var style := get_theme_stylebox("panel") as StyleBoxFlat
		if style == null or sans_pointe: return
		draw_colored_polygon(pointe(), style.bg_color)

## Bulle fixe du conseil au Bureau : même pointe que la bulle ouverte, vers la tête de Gabi (`cible`, locale).
class BulleFixe extends Panel:
	var cible := Vector2.INF
	func pointe() -> PackedVector2Array:
		var style := get_theme_stylebox("panel") as StyleBoxFlat
		if not cible.is_finite() or style == null: return PackedVector2Array()
		return Pointe.vers(size, cible, float(style.corner_radius_top_left))
	func _draw() -> void:
		var style := get_theme_stylebox("panel") as StyleBoxFlat
		var p := pointe()
		if style != null and p.size() == 3: draw_colored_polygon(p, style.bg_color)

## Pointe de bulle de BD vers un point (coordonnées locales de la bulle) : base sur le côté que la direction vers la cible
## traverse, hors des arrondis ; bout à 24 px au plus du bord, dans la direction de la cible.
class Pointe:
	static func vers(taille: Vector2, cible: Vector2, rayon: float) -> PackedVector2Array:
		var w := 14.0
		var marge := rayon + w
		var d := cible - taille / 2.0
		var base: Vector2
		var axe: Vector2
		var normale: Vector2
		if absf(d.x) / maxf(1.0, taille.x) >= absf(d.y) / maxf(1.0, taille.y):
			base = Vector2(taille.x - 2.0 if d.x > 0.0 else 2.0, clampf(cible.y, marge, maxf(marge, taille.y - marge)))
			axe = Vector2(0, 1); normale = Vector2(signf(d.x) if d.x != 0.0 else 1.0, 0)
		else:
			base = Vector2(clampf(cible.x, marge, maxf(marge, taille.x - marge)), taille.y - 2.0 if d.y > 0.0 else 2.0)
			axe = Vector2(1, 0); normale = Vector2(0, signf(d.y) if d.y != 0.0 else 1.0)
		var direction := (cible - base).normalized()
		# La pointe sort toujours de la bulle, même quand la cible est presque dans l'axe du bord.
		if direction.dot(normale) < 0.4: direction = (direction + normale * 0.6).normalized()
		var longueur := clampf(base.distance_to(cible) - 4.0, 12.0, 24.0)
		return PackedVector2Array([base - axe * w, base + direction * longueur, base + axe * w])
