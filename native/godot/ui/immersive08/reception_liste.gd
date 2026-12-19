extends RefCounted
## Réception : rangée de filtres (états, services, favoris, archives) au-dessus des deux colonnes, puis, à gauche, la
## liste groupée par jour et la ligne d'un courrier avec ses réponses (maquette B, 08/12/2026).
const C = preload("res://ui/immersive08/components.gd")
const SeasonLabel = preload("res://ui/season_label.gd")
const Portraits = preload("res://ui/game_skin.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const Bandeau = preload("res://ui/bandeau_filtres.gd")
const Messages = preload("res://ui/immersive08/reception_messages.gd")
const AgentJoueur = preload("res://ui/agent_joueur.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")
const Identity = preload("res://ui/player_identity.gd")
const Expediteur = preload("res://ui/immersive08/expediteur_courrier.gd")
const Reponses = preload("res://ui/immersive08/reception_reponses.gd")
const Replie = preload("res://ui/immersive08/reception_replie.gd")

## Réponses sur la ligne d'un courrier à faire : hauteur de base, corps du texte et écart.
const ACTION_H := 36.0
const ACTION_TEXTE := 17
const ACTION_GAP := 8.0

## Rangée de filtres sur toute la largeur : Tous · Non lus · À faire, un filtre coloré par service qui a du courrier,
## les états rares quand ils existent (En attente, Infos), puis Favoris et Archives. Elle passe à la ligne si la place
## manque. Rend sa hauteur (unités du gabarit).
static func _list_filters(page: Control, app: Control, state: Dictionary, active: Array) -> float:
	var counts := Reading.counts(active, app.model)
	var neutre: bool = state.category == "Tous"
	# [légende, nom du bouton, dossier, état, service, couleur, icône, choisi, infobulle]
	var filters: Array = [
		["Tous %d" % active.size(), "InboxFolder0", 0, "all", "Tous", C.IVORY, "", state.folder == 0 and state.activity_filter == "all" and neutre, "Tous les messages"],
		["Non lus %d" % Canvas.unread(app), "InboxFolder1", 1, "all", "Tous", C.IVORY, "mail", state.folder == 1 and state.activity_filter == "all" and neutre, "Messages non lus"],
		["À faire %d" % counts.todo, "InboxActivity_todo", 0, "todo", "Tous", C.Charte.INTENSIF, "warning", state.folder == 0 and state.activity_filter == "todo", Reading.LABELS.todo + ". Les messages sans décision explicite restent des informations."],
	]
	for service: String in Canvas.SERVICES:
		var count := active.filter(func(message: Dictionary): return Canvas._service(message) == service).size()
		if count == 0 and state.category != service: continue
		filters.append(["%s %d" % [service, count], "InboxService_" + service, 0, "all", service, Messages.couleur(service), Canvas.SERVICE_ICONS.get(service, "home"), state.category == service, service])
	for key: String in ["waiting", "info"]:
		if int(counts[key]) == 0 and state.activity_filter != key: continue
		var mot: String = "En attente" if key == "waiting" else "Infos"
		filters.append(["%s %d" % [mot, int(counts[key])], "InboxActivity_" + key, 0, key, "Tous", C.MUTED, "", state.folder != 3 and state.activity_filter == key, Reading.LABELS[key]])
	filters = Replie.onglets(filters, counts)
	var favoris := active.filter(func(item: Dictionary): return state.marks.get(item.id, {}).get("favorite", false)).size()
	filters.append(["Favoris %d" % favoris, "InboxFolder2", 2, "all", "Tous", C.GOLD, "star", state.folder == 2 and neutre, "Messages favoris"])
	filters.append(["Archives %d" % Canvas.messages_archived(app), "InboxFolder3", 3, "all", "Tous", C.MUTED, "", state.folder == 3 and neutre, "Messages archivés"])
	# Petite fenêtre : cible minimale et marges serrées, pour laisser la hauteur à la lettre.
	var hauteur := C.reach(44)
	var marge := 4.0 if C.dense() else 8.0
	var x := 8.0
	var y := marge
	for filter: Array in filters:
		var chosen: bool = filter[7]
		var folder: int = filter[2]
		var activity: String = filter[3]
		var category: String = filter[4]
		var id: String = filter[1]
		var tone: Color = filter[5]
		var action := C.button(filter[0], func():
			state.folder = folder
			state.activity_filter = activity
			state.category = category
			if activity != "all": state.selected = ""
			state.scroll = 0
			Canvas._redraw(app,id), false, app.accent)
		action.name = id
		action.alignment = HORIZONTAL_ALIGNMENT_CENTER
		action.custom_minimum_size = Vector2.ZERO
		action.add_theme_font_size_override("font_size", C.font_px(19))
		for look in ["normal", "hover", "pressed", "focus"]:
			# Charte finale : filtre actif = pilule en aplat crème, texte panneau ; inactif = voile et contour de sa couleur.
			var pill := C.box(C.IVORY if chosen else Color(tone, .22 if look == "hover" else .10), C.Charte.OR if look == "focus" else Color.TRANSPARENT if chosen else Color(tone, .5), C.Charte.RAYON_PILULE, 12)
			pill.content_margin_top = 0; pill.content_margin_bottom = 0
			action.add_theme_stylebox_override(look, pill)
		action.tooltip_text = filter[8]
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			action.add_theme_color_override(key, C.Charte.PANNEAU if chosen else tone)
		var largeur := C.BOLD.get_string_size(action.text, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(19)).x / C.density + 34.0
		var icone: String = filter[6]
		if not icone.is_empty():
			action.icon = C.icon_texture(icone, C.Charte.PANNEAU if chosen else tone)
			action.expand_icon = true
			action.add_theme_constant_override("icon_max_width", C.px(20))
			largeur += 30.0
		if x > 8.0 and x + largeur > Canvas.PAGE.x - 8.0:
			x = 8.0
			y += hauteur + 8.0
		page.add_child(action)
		_poser_bouton(action, Rect2(x, y, largeur, hauteur))
		x += largeur + 8.0
	var total := y + hauteur + marge
	# Bandeau des filtres (demande de Léo du 21/11/2026) : la rangée dans un panneau teinté détouré.
	Bandeau.poser(page, Rect2(0, 0, Canvas.PAGE.x, total))
	return total

static func _list(card: Panel, app: Control, state: Dictionary, messages: Array, entries: Array, height: float) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "InboxMessageScroll"
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	D.place(scroll,Rect2(0,1,Canvas.LIST_WIDTH,height-2))
	var rows := C.v(0)
	rows.name = "InboxMessageRows"
	C.fill(rows)
	scroll.add_child(rows)
	if messages.is_empty():
		D.text(card,26,52,"Aucun message dans cette vue.",24,C.MUTED,600,Canvas.LIST_WIDTH-52)
	var section := ""
	var sections := 0
	var plan: Array = Replie.plan(app, state, entries)
	for element: Dictionary in plan:
		if element.has("vide"):
			Replie.vide(rows)
			continue
		if element.has("pile"):
			Replie.ligne(rows, app, state, element)
			section = ""
			continue
		var entry: Dictionary = element.entry
		var linked: Array = entry.messages
		if element.get("court", false):
			section = ""
			for item: Dictionary in linked: Replie.ligne_courte(rows, app, state, item)
			continue
		if entry.section != section:
			section = entry.section
			_day_heading(rows, section, sections)
			sections += 1
		if entry.get("selections", false):
			# Ouverte à la demande, et toujours quand le courrier ouvert en fait partie (jamais caché sous la ligne repliée).
			var ouverte: bool = state.expanded_threads.get(entry.key, false) or linked.any(func(item: Dictionary): return item.id == state.selected)
			_selections_row(rows, app, state, entry, ouverte)
			if ouverte:
				for item: Dictionary in linked: _row(rows, app, state, item)
			continue
		if linked.size() > 1:
			var default_open: bool = linked.any(func(item: Dictionary): return item.id == state.selected or Reading.status(item, app.model).key == "todo")
			var opened: bool = state.expanded_threads.get(entry.key, default_open)
			var title: String = str(linked[0].get("subject",linked[0].category))
			var notice: Dictionary = linked[0].get("calendar_notice",{})
			if not str(notice.get("opponent","")).is_empty(): title += " · " + str(notice.opponent)
			var context: Dictionary = linked[0].get("press_invitation",{}).get("context",{})
			if context.has_all(["season","week"]): title += " · %s / sem. %d" % [SeasonLabel.label(context.season),int(context.week)+1]
			var group_id := "InboxThread_" + str(entry.key).sha256_text().left(12)
			var key: String = entry.key
			var toggle := C.button(("▾ " if opened else "▸ ") + "%s · %d courriers" % [title,linked.size()], func():
				state.expanded_threads[key] = not opened
				Canvas._redraw(app, group_id), false, app.accent)
			toggle.add_theme_font_size_override("font_size", maxi(12, C.px(17)))
			toggle.custom_minimum_size.y = C.px(38)
			toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
			toggle.clip_text = true
			toggle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			toggle.name = group_id
			toggle.set_meta("thread_key", key)
			toggle.add_theme_stylebox_override("normal", C.box(Color(C.PANEL, 0), Color(C.LINE, .35), 0, 16))
			rows.add_child(toggle)
			if not opened: continue
		for item: Dictionary in linked: _row(rows, app, state, item)
	_blocking_notice(rows, app)
	scroll.set_deferred("scroll_vertical",int(state.scroll))

## En-tête de jour dans la liste (« AUJOURD'HUI », « HIER », date).
static func _day_heading(rows: Control, caption: String, index: int) -> void:
	var box := MarginContainer.new()
	box.name = "InboxDay_%d" % index
	box.add_theme_constant_override("margin_left", C.px(22))
	box.add_theme_constant_override("margin_top", C.px(16 if index > 0 else 10))
	box.add_theme_constant_override("margin_bottom", C.px(6))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := C.label(caption, 18, C.FAINT.lightened(.15), true, 700)
	label.name = "InboxDayLabel"
	box.add_child(label)
	rows.add_child(box)

## Ligne « Sélections · N » (direction A, 05/12/2026) : tous les courriers des sélections en une ligne, drapeaux des
## nations concernées (4 au plus, puis « +N »), point et pastille des non lus ; un clic déplie ou replie la liste.
static func _selections_row(rows: Control, app: Control, state: Dictionary, entry: Dictionary, ouverte: bool) -> void:
	var membres: Array = entry.messages
	var width := Canvas.LIST_WIDTH - 16
	var height := 86.0
	var key := str(entry.key)
	var row := C.button("", func():
		state.expanded_threads[key] = not ouverte
		# Repliée alors qu'un de ses courriers était ouvert : la lettre revient au premier courrier de la liste.
		if ouverte and membres.any(func(item: Dictionary): return item.id == state.selected): state.selected = ""
		Canvas._redraw(app, "InboxSelections"), false, app.accent)
	row.name = "InboxSelections"
	row.set_meta("thread_key", key)
	# Le chevron est le texte du bouton (comme les autres fils dépliables) : ▸ replié, ▾ déplié.
	row.text = "▾" if ouverte else "▸"
	row.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_theme_font_size_override("font_size", maxi(12, C.px(20)))
	row.custom_minimum_size = Vector2(width, height) * C.density
	row.accessibility_name = "Sélections · %d courriers" % membres.size()
	rows.add_child(row)
	load("res://ui/survol_ligne.gd").appliquer(row, false, Color(C.PANEL, 0), app.accent)
	var teinte := Messages.couleur("Sélections")
	D.rect(row, Rect2(0, 0, 4, height), teinte, 0).name = "InboxRowFamily"
	D.rect(row, Rect2(0, height - 1, width, 1), Color(C.LINE, .35), 1).name = "RowRule"
	var non_lus := membres.filter(func(item: Dictionary): return Canvas._any_unread(state.marks, item)).size()
	if non_lus > 0: D.rect(row, Rect2(14, 22, 12, 12), teinte, 6).name = "UnreadDot"
	var tuile := D.rect(row, Rect2(36, 12, 30, 30), Color(teinte, .14), 8, Color(teinte, .5))
	Canvas._icon(tuile, "flag", Rect2(6, 6, 18, 18), teinte)
	var titre := D.text(row, 78, 33, "Sélections · %d" % membres.size(), 17, teinte, 700, 150)
	titre.name = "InboxRowSender"
	# Repère « à faire » : réponses attendues (distinct des non-lus) et plus proche échéance.
	var a_faire := membres.filter(func(item: Dictionary): return Reading.status(item, app.model).key == "todo")
	row.set_meta("todo_count", a_faire.size())
	if not a_faire.is_empty():
		var echeance := ""
		for item: Dictionary in a_faire:
			echeance = Canvas._deadline(app, item)
			if not echeance.is_empty(): break
		var urgent: bool = a_faire.any(func(item: Dictionary): return Reading.status(item, app.model).urgent)
		var legende := ("! À FAIRE %d" if urgent else "À FAIRE %d") % a_faire.size() + ("" if echeance.is_empty() else " · " + echeance.to_upper())
		var ton: Color = Messages.ROUGE_BANDE if urgent else C.GOLD
		var largeur := minf(width - 330, C.font(700).get_string_size(legende, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, C.px(15))).x / C.density + 22)
		var repere := D.rect(row, Rect2(232, 14, largeur, 24), C.Charte.VOILE_DORE if ton == C.GOLD else Color(ton, .16), 6)
		repere.name = "InboxSelectionsTodo"
		D.text(repere, 10, 18, legende, 15, ton, 700, largeur - 14)
	var heure := str(membres[0].get("hour", ""))
	if not heure.is_empty(): D.text(row, width - 44, 33, heure, 16, C.FAINT.lightened(.2), 500, 80, HORIZONTAL_ALIGNMENT_RIGHT, true).name = "InboxRowHour"
	# Drapeaux des nations, du courrier le plus récent au plus ancien, chacun une fois.
	var codes: Array[String] = []
	var equipes: Array = app.model.get("international", {}).get("teams", []) if app.model.get("international") is Dictionary else []
	for item: Dictionary in membres:
		var nation := str(item.international_event.get("nation", ""))
		for equipe: Dictionary in equipes:
			var code := str(equipe.get("flagCode", ""))
			if str(equipe.get("id", "")) == nation and not code.is_empty() and not code in codes: codes.append(code)
	var x := 36.0
	for index in mini(codes.size(), 4):
		var texture := Identity.flag_texture(codes[index])
		if texture == null: continue
		var drapeau := TextureRect.new()
		drapeau.name = "SelectionsFlag%d" % index
		drapeau.texture = texture
		drapeau.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		drapeau.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		drapeau.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(drapeau)
		D.place(drapeau, Rect2(x, 56, 34, 22))
		x += 42
	if codes.size() > 4: D.text(row, x + 2, 73, "+%d" % (codes.size() - 4), 17, C.MUTED, 700, 60)
	elif codes.is_empty(): D.text(row, 36, 73, str(membres[0].get("subject", "")), 19, C.IVORY if non_lus > 0 else Color(C.IVORY, .62), 600, width - 120)
	if non_lus > 0:
		var pastille := D.rect(row, Rect2(width - 96, 54, 40, 24), Color(teinte, .16), 12)
		pastille.name = "InboxSelectionsUnread"
		D.text(pastille, 20, 18, str(non_lus), 15, teinte, 700, 38, HORIZONTAL_ALIGNMENT_CENTER)

