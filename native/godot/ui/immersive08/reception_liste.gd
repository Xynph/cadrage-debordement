extends RefCounted
## Réception : la liste groupée par jour, sous la barre des vues (reception_filtres.gd) ; une ligne de courrier est
## dessinée par reception_ligne.gd (comme FM, Léo, 22/12/2026).
const C = preload("res://ui/immersive08/components.gd")
const SeasonLabel = preload("res://ui/season_label.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")
const Messages = preload("res://ui/immersive08/reception_messages.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")
const Identity = preload("res://ui/player_identity.gd")
const Expediteur = preload("res://ui/immersive08/expediteur_courrier.gd")
const Replie = preload("res://ui/immersive08/reception_replie.gd")
const Ligne = preload("res://ui/immersive08/reception_ligne.gd")

static func _list(card: Panel, app: Control, state: Dictionary, messages: Array, entries: Array, top: float, height: float) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "InboxMessageScroll"
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	D.place(scroll,Rect2(0,top,Canvas.LIST_WIDTH,height-1))
	var rows := C.v(0)
	rows.name = "InboxMessageRows"
	C.fill(rows)
	scroll.add_child(rows)
	if messages.is_empty() and not Replie.a_traiter(state):
		D.text(card,Ligne.MARGE_X,top+52,"Aucun courrier",24,C.MUTED,600,Canvas.LIST_WIDTH-52).name = "InboxAucunMessage"
	var section := ""
	var sections := 0
	var plan: Array = Replie.plan(state, entries)
	for element: Dictionary in plan:
		if element.has("vide"):
			Replie.vide(rows)
			continue
		var entry: Dictionary = element.entry
		var linked: Array = entry.messages
		if entry.section != section:
			section = entry.section
			_day_heading(rows, section, sections, Canvas._jour_relatif(app, linked[0]))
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
			toggle.custom_minimum_size.y = C.px(C.reach(38))
			toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
			toggle.clip_text = true
			toggle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			toggle.name = group_id
			toggle.set_meta("thread_key", key)
			toggle.add_theme_stylebox_override("normal", C.box(Color(C.PANEL, 0), Color(C.LINE, .35), 0, 16))
			rows.add_child(toggle)
			if not opened: continue
		for item: Dictionary in linked: _row(rows, app, state, item)
	if not messages.is_empty(): _conservation(rows, app)
	_blocking_notice(rows, app)
	scroll.set_deferred("scroll_vertical",int(state.scroll))

## Dernière ligne de la liste : combien de temps le courrier est gardé, et comment conserver une lettre.
static func _conservation(rows: Control, app: Control) -> void:
	var jours := Canvas.conservation(app.model)
	if jours <= 0: return
	var corps := C.font_px(18)
	var largeur := Canvas.LIST_WIDTH - 16
	var ligne := Control.new()
	ligne.name = "InboxConservation"
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var haut := Ligne.hauteur_texte(corps)
	ligne.custom_minimum_size = Vector2(largeur, haut * 2.0 + 44.0) * C.density
	rows.add_child(ligne)
	Ligne.texte(ligne, Rect2(Ligne.MARGE_X, 20, largeur - Ligne.MARGE_X * 2.0, haut), "Le courrier est gardé %s." % ("deux semaines" if jours == 14 else "%d jours" % jours), corps, C.MUTED, 500, "InboxConservationDuree", HORIZONTAL_ALIGNMENT_CENTER)
	var mot := "Une étoile conserve une lettre."
	var large := minf(Ligne.largeur_texte(mot, corps, 500) + 4.0, largeur - Ligne.MARGE_X * 2.0 - 26.0)
	var x := (largeur - large - 26.0) / 2.0
	Canvas._icon(ligne, "star-solid", Rect2(x, 24.0 + haut + (haut - 18.0) / 2.0, 18, 18), C.Charte.OR)
	Ligne.texte(ligne, Rect2(x + 26.0, 24.0 + haut, large, haut), mot, corps, C.MUTED, 500, "InboxConservationEtoile")

## En-tête de jour (« Mer 13 mars ») : bande des en-têtes de tableau, distincte des lignes rayées ; « Aujourd'hui » ou « Hier » à droite.
static func _day_heading(rows: Control, caption: String, index: int, relatif: String = "") -> void:
	var corps := C.font_px(18)
	var largeur := Canvas.LIST_WIDTH - 16
	var hauteur := Ligne.hauteur_texte(corps) + 12.0
	var bande := D.rect(rows, Rect2(0, 0, largeur, hauteur), C.Charte.BANDEAU_ENTETE)
	bande.name = "InboxDay_%d" % index
	bande.custom_minimum_size = Vector2(largeur, hauteur) * C.density
	C.Charte.sans_ombre(bande.get_theme_stylebox("panel") as StyleBoxFlat)
	Ligne.texte(bande, Rect2(Ligne.MARGE_X, 0, largeur - 200, hauteur), caption, corps, C.MUTED, 700, "InboxDayLabel", HORIZONTAL_ALIGNMENT_LEFT, true)
	if not relatif.is_empty(): Ligne.texte(bande, Rect2(largeur - Ligne.MARGE_X - 170, 0, 170, hauteur), relatif, corps, C.MUTED, 500, "InboxDayRelatif", HORIZONTAL_ALIGNMENT_RIGHT, true)

