extends RefCounted
## Réception, gabarits d'un courrier : coupure de journal (presse) et bilan de l'infirmerie (médical).
const BanqueImages = preload("res://ui/banque_images.gd")
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Link = preload("res://ui/entity_link.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const CompteRendu = preload("res://ui/immersive08/compte_rendu_carte.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")

## Coupure de journal : carte crème, titre du média, rubrique, grand titre, chapeau en italique, texte sur deux
## colonnes, photo seulement si la banque d'images en a une pour ce papier (aucun cadre vide).
static func _clipping(app: Control, message: Dictionary, mail: Dictionary, width: float) -> Control:
	var ink := C.Charte.CREME
	var paper := PanelContainer.new()
	paper.name = "InboxPressClipping"
	# Coupure de presse : titre, rubrique et colonnes sur une carte sombre, comme le reste du courrier ouvert.
	var style := C.box(C.Charte.PANNEAU_2, Color.TRANSPARENT, 12, 34)
	C.Charte.sans_ombre(style)
	paper.add_theme_stylebox_override("panel", style)
	paper.custom_minimum_size.x = C.px(width)
	var column := C.v(10)
	paper.add_child(column)
	var masthead := C.h(16)
	var media := C.label(str(mail.get("expediteur", "La presse")), 40, ink, true, 800)
	media.name = "InboxPressMedia"
	C.fill(media)
	masthead.add_child(media)
	var stamp := Canvas._short_date(Canvas._day(message), "", true)
	var dateline := C.label(stamp.left(1).to_upper() + stamp.substr(1) + "\nRugby", 16, Color(ink,.7), false, 500)
	dateline.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	masthead.add_child(dateline)
	column.add_child(masthead)
	var rule := ColorRect.new()
	rule.color = Color(ink,.85)
	rule.custom_minimum_size.y = maxi(2, C.px(4))
	column.add_child(rule)
	var rubrique := C.label(Canvas.RUBRIQUES.get(str(mail.get("type", "")), "SPORT"), 17, C.Charte.DORE, true, 700)
	rubrique.name = "InboxPressRubrique"
	column.add_child(rubrique)
	var headline := C.wrap("", 54, ink, true, 800)
	headline.text = str(mail.get("sujet", message.get("subject", "")))
	headline.name = "InboxPressHeadline"
	column.add_child(headline)
	# Compte rendu du match en carte (idée FM n°19, choix de Léo du 23/11) : sur l'article du dernier match seulement.
	var carte_match: Control = CompteRendu.carte(app, mail, width - 68.0)
	if carte_match != null: column.add_child(carte_match)
	var paragraphs: Array[String] = []
	for part in str(mail.get("corps", "")).replace("\r", "").split("\n"):
		if not part.strip_edges().is_empty(): paragraphs.append(part.strip_edges())
	if paragraphs.size() > 1:
		var lead := C.wrap(paragraphs[0], 24, Color(ink,.82), false, 500)
		lead.name = "InboxPressLead"
		var slanted := FontVariation.new()
		slanted.base_font = C.BODY
		slanted.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
		lead.add_theme_font_override("font", slanted)
		column.add_child(lead)
		paragraphs.remove_at(0)
	# Deux colonnes équilibrées au nombre de caractères.
	var total := 0
	for part in paragraphs: total += part.length()
	var left: Array[String] = []
	var right: Array[String] = []
	var used := 0
	for part in paragraphs:
		if used < total / 2.0 or left.is_empty(): left.append(part); used += part.length()
		else: right.append(part)
	if right.is_empty() and left.size() == 1 and left[0].length() > 220:
		var words := left[0].split(" ")
		var half := words.size() / 2
		right.append(" ".join(words.slice(half)))
		left[0] = " ".join(words.slice(0, half))
	var columns := C.h(28)
	columns.name = "InboxPressColumns"
	for side: Array in [left, right]:
		if side.is_empty(): continue
		var text := C.wrap("\n\n".join(PackedStringArray(side)), 22, ink, false, 500)
		text.add_theme_constant_override("line_spacing", C.px(5))
		C.fill(text)
		text.name = "InboxPressColumn%d" % columns.get_child_count()
		columns.add_child(text)
	var photo_id := Canvas.photo_resultat(str(mail.get("corps", "")) + " " + str(mail.get("sujet", "")))
	if photo_id != "mail-pitch" and BanqueImages.texture(photo_id) != null:
		var picture := C.photo(photo_id, Vector2(C.px(220), C.px(160)))
		picture.name = "InboxPressPhoto"
		picture.custom_minimum_size = Vector2(C.px(220), C.px(160))
		picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		columns.add_child(picture)
	column.add_child(columns)
	var answered := ClubMail.answer(app.model, mail)
	if not answered.is_empty() or str(mail.get("status", "")) == "classe":
		var after := str(message.get("text", "")).get_slice("\n\n— ", 1)
		var note := after.substr(after.find("\n\n") + 2) if after.find("\n\n") >= 0 else ""
		if not note.strip_edges().is_empty():
			var receipt := C.wrap(note.strip_edges(), 18, Color(ink,.75), false, 600)
			receipt.name = "InboxPressReceipt"
			column.add_child(receipt)
	return paper

## Marge à droite du texte de chaque colonne du tableau (px de mise en page), pour ne jamais coller la colonne voisine.
const INFIRMARY_GUTTER := 16.0
## Colonnes [titre, clé de tri, part de la largeur] ; « JOUEUR » porte le visage, le nom et le (i) ; « BLESSURE » est la plus large.
const INFIRMARY_COLUMNS := [["JOUEUR", "name", .25], ["POSTE", "pos", .15], ["BLESSURE", "injury", .25], ["RETOUR ESTIMÉ", "back", .16], ["PROCHAIN MATCH", "status", .19]]
const INFIRMARY_FACE := 34.0
const INFIRMARY_INFO := 28.0

## Tableau de l'infirmerie (données réelles de la partie) : joueurs blessés et en reprise, retour estimé et statut
## pour la prochaine rencontre (forfait rouge, apte vert, risque doré).
static func infirmary_rows(model: Dictionary) -> Array[Dictionary]:
	var today := str(model.get("meta", {}).get("calendarToday", ""))
	var medical: Array = model.get("clubLife", {}).get("clubSupport", {}).get("medical", {}).get("players", [])
	var stages := {}
	for record: Variant in medical:
		if record is Dictionary: stages[str(record.get("id", ""))] = record
	var result: Array[Dictionary] = []
	for player: Dictionary in model.get("squad", []):
		var weeks := float(player.get("injury", 0)) if (player.get("injury") is int or player.get("injury") is float) else 0.0
		var record: Dictionary = stages.get(str(player.get("id", "")), {})
		var condition := float(player.get("condition", 100)) if (player.get("condition") is int or player.get("condition") is float) else 100.0
		var row := {"id":str(player.id), "name":str(player.get("name", "")), "pos":str(player.get("pos", "")), "weeks":weeks, "player":player}
		if weeks > 0:
			row.injury = ClubMail.injury_label(model, player) if not ClubMail.retour_commotion(player).is_empty() else "%s · %s" % [ClubMail.injury_label(model, player), P.plural(ceili(weeks), "semaine", "semaines")]
			row.back = ("≈ " + Canvas._short_date(Canvas._shift(today, roundi(weeks * 7)), today, false)) if today.length() >= 10 else "%d sem." % ceili(weeks)
			# Commotion : la date du protocole fait foi.
			var commotion: Variant = player.get("commotion")
			if commotion is Dictionary and bool(commotion.get("enCours", false)) and str(commotion.get("retour", "")).length() >= 10:
				row.back = Canvas._short_date(str(commotion.retour), today, false)
			row.status = "Forfait"; row.tone = "alert"
		elif str(record.get("stage", "")) == "reprise":
			var risky := condition < 80.0
			row.injury = "En reprise · condition %d %%" % roundi(condition)
			row.back = "Rétabli"
			row.status = "Risque" if risky else "Apte"; row.tone = "gold" if risky else "mint"
		elif condition < Canvas.INCERTAIN:
			# Ni blessé ni en reprise : fatigué. « Gêne · À évaluer » sous un courrier « Aucun blessé » se lisait comme une blessure.
			row.injury = "Fatigue · condition %d %%" % roundi(condition)
			row.back = "Pas blessé"
			row.status = "Incertain"; row.tone = "gold"; row.weeks = -1.0
		else: continue
		result.append(row)
	result.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.weeks) > float(b.weeks))
	return result