## Une ligne de la liste, sur deux lignes (choix A de Léo, 23/11/2026) : pastille de catégorie colorée (icône + mot ;
## clic = filtre de la liste sur ce sujet), expéditeur et heure ; objet en gras si non lu, avec un point de la couleur
## de la catégorie ; étiquette « RÉPONSE REQUISE · échéance » (rouge, ⚠) et liseré rouge sur un courrier du club qui
## attend une décision, « À FAIRE » (doré) ou « ! URGENT » sinon. Un courrier à faire porte ses réponses en boutons
## sous cette étiquette (un clic envoie, sans ouvrir le courrier).
static func _row(rows: Control, app: Control, state: Dictionary, message: Dictionary) -> void:
	var id := Canvas._row_id(message)
	var selected: bool = message.id == state.selected
	var mark: Dictionary = state.marks.get(message.id, {})
	var is_unread: bool = Canvas._any_unread(state.marks, message)
	var count := Canvas.members(message).size()
	var reading := Reading.status(message, app.model)
	var tagged: bool = reading.key == "todo" or reading.urgent
	var requise := tagged and Messages.attend(app, message)
	# Répondu (par toi ou par Gabi) : ligne normale, sans rouge, avec une marque sobre « ✓ RÉPONDU ».
	var repondu := not tagged and Messages.repondu(app, message)
	var width := Canvas.LIST_WIDTH - 16
	var actions: Array = _row_actions(app, message) if tagged else []
	var due: String = Canvas._deadline(app, message) if tagged else ""
	# Avec des réponses sur la ligne, l'étiquette ne garde que l'échéance : les boutons disent qu'une réponse attend.
	var caption := ""
	if tagged:
		if actions.is_empty(): caption = ("RÉPONSE REQUISE" if requise else "! URGENT" if reading.urgent else "À FAIRE") + ("" if due.is_empty() else " · " + due.to_upper())
		else: caption = due.to_upper() if not due.is_empty() else "! URGENT" if reading.urgent else "À FAIRE"
	var tag_width := 0.0
	if tagged: tag_width = minf(width - 56, C.font(700).get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(15)).x / C.density + 22 + (22 if requise else 0))
	var layout := _action_layout(actions, width, tag_width)
	var height := 110.0 if tagged or repondu else 86.0
	if not actions.is_empty(): height = float(layout.bottom) + 10.0
	var row := C.button("", func():
		# Second clic d'un double clic sur une réponse : la ligne reconstruite est sous le curseur, elle ne s'ouvre pas.
		if Time.get_ticks_msec() - int(state.get("reponse_en_ligne", -1000)) < 500: return
		state.selected = message.id
		state.press_opened = message.id if message.has("press_invitation") else ""
		# Ouvrir = lu, dans tous les filtres (demande de Léo du 05/12/2026). Sous « Non lus », la ligne reste à sa place
		# jusqu’au prochain changement de filtre ou d’écran : la liste ne saute pas sous le curseur.
		Canvas._mark_members(state, message, "read", true)
		if state.folder == 1:
			for member: String in Canvas.members(message): state.garder_non_lus[member] = true
		Canvas._redraw(app, id), false, app.accent)
	row.name = id
	row.gui_input.connect(_message_key.bind(app, message.id))
	row.custom_minimum_size = Vector2(width, height) * C.density
	row.tooltip_text = message.text
	row.set_meta("message_text", message.text)
	row.set_meta("message_id", message.id)
	row.set_meta("message_count", count)
	row.accessibility_name = "%s%s · %s · %s" % ["Non lu · " if is_unread else "", "Réponse requise" if requise else reading.label, message.get("subject", message.category), message.text]
	rows.add_child(row)
	load("res://ui/survol_ligne.gd").appliquer(row, selected, Color(C.PANEL, 0), app.accent)
	if requise:
		D.rect(row, Rect2(0, 0, width, height), Color(Messages.ROUGE_BANDE, .10), 0).name = "InboxRowRequired"
		D.rect(row, Rect2(0, 0, 4, height), Messages.ROUGE_BANDE, 0).name = "InboxRowRequiredRule"
	D.rect(row, Rect2(0, height - 1, width, 1), Color(C.LINE, .35), 1).name = "RowRule"
	var service := Canvas._service(message)
	var teinte := Messages.couleur(service)
	# Direction A (05/12/2026) : barre de la couleur de la famille (le rouge « réponse requise » garde la sienne).
	if not requise: D.rect(row, Rect2(0, 0, 4, height), teinte, 0).name = "InboxRowFamily"
	var filtre := func():
		state.category = service
		if state.folder >= 2: state.folder = 0
		state.activity_filter = "all"
		state.scroll = 0
		Canvas._redraw(app, "InboxService_" + service)
	var hour := str(message.get("hour", ""))
	var meta_width := (84.0 if not hour.is_empty() else 0.0) + (30.0 if mark.get("favorite", false) else 0.0) + (54.0 if count > 1 else 0.0)
	if is_unread: D.rect(row, Rect2(14, 22, 12, 12), teinte, 6).name = "UnreadDot"
	var service_w := minf(Messages.largeur_pastille(service, 17), 250.0)
	var pill := Messages.pastille(row, Rect2(36, 12, service_w, 30), service, Canvas.SERVICE_ICONS.get(service, "home"), 17, filtre)
	pill.tooltip_text = service + " · " + Canvas._sender(app, message)
	# Courrier signé par un agent nommé : son visage devant son nom (même visage que dans sa fenêtre et la discussion).
	var sender_x := 36 + service_w + 12
	var agent := Canvas._mail_agent(app, message)
	# Visage du courrier (règle commune avec la fenêtre TRAITEMENT et le Bureau, choix de Léo du 04/12) : courrier médical
	# d'un seul joueur = son visage, sinon le médecin ; autre courrier = le joueur qui signe.
	if _sender_badge(row, app, message, Rect2(sender_x, 12, 30, 30)):
		sender_x += 40
	elif not agent.is_empty():
		AgentJoueur.poser_portrait(row, Rect2(sender_x, 12, 30, 30), agent, "InboxRowAgentFace").mouse_filter = Control.MOUSE_FILTER_IGNORE
		sender_x += 40
	var sender_full := Canvas._sender(app, message)
	var sender_room := width - (sender_x - 36) - 48 - 20 - meta_width
	var sender_label := D.text(row, sender_x, 33, _short_sender(sender_full, sender_room), 17, teinte, 600, sender_room)
	sender_label.name = "InboxRowSender"
	sender_label.tooltip_text = sender_full
	var meta_x := width - 18
	if not hour.is_empty():
		D.text(row, meta_x, 33, hour, 16, C.FAINT.lightened(.2), 500, 80, HORIZONTAL_ALIGNMENT_RIGHT, true).name = "InboxRowHour"
		meta_x -= 86
	if mark.get("favorite", false):
		Canvas._icon(row, "star", Rect2(meta_x - 18, 16, 18, 18), C.GOLD)
		meta_x -= 28
	if count > 1:
		var badge := D.rect(row, Rect2(meta_x - 48, 14, 46, 24), Color(C.MUTED, .12), 12, Color(C.MUTED, .5))
		badge.name = "InboxRowCount"
		D.text(badge, 23, 18, "×%d" % count, 15, C.IVORY, 700, 44, HORIZONTAL_ALIGNMENT_CENTER)
	var subject := str(message.get("subject", message.get("pack_subject", Canvas._subject(message.text))))
	var objet_deja_accorde := message.has("club_mail") or message.has("pack_subject")
	var title := D.text(row, 36, 72, "" if objet_deja_accorde else subject, 21, C.IVORY if is_unread else Color(C.IVORY, .62), 700 if is_unread else 500, width - 56)
	if objet_deja_accorde:
		title.text = subject
		title.tooltip_text = subject
	if tagged:
		var tone: Color = Messages.ROUGE_BANDE if requise or reading.urgent else C.GOLD
		var place: Vector2 = Vector2(36, 80) if actions.is_empty() else layout.tag
		# Doré : voile de la charte (jamais un aplat doré hors Continuer) ; rouge : voile de la bande « réponse requise ».
		var tag := D.rect(row, Rect2(place.x, place.y, tag_width, 24), C.Charte.VOILE_DORE if tone == C.GOLD else Color(tone, .16), 6)
		tag.name = "InboxTodoTag"
		var tx := 10.0
		if requise:
			var alerte := C.icon("warning", C.px(16), tone)
			tag.add_child(alerte)
			D.place(alerte, Rect2(8, 4, 16, 16))
			tx = 30.0
		D.text(tag, tx, 18, caption, 15, tone, 700, tag_width - tx - 6)
		for index in actions.size(): _action_button(row, app, actions[index], layout.rects[index])
	elif repondu:
		var marque := "✓ GABI A RÉPONDU" if ClubMail.delegated(app.model, message.club_mail) else "✓ RÉPONDU"
		var marque_w := C.font(700).get_string_size(marque, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, C.px(15))).x / C.density + 22
		var fait := D.rect(row, Rect2(36, 80, marque_w, 24), Color(C.Charte.GRIS_VERT, .12), 6)
		fait.name = "InboxRowAnswered"
		D.text(fait, 10, 18, marque, 15, C.Charte.GRIS_VERT, 700, marque_w - 14)

