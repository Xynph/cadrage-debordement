extends Node
## Consignes en un clic pendant le match : bouton « Express » de la bande des commandes et sa petite liste (choix de Léo
## du 07/12/2026). Quatre intentions règlent d'un coup plusieurs consignes en direct du moteur (commande
## `set_consignes {axe, valeur}`, aucune commande nouvelle). Un clic applique tout de suite. Une seule à la fois : en
## choisir une autre rend d'abord les réglages d'avant, recliquer sur l'allumée les rend aussi ; un réglage changé à la
## main entre-temps n'est jamais écrasé par ces réglages d'avant. La pastille allumée se déduit des valeurs demandées
## (en carrière Monde elles attendent le prochain arrêt de jeu : « ⧗ »). Le moteur ne prend qu'une décision à la fois :
## les commandes partent une par une en demandes discrètes (`send_discret`) : le jeu n'est jamais occupé, la bande ne
## se grise pas, aucune action du joueur n'est refusée ; le dernier clic « Express » gagne, et un réglage fait à la main
## pendant l'envoi aussi. Les réglages d'avant sont oubliés à chaque nouveau match.
const Charte = preload("res://ui/charte.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const MenuJoueur = preload("res://ui/contextual/match_menu_joueur.gd")
const Pilotage = preload("res://ui/contextual/match_consignes.gd")
const Fenetre = preload("res://ui/contextual/match_consignes_fenetre.gd")
const Banc = preload("res://ui/contextual/match_banc_fm.gd")
const PAL: Dictionary = MenuJoueur.PAL

const NOM := "MatchExpress"
## Clé de la mémoire de séance : {match, minute, id, avant, aEnvoyer, envois, enRoute, manuel}.
const MEMOIRE := "match_express"

## [id, libellé, icône, couleur, réglages {axe: cran}].
const CONSIGNES := [
	["bonus", "Chercher le bonus", "tout", Charte.INTENSIF,
		{"finDeMatch": "tout", "rythme": "rapide", "relance": "relancer", "piedJeu": "moins", "maul": "souvent", "penalites": "touch"}],
	["points", "Prendre les points", "cible", Charte.CONDITION, {"penalites": "points", "discipline": "stricte"}],
	["camp", "Sortir de notre camp", "pied", Charte.MORAL,
		{"piedJeu": "plus", "relance": "degager", "touche": "sure", "coupsEnvoi": "longs"}],
	["ballon", "Garder le ballon", "main", Charte.CONFIANCE,
		{"piedJeu": "moins", "rythme": "lent", "rucks": "prudente", "touche": "sure", "melee": "vite"}],
]

var between: Control
## Bouton « Express » de la bande des commandes.
var bouton: Button
var _calque: Control
var _liste: PanelContainer
## id → ligne de la liste ouverte.
var _lignes := {}
var _cle := ""
## Habillage « lien » d'origine du bouton, rendu quand la liste se ferme.
var _styles := {}
var _teintes := {}
const ETATS := ["normal", "hover", "pressed", "hover_pressed", "focus"]
const ENCRES := ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]
## Dernier modèle du jeu vu : l'état est relu à chaque réponse du moteur, temps fort 3D compris.
var _modele_vu: Variant

