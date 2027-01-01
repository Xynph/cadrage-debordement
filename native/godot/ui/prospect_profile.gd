extends RefCounted
## Dossier de lecture des seuls candidats publiés par la fenêtre appelante.
const FocusLater := preload("res://ui/focus_later.gd")
const G = preload("res://ui/carnet_skin.gd")
const Copy = preload("res://ui/management_copy.gd")
const Sort = preload("res://ui/recruitment_sort.gd")
const Dialogs = preload("res://ui/immersive08/dialogs.gd")

static func projected_person(app: Control, source: String, id: String) -> Dictionary:
	if id.is_empty(): return {}
	var life: Dictionary = app.model.get("clubLife", {})
	var people: Array
	match source:
		"regen-candidates": people = life.get("regenScouting", {}).get("candidates", [])
		"regen-shortlist": people = life.get("regenScouting", {}).get("shortlist", [])
		"interclub": people = life.get("interclubMarket", {}).get("candidates", [])
		_: return {}
	var found: Array = people.filter(func(person: Dictionary):
		return str(person.get("playerId", person.get("id", ""))) == id)
	if found.size() != 1 or not found[0].get("name") is String or str(found[0].name).is_empty(): return {}
	var personne: Dictionary = found[0].duplicate(true)
	if source == "interclub": enrichir_interclub(app, personne)
	else: _completer_releve(app, personne, id)
	return personne

## Relève : le candidat du vivier ne porte pas ses qualités, sa fiche du marché (même joueur) les a toujours, observé ou non
## (décision de Léo du 01/01/2027) ; Niveau et Potentiel y suivent la même connaissance.
static func _completer_releve(app: Control, personne: Dictionary, id: String) -> void:
	for ligne: Variant in app.model.get("market", []):
		if not ligne is Dictionary or str(ligne.get("id", "")) != id: continue
		for cle: String in CLES_QUALITES:
			if ligne.has(cle): personne[cle] = ligne[cle]
		return

## Qualités visibles (décision de Léo du 25/11/2026) : les ~5900 candidats du marché entre clubs n'en portent aucune ; la
## fiche du club vendeur (commande de lecture seule `club_sheet`, gardée par club_sheet_canvas.gd) les donne avec la
## projection de connaissance. Rien n'est copié si la fiche n'est pas chargée (voir demander_qualites).
const CLES_QUALITES := ["attributesV2", "attributesV2Range", "positionRatings", "niveauCalcule", "knowledge", "rating", "potential",
	"ratingRange", "potentialRange", "primaryPosition", "primaryPositions", "secondaryPositions", "qualifiedFrontRowPositions",
	"positionFamiliarity", "positionFamiliarityLevels"]

static func _ligne_fiche_club(app: Control, personne: Dictionary) -> Dictionary:
	var club := int(float(str(personne.get("clubId", -1))))
	if club < 0: return {}
	var fiche: Dictionary = load("res://ui/immersive08/club_sheet_canvas.gd").cached(app, club)
	var id := str(personne.get("playerId", personne.get("id", "")))
	for ligne: Variant in fiche.get("squad", []):
		if ligne is Dictionary and str(ligne.get("id", "")) == id: return ligne
	return {}

static func enrichir_interclub(app: Control, personne: Dictionary) -> void:
	var ligne := _ligne_fiche_club(app, personne)
	if ligne.is_empty(): return
	for cle: String in CLES_QUALITES:
		if ligne.has(cle): personne[cle] = ligne[cle]

static func qualites_visibles(personne: Dictionary) -> bool:
	return not load("res://ui/player_attributes.gd").detail(personne, false).is_empty()

static func qualites_chargees(app: Control, personne: Dictionary) -> bool:
	return not _ligne_fiche_club(app, personne).is_empty()

## Demande la fiche du club vendeur (une fois par instant de carrière) à l'ouverture du dossier : la réponse reconstruit la page.
static func demander_qualites(app: Control, personne: Dictionary) -> void:
	var club := int(float(str(personne.get("clubId", -1))))
	if club >= 0 and not qualites_chargees(app, personne): load("res://ui/immersive08/club_sheet_canvas.gd").request(app, club)