## Réponses portées par la ligne d'un courrier à faire : {name, label, color, icon, enabled, tooltip, action}.
## Courrier du club : ses réponses, « Le recevoir » quand l'entretien est possible, puis Gabi s'il accepte la
## délégation. Changement de date : les deux choix de préparation. Aucun effet n'est annoncé.
static func _row_actions(app: Control, message: Dictionary) -> Array:
	var result: Array = []
	if message.get("calendar_notice", {}).get("status") == "pending":
		for choix: Array in [["InboxRowRecalibrate", "Recaler la préparation", "recalibrate", "calendar"], ["InboxRowKeep", "Conserver la préparation", "keep", "check"]]:
			result.append({"name":choix[0], "label":choix[1], "color":Messages.couleur("Calendrier"), "icon":choix[3], "enabled":true, "tooltip":choix[1],
				"action":Reponses._decide_calendar_from_row.bind(app, message, choix[2])})
		return result
	var mail: Dictionary = message.get("club_mail", {})
	if mail.is_empty() or not ClubMail.awaiting(app.model, mail): return result
	var adjoint: Variant = mail.get("adjoint")
	# Un clic débite : le prix est écrit sur le bouton (celui de la réponse de Gabi sur « Gabi »).
	var prix_gabi := ""
	for option: Dictionary in mail.get("reponses", []):
		var id := str(option.get("id", ""))
		var prix := _prix(option)
		if adjoint is String and adjoint == id: prix_gabi = prix
		var dispo: bool = option.get("disponible", false)
		var infobulle := str(option.get("libelle", ""))
		if not dispo: infobulle += "\n" + str(option.get("raison", ""))
		elif adjoint is String and adjoint == id: infobulle += "\nAvis de Gabi"
		result.append({"name":"InboxRowReply_" + id, "label":str(option.get("libelle", "")) + prix, "color":Messages.genre(str(option.get("genre", "neutre")))[0], "icon":"",
			"enabled":dispo, "tooltip":infobulle, "action":Reponses._reply_from_row.bind(app, message, id, bool(option.get("ouvrir", false)))})
	var entretien: Dictionary = load("res://ui/conversation_panneau.gd").courrier(app.model, str(mail.get("id", "")))
	if not entretien.is_empty():
		result.append({"name":"InboxRowRecevoir", "label":"Reprendre l’entretien" if entretien.get("reprise", false) else "Le recevoir", "color":C.IVORY, "icon":"people",
			"enabled":true, "tooltip":"Le recevoir en tête à tête", "action":Reponses._receive_from_row.bind(app, message, str(entretien.get("playerId", "")), str(entretien.get("sujet", "")))})
	if adjoint is String:
		result.append({"name":"InboxRowDelegate", "label":"Gabi" + prix_gabi, "color":Messages.GABI, "icon":"people", "enabled":true, "tooltip":"Gabi répond à ta place",
			"action":Reponses._reply_from_row.bind(app, message, ClubMail.DELEGUER, false)})
	return result

