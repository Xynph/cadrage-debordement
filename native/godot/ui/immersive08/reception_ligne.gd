extends RefCounted
## Réception : densité d'une ligne de la liste, à la façon de la boîte de réception de Football Manager (demande de Léo,
## 19/12/2026 : « moins d'infos dans la liste »). Trois densités proposées (CD_COURRIER_DENSITE = A, B ou C ; vide = ligne actuelle) :
##   A « très épurée » : une seule ligne : point lu/non lu, expéditeur, objet, urgence, heure ;
##   B « intermédiaire » : deux lignes : visage et expéditeur, heure, urgence ; objet dessous ;
##   C « actuelle allégée » : deux lignes comme aujourd'hui, sans les boutons de réponse ni les étiquettes.
## Ce qui quitte la ligne (famille, échéance, réponses, « répondu ») reste dans le panneau de lecture à droite.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")
const Messages = preload("res://ui/immersive08/reception_messages.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")
const AgentJoueur = preload("res://ui/agent_joueur.gd")

static func densite() -> String:
	var voulue := OS.get_environment("CD_COURRIER_DENSITE")
	return voulue if voulue in ["A", "B", "C"] else ""

static func ligne(rows: Control, app: Control, state: Dictionary, message: Dictionary, mode: String) -> void:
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
	var hauteur: float = {"A": 46.0, "B": 70.0, "C": 86.0}[mode]
	var service := Canvas._service(message)
	var teinte := Messages.couleur(service)
	var row := C.button("", func():
		state.selected = message.id
		state.press_opened = message.id if message.has("press_invitation") else ""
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
	row.set_meta("densite", mode)
	row.accessibility_name = "%s%s · %s · %s" % ["Non lu · " if non_lu else "", "Réponse requise" if requise else reading.label, message.get("subject", message.category), message.text]
	rows.add_child(row)
	load("res://ui/survol_ligne.gd").appliquer(row, selected, Color(C.PANEL, 0), app.accent)
	if requise: D.rect(row, Rect2(0, 0, largeur, hauteur), Color(Messages.ROUGE_BANDE, .10), 0).name = "InboxRowRequired"
	D.rect(row, Rect2(0, hauteur - 1, largeur, 1), Color(C.LINE, .35), 1).name = "RowRule"
	D.rect(row, Rect2(0, 0, 4, hauteur), Messages.ROUGE_BANDE if requise else teinte, 0).name = "InboxRowFamily"
	var milieu := hauteur / 2.0
	if non_lu: D.rect(row, Rect2(14, milieu - 6 if mode != "C" else 22, 12, 12), teinte, 6).name = "UnreadDot"
	var heure := str(message.get("hour", ""))
	var sujet := str(message.get("subject", message.get("pack_subject", Canvas._subject(message.text))))
	var expediteur: String = Canvas._sender(app, message)
	var couleur_objet: Color = C.IVORY if non_lu else Color(C.IVORY, .62)
	var poids := 700 if non_lu else 500
	# Droite de la ligne : heure, puis icône d'urgence (⚠ rouge = urgent, horloge dorée = décision à prendre), étoile.
	var x := largeur - 18.0
	var base := milieu + 6 if mode == "A" else 33.0
	if not heure.is_empty():
		D.text(row, x, base, heure, 16, C.FAINT.lightened(.2), 500, 80, HORIZONTAL_ALIGNMENT_RIGHT, true).name = "InboxRowHour"
		x -= 90
	if decision:
		var ton: Color = Messages.ROUGE_BANDE if reading.urgent else C.GOLD
		var icone := C.icon("warning" if reading.urgent else "clock", C.px(20), ton)
		icone.name = "InboxRowUrgence"
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icone)
		D.place(icone, Rect2(x - 20, base - 17, 20, 20))
		x -= 30
	if mark.get("favorite", false):
		Canvas._icon(row, "star", Rect2(x - 18, base - 16, 18, 18), C.GOLD)
		x -= 28
	if count > 1 and mode != "A":
		D.text(row, x, base, "×%d" % count, 16, C.MUTED, 700, 40, HORIZONTAL_ALIGNMENT_RIGHT)
		x -= 46
	var droite := x
	match mode:
		"A":
			D.text(row, 36, base, Liste.call("_short_sender", expediteur, 176), 18, teinte, 600, 176).name = "InboxRowSender"
			var objet := D.text(row, 224, base, sujet, 18, couleur_objet, poids, droite - 224)
			objet.name = "InboxRowSubject"
		"B":
			var depart := 36.0
			if Liste.call("_sender_badge", row, app, message, Rect2(depart, 8, 28, 28)): depart += 38
			else:
				var agent := Canvas._mail_agent(app, message)
				if not agent.is_empty():
					AgentJoueur.poser_portrait(row, Rect2(depart, 8, 28, 28), agent, "InboxRowAgentFace").mouse_filter = Control.MOUSE_FILTER_IGNORE
					depart += 38
			var nom := D.text(row, depart, 30, Liste.call("_short_sender", expediteur, droite - depart - 10), 18, teinte, 600, droite - depart - 10)
			nom.name = "InboxRowSender"
			nom.tooltip_text = expediteur
			D.text(row, 36, 58, sujet, 19, couleur_objet, poids, largeur - 56).name = "InboxRowSubject"
		_:
			var pastille := Messages.pastille(row, Rect2(36, 12, minf(Messages.largeur_pastille(service, 17), 250.0), 30), service, Canvas.SERVICE_ICONS.get(service, "home"), 17, func(): pass)
			pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var depart := 36 + minf(Messages.largeur_pastille(service, 17), 250.0) + 12
			D.text(row, depart, 33, Liste.call("_short_sender", expediteur, droite - depart - 10), 17, teinte, 600, droite - depart - 10).name = "InboxRowSender"
			D.text(row, 36, 72, sujet, 21, couleur_objet, poids, largeur - 56).name = "InboxRowSubject"
