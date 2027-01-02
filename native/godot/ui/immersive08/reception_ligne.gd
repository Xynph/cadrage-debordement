extends RefCounted
## Réception : une ligne de la liste, comme dans la boîte de réception de Football Manager (Léo, 22/12/2026). En haut,
## l'expéditeur en petit et le service à droite, en gris, sans cadre ni couleur ; dessous, l'objet en grand, l'échéance et
## l'heure. Expéditeur et objet partent toujours de la même verticale ; urgence et heure tiennent chacune leur colonne.
##  - non lu : objet en gras clair, point clair à gauche de l'objet (colonne du point, vide pour un courrier lu) ;
##  - lu : tout est grisé ;
##  - sélectionné : fond plus clair et liseré crème à gauche (le liseré n'est à personne d'autre).
## Un filet sépare les lignes. La rayure une ligne sur deux reste celle de toutes les listes (crème 6,5 %) : le fond du
## courrier sélectionné est quatre fois plus clair, et le liseré le désigne sans ambiguïté.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")
const Messages = preload("res://ui/immersive08/reception_messages.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")
const AgentJoueur = preload("res://ui/agent_joueur.gd")
const MARGE_X := 24.0
## Départ des textes de la ligne : la marge, puis la colonne du point « non lu ».
const GAUCHE := MARGE_X + 20.0
## Service écrit sur la ligne (Léo, 22/12/2026, variante B). false = variante C : le service ne se lit plus que dans le
## courrier ouvert (les suites qui contrôlent « InboxRowTagLabel » sont alors à revoir).
const SERVICE_SUR_LA_LIGNE := true
const MARGE_Y := 12.0
const VISAGE := 26.0
const T_EXPEDITEUR := 18
const T_OBJET := 25
const T_ETIQUETTE := 16
## Fond du courrier sélectionné : panneau éclairci de 28 % de crème (survol 17 %, rayure 6,5 %).
static var SELECTION := C.Charte.PANNEAU.lerp(C.Charte.CREME, .28)

## Corps de l'objet (px) : toujours plus grand que l'expéditeur, même quand la petite fenêtre relève les petits textes.
static func corps_objet() -> int:
	return maxi(C.plancher + 2, C.px(T_OBJET))

static func hauteur_texte(corps: int, graisse: int = 700) -> float:
	return C.font(graisse).get_height(corps) / C.density

static func largeur_texte(texte: String, corps: int, graisse: int) -> float:
	return C.font(graisse).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x / C.density + 3.0

## Hauteur de la première rangée (expéditeur, étiquette).
static func rangee_haute() -> float:
	return maxf(VISAGE, hauteur_texte(C.font_px(T_ETIQUETTE)) + 4.0)

## Texte posé par son haut et mesuré : corps en pixels réels, jamais d'infobulle.
static func texte(parent: Control, zone: Rect2, valeur: String, corps: int, couleur: Color, graisse: int, nom: String, align := HORIZONTAL_ALIGNMENT_LEFT, brut := false) -> Label:
	var label := C.label("" if brut else valeur, 20, couleur, true, graisse)
	if brut: label.text = valeur
	label.name = nom
	label.add_theme_font_override("font", C.font(graisse))
	label.add_theme_font_size_override("font_size", corps)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	D.place(label, zone)
	# Un libellé ne descend jamais sous 23 px de haut : en petite fenêtre, il est recentré sur sa rangée.
	label.position.y -= maxf(0.0, label.size.y - zone.size.y * C.density) / 2.0
	return label

## Fond commun des lignes : sélection visible, survol du jeu, filet de séparation.
static func habiller(row: Button, app: Control, choisie: bool, largeur: float, hauteur: float) -> void:
	var fond = load("res://ui/survol_ligne.gd").appliquer(row, choisie, SELECTION if choisie else Color(C.PANEL, 0), app.accent, 0.0)
	fond.sans_rayure = choisie
	D.rect(row, Rect2(0, hauteur - 1, largeur, 1), C.Charte.FILET).name = "RowRule"
	if choisie: D.rect(row, Rect2(0, 0, 5, hauteur - 1), C.IVORY).name = "InboxRowSelected"