static func target_available(app: Control, source: String, id: String) -> bool:
	return not projected_person(app, source, id).is_empty()

static func inspection_button(app: Control, owner: Window, source: String, id: String, caption: String, control_name: String, portrait: Control = null) -> Button:
	var target := {"kind":"prospect", "source":source, "id":id}
	var link := G.button(caption if portrait == null else "", func():
		app.navigation_controller.inspect_entity(target, owner))
	link.name = control_name
	link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	link.add_theme_font_size_override("font_size", G.Base.reading_size(20))
	link.set_meta("entity_kind", "prospect")
	link.set_meta("entity_id", id)
	link.set_meta("entity_source", source)
	link.accessibility_name = "Consulter le dossier · " + caption
	link.tooltip_text = link.accessibility_name
	link.disabled = not target_available(app, source, id)
	if portrait != null:
		link.custom_minimum_size = portrait.get_combined_minimum_size()
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		link.add_child(portrait)
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return link

static func has_child_window(owner: Node) -> bool:
	for child: Node in owner.get_children():
		if child is Window and child.visible and not child.is_queued_for_deletion(): return true
		if has_child_window(child): return true
	return false

static func open_target(app: Control, source: String, id: String, owner: Window) -> bool:
	var person := projected_person(app, source, id)
	if person.is_empty() or not is_instance_valid(owner) or owner.is_queued_for_deletion(): return false
	if has_child_window(owner): return false
	var prior := owner.gui_get_focus_owner()
	var return_focus: WeakRef = weakref(prior) if prior != null else null
	var dialog := AcceptDialog.new()
	dialog.name = "ProspectProfile"
	dialog.title = "Dossier · " + str(person.name)
	dialog.transient = true
	dialog.exclusive = true
	dialog.set_meta("navigation_read_only", true)
	dialog.set_meta("entity_kind", "prospect")
	dialog.set_meta("entity_id", id)
	dialog.set_meta("entity_source", source)
	var preferred := Vector2i(mini(880, maxi(360, owner.size.x - 40)), mini(640, maxi(360, owner.size.y - 60)))
	app._prepare_dialog(dialog, preferred.x)
	dialog.get_ok_button().text = "RETOUR AU CATALOGUE"
	dialog.get_ok_button().name = "ProspectProfileClose"
	var content := G.v(8)
	content.custom_minimum_size = Vector2(preferred.x - 64, preferred.y - 100)
	dialog.add_child(content)
	var heading := G.h(12)
	content.add_child(heading)
	heading.add_child(G.portrait(0, 72, person))
	var identity := G.v(4)
	G.fill(identity)
	heading.add_child(identity)
	var name_label := G.wrap(str(person.name), 24, G.INK)
	name_label.name = "ProspectProfileName"
	identity.add_child(name_label)
	identity.add_child(G.wrap("%s · %s ans" % [person.get("pos", "—"), G.n(person.get("age", "—"))], 15, G.INK))
	var tabs := TabContainer.new()
	tabs.name = "ProspectProfileTabs"
	G.fill(tabs, true)
	content.add_child(tabs)
	var profile := G.scroll(tabs)
	profile.get_parent().name = "Profil"
	_profile(profile, person, source)
	var observation := G.scroll(tabs)
	observation.get_parent().name = "Observation"
	_observation(observation, person)
	if qualites_visibles(person):
		var qualites_zone := G.scroll(tabs)
		qualites_zone.get_parent().name = "Qualités"
		qualites(app, qualites_zone, person)
	var terms := G.scroll(tabs)
	terms.get_parent().name = "Contrat"
	_contract(terms, person, source)
	var squad := G.scroll(tabs)
	squad.get_parent().name = "Ton effectif"
	_squad(squad, app.model.get("squad", []), person)
	var close := func():
		dialog.queue_free()
		_restore_focus.call_deferred(owner, return_focus)
	dialog.confirmed.connect(close)
	dialog.canceled.connect(close)
	owner.add_child(dialog)
	Dialogs.show_centered(dialog, preferred)
	FocusLater.grab(dialog.get_ok_button())
	return true

