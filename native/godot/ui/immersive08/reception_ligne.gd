extends RefCounted
## Réception : une ligne de la liste, à la façon de la boîte de réception de Football Manager (demande de Léo, 19/12/2026 :
## « moins d'infos dans la liste »). Deux lignes : visage et expéditeur, icône d'urgence et heure ; l'objet dessous, en gras
## si non lu. Ce qui n'y est plus (famille, échéance, réponses, « répondu ») se lit dans le panneau de lecture à droite.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")
const Messages = preload("res://ui/immersive08/reception_messages.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")
const AgentJoueur = preload("res://ui/agent_joueur.gd")
const HAUTEUR := 70.0

static func ligne(rows: Control, app: Control, state: Dictionary, message: Dictionary) -> void:
	# Chargée à l'appel : la liste précharge ce fichier (pas de précharge circulaire).
	var Liste: GDScript = load("res://ui/immersive08/reception_liste.gd")
	var id := Canvas._row_id(message)
	var selected: bool = message.id == state.selected
	var mark: Dictionary = state.marks.get(message.id, {})
	var non_lu: bool = Canvas._any_unread(state.marks, message)
	var count := Canvas.members(message).size()
	var reading := Reading.status(message, app.model)
	var decision: bool = reading.key == "todo" or reading.urgent
	var requise: bool = decision and Messages.attend(app, message)
	var largeur := Canvas.LIST_WIDTH - 16
	var service := Canvas._service(message)
	var teinte := Messages.couleur(service)
	var row := C.button("", func():
		state.selected = message.id
		state.press_opened = message.id if message.has("press_invitation") else ""
		# Ouvrir = lu, dans tous les filtres. Sous « Non lus », la ligne reste à sa place jusqu'au prochain changement de filtre.
		Canvas._mark_members(state, message, "read", true)
		if state.folder == 1:
			for member: String in Canvas.members(message): state.garder_non_lus[member] = true
		Canvas._redraw(app, id), false, app.accent)
	row.name = id
	row.gui_input.connect(Callable(Liste, "_message_key").bind(app, message.id))
	row.custom_minimum_size = Vector2(largeur, HAUTEUR) * C.density
	row.tooltip_text = message.text
	row.set_meta("message_text", message.text)
	row.set_meta("message_id", message.id)
	row.set_meta("message_count", count)
	row.accessibility_name = "%s%s · %s · %s" % ["Non lu · " if non_lu else "", "Réponse requise" if requise else reading.label, message.get("subject", message.category), message.text]
	rows.add_child(row)
	load("res://ui/survol_ligne.gd").appliquer(row, selected, Color(C.PANEL, 0), app.accent)
	if requise:
		D.rect(row, Rect2(0, 0, largeur, HAUTEUR), Color(Messages.ROUGE_BANDE, .10), 0).name = "InboxRowRequired"
		D.rect(row, Rect2(0, 0, 4, HAUTEUR), Messages.ROUGE_BANDE, 0).name = "InboxRowRequiredRule"
	D.rect(row, Rect2(0, HAUTEUR - 1, largeur, 1), Color(C.LINE, .35), 1).name = "RowRule"
	# Barre de la couleur de la famille (le rouge « réponse requise » garde la sienne).
	if not requise: D.rect(row, Rect2(0, 0, 4, HAUTEUR), teinte, 0).name = "InboxRowFamily"
	if non_lu: D.rect(row, Rect2(14, 29, 12, 12), teinte, 6).name = "UnreadDot"
	var heure := str(message.get("hour", ""))
	var sujet := str(message.get("subject", message.get("pack_subject", Canvas._subject(message.text))))
	var expediteur: String = Canvas._sender(app, message)
	# Droite de la ligne : heure, icône d'urgence (⚠ rouge = urgent, horloge dorée = décision à prendre), étoile, nombre de courriers.
	var x := largeur - 18.0
	if not heure.is_empty():
		D.text(row, x, 30, heure, 16, C.FAINT.lightened(.2), 500, 80, HORIZONTAL_ALIGNMENT_RIGHT, true).name = "InboxRowHour"
		x -= 90
	if decision:
		var ton: Color = Messages.ROUGE_BANDE if reading.urgent else C.GOLD
		var icone := C.icon("warning" if reading.urgent else "clock", C.px(20), ton)
		icone.name = "InboxRowUrgence"
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icone)
		D.place(icone, Rect2(x - 20, 13, 20, 20))
		x -= 30
	if mark.get("favorite", false):
		Canvas._icon(row, "star", Rect2(x - 18, 14, 18, 18), C.GOLD)
		x -= 28
	if count > 1:
		var badge := D.text(row, x, 30, "×%d" % count, 16, C.MUTED, 700, 40, HORIZONTAL_ALIGNMENT_RIGHT)
		badge.name = "InboxRowCount"
		x -= 46
	# Visage devant l'expéditeur (règle commune avec la fenêtre TRAITEMENT et le Bureau).
	var depart := 36.0
	if Liste.call("_sender_badge", row, app, message, Rect2(depart, 8, 28, 28)): depart += 38
	else:
		var agent := Canvas._mail_agent(app, message)
		if not agent.is_empty():
			AgentJoueur.poser_portrait(row, Rect2(depart, 8, 28, 28), agent, "InboxRowAgentFace").mouse_filter = Control.MOUSE_FILTER_IGNORE
			depart += 38
	var place := x - depart - 10
	var nom := D.text(row, depart, 30, Liste.call("_short_sender", expediteur, place), 18, teinte, 600, place)
	nom.name = "InboxRowSender"
	nom.tooltip_text = expediteur
	# Objet déjà accordé par le moteur (courrier du club, pack) : posé tel quel, sans repasser par l'accord des libellés.
	var objet_deja_accorde := message.has("club_mail") or message.has("pack_subject")
	var objet := D.text(row, 36, 58, "" if objet_deja_accorde else sujet, 19, C.IVORY if non_lu else Color(C.IVORY, .62), 700 if non_lu else 500, largeur - 56)
	if objet_deja_accorde:
		objet.text = sujet
	objet.name = "InboxRowSubject"
	objet.tooltip_text = sujet
