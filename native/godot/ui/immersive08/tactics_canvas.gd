extends RefCounted
## Écran Composition (route « Composition », chapitre Tactique) — maquette A « la feuille, comme FM » choisie par Léo le
## 07/12/2026 : terrain vertical à gauche (tactics_vertical.gd, niveau en grand sur les maillots), à droite UNE liste
## titulaires / remplaçants / hors groupe (tactics_liste.gd) dont les onglets montrent le face-à-face (tactics_impact.gd),
## les doublures avec les candidats du poste (tactics_candidats.gd) et la première ligne. En-tête visuel
## (tactics_entete.gd : pastilles de la feuille, actions, bandeau du match). Jamais de petite fenêtre : les choix annexes
## sont des sous-pages (tactics_sous_pages.gd). L'interface n'écrit jamais l'état du jeu : commandes du moteur seulement.
## Exemple : page dédiée de la coque, `TacticsCanvas.build(app, canvas)`.
const FocusLater := preload("res://ui/focus_later.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Poste = preload("res://ui/immersive08/tactics_poste.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Impact = preload("res://ui/immersive08/tactics_impact.gd")
const Candidats = preload("res://ui/immersive08/tactics_candidats.gd")
const SousPages = preload("res://ui/immersive08/tactics_sous_pages.gd")
const Vertical = preload("res://ui/immersive08/tactics_vertical.gd")
const Liste = preload("res://ui/immersive08/tactics_liste.gd")
const Roles = preload("res://ui/immersive08/tactics_roles.gd")
const Cover = preload("res://ui/lineup_cover.gd")
const Espoir = preload("res://ui/espoir_appel.gd")
const PersonName = preload("res://ui/person_name.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Aide = preload("res://ui/immersive08/tactics_aide.gd")
const Rebours = preload("res://ui/rebours_match.gd")
const Entete = preload("res://ui/immersive08/tactics_entete.gd")
const Onglets = preload("res://ui/immersive08/tactics_onglets.gd")
const Finisseurs = preload("res://ui/immersive08/tactics_finisseurs.gd")
## Hauteur du gabarit (unités) ; largeur 2248 comme toutes les pages de la coque.
const HAUTEUR := 1305.0
## Composition en petite fenêtre (1280 × 720) : un peu plus courte, la page ne défile pas (seule la liste défile).
const HAUTEUR_COMPACTE := 1270.0

## Page : Ctrl+Entrée valide la feuille depuis n'importe quel poste.
class PageComposition extends Control:
	func _input(event: InputEvent) -> void:
		var touche := event as InputEventKey
		if touche == null or not touche.pressed or touche.echo or not touche.ctrl_pressed: return
		if touche.keycode not in [KEY_ENTER, KEY_KP_ENTER] or not is_visible_in_tree(): return
		var bouton := find_child("TacticsValidate", true, false) as Button
		var vue := get_viewport()
		vue.set_input_as_handled()
		# Valider change d'écran (cette page quitte l'arbre) : différé pour finir le traitement de la touche d'abord.
		if bouton != null and not bouton.disabled: bouton.pressed.emit.call_deferred()

static func hauteur(app: Control) -> float:
	var composition := Selection.nation(app) or (SousPages.actuelle(app).is_empty() and Onglets.actuel(app) == 0)
	# Finisseurs, les tireurs et la rotation tiennent aussi sans défilement en petite fenêtre.
	return HAUTEUR_COMPACTE if (composition or Onglets.actuel(app) == 5 or SousPages.actuelle(app) in ["roles", "rotation"]) and C.dense() else HAUTEUR

static func build(app: Control, canvas: Control = null) -> Control:
	var page := PageComposition.new()
	page.name = "ImmersiveTactics"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := hauteur(app)
	page.custom_minimum_size = Vector2(2248, h) * C.density
	if canvas != null:
		canvas.add_child(page)
		canvas.custom_minimum_size.y = maxf(canvas.custom_minimum_size.y, h * C.density)
		D.place(page, Rect2(0, 0, 2248, h))
	app.selected_slot = clampi(int(app.selected_slot), 0, 22)
	# Première ouverture sous le budget de 250 ms (tests/godot-portraits-prechauffage.gd) : la feuille et l'effectif sont
	# indexés une fois pour toute la construction ; chaque fond naît avec le rayon de la charte (§3), sans passe après coup.
	Selection.lecture_debut(app.model)
	var construite := _construire(app, page)
	Selection.lecture_fin()
	return construite

static func _construire(app: Control, page: Control) -> Control:
	var etat := Selection.state(app)
	var pris: Variant = etat.get("pris")
	if pris is Dictionary and Selection.payload(app, str(pris.get("player_id", "")), int(pris.get("source", -1))) == null: etat.erase("pris")
	# Feuille de match de la sélection (tactics_nation.gd) : même écran, sans sous-pages ni onglets du club.
	var nation := Selection.nation(app)
	var sous: String = "" if nation else SousPages.actuelle(app)
	if not sous.is_empty():
		SousPages.build(app, page, sous)
		return page
	# Onglets Consignes, Phases arrêtées, Entraînement : même page, même en-tête (tactics_onglets.gd).
	var onglet := 0 if nation else Onglets.actuel(app)
	if onglet != 0:
		Onglets.build(app, page, onglet)
		_onglets(app, page)
		return page
	var choisir_cb := func(slot: int): choisir(app, slot)
	var clavier_cb := func(event: InputEvent, slot: int, carte: Control): clavier(app, event, slot, carte)
	if nation: app.tactics_nation.entete(app, page, {"choisir": func(slot: int): montrer_candidats(app, slot), "corriger": _place_a_corriger(app)})
	else:
		_entete(app, page)
		_onglets(app, page)
	# Sélection : ni avis du staff du club ni échanges de quotas (Bleus).
	var avis: Dictionary = {} if nation else Impact.avis(app)
	var bleus: Dictionary = {} if nation else _bleus_marques(app)
	var premiere := Selection.premiere_ligne(app.model)
	var bas := hauteur(app) - 4.0
	Vertical.build(app, page, choisir_cb, clavier_cb, avis, bleus, bas)
	Aide.echelle(app, page, 270.0, 770.0, Vertical.BANDEAU.position.y + 30.0)
	Aide.choix(app, page, Rect2(Vertical.TERRAIN.position, Vector2(Vertical.TERRAIN.size.x, bas - Vertical.TERRAIN.position.y)), func(slot: int): montrer_candidats(app, slot))
	# Feuille de la sélection : ses deux réglages de feuille et « Vider la feuille » sur la ligne des onglets.
	if nation: app.tactics_nation.panneau(app, page, Rect2(1148, 132, 1100, 44))
	Liste.build(app, page, bas, {"choisir": choisir_cb, "clavier": clavier_cb, "candidats": func(slot: int): montrer_candidats(app, slot),
		"avis": avis, "bleus": bleus, "premiere": premiere, "adversaire": "" if nation else _adversaire(app)})
	_restore_focus.call_deferred(app)
	return page

static func _adversaire(app: Control) -> String:
	var match_ := Rebours.rencontre(app.model)
	if match_.is_empty(): return ""
	var club_id: Variant = app.model.get("club", {}).get("id")
	var autre: Dictionary = match_.get("away", {}) if match_.get("home", {}).get("id") == club_id else match_.get("home", {})
	return G.club_name(autre)

## En-tête visuel (tactics_entete.gd) : titre, pastilles de la feuille, actions, bandeau du match.
static func _entete(app: Control, page: Control) -> void:
	Entete.build(app, page, {"choisir": func(slot: int): montrer_candidats(app, slot), "valider": func(): validate(app), "corriger": _place_a_corriger(app)})

## Première place à corriger : vide, sinon tenue par un joueur que le moteur n'y accepte plus ; -1 sinon.
static func _place_a_corriger(app: Control) -> int:
	for index in 23:
		if Selection.slot(app.model, index).get("playerId") == null: return index
	for index in 23:
		var id: Variant = Selection.slot(app.model, index).get("playerId")
		if id != null and str(id) not in Selection.slot(app.model, index).get("eligibleIds", []): return index
	return -1

## « COMPOSITION → » pressé depuis la composition : candidats de la première place à corriger, sinon la ligne de validité.
static func montrer_la_place(app: Control) -> void:
	var place := _place_a_corriger(app)
	if place >= 0:
		montrer_candidats(app, place)
		return
	var corriger := app.root_content.find_child("TacticsCorriger", true, false) as Control
	if corriger != null:
		FocusLater.grab(corriger)
		return
	# Feuille complète mais pas validée : « Valider la feuille » s'allume (jamais validée à la place du joueur).
	var valider := app.root_content.find_child("TacticsValidate", true, false) as BaseButton
	if valider != null and valider.is_visible_in_tree() and not valider.disabled:
		load("res://ui/signe_decision.gd").signaler(app, valider, "TacticsValidate")

## Onglets du chapitre Tactique et pastilles Plan / Défense (→ Consignes).
static func _onglets(app: Control, page: Control) -> void:
	var onglets := [[0, "Composition"], [1, "Consignes"], [2, "Phases arrêtées"], [4, "Entraînement"]]
	if Finisseurs.disponible(app): onglets.insert(3, [5, "Finisseurs"])
	var x := 0.0
	for onglet: Array in onglets:
		var index: int = onglet[0]
		var largeur := C.DISPLAY.get_string_size(str(onglet[1]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(20))).x / C.density + 40
		_onglet(app, page, Rect2(x, 132, largeur, 44), str(onglet[1]), index)
		x += largeur + 6
	var fin_alertes := Onglets.alertes(app, page, x + 24, 137)
	D.line(page, Vector2(0, 176), Vector2(2248, 176), Charte.FILET)
	# Finisseurs : les trois plans prennent la place des pastilles Plan et Défense.
	if Onglets.actuel(app) == 5:
		Finisseurs.plans(app, page)
		return
	var tactique: Dictionary = app.model.get("tactics", {})
	Entete.plan(app, page, _libelle(tactique.get("attacks", []), tactique.get("attack")), _libelle(tactique.get("defenses", []), tactique.get("defense")), fin_alertes if Onglets.actuel(app) == 0 else -1.0)

static func _libelle(options: Variant, id: Variant) -> String:
	if options is Array:
		for option: Variant in options:
			if option is Dictionary and option.get("id") == id: return str(option.get("label", id))
	return str(id) if id != null else "—"

static func _onglet(app: Control, page: Control, zone: Rect2, texte: String, index: int) -> void:
	pilule(page, zone, texte, "TacticsTab" + str(index), index == Onglets.actuel(app), func(): _ouvrir_onglet(app, index))

## Onglet en pilule de la ligne des onglets (aussi ceux de Sélections sur la feuille de la sélection, tactics_nation.gd).
static func pilule(page: Control, zone: Rect2, texte: String, nom: String, choisi: bool, action: Callable) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.text = texte.to_upper()
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.add_theme_font_override("font", C.DISPLAY)
	bouton.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(20)))
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		bouton.add_theme_color_override(etat, Charte.PANNEAU if choisi else Charte.IVOIRE_2)
	# Onglet de la charte §7.1 : pilule ; actif = aplat crème, texte `PANNEAU` ; survol `PANNEAU_2`.
	var fond := C.box(Charte.IVOIRE if choisi else Color.TRANSPARENT, Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
	for etat in ["normal", "pressed", "hover_pressed"]: bouton.add_theme_stylebox_override(etat, fond)
	bouton.add_theme_stylebox_override("hover", fond if choisi else C.box(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_PILULE, 0))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 0)
	focus.set_border_width_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.pressed.connect(action)
	page.add_child(bouton)
	D.place(bouton, zone)
	return bouton