static func _restore_focus(owner: Window, reference: WeakRef) -> void:
	if not is_instance_valid(owner) or not owner.visible or reference == null: return
	await owner.get_tree().process_frame
	if not is_instance_valid(owner) or not owner.visible: return
	var target := reference.get_ref() as Control
	if is_instance_valid(target) and target.is_visible_in_tree() and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()

## Étiquette courte d'un motif d'indisponibilité du marché entre clubs (interclub-market.cjs : `reason`). Jamais la phrase
## du moteur, mais chaque montant, date et échéance qu'elle donne (« 9 100 000 € par an », « le 3 janvier », « avant le 30 juin »,
## « la saison prochaine »). Motif inconnu : « Indisponible ». Format : [motif du moteur (regex), étiquette avec {1}, {2}, {3}].
const MOTIFS := [
	["^Accord conclu : il rejoindra ton club le (.+)$", "Accord conclu · arrivée le {1}"],
	["^Pré-contrat signé : il rejoindra ton club le (.+)$", "Pré-contrat signé · arrivée le {1}"],
	["^Accords disponibles hors match en saison régulière$", "Accords hors match, en saison régulière"],
	["^Hors budget de transferts : il reste (.+) sur l’enveloppe de (.+) fixée par le conseil(?:\\. Une rallonge du conseil ne suffirait pas : la caisse doit rester au-dessus de (.+))?$", "Hors budget de transferts : reste {1} sur {2}{3}"],
	["^La caisse ne permet plus de transfert : elle doit rester au-dessus de (.+)$", "Caisse à garder au-dessus de {1}"],
	["^Réserve de trésorerie de (.+) requise après indemnité$", "Réserve de trésorerie de {1} requise après l’indemnité"],
	["^La demande salariale dépasse le plafond de (.+) par semaine$", "Salaire demandé au-dessus du plafond de {1} par semaine"],
	["^Trésorerie insuffisante pour provisionner les huit prochaines semaines du nouveau salaire$", "Trésorerie insuffisante : huit prochaines semaines de salaire à provisionner"],
	["^L’A2R encadre la masse salariale du club : pas au-delà de (.+) par an(?:\\. .*)?$", "A2R : masse salariale limitée à {1} par an"],
	["^L’A2R n’homologue pas les contrats des nouvelles recrues tant que les comptes du club ne sont pas rétablis$", "A2R : contrats des recrues non homologués tant que les comptes ne sont pas rétablis"],
	["^L’A2R n’homologuera aucune recrue sans l’apport de (.+) demandé avant le (.+)$", "A2R : apport de {1} demandé avant le {2}"],
	["^L’A2R a interdit au club de recruter jusqu’au début de la saison prochaine$", "A2R : recrutement interdit jusqu’au début de la saison prochaine"],
	["^Ton effectif de la saison prochaine est déjà complet \\((.+)\\)$", "Effectif de la saison prochaine complet ({1})"],
	["^Effectif acheteur complet$", "Effectif acheteur complet"],
	["^Nouvelle recrue : attends trois journées avant de la revendre$", "Recrue récente : trois journées d’attente avant la revente"],
	["^Le vendeur conserve au moins (\\d+) professionnels$", "Vendeur : au moins {1} professionnels à conserver"],
	["^Le vendeur doit conserver deux joueurs de cette famille de poste$", "Vendeur : deux joueurs de cette famille de poste à conserver"],
	["^Il vise un club plus ambitieux$", "Il vise un club plus ambitieux"],
	["^A annoncé qu’il arrêtera sa carrière à la fin de la saison$", "Retraite annoncée à la fin de la saison"],
	["^Transfert conclu avec (.+) : il le rejoindra le (.+)$", "Transfert conclu avec {1} · arrivée le {2}"],
	["^A signé un pré-contrat avec (.+) pour la saison prochaine$", "Pré-contrat signé avec {1} pour la saison prochaine"],
	["^Il a déjà signé un pré-contrat avec un autre club$", "Pré-contrat signé avec un autre club"],
	["^Joueur concerné par un prêt$", "Joueur concerné par un prêt"],
	["^Joueur majeur sous contrat requis$", "Joueur majeur sous contrat requis"],
	["^Espoir : disponible à la vente à partir de (.+)$", "Espoir : vente à partir de {1}"],
	["^Pré-contrats indisponibles dans cette carrière$", "Pré-contrats indisponibles dans cette carrière"],
]