## Montant d'une réponse disponible, prêt à suivre son libellé (« · 4 000 € » ; une recette garde son mot).
static func _prix(option: Dictionary) -> String:
	var suite := ""
	if not option.get("disponible", false): return suite
	for part: String in str(option.get("effets", "")).split(" · ", false):
		if part.contains("€"): suite += " · " + part.strip_edges().trim_prefix("Coût ")
	return suite

## Place des boutons (passage à la ligne) puis de l'échéance, à droite de la dernière ligne si elle y tient :
## {rects, tag, bottom}, en unités du gabarit dans la ligne.
static func _action_layout(actions: Array, width: float, tag_width: float) -> Dictionary:
	var rects: Array[Rect2] = []
	if actions.is_empty(): return {"rects":rects, "tag":Vector2.ZERO, "bottom":0.0}
	var left := 36.0
	var right := width - 14.0
	var h := Canvas._h(ACTION_H)
	var x := left
	var y := 84.0
	for action: Dictionary in actions:
		var w := C.BOLD.get_string_size(str(action.label), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(ACTION_TEXTE)).x / C.density + 28.0
		if not str(action.icon).is_empty(): w += 26.0
		# Jamais presque rond : un bouton aussi haut que large (« Lu ») se barre d'un trait au raccord des arrondis.
		w = clampf(w, h * 2.0, right - left)
		if x > left and x + w > right:
			x = left
			y += h + ACTION_GAP
		rects.append(Rect2(x, y, w, h))
		x += w + ACTION_GAP
	if x + tag_width > right: return {"rects":rects, "tag":Vector2(left, y + h + ACTION_GAP), "bottom":y + h + ACTION_GAP + 24.0}
	return {"rects":rects, "tag":Vector2(right - tag_width, y + (h - 24.0) / 2.0), "bottom":y + h}