## Pose le bouton dans la bande des commandes, juste avant « Cris ».
static func poser(hote: Control, barre: Control) -> Node:
	var ancien := hote.get_node_or_null(NOM)
	if ancien != null:
		var vieux: Variant = ancien.get("_calque")
		if vieux is Node and is_instance_valid(vieux): (vieux as Node).queue_free()
		hote.remove_child(ancien)
		ancien.queue_free()
	var express := new()
	express.name = NOM
	express.between = hote
	hote.add_child(express)
	var b: Button = hote._lien("Express", express.basculer_liste, "MatchExpressBouton")
	b.add_theme_font_size_override("font_size", hote.fpx(22 * float(hote.get_script().get_script_constant_map().get("BARRE_HAUT", 1.28))))
	b.add_theme_constant_override("icon_max_width", hote.px(24))
	b.add_theme_constant_override("h_separation", hote.px(5))
	for etat: String in ETATS:
		if b.has_theme_stylebox_override(etat): express._styles[etat] = b.get_theme_stylebox(etat)
	for k: String in ENCRES:
		if b.has_theme_color_override(k): express._teintes[k] = b.get_theme_color(k)
	# Un bouton de plus : la bande se resserre un peu pour que l'état du jeu garde sa place.
	barre.add_theme_constant_override("separation", 9)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.visible = false
	# Le clic reste pris pendant une minute en route (envoi discret) : jamais grisé.
	b.set_meta("toujours_cliquable", true)
	express.bouton = b
	barre.add_child(b)
	var cris := barre.get_node_or_null("MatchBetweenShouts")
	if cris != null and not cris.is_queued_for_deletion(): barre.move_child(b, cris.get_index())
	express.rafraichir(true)
	# L'écran se reconstruit (taille, échelle) : la liste ouverte revient.
	if bool(hote.get_meta("express_menu", false)): express.call_deferred("ouvrir_liste")
	return express

func px(v: float) -> int: return between.px(v)

func _exit_tree() -> void:
	if is_instance_valid(_calque) and not between.is_ancestor_of(_calque): _calque.queue_free()

# ------------------------------------------------------------------ état

func _modele() -> Dictionary:
	var app: Object = between._app()
	var m: Variant = app.get("model") if app != null else null
	return m if m is Dictionary else {}

func _live() -> Dictionary:
	var l: Variant = _modele().get("live")
	return l if l is Dictionary else {}

func _pilotage() -> Dictionary:
	return Pilotage.pilotage(_live())

func disponible() -> bool:
	return not Pilotage.axes(_pilotage()).is_empty() and not bool(_live().get("finished", false))

## Mémoire de la rencontre en cours : elle survit à la mi-temps et à la reconstruction de l'écran ; autre rencontre
## (date, clubs) ou coup d'envoi redonné : repartie de zéro.
func _memoire() -> Dictionary:
	var vide := {"match": "", "minute": 0.0, "id": "", "avant": {}, "aEnvoyer": [], "envois": {}, "enRoute": "", "manuel": {}}
	var app: Object = between._app()
	var ui: Variant = app.get("management_ui") if app != null else null
	if not ui is Dictionary or _live().is_empty(): return vide
	var meta: Dictionary = _modele().get("meta", {}) if _modele().get("meta") is Dictionary else {}
	var equipes: Array = _live().get("teams", []) if _live().get("teams") is Array else []
	var cle := "%s|%s|%s|%s" % [meta.get("season"), meta.get("calendarToday"), meta.get("date"),
		",".join(equipes.map(func(e: Variant): return str((e as Dictionary).get("name", "")) if e is Dictionary else ""))]
	var minute := float(_live().get("minute", 0))
	var m: Variant = (ui as Dictionary).get(MEMOIRE)
	if not m is Dictionary or str((m as Dictionary).get("match", "")) != cle or (minute <= 0.0 and float((m as Dictionary).get("minute", 0.0)) > 0.0):
		m = vide
		m.match = cle
		ui[MEMOIRE] = m
	m.minute = maxf(minute, float(m.minute))
	return m

func _axe(id: String) -> Dictionary:
	for a: Variant in Pilotage.axes(_pilotage()):
		if a is Dictionary and str(a.get("id", "")) == id: return a
	return {}

## Cran demandé : envoi en route, sinon réglage à la main pas encore revenu du moteur, sinon file du prochain arrêt,
## sinon cran en place.
func demande(axe: String) -> String:
	var m := _memoire()
	if m.envois.has(axe): return str(m.envois[axe])
	var app: Object = between._app()
	if app != null and bool(app.get("waiting")):
		if m.manuel.has(axe): return str(m.manuel[axe])
	else: (m.manuel as Dictionary).clear()
	var attente := Fenetre.en_attente(_pilotage(), axe)
	return attente if not attente.is_empty() else Pilotage.cran(_pilotage(), _axe(axe))