## Service en gris, sans cadre, fond ni couleur de famille, calé à droite ; rend sa largeur (0 s'il n'est pas écrit).
static func etiquette(row: Control, service: String, droite: float, y: float, haut: float, attenuee: bool) -> float:
	if not SERVICE_SUR_LA_LIGNE: return -12.0
	var corps := C.font_px(T_ETIQUETTE)
	var largeur := largeur_texte(service, corps, 600)
	var cadre := D.rect(row, Rect2(droite - largeur, y, largeur, haut), Color(C.PANEL, 0))
	C.Charte.sans_ombre(cadre.get_theme_stylebox("panel") as StyleBoxFlat)
	cadre.name = "InboxRowTag"
	cadre.set_meta("service", service)
	texte(cadre, Rect2(0, 0, largeur, haut), service, corps, C.Charte.IVOIRE_3 if attenuee else C.MUTED, 600, "InboxRowTagLabel", HORIZONTAL_ALIGNMENT_RIGHT)
	return largeur

## Point « non lu », dans sa colonne à gauche de l'objet.
static func point(row: Control, y: float, haut: float) -> void:
	D.rect(row, Rect2(MARGE_X - 4, y + haut / 2.0 - 5, 10, 10), C.IVORY, 5).name = "UnreadDot"

## Heure à droite ; rend la place prise.
static func heure(row: Control, valeur: String, non_lu: bool, droite: float, y: float, haut: float) -> float:
	var corps := C.font_px(T_EXPEDITEUR)
	var largeur := largeur_texte(valeur, corps, 500) if not valeur.is_empty() else 0.0
	if largeur > 0.0: texte(row, Rect2(droite - largeur, y, largeur, haut), valeur, corps, C.IVORY if non_lu else C.Charte.IVOIRE_3, 500, "InboxRowHour", HORIZONTAL_ALIGNMENT_RIGHT)
	return largeur + 24.0