## Bouton de réponse d'une ligne : voile et texte de la couleur de la famille de la réponse.
static func _action_button(row: Button, app: Control, spec: Dictionary, rect: Rect2) -> void:
	var tone: Color = spec.color
	var button := Button.new()
	button.name = str(spec.name)
	button.text = str(spec.label)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", C.BOLD)
	button.add_theme_font_size_override("font_size", C.font_px(ACTION_TEXTE))
	for look in ["normal", "hover", "pressed", "focus", "disabled"]:
		var teinte: Color = C.Charte.GRIS_VERT if look == "disabled" else tone
		var voile := .06 if look == "disabled" else .34 if look in ["hover", "pressed"] else .16
		var style := C.box(Color(teinte, voile), teinte if look in ["hover", "focus"] else Color(teinte, .55), C.Charte.RAYON_PILULE, 10)
		style.content_margin_top = 0; style.content_margin_bottom = 0
		C.Charte.sans_ombre(style)
		button.add_theme_stylebox_override(look, style)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: button.add_theme_color_override(key, tone.lightened(.25))
	button.add_theme_color_override("font_disabled_color", C.FAINT)
	if not str(spec.icon).is_empty():
		button.icon = C.icon_texture(str(spec.icon), tone)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", C.px(18))
	button.disabled = not spec.enabled or app.waiting
	button.tooltip_text = str(spec.tooltip)
	button.pressed.connect(spec.action)
	row.add_child(button)
	_poser_bouton(button, rect)