static func motif_court(reason: String) -> String:
	var texte := reason.strip_edges().trim_suffix(".")
	for regle: Array in MOTIFS:
		var trouve := RegEx.create_from_string(str(regle[0])).search(texte)
		if trouve == null: continue
		var etiquette := str(regle[1])
		for n in range(1, 4):
			var valeur := trouve.get_string(n) if n < trouve.get_group_count() + 1 else ""
			# Dernier groupe optionnel (rallonge du conseil) : « · caisse au-dessus de X ».
			if n == 3 and not valeur.is_empty() and str(regle[1]).begins_with("Hors budget"): valeur = " · caisse à garder au-dessus de " + valeur
			etiquette = etiquette.replace("{%d}" % n, valeur)
		return etiquette
	return "Indisponible"

static func _profile(parent: Container, person: Dictionary, source: String) -> void:
	if source == "interclub":
		parent.add_child(G.section("Club actuel", str(person.get("club", "—"))))
	else:
		var origin: Dictionary = person.get("origin", {})
		parent.add_child(G.section("Parcours", Copy.notice("scouting", origin.get("label", "Origine non précisée"))))
		if origin.get("season") != null: parent.add_child(G.wrap("Origine en saison %s · disponible depuis la saison %s" % [G.season_label(origin.season), G.season_label(origin.get("availableSince", "—"))], 14))
		if person.has("matchingSlots"): parent.add_child(G.wrap("Besoins du club compatibles : %d" % person.matchingSlots.size(), 14))
	var reason := str(person.get("reason", ""))
	# Fin de contrat : le moteur donne une phrase, le dossier n'en montre que l'étiquette (échéance et date du pré-contrat).
	var date_precontrat := reason.get_slice(" à partir du ", 1) if reason.begins_with("Son contrat s’achève cette saison") and reason.contains(" à partir du ") else ""
	if not date_precontrat.is_empty(): parent.add_child(G.section("Contrat", "Fin cette saison · pré-contrat dès le " + date_precontrat))
	elif not reason.is_empty():
		# Marché entre clubs : le moteur donne une phrase (parfois écrite pour le vendeur) ; le dossier n'en montre que l'étiquette.
		parent.add_child(G.wrap(motif_court(reason) if source == "interclub" else Copy.notice("scouting", reason), 14, G.ALERT))

static func _observation(parent: Container, person: Dictionary) -> void:
	parent.add_child(G.section("Observation", Sort.report_label(person)))
	parent.add_child(G.wrap("Niveau : %s · potentiel : %s" % [G.rating_text(person), G.potential_text(person)], 16, G.INK))
	var observed: Variant = person.get("knowledge", {}).get("observedAt")
	if observed is Dictionary and observed.get("season") != null:
		parent.add_child(G.wrap("Dernière observation · saison %s · semaine %s" % [G.season_label(observed.season), G.n(observed.get("week", "—"))], 14))
	var evidence: Dictionary = person.get("evidence", {})
	if evidence.get("stale", false): parent.add_child(G.wrap("Rapport ancien", 14, G.GOLD))
	var assessment: Dictionary = person.get("assessment", {})
	for section: Array in [["observed", "Faits relevés"], ["estimates", "Appréciations du recruteur"]]:
		var entries: Array = assessment.get(section[0], [])
		if entries.is_empty(): continue
		parent.add_child(G.section(section[1]))
		for entry: String in entries: parent.add_child(G.wrap(entry, 14, G.INK))

