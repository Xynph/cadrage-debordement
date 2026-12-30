extends RefCounted
## Sous-page « Nouvelle génération du centre » (Formation) : trois repères (juniors, centre, recrues gardées), la table
## des candidats à gauche (un clic sur la ligne garde le jeune), les jeunes à libérer à droite, et la validation avec
## confirmation en place. Commande moteur inchangée : `academy_intake_confirm`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const EnPlace = preload("res://ui/confirmation_en_place.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Ferme = preload("res://ui/ferme.gd")

const PAS := 66.0

static func build(app: Control, cadre: Control) -> void:
	var donnees: Dictionary = app.model.get("clubLife", {}).get("academyIntake", {})
	var academie: Array = app.model.get("decisions", {}).get("development", {}).get("academy", [])
	if not donnees.get("available", false):
		app.management_ui.erase("academy_intake_draft")
		D.text(cadre, 24, 60, "Aucune nouvelle génération à examiner pour le moment.", 22, Charte.IVOIRE_2, 600, 1400)
		return
	var candidats: Array = donnees.get("players", [])
	var generation := [donnees.get("season"), donnees.get("context", {}).get("club")]
	var brouillon: Dictionary = app.management_ui.get("academy_intake_draft", {})
	if brouillon.get("generation") != generation:
		brouillon = {"generation":generation, "garder":{}, "liberer":{}}
		app.management_ui.academy_intake_draft = brouillon
	var garder: Dictionary = brouillon.garder
	var liberer: Dictionary = brouillon.liberer
	var ids_candidats := candidats.map(func(p: Dictionary): return str(p.id))
	var ids_centre := academie.map(func(p: Dictionary): return str(p.id))
	for id: String in garder.keys():
		if id not in ids_candidats: garder.erase(id)
	for id: String in liberer.keys():
		if id not in ids_centre: liberer.erase(id)
	var crabos_maintenant := int(donnees.get("juniors", 0))
	var plafond := int(donnees.get("juniorsCap", 35))
	var capacite := int(donnees.get("capacity", 75))

	var juniors := _repere(cadre, 0, "JUNIORS APRÈS TON CHOIX")
	(juniors.valeur as Label).name = "AcademyIntakeCounter"
	var centre := _repere(cadre, 436, "PLACES AU CENTRE")
	var recrues := _repere(cadre, 872, "RECRUES GARDÉES")
	var envoi: Array = [Callable()]
	var valider: Button = Kit.bouton_ivoire(cadre, Rect2(1748, 12, 500, 60), "Valider le choix", func(): envoi[0].call(), "AcademyIntakeValider")
	var info_blocage := D.text(cadre, 2248, 112, "", 19, Charte.D, 600, 900, HORIZONTAL_ALIGNMENT_RIGHT)
	D.text(cadre, 1320, 36, "Les autres candidats quittent le centre.", 17, Charte.IVOIRE_2, 500, 410)
	D.text(cadre, 1320, 68, "Sans choix avant la 1re journée,", 17, Charte.IVOIRE_3, 500, 410)
	D.text(cadre, 1320, 96, "le responsable décide.", 17, Charte.IVOIRE_3, 500, 410)

	var annuler_confirmation := func():
		var bloc := cadre.get_node_or_null("AcademyIntakeConfirm")
		if bloc != null:
			cadre.remove_child(bloc)
			bloc.queue_free()
	var rafraichir := func():
		var crabos_liberes := 0
		for joueur: Dictionary in academie:
			if liberer.has(str(joueur.id)) and int(joueur.age) <= 17: crabos_liberes += 1
		var total_crabos := crabos_maintenant - crabos_liberes + garder.size()
		var tous := int(donnees.get("academy", 0)) - liberer.size() + garder.size()
		var plein := total_crabos > plafond or tous > capacite
		_remplir(juniors, total_crabos, plafond)
		_remplir(centre, tous, capacite)
		_remplir(recrues, garder.size(), candidats.size())
		info_blocage.text = "Fais de la place avant de valider." if plein else ""
		# Pourquoi c'est fermé : écrit à côté (info_blocage). L'attente du moteur grise sans raison.
		Ferme.si(valider, plein, "complet", info_blocage.text, Ferme.ECRAN)
		Ferme.occupe(valider, app.waiting)

	# Candidats : les plus prometteurs d'abord.
	var notes := {}
	for p: Dictionary in candidats: notes[str(p.id)] = Notation.resume(app.model, p, true)
	var tries := candidats.duplicate()
	tries.sort_custom(func(a: Dictionary, b: Dictionary):
		var x: Dictionary = notes[str(a.id)]
		var y: Dictionary = notes[str(b.id)]
		if x.potentiel != y.potentiel: return int(x.potentiel) > int(y.potentiel)
		if x.niveau != y.niveau: return int(x.niveau) > int(y.niveau)
		return str(a.id) < str(b.id))
	var gauche := D.rect(cadre, Rect2(0, 140, 1400, 904), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	Kit.titre(gauche, 24, 46, "Les candidats · %d" % candidats.size(), 26, 700)
	D.text(gauche, 1376, 44, "Un clic sur une ligne pour le garder", 17, Charte.IVOIRE_3, 600, 520, HORIZONTAL_ALIGNMENT_RIGHT)
	for colonne: Array in [[150, "JOUEUR"], [610, "POSTE"], [880, "ÂGE"], [990, "NIV."], [1100, "POT."]]:
		D.text(gauche, colonne[0], 88, colonne[1], 16, Charte.IVOIRE_3, 700)
	D.line(gauche, Vector2(16, 102), Vector2(1384, 102), Charte.FILET)
	var liste := _defilement(gauche, "AcademyIntakeScroll", Rect2(16, 108, 1368, PAS * 12))
	for k in tries.size():
		var joueur: Dictionary = tries[k]
		var id := str(joueur.id)
		var note: Dictionary = notes[id]
		var rang := _rang(liste, 1340)
		var fond := D.rect(rang, Rect2(0, 2, 1340, PAS - 4), Color(Charte.GAIN, .2), Charte.RAYON_PETIT)
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.visible = garder.has(id)
		var case_ := CheckBox.new()
		case_.name = "Keep_" + id.replace("-", "_")
		case_.accessibility_name = _phrase(joueur)
		Kit.styler_case(case_)
		rang.add_child(case_)
		# La case prend toute la ligne : un clic n'importe où coche.
		D.place(case_, Rect2(16, 0, 1324, PAS))
		_portrait(rang, joueur, Rect2(70, 6, 50, 54))
		D.text(rang, 134, 42, str(joueur.name), 24, Charte.IVOIRE, 800, 450)
		D.text(rang, 594, 41, str(joueur.pos), 20, Charte.IVOIRE_2, 500, 270)
		D.text(rang, 864, 41, "%d ans" % int(joueur.age), 20, Charte.IVOIRE_2, 500, 100)
		Notation.pastille_note(rang, 974, PAS / 2.0, note.niveau_note, 40, "AcademyIntakeNiveau")
		Notation.pastille_note(rang, 1084, PAS / 2.0, note.potentiel_note, 40, "AcademyIntakePotentiel")
		if joueur.get("prodigy", false): D.text(rang, 1190, 41, "PRODIGE", 18, Charte.DORE, 800, 120)
		SurvolLigne.rayer_ligne(rang, k)
		case_.set_pressed_no_signal(garder.has(id))
		case_.toggled.connect(func(actif: bool):
			if actif: garder[id] = true
			else: garder.erase(id)
			fond.visible = actif
			annuler_confirmation.call()
			rafraichir.call())

	var droite := D.rect(cadre, Rect2(1416, 140, 832, 904), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	Kit.titre(droite, 24, 46, "Faire de la place", 26, 500)
	D.text(droite, 808, 44, "Départ définitif", 17, Charte.D, 700, 260, HORIZONTAL_ALIGNMENT_RIGHT)
	D.text(droite, 24, 88, "Coche un jeune pour le libérer.", 17, Charte.IVOIRE_3, 600, 500)
	D.line(droite, Vector2(16, 102), Vector2(816, 102), Charte.FILET)
	var sortants := _defilement(droite, "AcademyReleaseScroll", Rect2(16, 108, 800, PAS * 12))
	for k in academie.size():
		var joueur: Dictionary = academie[k]
		var id := str(joueur.id)
		var rang := _rang(sortants, 772)
		var fond := D.rect(rang, Rect2(0, 2, 772, PAS - 4), Color(Charte.D, .2), Charte.RAYON_PETIT)
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.visible = liberer.has(id)
		var case_ := CheckBox.new()
		case_.name = "Release_" + id.replace("-", "_")
		case_.accessibility_name = "Libérer · " + _phrase(joueur)
		Kit.styler_case(case_)
		rang.add_child(case_)
		D.place(case_, Rect2(16, 0, 640, PAS))
		_portrait(rang, joueur, Rect2(70, 6, 50, 54))
		D.text(rang, 134, 30, str(joueur.name), 22, Charte.IVOIRE, 800, 430)
		D.text(rang, 134, 56, "%s · %s · %d ans" % ["Juniors" if int(joueur.age) <= 17 else "Espoirs", str(joueur.pos), int(joueur.age)], 17, Charte.IVOIRE_2, 500, 430)
		Notation.pastille_note(rang, 586, PAS / 2.0, Notation.resume(app.model, joueur, true).niveau_note, 36, "AcademyReleaseNiveau")
		var fiche := Button.new()
		fiche.name = "IntakeSheet_" + id.validate_node_name()
		fiche.text = "Fiche →"
		fiche.focus_mode = Control.FOCUS_ALL
		fiche.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		C.style_bouton_lien(fiche, 18)
		var cible := {"kind":"academy", "id":id}
		fiche.pressed.connect(func(): app.navigation_controller.open_entity(cible))
		rang.add_child(fiche)
		D.place(fiche, Rect2(650, 10, 112, 46))
		SurvolLigne.rayer_ligne(rang, k)
		case_.set_pressed_no_signal(liberer.has(id))
		case_.toggled.connect(func(actif: bool):
			if actif: liberer[id] = true
			else: liberer.erase(id)
			fond.visible = actif
			annuler_confirmation.call()
			rafraichir.call())

	rafraichir.call()
	envoi[0] = (func():
		if valider.disabled: return
		var lignes: Array = [{"id":"AcademyIntakeResume", "text":"Tu gardes %d jeune(s) et tu en libères %d." % [garder.size(), liberer.size()]}]
		if not liberer.is_empty(): lignes.append({"id":"AcademyIntakeIrreversible", "text":"Les jeunes libérés quittent définitivement le centre : ce n’est pas réversible."})
		var garder_confirmes := garder.keys()
		var liberer_confirmes := liberer.keys()
		var envoyer := func():
			if garder_confirmes == garder.keys() and liberer_confirmes == liberer.keys():
				app._command("academy_intake_confirm", {"context": donnees.get("context"), "confirmed": true, "keep": garder_confirmes, "release": liberer_confirmes})
		var bloc := EnPlace.ouvrir(app, cadre, "AcademyIntakeConfirm", "Libérer et valider" if not liberer.is_empty() else "Valider le choix", lignes, "Libérer et valider" if not liberer.is_empty() else "Confirmer", envoyer)
		bloc.z_index = 20
		D.place(bloc, Rect2(1348, 132, 900, 10)))

## Repère chiffré avec jauge : {valeur, jauge}.
static func _repere(cadre: Control, x: float, titre: String) -> Dictionary:
	var carte := D.rect(cadre, Rect2(x, 0, 420, 124), Charte.PANNEAU, Charte.RAYON_CARTE)
	D.text(carte, 24, 34, titre, 17, Charte.IVOIRE_3, 700, 380)
	var valeur := D.text(carte, 24, 86, "", 40, Charte.IVOIRE, 800, 380)
	D.rect(carte, Rect2(24, 100, 372, 10), Charte.PANNEAU_3, 5)
	return {"valeur":valeur, "jauge":D.rect(carte, Rect2(24, 100, 10, 10), Charte.GAIN, 5)}

static func _remplir(repere: Dictionary, n: int, maximum: int) -> void:
	(repere.valeur as Label).text = "%d / %d" % [n, maximum]
	var trop := n > maximum
	(repere.valeur as Label).add_theme_color_override("font_color", Charte.D if trop else Charte.IVOIRE)
	var jauge := repere.jauge as Panel
	jauge.visible = n > 0
	jauge.size.x = C.px(maxf(10.0, 372.0 * clampf(float(n) / maxf(1.0, maximum), 0, 1)))
	jauge.modulate = Charte.D.lightened(.2) if trop else Color.WHITE

static func _defilement(parent: Control, nom: String, zone: Rect2) -> Control:
	var defilement := ScrollContainer.new()
	defilement.name = nom
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defilement.follow_focus = true
	parent.add_child(defilement)
	D.place(defilement, zone)
	var liste := C.v(0)
	liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defilement.add_child(liste)
	return liste

static func _rang(liste: Control, largeur: float) -> Control:
	var rang := Control.new()
	rang.custom_minimum_size = Vector2(C.px(largeur), C.px(PAS))
	rang.mouse_filter = Control.MOUSE_FILTER_PASS
	liste.add_child(rang)
	return rang

static func _portrait(parent: Control, p: Dictionary, zone: Rect2) -> void:
	var visage := G.portrait(int(p.get("portraitIndex", 0)), 0, p)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(visage)
	D.place(visage, zone)

static func _phrase(p: Dictionary) -> String:
	# Notation façon FM : lettres du staff, jamais les chiffres du moteur.
	var prodige := " · prodige" if p.get("prodigy", false) else ""
	return "%s · %s · %d ans · niveau %s · potentiel %s%s" % [p.name, p.pos, int(p.age), G.rating_text(p, true), G.potential_text(p), prodige]