## Onglets de la même page (tactics_onglets.gd) ; Composition déjà ouverte : focus sur les candidats du poste choisi.
static func _ouvrir_onglet(app: Control, index: int) -> void:
	if index == 0 and Onglets.actuel(app) == 0:
		montrer_candidats(app, app.selected_slot, true)
		return
	Onglets.choisir_onglet(app, index)

static func _bleus_marques(app: Control) -> Dictionary:
	var marques := {}
	var bleus: Dictionary = app.SquadViews.bleus_resume(app)
	for e: Dictionary in bleus.get("echanges", []): marques[int(e.slot)] = true
	return marques

## Choisir une place (maillot, ligne de la liste) : elle est marquée sur le terrain et dans la liste. Un second appui
## sur la place déjà choisie ouvre ses candidats, focus sur le premier (clavier : Entrée puis ↑ ↓).
static func choisir(app: Control, index: int) -> void:
	var etat := Selection.state(app)
	var vue := Liste.vue(app)
	# Un clic sur une place d'une feuille vide : le manager compose lui-même. Place à revoir : ses candidats tout de suite.
	if Aide.choix_visible(app): Aide.je_compose(app)
	if Selection.a_remplacer(app.model, index) and not (app.selected_slot == index and vue == "doublures"):
		montrer_candidats(app, index)
		return
	if app.selected_slot == index:
		if app.root_content.find_child("TacticsCandidateRows", true, false) != null:
			_focus_candidat(app)
			return
		if vue == "feuille":
			montrer_candidats(app, index, true)
			return
	app.selected_slot = index
	if vue in ["face", "premiere"]: etat.vue = "feuille"
	etat.message = ""
	etat.scroll = 0
	etat.defiler = true
	etat.focus = "LineupSlot%02d" % (index + 1)
	app._render()
	_restore_focus(app)