static func _money(value: Variant) -> String:
	return G.euros(value) if value is int or value is float else "Non communiqué"

static func _salary(value: Variant) -> String:
	return G.salary(value) if value is int or value is float else "Non communiqué"

static func _contract(parent: Container, person: Dictionary, source: String) -> void:
	parent.add_child(G.section("Conditions connues"))
	parent.add_child(G.wrap(("Indemnité au club : " if source == "interclub" else "Prime à la signature : ") + _money(person.get("fee")), 15, G.INK))
	parent.add_child(G.wrap(("Salaire proposé : " if source == "interclub" else "Salaire demandé : ") + _salary(person.get("salary")), 15, G.INK))
	if source == "interclub":
		parent.add_child(G.wrap("Échéance conservée : saison %s" % G.season_label(person.get("contractEnd", "—")), 15, G.INK))
	else:
		for term: Dictionary in person.get("terms", []):
			parent.add_child(G.section("%s saison(s) · %s échéances" % [G.n(term.get("years", "—")), G.n(term.get("payments", "—"))]))
			parent.add_child(G.wrap("Engagement connu : %s · prime %s et salaire %s" % [_money(term.get("knownCommitment")), _money(term.get("fee")), _salary(term.get("salary"))], 14, G.INK))

static func _squad(parent: Container, squad: Array, person: Dictionary) -> void:
	parent.add_child(G.section("Tes joueurs au même poste"))
	var peers: Array = squad.filter(func(member: Dictionary): return str(member.get("pos", "")) == str(person.get("pos", "")))
	if peers.is_empty(): parent.add_child(G.wrap("Aucun joueur à ce poste", 14))
	for member: Dictionary in peers:
		parent.add_child(G.section(str(member.get("name", "")), "%s ans · niveau %s" % [G.n(member.get("age", "—")), G.rating_text(member, true)]))
		parent.add_child(G.wrap("Contrat jusqu’à la saison %s · %s" % [G.season_label(member.get("contractEnd", "—")), _salary(member.get("salary"))], 14))

## Onglet Qualités du dossier d'un joueur d'un autre club : ses 36 qualités (chiffres, ou fourchettes si l'option de
## carrière « En fourchette » est active) et sa note au poste en lettre, comme sur la fiche d'un de nos joueurs.
static func qualites(app: Control, parent: Container, person: Dictionary) -> bool:
	var C: Variant = load("res://ui/immersive08/components.gd")
	var Commune: Variant = load("res://ui/immersive08/fiche_commune.gd")
	var D: Variant = load("res://ui/immersive08/primitives.gd")
	var Notation: Variant = load("res://ui/notation_staff.gd")
	var valeurs: Dictionary = load("res://ui/player_attributes.gd").detail(person, false)
	if valeurs.is_empty(): return false
	var zone := Control.new()
	zone.name = "ProspectQualites"
	zone.custom_minimum_size = Vector2(C.px(1480.0), C.px(420.0))
	parent.add_child(zone)
	var principaux: Variant = person.get("primaryPositions", [person.get("primaryPosition")])
	var numero := int(principaux[0]) if principaux is Array and not (principaux as Array).is_empty() and (principaux[0] is int or principaux[0] is float) else 0
	if numero >= 1 and numero <= 15:
		D.text(zone, 0, 34, "Au poste", 21, load("res://ui/charte.gd").IVOIRE_2, 600, 160)
		Notation.pastille_note(zone, 170.0, 24.0, Notation.lettre_poste(app.model, person, numero, false), 34.0, "ProspectNotePoste")
	Commune.grille_attributs(zone, Vector2(0, 52), Vector2(1480, 340), valeurs, "ProspectAttribute_", {"fourchettes": Commune.fourchettes(person)})
	return true
