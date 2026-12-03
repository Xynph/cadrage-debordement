extends RefCounted
const G = preload("res://ui/carnet_skin.gd")
const C = preload("res://ui/immersive08/components.gd")
const Editorial = preload("res://ui/entry_editorial.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")

static func _action(button: Button, primary: bool = false, height: int = 42) -> void:
	Editorial.action(button, primary, false, height)
	# Même police condensée que les titres de la page (« Personnalisation », « Jeu de base »).
	button.add_theme_font_override("font", C.BOLD)

static func page(app: Control, target_scope: String = "") -> Control:
	var window_size := app.get_window().size
	C.configure(window_size.y, window_size.x)
	var page := C.v(15)
	page.name = "CarnetPacks"
	C.fill(page)
	var autonome := target_scope.is_empty()
	var creation: bool = (app.pack_manager.scope if autonome else target_scope) == "creation"
	var edition := str({"world-champ":"MONDE", "world-nationale":"MONDE + NATIONALE", "world-japan":"MONDE + JAPON", "world-pacific":"MONDE + PACIFIQUE", "world":"MONDE"}.get(app.pack_manager.mode(target_scope), "FRANCE 30"))
	var installed: Array = app.pack_manager.installed(target_scope)
	var preview: Dictionary = app.pack_manager.preview(target_scope)
	var top := C.h(16)
	page.add_child(top)
	if autonome:
		var back := C.button("← Retour", app.pack_manager.back)
		back.name = "PackBack"
		_action(back)
		top.add_child(back)
	var heading := C.v(2)
	var importing := C.button("Importer un fichier", app.pack_manager.choose_file)
	importing.name = "PackImportZip"
	_action(importing)
	importing.disabled = app.waiting
	top.add_child(importing)
	# Packs abonnés sur le Steam Workshop : liste vide tant que Steamworks n'est pas configuré (steam/steam.json).
	var abonnes: Array = app.pack_manager.workshop_packs()
	for index in abonnes.size():
		var workshop_pack: Dictionary = abonnes[index]
		var subscribed := C.button("Workshop · fichier %d" % (index + 1), app.pack_manager.inspect.bind(str(workshop_pack.path)))
		subscribed.name = "PackWorkshop" + str(workshop_pack.item_id)
		_action(subscribed)
		subscribed.disabled = app.waiting
		top.add_child(subscribed)
	var calendar := C.button("Atelier calendrier", func(): preload("res://ui/competition_editor_view.gd").open(app))
	calendar.name = "OpenCompetitionEditor"
	_action(calendar)
	calendar.disabled = app.waiting
	# L'atelier crée une compétition à 14 clubs hors du Monde : recettes seulement (CD_MODES_HERITES=1).
	if app.model.get("meta", {}).get("legacyModes", false): top.add_child(calendar)
	else: calendar.queue_free()
	C.fill(heading)
	top.add_child(heading)
	var edition_label := C.label(("NOUVELLE CARRIÈRE" if creation else "CARRIÈRE EN COURS") + "  /  " + edition, 18, C.MUTED)
	edition_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	edition_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	edition_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	heading.add_child(edition_label)
	page.add_child(C.rule())

	var compatible: bool = creation or app.model.get("meta", {}).get("database", {}).get("active", false)
	var packs: Dictionary = app.model.get("packs", {})
	var selected: String = app.pack_manager.selected_id(target_scope)
	if not compatible:
		page.add_child(C.wrap("Cette carrière ne prend pas en charge les fichiers personnalisés.", 21, C.ALERT))
	var stockage := str(packs.get("storageWarning", ""))
	if not stockage.is_empty(): page.add_child(C.wrap(stockage, 21, C.ALERT))
	if not app.last_error.is_empty(): page.add_child(C.wrap(app.last_error, 21, C.ALERT))

	var inspected_id := str(preview.get("id", ""))
	var inspected_installed := installed.any(func(pack: Dictionary): return str(pack.id) == inspected_id)
	var layouts := C.h(20)
	page.add_child(layouts)
	var base_column := C.v(0)
	C.fill(base_column, false, .375)
	layouts.add_child(base_column)
	var pack_column := C.v(14)
	C.fill(pack_column, false, .625)
	layouts.add_child(pack_column)
	var picture_height := clampf(window_size.y * .235, 140, 330)
	_catalogue(app, base_column, selected, compatible, picture_height, target_scope)
	var analysing := not preview.is_empty() and not inspected_installed
	if analysing:
		_preview(app, pack_column, preview, target_scope)
	elif installed.is_empty():
		_empty(pack_column, picture_height)
	var featured: Dictionary = {}
	if not installed.is_empty():
		# After installation, surface the imported pack even if another pack is active.
		var spotlight_id := inspected_id if inspected_installed and app.last_command == "pack_install" else selected
		featured = installed[0]
		for pack: Dictionary in installed:
			if str(pack.id) == spotlight_id:
				featured = pack
				break
		_installed_card(app, pack_column, featured, selected, compatible, creation, true, 0 if analysing else picture_height, target_scope)
	if installed.size() > 1:
		pack_column.add_child(C.label("Autres fichiers installés", 28, C.IVORY, true, 700))
	for pack: Dictionary in installed:
		if pack.id != featured.id:
			_installed_card(app, pack_column, pack, selected, compatible, creation, false, 0, target_scope)

	page.add_child(C.rule())
	# Pied de page : l'état à gauche, la place réservée à Gabi (« Gabi · ? », « Visite ») à droite, sous le filet,
	# pour que ses boutons ne touchent jamais le filet du pied de page.
	var footer := C.h(16)
	footer.name = "PacksFooter"
	page.add_child(footer)
	var status := C.wrap("Analyse en cours…" if app.waiting else "RUGBY LEGACY 27     /     Installation locale", 18)
	C.fill(status)
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(status)
	if autonome: app.status = status
	# Un seul fichier détaillé : l’onglet tient sans défiler, les photos cèdent la hauteur qui manque.
	if installed.size() == 1 and not analysing:
		var ajuster := func(): _tenir_sans_defiler.call_deferred(page, picture_height)
		page.resized.connect(ajuster)
		page.visibility_changed.connect(ajuster)
	var slot := Control.new()
	slot.name = "PacksGabiSlot"
	slot.custom_minimum_size = Vector2(150, 34)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(slot)
	return page

