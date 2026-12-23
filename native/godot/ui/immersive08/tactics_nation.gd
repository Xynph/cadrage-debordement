extends RefCounted
## Feuille de match de la sélection (décision de Léo, 04/12/2026) : le MÊME écran que la Composition du club
## (tactics_canvas.gd : terrain, banc, candidats, glisser-déposer, clavier), paramétré pour la sélection. L'écran du club
## lit `app.model` et envoie `set_lineup` ; ici il reçoit un relais (`Relais`) dont le modèle est la feuille de la
## sélection (joueurs = convoqués + renforts proposés par le moteur, places permises = choicesBySlot) et dont les choix
## partent en `national_set_sheet`. Consignes, rôles, quotas, face-à-face et avis du staff du club sont masqués ; la liste
## n'a ni moral ni forme (données absentes pour les convoqués). Le réglage de feuille de la sélection (deux choix) et
## « Vider la feuille » tiennent sur la ligne des onglets, « Jouer » dans l'en-tête.
## En-tête comme au club (07/12/2026), avec les pièces de tactics_entete.gd : pastilles de la feuille, « Proposition du
## staff » (la feuille suggérée par le moteur, enregistrée en un clic) et bandeau du match aux drapeaux des nations.
## Page dédiée de la coque (shell._dedicated_page) : route « Sélections », onglet « Feuille de match ».
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Entete = preload("res://ui/immersive08/tactics_entete.gd")
const Sheet = preload("res://ui/national_sheet.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Acces = preload("res://ui/selections_groupe_acces.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Ferme = preload("res://ui/ferme.gd")
const CompetitionTag = preload("res://ui/competition_tag.gd")

const SECTIONS := [["callups", "Convocations"], ["editions", "Compétitions"], ["offers", "Offres"], ["availability", "Disponibilités"], ["sheet", "Feuille de match"]]
## Poste de chaque place du banc (mêmes libellés que la feuille de la sélection) : talonneur, piliers, 2e et 3e ligne,
## demi de mêlée, ouvreur (lignes arrière), arrière (trois-quarts / arrière).
const BANC_POSTES := [2, 1, 3, 4, 6, 9, 10, 15]
## Famille de chaque poste du XV (international-callups.cjs, families) : 0 piliers, 1 talonneur, 2 deuxième ligne, 3 troisième
## ligne, 4 demi de mêlée, 5 ouvreur, 6 ailiers, 7 centres, 8 arrière ; même code que le champ `fam` d'un convoqué.
const FAMILLES := [0, 1, 0, 2, 2, 3, 3, 3, 4, 5, 6, 7, 7, 6, 8]
const MODES := [["manuel", "Je fais moi-même"], ["vides", "Le staff complète"]]

## Relais de l'application pour l'écran de composition : même interface que main.gd pour ce que l'écran lit, modèle de
## la sélection, choix envoyés au moteur en feuille de sélection. Enfant de la page (libéré avec elle), sans taille ni
## souris, posé à l'origine de l'écran hors de la mise en page (`top_level`) comme la coque : la mini-fiche joueur
## (carte_joueur_survol.gd, `app.add_child`) s'y dessine au même endroit qu'au club.
class Relais extends Control:
	var reel: Control
	var model: Dictionary = {}
	var management_ui: Dictionary = {}
	var tactics_nation: Script
	var selected_slot: int:
		get: return int(management_ui.get("selected_slot", 0))
		set(valeur): management_ui.selected_slot = valeur
	var waiting: bool:
		get: return reel.waiting
	var root_content: Control:
		get: return reel.root_content
	var navigation_controller: Node:
		get: return reel.navigation_controller
	var accent: Color:
		get: return reel.accent
	var coach: Control:
		get: return reel.coach
	var SquadViews: Script:
		get: return reel.SquadViews
	var Immersive: Script:
		get: return reel.Immersive
	## Propriétés de la coque (route, bridge…) ; les signaux et propriétés d'un Control restent ceux du relais (sinon
	## `tree_exiting` serait celui de la coque : guetteur de la mini-fiche jamais libéré avec la page).
	static var _natives: Dictionary = {}
	func _get(propriete: StringName) -> Variant:
		if _natives.is_empty():
			for info: Dictionary in ClassDB.class_get_property_list("Control"): _natives[StringName(info.name)] = true
		if not is_instance_valid(reel) or ClassDB.class_has_signal("Control", propriete) or _natives.has(propriete): return null
		return reel.get(propriete)
	func _live() -> Dictionary: return reel._live()
	func _render(remember_ui: bool = true) -> void: reel._render(remember_ui)
	func _navigate(target: String, remember_ui: bool = true, keep_subview: bool = false) -> void: reel._navigate(target, remember_ui, keep_subview)
	## Fenêtre de la coque ; l'écran redessiné (relais libéré) la ferme, et son rappel ne s'exécute plus sur un relais libéré.
	func confirm(title: String, text: String, callback: Callable, focus_cancel := false) -> void:
		var moi: WeakRef = weakref(self)
		reel.confirm(title, text, func(): if moi.get_ref() != null: callback.call(), focus_cancel)
		var fenetres := reel.get_children().filter(func(n: Node): return n is ConfirmationDialog and n.visible and not n.is_queued_for_deletion())
		if fenetres.is_empty(): return
		var fenetre: WeakRef = weakref(fenetres[-1])
		tree_exiting.connect(func():
			var ouverte := fenetre.get_ref() as Window
			if ouverte != null:
				ouverte.hide()
				ouverte.queue_free())
	func _command(command: String, payload: Dictionary = {}, _target_route: String = "") -> bool:
		if command != "set_lineup": return false
		return reel._command("national_set_sheet", tactics_nation.feuille_apres(model, payload.get("playerId"), int(payload.get("slot", -1))))

static func international(app: Control) -> Dictionary:
	var valeur: Variant = app.model.get("international", {})
	return valeur if valeur is Dictionary else {}

## Onglet « Feuille de match » de Sélections ouvert, rencontre à préparer et choix par place du moteur.
static func active(app: Control) -> bool:
	if app.route != "Sélections" or str(app.management_ui.get("international_section", "")) != "sheet": return false
	if not str(app.management_ui.get("international", {}).get("navigation_id", "")).is_empty(): return false
	var vue: Script = load("res://ui/international_view.gd")
	return not vue._editable_fixture(app.model).is_empty() and not Sheet.slots(international(app)).is_empty()

## Modèle de l'écran de composition, à la forme de celui du club : feuille (places, joueur, joueurs permis) et effectif.
static func modele(app: Control) -> Dictionary:
	var inter := international(app)
	var places := Sheet.slots(inter)
	var statut := Sheet.feuille(inter)
	var ids: Array = Array(statut.get("lineup", [])) + Array(statut.get("reserves", []))
	var slots: Array = []
	for index in 23:
		var id: Variant = ids[index] if index < ids.size() else null
		slots.append({"slot": index, "playerId": id, "eligibleIds": places[index] if places[index] is Array else [],
			"positionNumber": index + 1 if index < 15 else BANC_POSTES[index - 15]})
	var m: Dictionary = app.model.duplicate(false)
	m.selection = {"slots": slots, "valid": statut.get("complete", false) == true and int(statut.get("compte", 0)) == 23, "errors": []}
	# Joueurs de la sélection : le moteur ne projette pas de note par poste hors du club ; la note au poste d'un convoqué
	# est son Niveau (connu du sélectionneur) à chaque place où le moteur le propose, sinon rien (« — »).
	var joueurs: Array = []
	for person: Variant in inter.get("squad", []):
		if not person is Dictionary: continue
		var copie := _avec_niveau(app, person)
		# Postes (colonne Postes, doublures, familiarité) : poste du joueur, puis les autres postes de sa famille où le moteur
		# le propose. Le moteur propose un joueur de club à toute place hors première ligne (international-callups.cjs,
		# isSlotEligible) : ces places-là ne disent rien de ses postes (un pilier n'est pas « 4·6·8·9·10·11·12·15 »).
		if not person.has("primaryPosition"):
			var postes: Array[int] = []
			var principal := Sheet.XV.find(str(person.get("pos", ""))) + 1
			if principal > 0: postes.append(principal)
			for place: Dictionary in slots.slice(0, 15):
				var numero := int(place.positionNumber)
				if str(person.get("id", "")) in place.eligibleIds and FAMILLES[numero - 1] == int(person.get("fam", -1)) and Selection.ROLES[numero - 1] not in postes.map(func(n: int): return Selection.ROLES[n - 1]): postes.append(numero)
			if not postes.is_empty():
				copie.primaryPosition = postes[0]
				copie.secondaryPositions = postes.slice(1)
		var niveau: Variant = copie.niveauCalcule.niveau if copie.has("niveauCalcule") else person.get("rating")
		if not person.get("positionRatings") is Dictionary and (niveau is int or niveau is float):
			var notes := {}
			for place: Dictionary in slots:
				if str(person.get("id", "")) in place.eligibleIds: notes[str(place.positionNumber)] = niveau
			copie.positionRatings = notes
		joueurs.append(copie)
	m.squad = joueurs
	m.tactics = {}
	return m

## Copie d'un convoqué. Son Niveau calculé (`niveauCalcule`) vient du moteur avec la projection de la sélection, dès
## l'ouverture : celui de la fiche de son club (club-sheet.cjs, lignesNiveau). Même lettre partout et tout le temps pour un
## convoqué (04/12/2026) : maillot, candidats, mini-fiche et fiche complète ; la fiche du club chargée n'y change rien.
static func _avec_niveau(_app: Control, person: Dictionary) -> Dictionary:
	return person.duplicate(false)

## Modèle de notation de la fiche complète d'un convoqué (source « selection ») : les lettres y sont relatives aux convoqués
## de la sélection, comme sur la feuille (référence de l'effectif = `squad` de ce modèle), pas au XV du club.
static func notation(app: Control) -> Dictionary:
	var m: Dictionary = app.model.duplicate(false)
	var joueurs: Array = []
	for person: Variant in international(app).get("squad", []):
		if person is Dictionary: joueurs.append(_avec_niveau(app, person))
	m.squad = joueurs
	return m

## Feuille envoyée au moteur après un choix de l'écran (`set_lineup` du club) : poser un joueur à une place (échange si
## l'occupant peut tenir la place quittée), ou la libérer (`id` nul).
static func feuille_apres(model: Dictionary, id: Variant, cible: int) -> Dictionary:
	var ids: Array = []
	var permis: Array = []
	for index in 23:
		ids.append(null)
		permis.append([])
	for place: Dictionary in model.get("selection", {}).get("slots", []):
		ids[int(place.slot)] = place.get("playerId")
		permis[int(place.slot)] = place.get("eligibleIds", [])
	if cible >= 0 and cible < 23:
		var occupant: Variant = ids[cible]
		var source := ids.find(id) if id != null else -1
		ids[cible] = id
		if source >= 0 and source != cible: ids[source] = occupant if occupant != null and occupant in permis[source] else null
	return {"lineup": ids.slice(0, 15), "reserves": ids.slice(15)}

## Page : relais, écran de composition du club, puis en-tête et panneau de la sélection.
static func build(app: Control, canvas: Control) -> Control:
	var relais := Relais.new()
	relais.name = "NationalSheetRelay"
	relais.top_level = true
	relais.mouse_filter = Control.MOUSE_FILTER_IGNORE
	relais.reel = app
	relais.tactics_nation = load("res://ui/immersive08/tactics_nation.gd")
	if not app.management_ui.get("national_tactics") is Dictionary: app.management_ui.national_tactics = {}
	relais.management_ui = app.management_ui.national_tactics
	relais.model = modele(app)
	canvas.add_child(relais)
	relais.position = Vector2.ZERO
	relais.size = Vector2.ZERO
	var Canvas: Script = load("res://ui/immersive08/tactics_canvas.gd")
	return Canvas.build(relais, canvas)

## En-tête (à la place de celui du club) : titre, pastilles de la feuille, compteur « Feuille n/23 », « Proposition du
## staff », « Jouer » ; bandeau du match ; onglets de Sélections. `rappels` : {choisir: Callable(slot), corriger: int}.
static func entete(relais: Control, page: Control, rappels: Dictionary) -> void:
	var app: Control = relais.reel
	var inter := international(app)
	var titre := Kit.titre_page(page, 0, 40, "Feuille de match", 38, 700)
	titre.name = "CompositionTitle"
	var largeur := Charte.TITRE_FICHE.get_string_size("FEUILLE DE MATCH", HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(38))).x / C.density
	titre.size.x = (largeur + 4) * C.density
	var droite := 2248.0
	var vue: Script = load("res://ui/international_view.gd")
	var jour: Variant = inter.get("currentManagedFixture")
	var jouer: Button = null
	if jour is Dictionary:
		jouer = Entete.bouton(page, droite, vue.jouer_texte(app), "ball", func(): vue.ouvrir_avant_match(app), "NationalPlayMatch", true)
		# Le motif (« Feuille », « Club ») est déjà écrit sur le bouton (jouer_texte) : il garde son dessin.
		Ferme.si(jouer, not vue.jouer_permis(app) and not app.waiting, "feuille" if str(vue.jouer_motif(app)) == "Feuille" else "club", "", Ferme.ECRAN)
		Ferme.occupe(jouer, app.waiting)
		droite -= jouer.size.x / C.density + 16
	var suggestion: Variant = inter.get("sheet")
	var staff := Entete.bouton(page, droite, "Proposition du staff", "people", func():
		app._command("national_set_sheet", {"lineup": suggestion.lineup, "reserves": suggestion.reserves}), "NationalSheetStaff")
	Ferme.si(staff, (not suggestion is Dictionary or not Selection.editable(relais)) and not relais.waiting, Ferme.periode(relais) if suggestion is Dictionary else "indisponible")
	Ferme.occupe(staff, relais.waiting)
	staff.tooltip_text = "Composition recommandée par le staff"
	droite -= staff.size.x / C.density + 16
	var complet := not Sheet.incomplete(inter)
	var compte := Kit.puce(page, Rect2(droite - 170, 12, 170, 40), Sheet.compteur(inter), Charte.CONDITION if complet else Charte.PERTE, Charte.PANNEAU, "NationalSheetCount")
	compte.set_meta("texte", Sheet.compteur(inter))
	droite -= 170
	# Mêmes pastilles qu'au club, sans le quota du championnat ; « Valide » mène à « Jouer » le jour du match.
	var pastilles := rappels.duplicate()
	pastilles.quota = false
	pastilles.valide = (func(): jouer.grab_focus()) if jouer != null else Callable()
	Entete._feuille(relais, page, largeur + 24, droite - 24, pastilles)
	var fin := _bandeau(relais, page)
	Entete._premier_sous_80(relais, page, fin + 24, rappels.choisir, Acces.ZONE.position.x if Acces.present(inter) else 2248.0)
	D.line(page, Vector2(0, 122), Vector2(2248, 122), Charte.FILET)
	var x := 0.0
	var Canvas: Script = load("res://ui/immersive08/tactics_canvas.gd")
	# Sélectionneur sans club : ces écrans sont dans le menu de gauche.
	for section: Array in ([] if load("res://ui/international_view.gd").nation_only(app.model) else SECTIONS):
		var texte := str(section[1])
		var large := C.DISPLAY.get_string_size(texte.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(20))).x / C.density + 40
		var cle := str(section[0])
		Canvas.pilule(page, Rect2(x, 132, large, 44), texte, "NationalSection_" + cle, cle == "sheet", func():
			app.management_ui.international_section = cle
			app._render())
		x += large + 6
	D.line(page, Vector2(0, 176), Vector2(2248, 176), Charte.FILET)