## Candidats d'une place (onglet Doublures) : doublure, pastille de l'en-tête, avis du staff, « Candidats → ».
static func montrer_candidats(app: Control, index: int, au_clavier: bool = false) -> void:
	var etat := Selection.state(app)
	app.selected_slot = index
	etat.vue = "doublures"
	etat.message = ""
	etat.scroll = 0
	etat.focus = "" if au_clavier else "LineupSlot%02d" % (index + 1)
	app._render()
	if au_clavier: _focus_candidat(app)
	else: _restore_focus(app)

static func _focus_candidat(app: Control) -> void:
	var lignes: Node = app.root_content.find_child("TacticsCandidateRows", true, false)
	if lignes == null: return
	for ligne in lignes.get_children():
		if ligne is Button:
			FocusLater.grab(ligne)
			return

## Clavier sur une place (terrain ou banc) : Espace prend puis pose (échange), Échap annule, Suppr libère (confirmation),
## Maj+Entrée ouvre la fiche, I montre la mini-fiche. Alternative complète au glisser-déposer (K6).
static func clavier(app: Control, event: InputEvent, slot: int, carte: Control) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed or touche.echo or touche.alt_pressed or touche.meta_pressed or touche.ctrl_pressed: return
	var etat := Selection.state(app)
	var pris: Dictionary = etat.get("pris", {}) if etat.get("pris") is Dictionary else {}
	var person := Selection.occupant(app.model, slot)
	var id := str(person.get("id", ""))
	match touche.keycode:
		KEY_SPACE:
			if touche.shift_pressed: return
			carte.accept_event()
			if pris.is_empty():
				if person.is_empty():
					_annoncer(app, "Poste n° %d vide : rien à prendre." % (slot + 1), carte)
					return
				if Selection.payload(app, id, slot) == null:
					_annoncer(app, "La feuille ne se modifie pas maintenant.", carte)
					return
				etat.pris = {"player_id":id, "source":slot}
				_annoncer(app, "%s (n° %d) pris : flèches vers sa nouvelle place, puis Espace pour poser. Échap annule." % [str(person.get("name", "")), slot + 1], carte, true)
				return
			etat.erase("pris")
			if int(pris.get("source", -1)) == slot:
				_annoncer(app, "Déplacement annulé.", carte, true)
				return
			var payload: Variant = Selection.payload(app, str(pris.get("player_id", "")), int(pris.get("source", -1)))
			if Selection.can_drop(app, payload, slot):
				var nom := str(Selection.player(app.model, str(pris.get("player_id", ""))).get("name", ""))
				etat.message = "%s posé au n° %d." % [nom, slot + 1]
				Selection.apply(app, payload, slot)
			else:
				_annoncer(app, "Ce joueur ne peut pas tenir le n° %d : déplacement annulé." % (slot + 1), carte, true)
		KEY_ESCAPE:
			if pris.is_empty(): return
			carte.accept_event()
			etat.erase("pris")
			_annoncer(app, "Déplacement annulé.", carte, true)
		KEY_ENTER, KEY_KP_ENTER:
			if not touche.shift_pressed or person.is_empty(): return
			carte.accept_event()
			var cible := {"kind":"player", "id":id}
			# Feuille de la sélection (relais, tactics_nation.gd) : même fiche que le clic sur le nom (tactics_kit.nom).
			if app.get("tactics_nation") != null: cible.selection = true
			app.navigation_controller.open_entity(cible)
		KEY_DELETE:
			if person.is_empty() or not Selection.editable(app): return
			carte.accept_event()
			Candidats.liberer(app, id, slot)
		KEY_I:
			if person.is_empty() or touche.shift_pressed: return
			carte.accept_event()
			var ouverte: Control = CarteSurvol.actuelle(app)
			if ouverte != null and ouverte.get_meta("player_id", "") == id: CarteSurvol.cacher(app)
			else: CarteSurvol.montrer(app, id, "squad", carte)