static func ligne(rows: Control, app: Control, state: Dictionary, message: Dictionary) -> void:
	# Chargée à l'appel : la liste précharge ce fichier (pas de précharge circulaire).
	var Liste: GDScript = load("res://ui/immersive08/reception_liste.gd")
	var id := Canvas._row_id(message)
	# Page « courrier du matin » ouverte : toutes ses lettres sont marquées dans la liste.
	var selected: bool = Canvas.Matin.contient(state, str(message.id)) if Canvas.Matin.ouverte(state) else message.id == state.selected
	var mark: Dictionary = state.marks.get(message.id, {})
	var non_lu: bool = Canvas._any_unread(state.marks, message)
	var count := Canvas.members(message).size()
	var reading := Reading.status(message, app.model)
	var decision: bool = reading.key == "todo" or reading.urgent
	var requise: bool = decision and Messages.attend(app, message)
	var largeur := Canvas.LIST_WIDTH - 16
	var droite := largeur - MARGE_X
	var sujet := str(message.get("subject", message.get("pack_subject", Canvas._subject(message.text))))
	var expediteur: String = Canvas._sender(app, message)
	# Mesures : l'objet passe sur deux lignes quand il est trop long, et la ligne grandit.
	var haut1 := rangee_haute()
	var corps := corps_objet()
	var haut2 := hauteur_texte(corps)
	var valeur_heure := str(message.get("hour", ""))
	var bord_heure := droite - largeur_texte("00:00", C.font_px(T_EXPEDITEUR), 500) - 24.0
	var place_objet := bord_heure - GAUCHE - (36.0 if decision else 10.0)
	var graisse := 700 if non_lu else 500
	var police: Font = C.font(graisse)
	var deux := police.get_string_size(sujet, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > C.px(place_objet) - 2
	var hauteur := MARGE_Y * 2.0 + haut1 + 4.0 + haut2 * (2.0 if deux else 1.0)
	var row := C.button("", func():
		Canvas.Matin.fermer(state)
		state.selected = message.id
		state.press_opened = message.id if message.has("press_invitation") else ""
		# Ouvrir = lu, dans tous les filtres. Sous « Non lus », la ligne reste à sa place jusqu'au prochain changement de filtre.
		Canvas._mark_members(state, message, "read", true)
		if state.folder == 1:
			for member: String in Canvas.members(message): state.garder_non_lus[member] = true
		Canvas._redraw(app, id), false, app.accent)
	row.name = id
	row.gui_input.connect(Callable(Liste, "_message_key").bind(app, message.id))
	row.custom_minimum_size = Vector2(largeur, hauteur) * C.density
	row.set_meta("message_text", message.text)
	row.set_meta("message_id", message.id)
	row.set_meta("message_count", count)
	row.accessibility_name = "%s%s · %s · %s" % ["Non lu · " if non_lu else "", "Réponse requise" if requise else reading.label, message.get("subject", message.category), message.text]
	rows.add_child(row)
	habiller(row, app, selected, largeur, hauteur)
	# Première rangée : visage et expéditeur ; à droite l'étiquette, puis favori et nombre de courriers réunis.
	var attenuee := not non_lu and not selected
	var x := droite - etiquette(row, Canvas._service(message), droite, MARGE_Y, haut1, attenuee) - 12.0
	if mark.get("favorite", false):
		Canvas._icon(row, "star-solid", Rect2(x - 18, MARGE_Y + (haut1 - 18) / 2.0, 18, 18), C.Charte.OR)
		x -= 28
	if count > 1:
		texte(row, Rect2(x - 40, MARGE_Y, 40, haut1), "×%d" % count, C.font_px(T_ETIQUETTE), C.MUTED, 700, "InboxRowCount", HORIZONTAL_ALIGNMENT_RIGHT)
		x -= 48
	# Expéditeur, puis son visage quand il est connu (règle commune avec la fenêtre TRAITEMENT et le Bureau).
	var place := x - GAUCHE - VISAGE - 14.0
	var nom_court: String = Liste.call("_short_sender", expediteur, place)
	texte(row, Rect2(GAUCHE, MARGE_Y, place, haut1), nom_court, C.font_px(T_EXPEDITEUR), C.Charte.IVOIRE_3 if attenuee else C.MUTED, 500, "InboxRowSender")
	var rond := Rect2(GAUCHE + minf(place, largeur_texte(nom_court, C.font_px(T_EXPEDITEUR), 500)) + 8.0, MARGE_Y + (haut1 - VISAGE) / 2.0, VISAGE, VISAGE)
	if not Liste.call("_sender_badge", row, app, message, rond):
		var agent := Canvas._mail_agent(app, message)
		if not agent.is_empty(): AgentJoueur.poser_portrait(row, rond, agent, "InboxRowAgentFace").mouse_filter = Control.MOUSE_FILTER_IGNORE
		elif message.get("club_mail") is Dictionary and str(message.club_mail.get("type", "")) == "arrivee_predecesseur":
			# L'ancien coach n'a pas de visage : sa lettre, crème tant qu'elle est cachetée.
			var pli := C.icon("mail", 22, C.Charte.CREME if load("res://ui/immersive08/reception_enveloppe.gd").attend(app, message.club_mail) else C.MUTED)
			pli.name = "InboxRowLettre"
			row.add_child(pli)
			D.place(pli, rond.grow(-2))
	# Deuxième rangée : objet et heure. Objet déjà accordé par le moteur (courrier du club, pack) : posé tel quel.
	var y2 := MARGE_Y + haut1 + 4.0
	var objet_deja_accorde := message.has("club_mail") or message.has("pack_subject")
	var objet := texte(row, Rect2(GAUCHE, y2, place_objet, haut2 * (2.0 if deux else 1.0)), sujet, corps, C.IVORY if non_lu or selected else C.Charte.IVOIRE_3, graisse, "InboxRowSubject", HORIZONTAL_ALIGNMENT_LEFT, objet_deja_accorde)
	if deux:
		objet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		objet.max_lines_visible = 2
		objet.add_theme_constant_override("line_spacing", 0)
	# Heure claire aussi sur le courrier sélectionné : le gris des lignes lues se perd sur son fond clair.
	heure(row, valeur_heure, non_lu or selected, droite, y2, haut2)
	if non_lu: point(row, y2, haut2)
	# Un courrier rangé aux archives n'attend plus rien : ni horloge ni alerte.
	if decision and not mark.get("archived", false):
		var icone := C.icon("warning" if reading.urgent else "clock", 20, Messages.ROUGE_BANDE if reading.urgent else C.GOLD)
		icone.name = "InboxRowUrgence"
		row.add_child(icone)
		D.place(icone, Rect2(bord_heure - 22, y2 + (haut2 - 20) / 2.0, 20, 20))