## Réglage de feuille de la sélection en deux choix (un clic choisit et enregistre) et « Vider la feuille », à droite de la
## ligne des onglets ; la rencontre et sa date sous le titre.
static func panneau(relais: Control, page: Control, zone: Rect2) -> void:
	var app: Control = relais.reel
	var inter := international(app)
	var bloc := Control.new()
	bloc.name = "NationalSheetPanel"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	page.add_child(bloc)
	# La carte « Groupe » occupe la droite : les réglages passent à sa gauche.
	var groupe: bool = Acces.present(inter)
	if groupe: zone.position.x = Acces.ZONE.position.x - 16.0 - zone.size.x
	D.place(bloc, zone)
	var vide: bool = int(Sheet.feuille(inter).get("compte", 0)) == 0
	var vider := Kit.lien(bloc, Rect2(zone.size.x, 4, 0, 36), "Vider la feuille", func():
		var nul: Array = []
		nul.resize(23)
		app._command("national_set_sheet", {"lineup": nul.slice(0, 15), "reserves": nul.slice(15)}), "NationalSheetReset", 18, true)
	# Inactif (feuille vide) : mêmes marges qu'actif, sinon celles du thème coupent le libellé.
	vider.add_theme_stylebox_override("disabled", vider.get_theme_stylebox("normal"))
	vider.disabled = vide or app.waiting
	var mode := str(Sheet.feuille(inter).get("mode", "manuel"))
	var x := zone.size.x - vider.size.x / C.density - 16.0
	for i in range(MODES.size() - 1, -1, -1):
		var cle := str(MODES[i][0])
		var choisi := cle == mode
		var bouton := Button.new()
		bouton.name = "NationalSheetMode_" + cle
		bouton.text = str(MODES[i][1])
		bouton.toggle_mode = true
		bouton.button_pressed = choisi
		bouton.disabled = app.waiting
		bouton.focus_mode = Control.FOCUS_ALL
		bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		bouton.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(18)))
		bouton.add_theme_stylebox_override("normal", C.box(Charte.IVOIRE if choisi else Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 14))
		bouton.add_theme_stylebox_override("pressed", C.box(Charte.IVOIRE, Color.TRANSPARENT, Charte.RAYON_PILULE, 14))
		bouton.add_theme_stylebox_override("hover", C.box(Charte.IVOIRE if choisi else Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_PILULE, 14))
		for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			bouton.add_theme_color_override(etat, Charte.PANNEAU if choisi else Charte.IVOIRE)
		bouton.pressed.connect(func():
			if not choisi: app._command("national_set_feuille_mode", {"mode": cle}))
		bloc.add_child(bouton)
		var l := Kit.largeur(str(MODES[i][1]), 18) + 40.0
		x -= l
		D.place(bouton, Rect2(x, 2, l, 40))
		x -= 8
	var reglage := bloc.find_child("NationalSheetMode_" + str(MODES[0][0]), false, false) as Control
	if reglage != null: vider.position.y = roundf(reglage.position.y + (reglage.size.y - vider.size.y) / 2.0)
	# Groupe du sélectionneur (22/12/2026) : remplacer un convoqué, pendant le rassemblement.
	if groupe: Acces.poser(app, page, inter, Selection.editable(relais))