## Message lisible sous les candidats ; `rendre` redessine l'écran (marques « pris » / destinations) et garde le focus.
static func _annoncer(app: Control, texte: String, carte: Control, rendre: bool = false) -> void:
	var etat := Selection.state(app)
	etat.message = texte
	etat.focus = str(carte.name)
	if rendre:
		app._render()
		_restore_focus(app)
	else:
		Candidats._message(app)

static func _restore_focus(app: Control) -> void:
	var focus_id := str(Selection.state(app).get("focus", ""))
	if focus_id.is_empty(): return
	var focus: Control = app.root_content.find_child(focus_id, true, false)
	if focus != null: FocusLater.grab(focus)

## « Valider la feuille » : feuille valide → préparation du match. Sinon rien n'est envoyé : la ligne de validité dit
## pourquoi (pastille rouge) et son lien prend le focus (aucune fenêtre).
static func validate(app: Control) -> void:
	if app.model.get("selection", {}).get("valid", false) and _place_a_corriger(app) < 0:
		app._navigate("Préparation")
		return
	var corriger := app.root_content.find_child("TacticsCorriger", true, false) as Control
	if corriger != null: FocusLater.grab(corriger)

## Charge individuelle d'un joueur, ouverte depuis la fiche joueur : sous-page de la fiche (fiche_charge.gd), plus une
## fenêtre (décision de Léo du 19/11/2026).
static func _individual(app:Control,player:Dictionary) -> void:
	load("res://ui/immersive08/fiche_charge.gd").ouvrir(app,player)