## Pose un bouton à texte construit hors de l'écran : tant qu'il n'y est pas, sa taille minimale est calculée avec la
## police par défaut, bien plus grande. La place est redonnée dès qu'il y entre.
static func _poser_bouton(bouton: Button, rect: Rect2) -> void:
	D.place(bouton, rect)
	bouton.ready.connect(func(): D.place(bouton, rect), CONNECT_ONE_SHOT)

## Notice en tête de la liste : un rendez-vous obligatoire passe avant tout le reste (#810), avec un accès direct.
static func _blocking_notice(rows: Control, app: Control) -> void:
	var blocking := Canvas._blocking(app)
	if blocking.is_empty(): return
	var notice := C.v(6)
	notice.name = "ContextualInvitationsBlocked"
	var why := C.wrap("Rendez-vous obligatoire : " + app.contextual_director.meeting_label(blocking),17,C.GOLD)
	C.fill(why)
	notice.add_child(why)
	if blocking.get("kind") == "press" and not blocking.get("completed", false):
		var go := C.button("OUVRIR LA CONFÉRENCE DE PRESSE", func(): app._open_press_conference(), false, app.accent)
		go.name = "ContextualOpenPress"
		go.add_theme_font_size_override("font_size", C.px(17))
		notice.add_child(go)
	rows.add_child(notice)
	rows.move_child(notice, 0)