static func _tenir_sans_defiler(page: Control, hauteur: float) -> void:
	if not is_instance_valid(page) or not page.is_visible_in_tree(): return
	var zone: Node = page.get_parent()
	while zone != null and not zone is ScrollContainer: zone = zone.get_parent()
	if zone == null or (zone as ScrollContainer).size.y <= 0: return
	var manque: float = (zone.get_child(0) as Control).get_combined_minimum_size().y - (zone as ScrollContainer).size.y
	for photo: Node in page.find_children("*", "TextureRect", true, false):
		if not photo.has_meta("photo_carnet"): continue
		var cadre := photo as Control
		var cible := clampf(cadre.custom_minimum_size.y - manque, minf(C.px(80), hauteur), hauteur)
		if not is_equal_approx(cible, cadre.custom_minimum_size.y): cadre.custom_minimum_size.y = cible

static func _empty(parent: Container, picture_height: float) -> void:
	var content := _section(parent, "Import local", "Importer un fichier", "match-tunnel", picture_height)
	for step in [["01", "Ouvrir le ZIP", "Choisis une archive sur ton ordinateur."], ["02", "Vérifier le contenu", "Consulte les clubs, joueurs, compétitions et médias fournis."], ["03", "Installer", "Le fichier devient disponible pour tes prochaines carrières."]]:
		content.add_child(C.rule())
		var line := C.h(14)
		line.name = "PackStep" + step[0]
		line.tooltip_text = step[2]
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		content.add_child(line)
		line.add_child(C.label(step[0], 23, Editorial.BRASS))
		var title := C.label(step[1], 23, C.IVORY, true, 700)
		line.add_child(title)