## Disponibilité d'un joueur ni blessé ni en reprise : « Incertain · condition N % » sous le seuil du tableau de l'infirmerie, sinon « Apte »
## (même règle que `infirmary_rows`, pour que le panneau « Concerné » et le tableau disent la même chose).
static func condition_label(player: Dictionary) -> String:
	var condition := float(player.get("condition", 100)) if (player.get("condition") is int or player.get("condition") is float) else 100.0
	return ("Incertain · %d %%" % roundi(condition)) if condition < Canvas.INCERTAIN else "Apte"

## Hauteur (px) d'un libellé à retour à la ligne, à sa largeur minimale : lignes réelles de la police, sans coupure.
static func wrapped_height(label: Label) -> float:
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var flags := TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_MANDATORY
	var lines := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, label.custom_minimum_size.x - C.px(INFIRMARY_GUTTER), size, -1, flags).y
	return ceilf(lines) + C.px(10)

## Teinte (jeton de la charte) et pictogramme de chaque statut ; le mot est toujours écrit dans la pastille.
const INFIRMARY_TONES := {"alert":{"couleur":Charte.PERTE, "icone":"warning"}, "gold":{"couleur":Charte.INTENSIF, "icone":"hourglass"},
	"mint":{"couleur":Charte.GAIN, "icone":"check"}}
