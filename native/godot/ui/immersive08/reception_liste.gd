extends RefCounted
## Réception : rangée de filtres (états, services, favoris, archives) au-dessus des deux colonnes, puis, à gauche, la
## liste groupée par jour et la ligne d'un courrier (maquette B, 08/12/2026).
const C = preload("res://ui/immersive08/components.gd")
const SeasonLabel = preload("res://ui/season_label.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")
const Bandeau = preload("res://ui/bandeau_filtres.gd")
const Messages = preload("res://ui/immersive08/reception_messages.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")
const Identity = preload("res://ui/player_identity.gd")
const Expediteur = preload("res://ui/immersive08/expediteur_courrier.gd")
const Replie = preload("res://ui/immersive08/reception_replie.gd")
const Ligne = preload("res://ui/immersive08/reception_ligne.gd")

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
	# Une seule rangée lisible : au besoin les pastilles des services perdent leur icône (la couleur et le mot restent), puis
	# leurs marges se resserrent. Seule une boîte de réception tout à fait pleine à une très petite fenêtre passe à la ligne.
	var niveau := _niveau_compact(filters)
	var marge_texte: float = [34.0, 30.0, 26.0][niveau]
	var ecart: float = [8.0, 6.0, 4.0][niveau]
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
		var largeur: float = C.BOLD.get_string_size(action.text, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(19)).x / C.density + marge_texte
		var icone: String = filter[6]
		if not icone.is_empty() and niveau == 0:
			action.icon = C.icon_texture(icone, C.Charte.PANNEAU if chosen else tone)
			action.expand_icon = true
			action.add_theme_constant_override("icon_max_width", C.px(20))
			largeur += 30.0
		if x > 8.0 and x + largeur > Canvas.PAGE.x - 8.0:
			x = 8.0
			y += hauteur + 8.0
		page.add_child(action)
		_poser_bouton(action, Rect2(x, y, largeur, hauteur))
		x += largeur + ecart
	var total := y + hauteur + marge
	# Bandeau des filtres (demande de Léo du 21/11/2026) : la rangée dans un panneau teinté détouré.
	Bandeau.poser(page, Rect2(0, 0, Canvas.PAGE.x, total))
	return total

## Largeur (unités de la page) de la rangée de pastilles au niveau de compacité donné.
static func largeur_rangee(filters: Array, niveau: int) -> float:
	var total := 0.0
	for filter: Array in filters:
		total += C.BOLD.get_string_size(str(filter[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(19)).x / C.density + [34.0, 30.0, 26.0][niveau] + [8.0, 6.0, 4.0][niveau]
		if niveau == 0 and not str(filter[6]).is_empty(): total += 30.0
	return total

## Premier niveau de compacité (0 icônes et marges larges, 1 sans icône, 2 marges serrées) qui tient sur une seule rangée.
static func _niveau_compact(filters: Array) -> int:
	for niveau in 3:
		if largeur_rangee(filters, niveau) <= Canvas.PAGE.x - 16.0: return niveau
	return 2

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
		var entry: Dictionary = element.entry
		var linked: Array = entry.messages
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
			toggle.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(17)))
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
	var height := 70.0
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
	row.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(20)))
	row.custom_minimum_size = Vector2(width, height) * C.density
	row.accessibility_name = "Sélections · %d courriers" % membres.size()
	rows.add_child(row)
	load("res://ui/survol_ligne.gd").appliquer(row, false, Color(C.PANEL, 0), app.accent)
	var teinte := Messages.couleur("Sélections")
	D.rect(row, Rect2(0, 0, 4, height), teinte, 0).name = "InboxRowFamily"
	D.rect(row, Rect2(0, height - 1, width, 1), Color(C.LINE, .35), 1).name = "RowRule"
	var non_lus := membres.filter(func(item: Dictionary): return Canvas._any_unread(state.marks, item)).size()
	if non_lus > 0: D.rect(row, Rect2(14, 29, 12, 12), teinte, 6).name = "UnreadDot"
	var tuile := D.rect(row, Rect2(36, 8, 30, 30), Color(teinte, .14), 8, Color(teinte, .5))
	Canvas._icon(tuile, "flag", Rect2(6, 6, 18, 18), teinte)
	var titre := D.text(row, 78, 30, "Sélections · %d" % membres.size(), 18, teinte, 700, 150)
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
		var largeur := minf(width - 330, C.font(700).get_string_size(legende, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(15))).x / C.density + 22)
		var repere := D.rect(row, Rect2(232, 8, largeur, 24), C.Charte.VOILE_DORE if ton == C.GOLD else Color(ton, .16), 6)
		repere.name = "InboxSelectionsTodo"
		D.text(repere, 10, 18, legende, 15, ton, 700, largeur - 14)
	var heure := str(membres[0].get("hour", ""))
	if not heure.is_empty(): D.text(row, width - 44, 30, heure, 16, C.FAINT.lightened(.2), 500, 80, HORIZONTAL_ALIGNMENT_RIGHT, true).name = "InboxRowHour"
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
		D.place(drapeau, Rect2(x, 40, 36, 24))
		x += 44
	if codes.size() > 4: D.text(row, x + 2, 58, "+%d" % (codes.size() - 4), 18, C.MUTED, 700, 60)
	elif codes.is_empty(): D.text(row, 36, 58, str(membres[0].get("subject", "")), 19, C.IVORY if non_lus > 0 else Color(C.IVORY, .62), 600, width - 120)
	if non_lus > 0:
		var pastille := D.rect(row, Rect2(width - 100, 38, 52, 26), Color(teinte, .16), 13)
		pastille.name = "InboxSelectionsUnread"
		D.text(pastille, 26, 19, str(non_lus), 17, teinte, 700, 50, HORIZONTAL_ALIGNMENT_CENTER)

## Une ligne de la liste (demande de Léo, 19/12/2026 : « moins d'infos, comme sur FM »), sur deux lignes : visage et
## expéditeur, icône d'urgence et heure ; objet dessous, en gras si non lu. Réponses, échéance, famille et « répondu »
## se lisent dans le panneau de droite (reception_ligne.gd).
static func _row(rows: Control, app: Control, state: Dictionary, message: Dictionary) -> void:
	Ligne.ligne(rows, app, state, message)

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