func _definition(id: String) -> Array:
	for c: Array in CONSIGNES:
		if str(c[0]) == id: return c
	return []

## Réglages de cette consigne que le match propose.
func _reglages(id: String) -> Dictionary:
	var resultat := {}
	var def := _definition(id)
	if def.is_empty(): return resultat
	for axe: String in def[4]:
		if not _axe(axe).is_empty(): resultat[axe] = def[4][axe]
	return resultat

func _correspond(id: String) -> bool:
	var reglages := _reglages(id)
	for axe: String in reglages:
		if demande(axe) != str(reglages[axe]): return false
	return not reglages.is_empty()

## La consigne allumée ("" sinon) : celle choisie si ses valeurs sont toujours demandées, sinon la première qui l'est.
func allumee() -> String:
	var choisie := str(_memoire().id)
	if not choisie.is_empty() and _correspond(choisie): return choisie
	for c: Array in CONSIGNES:
		if _correspond(str(c[0])): return str(c[0])
	return ""

func _en_attente(id: String) -> bool:
	var envois: Dictionary = _memoire().envois
	for axe: String in _reglages(id):
		if envois.has(axe) or not Fenetre.en_attente(_pilotage(), axe).is_empty(): return true
	return false

# ------------------------------------------------------------------ clic et envoi

func choisir(id: String) -> void:
	if not disponible(): return
	var m := _memoire()
	var active := allumee()
	var cible := {}
	# Rendre les réglages d'avant la consigne choisie en dernier (ou l'allumée), seulement là où le sien est encore
	# demandé : un réglage changé à la main reste tel quel.
	var ancienne := str(m.id) if not str(m.id).is_empty() else active
	var reglages := _reglages(ancienne)
	var avant: Dictionary = m.avant
	for axe: String in reglages:
		if demande(axe) == str(reglages[axe]): cible[axe] = str(avant.get(axe, Fenetre.neutre(_axe(axe))))
	var voulus := _reglages(id)
	if active == id:
		# Les réglages d'avant étaient déjà ceux-là : recliquer l'éteint au cran neutre.
		if voulus.keys().all(func(axe: String): return str(cible.get(axe, demande(axe))) == str(voulus[axe])):
			for axe: String in voulus: cible[axe] = Fenetre.neutre(_axe(axe))
		m.id = ""
		m.avant = {}
	else:
		var d_avant := {}
		for axe: String in voulus: d_avant[axe] = str(cible.get(axe, demande(axe)))
		for axe: String in voulus: cible[axe] = str(voulus[axe])
		m.id = id
		m.avant = d_avant
	for axe: String in cible:
		# « Appliquer » du staff encore en route : le modèle ne dit pas encore ce qu'il change, tout est renvoyé.
		if demande(axe) == str(cible[axe]) and not _staff_en_route(): continue
		m.aEnvoyer = (m.aEnvoyer as Array).filter(func(e: Array): return str(e[0]) != axe)
		(m.aEnvoyer as Array).append([axe, str(cible[axe])])
		m.envois[axe] = str(cible[axe])
	_envoyer()
	rafraichir(true)

func _staff_en_route() -> bool:
	var app: Object = between._app()
	if not bool(app.get("waiting")): return false
	return str(app.get("last_command")) == "appliquer_staff" or str((app.get("queued_action") as Dictionary).get("command", "")) == "appliquer_staff"