## Ligne « Sélections · N » (direction A, 05/12/2026) : tous les courriers des sélections en une ligne, drapeaux des
## nations concernées (4 au plus, puis « +N »), non lus comptés près de l'heure ; un clic déplie ou replie la liste.
static func _selections_row(rows: Control, app: Control, state: Dictionary, entry: Dictionary, ouverte: bool) -> void:
	var membres: Array = entry.messages
	var width := Canvas.LIST_WIDTH - 16
	var droite := width - Ligne.MARGE_X
	var haut1 := Ligne.rangee_haute()
	var corps := Ligne.corps_objet()
	var haut2 := Ligne.hauteur_texte(corps)
	var height := Ligne.MARGE_Y * 2.0 + haut1 + 4.0 + haut2
	var key := str(entry.key)
	var row := C.button("", func():
		state.expanded_threads[key] = not ouverte
		# Repliée alors qu'un de ses courriers était ouvert : la lettre revient au premier courrier de la liste.
		if ouverte and membres.any(func(item: Dictionary): return item.id == state.selected): state.selected = ""
		Canvas._redraw(app, "InboxSelections"), false, app.accent)
	row.name = "InboxSelections"
	row.set_meta("thread_key", key)
	row.custom_minimum_size = Vector2(width, height) * C.density
	row.accessibility_name = "Sélections · %d courriers" % membres.size()
	rows.add_child(row)
	Ligne.habiller(row, app, false, width, height)
	# Le chevron est le texte du bouton (comme les autres fils dépliables), dans la marge : ▸ replié, ▾ déplié.
	row.text = "▾" if ouverte else "▸"
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_theme_font_size_override("font_size", C.font_px(Ligne.T_EXPEDITEUR))
	for etat in ["normal", "hover", "pressed", "hover_pressed"]: row.get_theme_stylebox(etat).content_margin_left = C.px(6)
	var non_lus := membres.filter(func(item: Dictionary): return Canvas._any_unread(state.marks, item)).size()
	# Première rangée : drapeaux des nations, du courrier le plus récent au plus ancien, chacun une fois.
	var codes: Array[String] = []
	var equipes: Array = app.model.get("international", {}).get("teams", []) if app.model.get("international") is Dictionary else []
	for item: Dictionary in membres:
		var nation := str(item.international_event.get("nation", ""))
		for equipe: Dictionary in equipes:
			var code := str(equipe.get("flagCode", ""))
			if str(equipe.get("id", "")) == nation and not code.is_empty() and not code in codes: codes.append(code)
	var x := Ligne.GAUCHE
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
		D.place(drapeau, Rect2(x, Ligne.MARGE_Y + (haut1 - 20) / 2.0, 30, 20))
		x += 38
	if codes.size() > 4:
		Ligne.texte(row, Rect2(x, Ligne.MARGE_Y, 50, haut1), "+%d" % (codes.size() - 4), C.font_px(Ligne.T_EXPEDITEUR), C.MUTED, 600, "SelectionsFlagPlus")
		x += 46
	var fin := droite - Ligne.etiquette(row, "Sélections", droite, Ligne.MARGE_Y, haut1, non_lus == 0) - 12.0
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
		var repere := Control.new()
		repere.name = "InboxSelectionsTodo"
		repere.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(repere)
		D.place(repere, Rect2(x, Ligne.MARGE_Y, fin - x, haut1))
		Ligne.texte(repere, Rect2(0, 0, fin - x, haut1), legende, C.font_px(Ligne.T_ETIQUETTE), Messages.ROUGE_BANDE if urgent else C.GOLD, 700, "InboxSelectionsTodoMot", HORIZONTAL_ALIGNMENT_RIGHT)
	# Deuxième rangée : nombre de non lus, point et heure du plus récent.
	var y2 := Ligne.MARGE_Y + haut1 + 4.0
	var pris := Ligne.heure(row, str(membres[0].get("hour", "")), non_lus > 0, droite, y2, haut2)
	if non_lus > 0: Ligne.texte(row, Rect2(droite - pris - 44, y2, 40, haut2), str(non_lus), C.font_px(Ligne.T_EXPEDITEUR), C.IVORY, 700, "InboxSelectionsUnread", HORIZONTAL_ALIGNMENT_RIGHT)
	Ligne.texte(row, Rect2(Ligne.GAUCHE, y2, droite - pris - 60 - Ligne.GAUCHE, haut2), "Sélections · %d" % membres.size(), corps, C.IVORY if non_lus > 0 else C.Charte.IVOIRE_3, 700 if non_lus > 0 else 500, "InboxRowSubject")

## Une ligne de la liste (reception_ligne.gd).
static func _row(rows: Control, app: Control, state: Dictionary, message: Dictionary) -> void:
	Ligne.ligne(rows, app, state, message)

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
		go.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(17)))
		notice.add_child(go)
	rows.add_child(notice)
	rows.move_child(notice, 0)

## Expéditeur qui tient dans la place de la ligne (largeur en unités du gabarit) : le nom entier, sinon sans article,
## sinon avec « commission » en « comm. » et les mots longs abrégés ; jamais coupé par des points de suspension.
static func _short_sender(sender: String, room: float) -> String:
	var font := C.font(500)
	var size := C.font_px(Ligne.T_EXPEDITEUR)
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