## Expéditeur qui tient dans la place de la ligne (largeur en unités du gabarit) : le nom entier, sinon sans article,
## sinon avec « commission » en « comm. » et les mots longs abrégés ; jamais coupé par des points de suspension.
static func _short_sender(sender: String, room: float) -> String:
	var font := C.font(500)
	var size := C.font_px(17)
	var fits := func(text: String) -> bool: return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / C.density <= room
	if fits.call(sender): return sender
	var words := sender.split(" ")
	var bare := sender
	if words.size() > 1 and words[0].to_lower() in ["le", "la", "les", "l'"]: bare = " ".join(words.slice(1)); bare = bare.left(1).to_upper() + bare.substr(1)
	if fits.call(bare): return bare
	var abbreviations := {"commission":"Comm.", "directeur":"Dir.", "directrice":"Dir.", "entraîneur":"Entr.", "formation":"form.", "responsable":"Resp.", "préparateur":"Prép.", "médecin":"Méd."}
	var short: PackedStringArray = []
	for word in bare.split(" "):
		if abbreviations.has(word.to_lower()): short.append(str(abbreviations[word.to_lower()]))
		elif word.length() > 9: short.append(word.left(5) + ".")
		else: short.append(word)
	var result := " ".join(short)
	if fits.call(result): return result
	# Dernier recours : les petits mots de liaison tombent (« Dir. centre form. »).
	var kept: PackedStringArray = []
	for word in short:
		if kept.is_empty() or not word.to_lower() in ["du", "de", "des", "d'", "la", "le", "les", "l'"]: kept.append(word)
	return " ".join(kept)