## Une demande discrète à la fois : la suivante part à la réponse. Un ordre du joueur n'attend ainsi qu'elle.
func _envoyer() -> void:
	if _live().is_empty(): return
	var m := _memoire()
	if (m.aEnvoyer as Array).is_empty() and str(m.enRoute).is_empty(): return
	var app: Object = between._app()
	var pont: Object = app.get("bridge")
	if pont.discrets_en_route() > 0: return
	# Un ordre du joueur attend derrière la minute en cours : il part d'abord (l'ordre des clics est respecté).
	if not (app.get("queued_action") as Dictionary).is_empty(): return
	var repondu := str(m.enRoute)
	if not repondu.is_empty():
		m.enRoute = ""
		if not (m.aEnvoyer as Array).any(func(e: Array): return str(e[0]) == repondu): m.envois.erase(repondu)
	if not disponible() or bool(app.get("connection_error")):
		(m.aEnvoyer as Array).clear()
		(m.envois as Dictionary).clear()
	elif not (m.aEnvoyer as Array).is_empty():
		var suivant: Array = (m.aEnvoyer as Array).pop_front()
		if pont.send_discret(Pilotage.COMMANDE, Pilotage.charge(str(suivant[0]), str(suivant[1]))): m.enRoute = str(suivant[0])
		else:
			(m.aEnvoyer as Array).clear()
			(m.envois as Dictionary).clear()
	if not repondu.is_empty(): rafraichir(true)

## Ordre du joueur sur une consigne encore à envoyer : elle sort de l'envoi (appelé par la coque, avant son ordre).
static func action_du_joueur(m: Dictionary, command: String, payload: Dictionary) -> void:
	var axes: Array = []
	var valeur := ""
	match command:
		"set_consignes":
			axes = [str(payload.get("axe", ""))]
			valeur = str(payload.get("valeur", ""))
		"set_penalty_policy":
			axes = ["penalites"]
			valeur = str(payload.get("policy", ""))
		"appliquer_staff": axes = payload.get("axes") if payload.get("axes") is Array else (m.envois as Dictionary).keys()
		"file_arret":
			var change: Variant = payload.get("change")
			if change is Dictionary and str(change.get("type", "")) == "consigne":
				axes = [str(change.get("axe", ""))]
				valeur = str(change.get("valeur", ""))
	if axes.is_empty(): return
	m.aEnvoyer = (m.aEnvoyer as Array).filter(func(e: Array): return str(e[0]) not in axes)
	for axe: Variant in axes:
		(m.envois as Dictionary).erase(str(axe))
		if not valeur.is_empty(): m.manuel[str(axe)] = valeur

func _process(_delta: float) -> void:
	if not is_instance_valid(between) or not between.is_node_ready(): return
	_envoyer()
	if not is_same(_modele_vu, _modele()):
		_modele_vu = _modele()
		rafraichir()
	# Une fenêtre du direct (Équipe, menu du match, page, petite fenêtre) passe devant : la liste se retire.
	var couvert: Variant = between.get("couvert")
	if is_instance_valid(_liste) and couvert is Callable and bool((couvert as Callable).call()): fermer_liste()

# ------------------------------------------------------------------ dessin

## Appelé à chaque réponse du moteur et après chaque clic : seul un état qui change est redessiné.
func rafraichir(force: bool = false) -> void:
	if not is_instance_valid(bouton): return
	var visible := disponible()
	bouton.visible = visible
	if not visible:
		if is_instance_valid(_calque): fermer_liste()
		return
	var active := allumee()
	var attente := not active.is_empty() and _en_attente(active)
	var cle := JSON.stringify([active, attente, is_instance_valid(_liste)])
	if cle == _cle and not force: return
	_cle = cle
	for id: String in _lignes:
		if is_instance_valid(_lignes[id]): _habiller_ligne(_lignes[id], id, id == active, id == active and attente)
	_habiller_bouton(active, attente)

## Sablier (envoi ou arrêt de jeu attendu), à la couleur de la consigne.
static func _sablier(couleur: Color) -> Texture2D:
	return _svg('<path d="M6 3h12M6 21h12M7 3v3l5 6-5 6v3M17 3v3l-5 6 5 6v3" fill="none" stroke="#%s" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>' % couleur.to_html(false))

static func _svg(contenu: String) -> Texture2D:
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24">%s</svg>' % contenu)
	return ImageTexture.create_from_image(image)