## Bandeau du match, comme au club : plaques aux couleurs des nations (drapeau, clic → fiche de la sélection),
## compétition, date et heure, stade, domicile / extérieur / neutre. Une donnée absente n'est pas affichée.
## Rend l'abscisse droite.
static func _bandeau(relais: Control, page: Control) -> float:
	var app: Control = relais.reel
	var inter := international(app)
	var match_: Variant = inter.get("currentManagedFixture")
	if not match_ is Dictionary: match_ = inter.get("nextManagedFixture")
	if not match_ is Dictionary: return 0.0
	var edition: Dictionary = {}
	for e: Variant in inter.get("editions", []):
		if e is Dictionary and str(e.get("id", "")) == str(match_.get("competitionId", "")): edition = e
	var Agenda: Script = load("res://ui/agenda_calendrier.gd")
	var Rencontres: Script = load("res://ui/selections_rencontres.gd")
	var vue: Script = load("res://ui/international_view.gd")
	var ligne: Dictionary = Agenda.ligne_rencontre(app, edition, match_, inter.get("teamNames", {}), str(inter.get("nation", "")))
	var equipes: Array = [ligne.dom, ligne.ext]
	var couleurs: Array[Color] = [Rencontres.couleur_nation(ligne.dom.brut, Charte.PANNEAU_3), Rencontres.couleur_nation(ligne.ext.brut, Charte.PANNEAU_3)]
	var proches := Vector3(couleurs[0].r - couleurs[1].r, couleurs[0].g - couleurs[1].g, couleurs[0].b - couleurs[1].b).length() < Entete.CLUBS_PROCHES
	var nous := 1 if str(ligne.ext.id) == str(inter.get("nation", "")) else 0
	var x := 0.0
	for side in 2:
		var equipe: Dictionary = equipes[side]
		var id := str(equipe.id)
		var drapeau: Control = vue.nation_badge(equipe.brut, C.px(40))
		drapeau.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var plaque := Entete._plaque(relais, page, x, {}, couleurs[side], side == 1, proches and side != nous, {"nom": equipe.nom,
			"embleme": drapeau, "acces": "Fiche de la sélection %s" % equipe.nom,
			"action": func(): app.navigation_controller.open_entity({"kind": "nation", "id": id})})
		plaque.name = "TacticsFixtureHome" if side == 0 else "TacticsFixtureAway"
		x += plaque.size.x / C.density
		if side == 0:
			D.text(page, x + 20, Entete.LIGNE_2 + 34, "–", 26, Charte.IVOIRE_2, 700, 40, HORIZONTAL_ALIGNMENT_CENTER)
			x += 40
	x += 20
	var competitions := func():
		app.management_ui.international_section = "editions"
		app._render()
	if not edition.is_empty():
		# Poule sans lettre (identifiant interne du moteur, ex. Coupe des Nations émergentes) : non affichée.
		var phase := str(ligne.phase)
		var poule := str(match_.get("pool", ""))
		if poule.length() > 2: phase = phase.trim_suffix(" · Poule " + poule)
		var zone := Rect2(x, Entete.LIGNE_2 + 8, 520, 34)
		var tag := CompetitionTag.build(page, zone, str(ligne.comp_cle), app.model, {"texte": "%s · %s" % [ligne.comp_nom, phase],
			"taille": 18, "logo": 22.0, "pastille": true, "ajuste": true, "nom": "TacticsFixtureCompetition"})
		var large := tag.size.x / C.density
		Pieces.rendre_cliquable(tag, Vector2(large, 34), competitions, "TacticsFixtureCompetitionLien", str(ligne.comp_nom), "", Charte.RAYON_PILULE)
		x += large + 12
	# En double rôle, « Calendrier » est celui du club : la date mène alors aux compétitions de la sélection.
	var seul: bool = inter.get("role") == "nation"
	x += Entete._tuile_date(relais, page, x, match_, Callable() if seul else competitions, "Calendrier" if seul else "Compétitions") + 12
	return Entete._lieu(page, x, str(ligne.lieu), str(ligne.lieu_genre), Callable())