## Visage rond devant l'expéditeur d'une ligne (InboxRowFace : joueur ; InboxRowDoctor : médecin) d'après la règle
## commune ui/immersive08/expediteur_courrier.gd ; faux si le courrier n'en a pas (l'agent ou rien, la pastille du
## service suffit).
static func _sender_badge(parent: Control, app: Control, message: Dictionary, area: Rect2) -> bool:
	var mail: Dictionary = message.club_mail if message.get("club_mail") is Dictionary else {}
	var visage := Expediteur.visage(mail, app.model.get("squad", []))
	return Expediteur.poser(parent, area, visage, "InboxRow") != null

static func _message_key(event: InputEvent, app: Control, message_id: String) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed: return
	if event.keycode not in [KEY_UP, KEY_DOWN, KEY_HOME, KEY_END]: return
	var rows: Node = app.root_content.find_child("InboxMessageRows", true, false)
	if rows == null: return
	var buttons: Array = rows.get_children().filter(func(node): return node is Button and node.has_meta("message_id"))
	var index := -1
	for position in buttons.size():
		if buttons[position].get_meta("message_id") == message_id: index = position; break
	if index < 0: return
	var next := clampi(index + (1 if event.keycode == KEY_DOWN else -1), 0, buttons.size()-1)
	if event.keycode == KEY_HOME: next = 0
	if event.keycode == KEY_END: next = buttons.size()-1
	app.get_viewport().set_input_as_handled()
	buttons[next].pressed.emit()