## Bouton « Express » : l'icône de la consigne en cours (sablier tant qu'elle attend) ; la place de l'icône est toujours
## gardée, la bande ne bouge pas d'un état à l'autre. Fond éclairé et trait or tant que la liste est ouverte.
func _habiller_bouton(active: String, attente: bool) -> void:
	var ouvert := is_instance_valid(_liste)
	var def := _definition(active)
	bouton.icon = _svg("") if def.is_empty() else (_sablier(def[3]) if attente else Banc.icone_texture(str(def[2]), def[3]))
	bouton.set_meta("attente", attente)
	bouton.set_meta("ouvert", ouvert)
	bouton.set_meta("consigne", active)
	for etat: String in ETATS:
		if not ouvert:
			if _styles.has(etat): bouton.add_theme_stylebox_override(etat, _styles[etat])
			else: bouton.remove_theme_stylebox_override(etat)
			continue
		var st := StyleBoxFlat.new()
		st.bg_color = Charte.PANNEAU_3
		st.border_color = Charte.OR
		st.border_width_bottom = maxi(2, px(3))
		st.set_corner_radius_all(Charte.RAYON_PETIT)
		st.content_margin_left = 6
		st.content_margin_right = 6
		bouton.add_theme_stylebox_override(etat, st)
	for k: String in ENCRES:
		if ouvert: bouton.add_theme_color_override(k, Charte.OR)
		elif _teintes.has(k): bouton.add_theme_color_override(k, _teintes[k])
		else: bouton.remove_theme_color_override(k)
	# L'icône garde la couleur de sa consigne, quel que soit l'état du lien.
	for k: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		bouton.add_theme_color_override(k, Color.WHITE)
	# La largeur du bouton change : l'état du jeu se recale dans la place restante.
	if between.has_method("_ajuster_phase"): between.call_deferred("_ajuster_phase")

## Ligne de la liste : éteinte, icône à sa couleur ; allumée, aplat plein ; en attente, « ⧗ » et liseré.
func _habiller_ligne(ligne: Button, id: String, allume: bool, attente: bool) -> void:
	var def := _definition(id)
	var couleur: Color = def[3]
	ligne.text = str(def[1]) + (" ⧗" if attente else "")
	ligne.icon = Banc.icone_texture(str(def[2]), Charte.ENCRE if allume else couleur.lightened(0.2))
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var survol := etat in ["hover", "hover_pressed", "pressed"]
		var st := StyleBoxFlat.new()
		if allume: st.bg_color = couleur.lightened(0.1) if survol else couleur
		else: st.bg_color = PAL.case if survol else Color(0, 0, 0, 0)
		st.set_corner_radius_all(Charte.RAYON_PETIT)
		st.anti_aliasing = true
		if attente:
			st.border_color = Charte.IVOIRE
			st.set_border_width_all(maxi(2, px(2)))
		if etat == "focus":
			st.bg_color = Color(0, 0, 0, 0)
			st.border_color = Charte.OR
			st.set_border_width_all(2)
		st.content_margin_left = px(12)
		st.content_margin_right = px(12)
		st.content_margin_top = px(4)
		st.content_margin_bottom = px(4)
		ligne.add_theme_stylebox_override(etat, st)
	var encre: Color = Charte.ENCRE if allume else PAL.encre
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		ligne.add_theme_color_override(k, encre)
	for k: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		ligne.add_theme_color_override(k, Color.WHITE)
	ligne.set_meta("allume", allume)
	ligne.set_meta("attente", attente)

# ------------------------------------------------------------------ liste

func liste_ouverte() -> bool: return is_instance_valid(_liste)

func basculer_liste() -> void:
	if liste_ouverte(): fermer_liste()
	else: ouvrir_liste()

## La liste vit dans la vue du direct (comme le menu « Cris ») : elle s'ouvre aussi pendant un temps fort 3D.
func _hote_liste() -> Control:
	var n: Node = bouton
	while n != null:
		if n.name == "ContextualLiveMatch" and n is Control: return n
		n = n.get_parent()
	return between