static func _section(parent: Container, caption: String, title: String, art: String = "", picture_height: float = 0, fill_height: bool = false, wrap_title: bool = false) -> VBoxContainer:
	var frame := PanelContainer.new()
	Editorial.surface(frame, Editorial.PANEL, Editorial.LINE, 1)
	if fill_height: C.fill(frame, true)
	parent.add_child(frame)
	var column := C.v(0)
	frame.add_child(column)
	if picture_height > 0: _picture(column, art, picture_height)
	var inset := C.margin(36)
	inset.add_theme_constant_override("margin_top", C.px(16))
	inset.add_theme_constant_override("margin_bottom", C.px(19))
	C.fill(inset, true)
	column.add_child(inset)
	var content := C.v(12)
	inset.add_child(content)
	var heading := C.h(14)
	content.add_child(heading)
	var titre := C.label(title, 52, C.IVORY, true, 700)
	if wrap_title: titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_child(C.fill(titre))
	if not caption.is_empty():
		var badge := PanelContainer.new()
		Editorial.surface(badge, Editorial.PANEL, Editorial.BRASS, 5)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.add_child(C.label(caption, 19, Editorial.BRASS, false))
		heading.add_child(badge)
	return content

static func _picture(parent: Container, art: String, height: float) -> void:
	var photo := C.photo(art, Vector2.ZERO, true, .56)
	photo.custom_minimum_size.y = height
	photo.set_meta("photo_carnet", true)
	parent.add_child(photo)

static func _catalogue(app: Control, parent: Container, selected: String, compatible: bool, picture_height: float, target_scope: String) -> void:
	var base_active := selected == "base"
	var content := _section(parent, "Actif" if base_active else "", "Jeu de base", "maquette-reality-base", picture_height, true)
	content.add_child(C.rule())
	var facts := C.h(18)
	content.add_child(facts)
	var database: Dictionary = app.pack_manager.database(target_scope)
	_fact(facts, app.pack_manager.playable_club_count(target_scope), "Clubs jouables")
	Editorial.divider(facts)
	_fact(facts, database.get("startingPlayerCount", database.get("playerCount", 0)), "Joueurs")
	# La règle des packs passe derrière un « i » (plus de phrase d'aide à l'écran).
	var regle := PastillesClub.info("Le calendrier et les règles restent inchangés.", "i", "PackBaseInfo")
	regle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	facts.add_child(regle)
	content.add_child(C.rule())
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(space)
	var base := C.button("Choisir le jeu de base", func(): app.pack_manager.select("base", target_scope))
	base.name = "PackUseBase"
	base.disabled = app.waiting or not compatible or base_active
	_action(base)
	base.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	content.add_child(base)

## Le nom du fichier n’est jamais affiché en titre (demande de Léo, 03/12) : « Ma personnalisation », puis « 2 », « 3 »…
## dans l’ordre d’installation. Un fichier pas encore installé prend le numéro suivant.
static func titre_personnalisation(app: Control, id: String, target_scope: String) -> String:
	var fichiers: Array = app.pack_manager.installed(target_scope)
	var rang := fichiers.size()
	for index in fichiers.size():
		if str(fichiers[index].get("id", "")) == id:
			rang = index
			break
	return "Ma personnalisation" if rang == 0 else "Ma personnalisation %d" % (rang + 1)

static func _installed_card(app: Control, parent: Container, pack: Dictionary, selected: String, compatible: bool, creation: bool, featured: bool, picture_height: float, target_scope: String) -> void:
	var id := str(pack.id)
	var active := id == selected
	var content := _section(parent, "Fichier personnalisé · actif" if active else "Fichier personnalisé · installé", titre_personnalisation(app, id, target_scope), "maquette-reality-pack", picture_height, false, not target_scope.is_empty())
	if featured:
		_inventory(content, pack, app.pack_manager.playable_club_count(target_scope))
		content.add_child(C.rule())
	else:
		var counts: Dictionary = pack.get("counts", {})
		content.add_child(C.wrap("%s joueurs · %s blasons de clubs" % [G.n(counts.get("players", 0)), G.n(counts.get("logos", 0))]))
	if active and not creation: return
	var actions := C.h(14)
	content.add_child(actions)
	if not active:
		var choice := C.button("UTILISER CE FICHIER  →", func(): app.pack_manager.select(id, target_scope), not creation)
		choice.disabled = app.waiting or not compatible
		_action(choice, not creation)
		actions.add_child(choice)
	if creation:
		actions.add_child(C.fill(Control.new()))
		var start := C.button("Nouvelle carrière", _create_with_pack.bind(app, id), true)
		start.name = "PackNewCareer" if featured else "PackNewCareer_" + id
		start.disabled = app.waiting or app.model.get("meta", {}).get("recoveryRequired", false)
		start.tooltip_text = "Choisir un club avec ce fichier"
		start.icon = C.icon_texture("arrow", Editorial.INK)
		start.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		start.expand_icon = true
		start.add_theme_constant_override("icon_max_width", C.px(31))
		start.custom_minimum_size.x = C.px(390)
		_action(start, true, maxi(42, C.px(66)) if featured else 42)
		actions.add_child(start)