## Rang de tri des statuts (le plus grave d'abord en ordre décroissant).
const INFIRMARY_RANKS := {"Forfait":3, "Incertain":2, "Risque":1, "Apte":0}
## Tri courant des en-têtes (clic = tri, second clic = sens inverse) : retour estimé, le plus long d'abord.
static var _tri := "back"
static var _descendant := true

static func _compare(a: Dictionary, b: Dictionary, key: String) -> int:
	var order := 0
	match key:
		"name": order = str(a.name).naturalnocasecmp_to(str(b.name))
		"pos": order = str(a.pos).naturalnocasecmp_to(str(b.pos))
		"injury": order = str(a.injury).naturalnocasecmp_to(str(b.injury))
		"back": order = signi(int(float(a.weeks) - float(b.weeks)))
		"status": order = int(INFIRMARY_RANKS.get(str(a.status), 0)) - int(INFIRMARY_RANKS.get(str(b.status), 0))
	return order

static func _sort(rows: Array[Dictionary]) -> void:
	var key := _tri
	var down := _descendant
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var order := _compare(a, b, key)
		if order == 0: return str(a.name).naturalnocasecmp_to(str(b.name)) < 0
		return order > 0 if down else order < 0)

## Pastille d'état : voile de la teinte, pictogramme et mot (jamais la couleur seule).
static func _pill(word: String, color: Color, icon: String, caption_name: String = "") -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := C.box(Color(color, .15), Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
	style.content_margin_left = C.px(10)
	style.content_margin_right = C.px(12)
	style.content_margin_top = C.px(3)
	style.content_margin_bottom = C.px(3)
	Charte.sans_ombre(style)
	pill.add_theme_stylebox_override("panel", style)
	var inner := C.h(8)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(inner)
	var picto := C.icon(icon, 20, color)
	picto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(picto)
	var caption := C.label(word, 20, color, true, 700)
	if not caption_name.is_empty(): caption.name = caption_name
	inner.add_child(caption)
	return pill

static func _heading_cell(text: String, key: String, width: float, action: Callable) -> Button:
	var button := Button.new()
	button.name = "InboxInfirmarySort_" + key
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(C.px(width), C.px(C.reach(36)))
	button.add_theme_font_override("font", Charte.TITRE_GRAS)
	button.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(16)))
	for look in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(look, C.box(Charte.PANNEAU_3 if look == "hover" else Color.TRANSPARENT, Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
	button.tooltip_text = "Trier : " + text.to_lower()
	button.set_meta("titre", text)
	button.pressed.connect(action)
	return button

static func _heading_refresh(header: Control) -> void:
	for button: Node in header.get_children():
		var key := str(button.name).trim_prefix("InboxInfirmarySort_")
		var active := key == _tri
		(button as Button).text = str(button.get_meta("titre")) + ((" ▼" if _descendant else " ▲") if active else "")
		for color_key in ["font_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(color_key, Charte.IVOIRE if active else Charte.IVOIRE_3)
		button.add_theme_color_override("font_hover_color", Charte.IVOIRE)

## Une ligne : visage, nom (lien vers la fiche, (i) pour la mini-fiche), poste, blessure, retour, pastille d'état.
## Survol de ligne ; un clic sur la ligne ouvre la fiche comme le nom.
static func _line(app: Control, data: Dictionary, index: int, widths: Array) -> PanelContainer:
	var tones: Dictionary = INFIRMARY_TONES[data.tone]
	var tone: Color = tones.couleur
	var line := PanelContainer.new()
	line.name = "InboxInfirmaryLine_%d" % index
	var normal := C.box(Color(Charte.PANNEAU_3, 0), Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
	var hover := C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
	Charte.sans_ombre(normal)
	Charte.sans_ombre(hover)
	line.add_theme_stylebox_override("panel", normal)
	line.mouse_entered.connect(func(): line.add_theme_stylebox_override("panel", hover))
	line.mouse_exited.connect(func(): line.add_theme_stylebox_override("panel", normal))
	var row := C.h(0)
	row.name = "InboxInfirmaryRow_%d" % index
	row.set_meta("player_id", data.id)
	line.add_child(row)
	var height := 0.0
	# Visage du joueur (même portrait que l'Effectif).
	var player: Dictionary = data.player
	var face := PanelContainer.new()
	face.name = "InboxInfirmaryFace_%d" % index
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.clip_contents = true
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.custom_minimum_size = Vector2(C.px(INFIRMARY_FACE), C.px(INFIRMARY_FACE))
	face.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
	var portrait := G.portrait_lazy(int(player.get("portraitIndex", 0)), C.px(INFIRMARY_FACE), player)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(portrait)
	row.add_child(face)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(C.px(10), 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	var target := C.reach(48)
	# Place du (i), en pixels réels : sa taille (14 px au moins) + son décalage de 4 px + une marge ; jamais moins que le gabarit.
	var reserve_px := maxi(C.px(INFIRMARY_INFO), maxi(14, C.px(18)) + 10)
	if Link.available(app, "player", data.id):
		var name_button := C.button(str(data.name), func(): pass)
		Link.bind(name_button, app, Link.target("player", data.id), str(data.name))
		C.style_bouton_lien(name_button, 21, true)
		CarteSurvol.lier_info(app, name_button, str(data.id), "squad", Callable(), false)
		name_button.name = "InboxInfirmaryPlayer_%d" % index
		name_button.set_meta("player_id", str(data.id))
		name_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		# Le (i) de la carte joueur se pose juste à droite du nom : on réserve sa place pour qu'il ne morde pas la colonne suivante.
		name_button.custom_minimum_size = Vector2(C.px(float(widths[0]) - INFIRMARY_FACE - 10.0) - reserve_px, C.px(target))
		name_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		row.add_child(name_button)
		var reserve := Control.new()
		reserve.custom_minimum_size = Vector2(reserve_px, 0)
		reserve.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(reserve)
		line.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: name_button.pressed.emit())
		line.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	else:
		var inert := C.label(str(data.name), 21, Charte.IVOIRE_3, false, 500)
		inert.custom_minimum_size = Vector2(C.px(float(widths[0]) - INFIRMARY_FACE - 10.0), C.px(target))
		inert.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(inert)
	height = maxf(height, C.px(target))
	# Poste, blessure, retour : textes entiers (retour à la ligne, jamais d'ellipse) ; le retour porte la teinte du statut.
	var values := [[str(data.pos), Charte.IVOIRE_2, 500, false], [str(data.injury), Charte.IVOIRE_2, 500, false], [str(data.back), tone, 700, true]]
	for step in values.size():
		var value: Array = values[step]
		var cell := C.label(value[0], 21, value[1], bool(value[3]), value[2])
		cell.custom_minimum_size = Vector2(C.px(float(widths[step + 1])), C.px(target))
		cell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var gutter := StyleBoxEmpty.new()
		gutter.content_margin_right = C.px(INFIRMARY_GUTTER)
		cell.add_theme_stylebox_override("normal", gutter)
		cell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		cell.custom_minimum_size.y = maxf(cell.custom_minimum_size.y, wrapped_height(cell))
		cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(cell)
		height = maxf(height, cell.custom_minimum_size.y)
	var status_cell := MarginContainer.new()
	status_cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_cell.custom_minimum_size = Vector2(C.px(float(widths[4])), 0)
	var pill := _pill(str(data.status), tone, str(tones.icone), "InboxInfirmaryStatus")
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_cell.add_child(pill)
	row.add_child(status_cell)
	line.custom_minimum_size.y = height
	return line

static func _fill(app: Control, body: VBoxContainer, rows: Array[Dictionary], widths: Array) -> void:
	for child: Node in body.get_children():
		body.remove_child(child)
		child.queue_free()
	for index in rows.size():
		var separator := ColorRect.new()
		separator.color = Color(C.LINE, .5)
		separator.custom_minimum_size.y = 1
		separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(separator)
		body.add_child(_line(app, rows[index], index, widths))

static func _infirmary(app: Control, width: float) -> Control:
	var table := C.v(0)
	table.name = "InboxInfirmary"
	table.add_child(C.label("BILAN DE L'INFIRMERIE", 20, Charte.CREME, true, 700))
	var rows := infirmary_rows(app.model)
	if rows.is_empty():
		# Effectif au complet : une pastille (pictogramme + mot court), aucune phrase.
		var none := _pill("Effectif au complet", Charte.GAIN, "check")
		none.name = "InboxInfirmaryEmpty"
		none.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		table.add_child(none)
		return table
	var widths: Array = INFIRMARY_COLUMNS.map(func(column: Array) -> float: return width * float(column[2]))
	# En-têtes triables : clic = tri sur la colonne, second clic = sens inverse ; flèche ▲/▼ sur la colonne triée.
	var header := C.h(0)
	header.name = "InboxInfirmaryHeader"
	table.add_child(header)
	# Lignes sous un en-tête figé : elles défilent dessous si elles dépassent INFIRMARY_MAX_ROWS (px de mise en page), aucune n'est masquée.
	var body := C.v(0)
	body.name = "InboxInfirmaryRows"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sort(rows)
	_fill(app, body, rows, widths)
	for column_index in INFIRMARY_COLUMNS.size():
		var column: Array = INFIRMARY_COLUMNS[column_index]
		var key := str(column[1])
		header.add_child(_heading_cell(str(column[0]), key, float(widths[column_index]), func():
			if _tri == key: _descendant = not _descendant
			else:
				_tri = key
				_descendant = key == "back"
			_sort(rows)
			_fill(app, body, rows, widths)
			_heading_refresh(header)))
	_heading_refresh(header)
	var scroll := ScrollContainer.new()
	scroll.name = "InboxInfirmaryScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var body_height := 0.0
	for line: Node in body.get_children(): body_height += (line as Control).custom_minimum_size.y
	scroll.custom_minimum_size.y = minf(body_height, C.px(Canvas.INFIRMARY_MAX_ROWS))
	scroll.add_child(body)
	table.add_child(scroll)
	return table