func ouvrir_liste() -> void:
	if liste_ouverte() or not disponible() or not is_instance_valid(bouton): return
	# Une seule liste à la fois : le menu « Cris » se ferme.
	var banc := between.get_node_or_null(Banc.NOM)
	if banc != null and banc.menu_ouvert(): banc.fermer_menu()
	_calque = Control.new()
	_calque.name = "MatchExpressMenu"
	_calque.mouse_filter = Control.MOUSE_FILTER_STOP
	_calque.z_index = 60
	_calque.gui_input.connect(func(e: InputEvent):
		var clic := e as InputEventMouseButton
		if clic != null and clic.pressed: fermer_liste())
	_hote_liste().add_child(_calque)
	_calque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	PetiteFenetre.enregistrer(_calque, fermer_liste)
	between.set_meta("express_menu", true)
	_liste = PanelContainer.new()
	_liste.name = "MatchExpressListe"
	_liste.add_theme_stylebox_override("panel", MenuJoueur.style_ardoise(px(12)))
	_liste.mouse_filter = Control.MOUSE_FILTER_STOP
	_calque.add_child(_liste)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", px(4))
	_liste.add_child(col)
	var tete := HBoxContainer.new()
	col.add_child(tete)
	var titre: Label = between._texte("EXPRESS", 20, PAL.encre2, false, true)
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(titre)
	var fermer := Button.new()
	fermer.name = "MatchExpressFermer"
	fermer.flat = true
	fermer.text = "✕"
	fermer.accessibility_name = "Fermer"
	fermer.focus_mode = Control.FOCUS_ALL
	fermer.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	fermer.add_theme_font_size_override("font_size", between.fpx(22))
	fermer.add_theme_color_override("font_color", PAL.encre2)
	fermer.add_theme_color_override("font_hover_color", PAL.encre)
	fermer.set_meta("contextual_enabled", true)
	fermer.set_meta("toujours_cliquable", true)
	fermer.pressed.connect(fermer_liste)
	tete.add_child(fermer)
	for c: Array in CONSIGNES:
		var ligne := Button.new()
		ligne.name = "MatchExpress_" + str(c[0])
		ligne.focus_mode = Control.FOCUS_ALL
		ligne.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		ligne.set_meta("contextual_enabled", true)
		ligne.set_meta("toujours_cliquable", true)
		ligne.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ligne.custom_minimum_size = Vector2(px(300), maxi(26, px(48)))
		ligne.add_theme_font_override("font", Charte.TITRE_EXTRA)
		ligne.add_theme_font_size_override("font_size", between.fpx(21))
		ligne.add_theme_constant_override("icon_max_width", maxi(14, px(26)))
		ligne.add_theme_constant_override("h_separation", px(8))
		ligne.pressed.connect(choisir.bind(str(c[0])))
		_lignes[str(c[0])] = ligne
		col.add_child(ligne)
	rafraichir(true)
	_liste.visible = false
	_placer_liste()

## Juste au-dessus du bouton, ou dessous quand le haut de l'écran manque de place (bande des commandes).
func _placer_liste(essais: int = 0) -> void:
	if not is_instance_valid(_liste) or not is_inside_tree(): return
	var r := bouton.get_global_rect()
	if r.size.x <= 0.0 and essais < 12:
		get_tree().process_frame.connect(_placer_liste.bind(essais + 1), CONNECT_ONE_SHOT)
		return
	_liste.size = _liste.get_combined_minimum_size()
	var ecran := between.get_viewport_rect().size
	var haut := r.position.y - px(6) - _liste.size.y
	var pos := Vector2(r.position.x, haut if haut >= px(8) else r.end.y + px(6))
	pos.x = clampf(pos.x, px(16), maxf(px(16), ecran.x - _liste.size.x - px(16)))
	_liste.position = pos - _calque.get_global_rect().position
	_liste.visible = true
	if essais < 2: get_tree().process_frame.connect(_placer_liste.bind(essais + 1), CONNECT_ONE_SHOT)

func fermer_liste() -> void:
	if not is_instance_valid(_calque) and not is_instance_valid(_liste): return
	between.set_meta("express_menu", false)
	if is_instance_valid(_calque): _calque.queue_free()
	_calque = null
	_liste = null
	_lignes.clear()
	rafraichir(true)