static func _create_with_pack(app: Control, id: String) -> void:
	if app.waiting:
		app._refuse_action("Attends la fin du traitement avant de continuer.")
		return
	if id == app.pack_manager.selected_id("creation"):
		var pages = load("res://ui/immersive08/accueil_pages.gd")
		if pages.depuis_creation(app): pages.fermer(app)
		else: app._navigate("Création")
	else:
		app._command("pack_select", {"id":id, "scope":"creation", "mode":app.pack_manager.mode("creation")}, "Création")

static func _inventory(parent: VBoxContainer, pack: Dictionary, playable_clubs: int = -1) -> void:
	var counts: Dictionary = pack.get("counts", {})
	parent.add_child(C.rule())
	var tiles := C.h(12)
	parent.add_child(tiles)
	_fact(tiles, playable_clubs if playable_clubs > 0 else counts.get("clubs", 0), "Clubs jouables")
	Editorial.divider(tiles)
	_fact(tiles, counts.get("players", 0), "Joueurs")
	Editorial.divider(tiles)
	if counts.has("competitions"):
		_fact(tiles, counts.competitions, "Compétitions")
	else:
		_fact(tiles, counts.get("logos", 0), "Blasons")
	var media := [["Portraits", "%s portraits de joueurs" % G.n(int(counts.get("official", 0)) + int(counts.get("synthetic", 0)))]]
	var identities := "%s blasons de clubs" % G.n(counts.get("logos", 0))
	if counts.has("competitionLogos"):
		identities += " · %s logos de compétitions" % G.n(counts.competitionLogos)
	media.append(["Blasons et logos", identities])
	if counts.has("staff"):
		media.append(["Staff", "%s membres · %s portraits" % [G.n(counts.staff), G.n(int(counts.get("staffOfficial", 0)) + int(counts.get("staffSynthetic", 0)))]])
	if counts.has("cityPhotos") or counts.has("stadiumPhotos"):
		media.append(["Lieux", "%s villes en photo · %s stades en photo" % [G.n(counts.get("cityPhotos", 0)), G.n(counts.get("stadiumPhotos", 0))]])
	if counts.has("journalists") or counts.has("outlets"):
		media.append(["Presse", "%s journalistes · %s rédactions" % [G.n(counts.get("journalists", 0)), G.n(counts.get("outlets", 0))]])
	for item: Array in media:
		parent.add_child(C.rule())
		var line := C.h(16)
		parent.add_child(line)
		var label := C.label(item[0], 24, C.IVORY, true, 700)
		label.custom_minimum_size.x = C.px(225)
		line.add_child(label)
		line.add_child(C.fill(C.wrap(item[1], 19, C.IVORY)))

static func _fact(parent: Container, value: Variant, caption: String) -> void:
	var line := C.h(8)
	C.fill(line)
	parent.add_child(line)
	var number := C.label(G.n(value), 36, C.IVORY, true, 700)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(number)
	var label := C.wrap(caption, 22, C.IVORY)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(C.fill(label))

static func _preview(app: Control, parent: Container, pack: Dictionary, target_scope: String) -> void:
	var content := _section(parent, "Fichier personnalisé · prêt à installer", titre_personnalisation(app, str(pack.get("id", "")), target_scope), "", 0, false, not target_scope.is_empty())
	_inventory(content, pack, app.pack_manager.playable_club_count(target_scope))
	if pack.get("rightsStatus", "") == "not-cleared-for-public-distribution":
		content.add_child(C.wrap("Droits de redistribution publique des photos et logos à vérifier séparément."))
	var install := C.button("INSTALLER CE FICHIER", app.pack_manager.install.bind(target_scope), true)
	_action(install, true)
	install.disabled = app.waiting
	install.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	content.add_child(install)
