extends RefCounted
## Réception, colonne centrale : lettre ouverte (en-tête, texte avec liens, fil de lecture, courrier suivant) et mesures de hauteur.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const GameSkin = preload("res://ui/game_skin.gd")
const Link = preload("res://ui/entity_link.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")
const Messages = preload("res://ui/immersive08/reception_messages.gd")
const Analyste = preload("res://ui/immersive08/analyste_match.gd")
const TestsPhysiques = preload("res://ui/immersive08/tests_physiques.gd")
const AgentJoueur = preload("res://ui/agent_joueur.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")
const Concerne = preload("res://ui/immersive08/reception_concerne.gd")
const Coupure = preload("res://ui/immersive08/reception_coupure_infirmerie.gd")
const Reponses = preload("res://ui/immersive08/reception_reponses.gd")
const Haut = preload("res://ui/immersive08/reception_lettre_haut.gd")
const Arbitre = preload("res://ui/immersive08/reception_arbitre.gd")
const Bilan = preload("res://ui/immersive08/reception_bilan.gd")
const Souvenir = preload("res://ui/immersive08/reception_souvenir.gd")
const Tableau = preload("res://ui/immersive08/reception_tableau.gd")
const Crise = preload("res://ui/immersive08/reception_crise.gd")
const Recit = preload("res://ui/immersive08/reception_recit.gd")
const Veille = preload("res://ui/immersive08/reception_veille.gd")
const Conseil = preload("res://ui/immersive08/reception_conseil.gd")
const Resultat = preload("res://ui/immersive08/reception_resultat.gd")
const Arrivee = preload("res://ui/immersive08/reception_arrivee.gd")

## Hauteur de l'en-tête teinté (expéditeur, objet, outils) ; le contenu commence dessous.
const ENTETE := 134.0

static func _is_word_char(character: String) -> bool:
	return character.to_lower() != character.to_upper() or character.is_valid_int()

## Joueurs et clubs cités dans un texte, prêts à devenir des liens : [{start, end, kind, id}], sans chevauchement,
## triés dans l'ordre du texte. Seules les entités qui ont un écran de destination sont rendues (jamais de lien mort).
static func entities(app: Control, text: String) -> Array:
	var candidates: Array = []
	var squad: Array = app.model.get("squad", [])
	var surnames := {}
	for player: Dictionary in squad:
		var words := str(player.get("name", "")).split(" ", false)
		if words.size() > 1: surnames[words[-1]] = int(surnames.get(words[-1], 0)) + 1
	for player: Dictionary in squad:
		var full := str(player.get("name", ""))
		if full.length() < 4: continue
		candidates.append([full, "player", str(player.get("id", ""))])
		var words := full.split(" ", false)
		if words.size() > 1 and words[-1].length() >= 5 and int(surnames.get(words[-1], 0)) == 1:
			candidates.append([words[-1], "player", str(player.get("id", ""))])
	var own: Dictionary = app.model.get("club", {})
	if own.has("id") and str(own.get("name", "")).length() >= 4: candidates.append([str(own.name), "club", str(own.id)])
	for division: Dictionary in app.model.get("leagues", []):
		for row: Dictionary in division.get("rows", []):
			var club := str(GameSkin.club_name(row))
			if club.length() >= 4: candidates.append([club, "club", str(row.get("id", ""))])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return str(a[0]).length() > str(b[0]).length())
	var taken: Array = []
	var found: Array = []
	var checked := {}
	for candidate: Array in candidates:
		var label := str(candidate[0])
		var from := 0
		while true:
			var start := text.find(label, from)
			if start < 0: break
			var end := start + label.length()
			from = end
			if start > 0 and _is_word_char(text[start - 1]): continue
			if end < text.length() and _is_word_char(text[end]): continue
			if taken.any(func(span: Array) -> bool: return start < int(span[1]) and end > int(span[0])): continue
			var key := "%s:%s" % [candidate[1], candidate[2]]
			if not checked.has(key): checked[key] = Link.available(app, str(candidate[1]), candidate[2])
			if not checked[key]: break
			taken.append([start, end])
			found.append({"start":start, "end":end, "kind":candidate[1], "id":candidate[2]})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.start) < int(b.start))
	return found

## Texte du courrier en BBCode : chaque entité citée devient un lien « kind:id » (doré, souligné).
static func linked_text(text: String, found: Array) -> String:
	var out := ""
	var cursor := 0
	var tone := C.Charte.DORE.to_html(false)
	for item: Dictionary in found:
		out += text.substr(cursor, int(item.start) - cursor).replace("[", "[lb]")
		out += "[url=%s:%s][color=#%s]%s[/color][/url]" % [item.kind, item.id, tone, text.substr(int(item.start), int(item.end) - int(item.start)).replace("[", "[lb]")]
		cursor = int(item.end)
	return out + text.substr(cursor).replace("[", "[lb]")

## Le contenu du courrier, sur le fond sombre (« le tableau ») : convocations en lignes de joueurs, carte du joueur
## concerné, texte avec liens (absent quand le tableau dit tout), échéances de contrats ou comparaison au poste.
## `bref` permis : si le courrier n'a que son texte, il passe dans la carte de la personne citée ou de l'expéditeur.
static func _letter(app: Control, message: Dictionary, width: float, bref_permis: bool = false) -> PanelContainer:
	var feuille := PanelContainer.new()
	feuille.name = "InboxLetter"
	var vide := StyleBoxFlat.new()
	vide.bg_color = Color.TRANSPARENT
	feuille.add_theme_stylebox_override("panel", vide)
	var column := C.v(0)
	column.add_theme_constant_override("separation", C.px(16))
	feuille.add_child(column)
	var blocs: Array = []
	var selection := Tableau.selection(app, message)
	var joueur := Tableau.joueur(app, message)
	if not selection.is_empty() and bool(selection.complet):
		if not (selection.pastilles as Array).is_empty(): blocs.append(Tableau.pastilles(selection.pastilles, width))
		blocs.append(_table_selection(app, message, selection, width))
	if not joueur.is_empty(): blocs.append(Haut.bandeau_joueur(app, message, joueur, width))
	# Courrier de blessure : les solutions au poste, sous la carte du blessé et avant le texte du médecin.
	var solutions: Control = load("res://ui/immersive08/blessure_solutions.gd").bloc_mail(app, message, width)
	if solutions != null: blocs.append(solutions)
	# Décision sur un joueur : la comparaison au poste vient avant le texte, sous les yeux au moment de répondre.
	var poste: Control = null if joueur.is_empty() else Tableau.comparaison(app, message, joueur, width)
	var decision := poste != null and bool(poste.get_meta("decision", false))
	if decision: blocs.append(poste)
	# Débuts d'un jeune : le moment, le score et le Niveau disent tout le texte.
	var debut: Control = load("res://ui/immersive08/reception_debut.gd").bloc_mail(app, message, width)
	# Résultat de la sélection : le score, les drapeaux et les marqueurs disent tout le texte.
	var resultat := Resultat.bloc_mail(app, message, width)
	if debut != null: blocs.append(debut)
	elif resultat != null: blocs.append(resultat)
	elif selection.is_empty() or not bool(selection.complet):
		blocs.append(_texte(app, message, joueur, width))
		if not selection.is_empty(): blocs.append(_table_selection(app, message, selection, width))
	# Lettre de départ du suivi : une carte par joueur parti (ils n'existent plus dans le jeu, la carte vient de la lettre).
	var cartes: Variant = message.get("club_mail", {}).get("cartes") if message.get("club_mail") is Dictionary else null
	if cartes is Array:
		for carte: Variant in cartes:
			if carte is Dictionary: blocs.append(Haut.carte_partant(message, carte, width))
	var echeances := Tableau.echeances(app, message, width)
	if echeances != null: blocs.append(echeances)
	if poste != null and not decision: blocs.append(poste)
	# Lettre du conseil ou d'un club : la carte du président aussi quand elle attend une réponse.
	var conseil := not Conseil.donnees(message).is_empty()
	if (bref_permis or conseil) and blocs.size() == 1 and blocs[0] is RichTextLabel and (conseil or str(message.get("text", "")).length() <= Haut.BREVE_MAX):
		var plain := (blocs[0] as RichTextLabel).get_parsed_text()
		(blocs[0] as Control).free()
		var sujet := Haut.sujet_bref(app, message, entities(app, plain))
		# Le nom est déjà en tête de la carte : la dernière ligne « Entretien avec … » ne le répète pas.
		var court := message.duplicate()
		if message.has("scene_invitation") and sujet.has("personne"): court.text = str(message.text).trim_suffix("\n\nEntretien avec %s." % str(sujet.personne.get("name", "")))
		# Lettre du conseil : la carte nomme déjà le signataire ; paragraphes serrés, pour que les chiffres tiennent dessous.
		if conseil: court.text = str(court.text).replace("\n\n— " + str(message.club_mail.get("expediteur", "")), "").replace("\n\n", "\n")
		blocs = [Haut.carte_breve(app, message, sujet, width, _texte(app, court, {}, Haut.largeur_breve(width), 27 if conseil else 29))]
		if conseil:
			var tuiles := Conseil.tuiles(message, width)
			if tuiles != null: blocs.append(tuiles)
		if message.has("scene_invitation"):
			var reperes := Haut.reperes(app, sujet, width)
			if reperes != null: blocs.append(reperes)
		feuille.set_meta("bref", true)
		feuille.set_meta("visage_expediteur", (blocs[0] as Control).name == "InboxSenderCard")
	if resultat != null: feuille.set_meta("bref", true)
	var total := 0.0
	for bloc: Control in blocs:
		column.add_child(bloc)
		total += float(bloc.get_meta("hauteur_px"))
	total += float(maxi(0, blocs.size() - 1)) * C.px(18)
	feuille.set_meta("hauteur_px", total)
	return feuille

static func _table_selection(app: Control, message: Dictionary, selection: Dictionary, width: float) -> Control:
	var n: int = (selection.lignes as Array).size()
	return Tableau.table(app, message, "%d JOUEUR%s" % [n, "S" if n > 1 else ""], Tableau.COL_CONVOCATION, selection.lignes, width, Messages.couleur(Canvas._service(message)), "InboxCallupTable", "InboxCallup_")

## Texte du courrier : noms de joueurs et de clubs en liens ; le clic ouvre la fiche.
static func _texte(app: Control, message: Dictionary, joueur: Dictionary, width: float, taille: int = 24) -> RichTextLabel:
	var lu := Messages.texte_sans_avis(message) if Messages.attend(app, message) else str(message.get("text", ""))
	var plain := Tableau.texte_en_lettres(app, joueur, lu)
	var pixels := maxi(C.plancher, C.px(taille))
	var flags := TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_MANDATORY
	var measured := C.BODY.get_multiline_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, float(C.px(width)), pixels, -1, flags)
	var line_height := C.BODY.get_height(pixels)
	# Une ligne de réserve sous le texte ; dans la carte d'un courrier court, seulement de quoi loger les jambages.
	var lines := maxf(1.0, roundf(measured.y / maxf(1.0, line_height))) + (1.0 if taille == 24 else .1)
	var body := RichTextLabel.new()
	body.name = "InboxMessageText"
	body.bbcode_enabled = true
	body.fit_content = false
	body.scroll_active = false
	body.selection_enabled = false
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_override("normal_font", C.BODY)
	body.add_theme_font_size_override("normal_font_size", pixels)
	body.add_theme_color_override("default_color", C.IVORY)
	body.add_theme_constant_override("line_separation", C.px(9))
	body.custom_minimum_size.y = lines * (line_height + C.px(9))
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.set_meta("hauteur_px", float(body.custom_minimum_size.y))
	body.text = linked_text(plain, entities(app, plain))
	# Survol d'un nom = rien (règle de Léo) ; le clic ouvre la fiche complète.
	body.meta_clicked.connect(func(meta: Variant):
		var parts := str(meta).split(":", true, 1)
		if parts.size() < 2 or not is_instance_valid(app.navigation_controller): return
		Canvas._open_related(app, message, func(): app.navigation_controller.open_entity({"kind":parts[0], "id":parts[1]})))
	return body

## Le mail ouvert : en-tête (service, expéditeur, date ; Favori, Lu, Archiver), grand titre, texte en colonne lisible
## (ou coupure de presse, ou bilan d'infirmerie), pièces liées, puis « TA RÉPONSE » et les actions en bas.
static func _detail(card: Panel, app: Control, state: Dictionary, message: Dictionary, height: float) -> void:
	var national: bool = app.Immersive.Selections.nation_only(app.model)
	var reading_width := Canvas._reading_width()
	if message.is_empty():
		D.text(card,Canvas.PAD,92,"Le courrier de la sélection" if national else "Le courrier du club",44,C.IVORY,700,Canvas._w-2*Canvas.PAD)
		var empty := C.wrap("Aucun message à afficher dans ce dossier.",24,C.MUTED)
		empty.name = "InboxMessageText"
		card.add_child(empty); D.place(empty,Rect2(Canvas.PAD,130,reading_width,80))
		return
	var mark: Dictionary = state.marks.get(message.id,{})
	var content_width := Canvas._w-2*Canvas.PAD
	var press := _press_mail(message)
	# Fiches qui remplacent le texte (analyse vidéo, désignation arbitrale, bilan de championnat). Les deux dernières
	# et la coupure de presse portent leur propre titre : l'en-tête ne le répète pas.
	var fiche: Control = null
	var titre_propre := not press.is_empty()
	if press.is_empty() and message.get("club_mail") is Dictionary:
		fiche = Analyste.bloc_mail(app, message.club_mail, content_width - 12.0)
		if fiche == null:
			fiche = Arbitre.bloc_mail(app, message.club_mail, content_width - 12.0, str(message.get("subject", "")), Canvas._deadline(app, message, true), bool(Reading.status(message, app.model).get("urgent", false)))
			if fiche == null: fiche = Souvenir.bloc_mail(app, message.club_mail, content_width - 12.0, str(message.get("subject", "")))
			if fiche == null: fiche = Bilan.bloc_mail(app, message.club_mail, content_width - 12.0, str(message.get("subject", "")))
			if fiche == null: fiche = Crise.bloc_mail(app, message.club_mail, content_width - 12.0, str(message.get("subject", "")))
			if fiche == null: fiche = Recit.bloc_mail(app, message.club_mail, content_width - 12.0, str(message.get("subject", "")))
			if fiche == null: fiche = Arrivee.bloc_mail(app, message.club_mail, content_width - 12.0, str(message.get("subject", "")))
			titre_propre = fiche != null
	_entete(card, app, state, message, mark, titre_propre)
	# Contenu puis, juste dessous, pièces liées, « TA RÉPONSE » et actions ; rappel Espace en bas du mail.
	var hint_base := height - 22 - _context_bar()
	# Courrier du club : bande rouge « RÉPONSE REQUISE » en pied (un clic sur une réponse l'envoie), puis, une fois
	# répondu, bande de la réponse donnée (par toi ou par Gabi).
	var bande := Messages.hauteur_bande(app, message)
	if bande > 0.0: hint_base = height - bande + 8.0
	var focused := message.has("press_invitation") or message.has("calendar_notice") or message.has("club_mail") or message.has("scene_invitation") or message.has("international_event")
	# Fiche ou coupure à titre propre : en-tête court (expéditeur et outils seuls), la fiche garde sa hauteur.
	var body_top := 106.0 if titre_propre else ENTETE + 14.0
	var lettre := press.is_empty() and not _analyse_mail(message)
	var concerned := Concerne._concerned_layout(app, message, reading_width, lettre)
	var footer := Canvas._h(46) + (float(concerned.height) + 14.0 if not concerned.is_empty() else 0.0)
	var probe := Panel.new()
	var attachments := Concerne._attachments(probe,app,state,message,0,focused,false,reading_width)
	if hint_base - 34 - footer - attachments - body_top < 200 and not focused:
		focused = true
		attachments = Concerne._attachments(probe,app,state,message,0,focused,false,reading_width)
	probe.free()
	var room := maxf(80.0, hint_base - 34 - footer - (attachments + 12 if attachments > 0 else 0.0) - 18 - body_top)
	# Analyse vidéo : la zone de lecture n'est jamais plus courte que le panneau quand l'écran a la place. S'il ne tient pas,
	# le bouton d'ouverture passe sur la rangée du bas, à gauche de « Non lu suivant » (libre), et la rangée « Concerné »
	# (club adverse, déjà dans le titre) cède sa place : la zone reprend toute la hauteur du pied.
	var sur_rangee_bas := false
	if fiche != null and _analyse_mail(message) and bande <= 0.0 and attachments <= 0.0 and fiche.custom_minimum_size.y / C.density + 12.0 + 26.0 > room:
		sur_rangee_bas = true
		concerned = {}
		room = maxf(room, hint_base + 8.0 - 18.0 - body_top)
	# Veille du derby : remplace la lettre dans la place restante, l'en-tête garde l'objet.
	if fiche == null and press.is_empty(): fiche = Veille.bloc_mail(app, message, content_width - 12.0, room)
	var content: Control
	var bref := false
	if not press.is_empty():
		content = Coupure._clipping(app, message, press, Canvas._w-2*Canvas.PAD-14)
	else:
		var column := C.v(22)
		column.name = "InboxReadingColumn"
		var marge := C.px(6)
		var support := MarginContainer.new()
		support.name = "InboxLetterSupport"
		for cote: String in ["left", "right", "top", "bottom"]: support.add_theme_constant_override("margin_" + cote, marge)
		column.add_child(support)
		# Tests de reprise du médecin (idée FM27 n° 36) : la liste des joueurs testés sous sa lettre.
		var tests: Control = TestsPhysiques.bloc_mail(app, message.get("club_mail", {}), content_width - 12.0) if message.get("club_mail") is Dictionary else null
		if tests != null: column.add_child(tests)
		# Courrier du médecin « joker médical » : le blessé et les compteurs sous la lettre.
		var joker: Control = load("res://ui/immersive08/joker_medical_page.gd").bloc_mail(app, message.get("club_mail", {}), content_width - 12.0) if message.get("club_mail") is Dictionary else null
		if joker != null: column.add_child(joker)
		if fiche == null:
			var feuille := _letter(app, message, content_width - 12.0, bande <= 0.0 and tests == null and joker == null)
			# Réponse attendue : les réponses en pied sont l'action principale, le lien vers l'écran reste discret.
			bref = bool(feuille.get_meta("bref", false)) and bande <= 0.0
			# Le visage est en grand dans la carte : l'en-tête garde le pictogramme du service.
			if bool(feuille.get_meta("visage_expediteur", false)): Haut.service_en_entete(card, message)
			fiche = feuille
		# Fiche d'arrivée dans un club : son bouton est l'action principale, en doré comme celui d'un courrier court.
		elif fiche.name == "InboxArrivee": bref = bande <= 0.0
		support.add_child(fiche)
		if message.get("category") == "Médical" and not national and tests == null and joker == null and fiche.name != "InboxArrivee": column.add_child(Coupure._infirmary(app, reading_width))
		content = column
	C.fill(content)
	# Courrier court : ses actions sont plus hautes.
	var h_actions := Canvas._h(Reponses.HAUTEUR_BREVE if bref else 46.0)
	room = maxf(80.0, room - (h_actions - Canvas._h(46)))
	var natural := _clipping_height(content, C.px(Canvas._w-2*Canvas.PAD-14)) if not press.is_empty() else _column_height(content, C.px(content_width))
	# Courrier court : l'action vient d'abord, puis les priorités en grandes cartes sur toute la largeur, si la place y est.
	var larges := 0.0
	var avec_priorites := attachments > 0.0 or message.has("scene_invitation")
	if bref and avec_priorites and message.get("calendar_notice", {}).is_empty():
		probe = Panel.new()
		larges = Concerne._attachments(probe, app, state, message, 0, false, false, content_width, true)
		probe.free()
		if natural / C.density + 26.0 + larges - attachments > room: larges = 0.0
		else: room -= larges - attachments
	var body_height := clampf(natural / C.density + 26, 80.0, room)
	var scroll := ScrollContainer.new()
	scroll.name = "InboxReadingScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	D.place(scroll,Rect2(Canvas.PAD,body_top,content_width,body_height))
	scroll.add_child(content)
	# Pied (pièces liées, réponses, actions) dans un calque propre : il suit le contenu si celui-ci s'avère plus haut.
	var top := body_top + body_height + 18
	var bottom := Panel.new()
	bottom.name = "InboxFooter"
	bottom.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bottom)
	var y := 0.0
	if larges > 0.0:
		Reponses._actions(bottom, app, state, message, 0)
		Reponses.agrandir(bottom, h_actions)
		y = h_actions + 34.0
		y += Concerne._attachments(bottom, app, state, message, y, false, true, content_width, true)
	elif attachments > 0:
		Concerne._attachments(bottom,app,state,message,y,focused,true,reading_width)
		y += attachments + 12
	if larges <= 0.0:
		Reponses._actions(bottom,app,state,message,int(y))
		if bref: Reponses.agrandir(bottom, h_actions)
		y += h_actions
	if not concerned.is_empty():
		y += 14.0
		Concerne._concerned_row(bottom, app, message, concerned, Canvas.PAD, y, reading_width)
		y += float(concerned.height)
	if bande > 0.0:
		var mail_id := str(message.club_mail.id)
		Messages.bande(card, app, message, Canvas._w, height, Canvas._deadline(app, message).to_upper(), Reading.status(message, app.model).key == "todo",
			func(choix: String): Reponses._reply_club_mail(app, mail_id, choix),
			_open_next.bind(app, str(message.get("id", ""))))
	else: _pied(card, app, message, height)
	D.place(bottom, Rect2(0, top, Canvas._w, y))
	# Plus de rappel « Espace : message non lu suivant » : dans la coque commune, Espace = Continuer partout.
	_settle_reading.call_deferred(scroll, bottom, (hint_base + 8.0 + Canvas._h(46) if sur_rangee_bas else hint_base - 34) * C.density)

## Analyse vidéo du dernier match : son panneau remplace la lettre (pas de bandeau du joueur).
static func _analyse_mail(message: Dictionary) -> bool:
	return message.get("club_mail") is Dictionary and str(message.club_mail.get("type", "")) == Analyste.TYPE

## Pied du courrier, collé au bas : « Non lu suivant » à droite. Il garde sa place même sous un mail court.
const CONTEXT_BAR := 56.0
const CONTEXT_GAP := 24.0

## Hauteur du pied : au moins celle d'une commande (en petite fenêtre, la cible minimale grandit).
static func _context_bar() -> float:
	return maxf(CONTEXT_BAR, C.reach(44) + 12.0)

static func _pied(card: Panel, app: Control, message: Dictionary, height: float) -> void:
	var width := Canvas._w - 2 * Canvas.PAD
	var box := Control.new()
	box.name = "InboxMailContext"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	D.place(box, Rect2(Canvas.PAD, height - 22 - _context_bar() + 8, width, _context_bar() - 8))
	# Lettre ouverte depuis la page « courrier du matin » : retour à la page.
	if Canvas.Matin.contient(Canvas._state(app), str(message.get("id", ""))) and not Canvas.Matin.ouverte(Canvas._state(app)):
		var retour := D.button(box, Rect2(0, 0, 340, C.reach(44)), "← Courrier du matin", Canvas.Matin.revenir.bind(app), false, "", true, app.accent, "InboxMatinRetour")
		C.style_bouton_contour(retour, 19)
		retour.alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Jamais grisé à tort : « suivant » = le premier non lu AUTRE que le courrier ouvert ; « Tout est lu » seulement s'il n'en reste aucun.
	var next := Canvas.next_unread(app, str(message.get("id", "")))
	var follow_width := 300.0
	if next.is_empty():
		D.text(box, width, 32, "Tout est lu", 18, C.FAINT, 600, follow_width, HORIZONTAL_ALIGNMENT_RIGHT).name = "InboxMailContextNext"
		return
	var follow := D.button(box, Rect2(width - follow_width, 0, follow_width, C.reach(44)), "Non lu suivant", _open_next.bind(app, str(message.get("id", ""))), false, "arrow", true, app.accent, "InboxMailContextNext")
	C.style_bouton_contour(follow, 19)
	follow.alignment = HORIZONTAL_ALIGNMENT_CENTER

## En-tête teinté de la couleur de la famille : visage ou pictogramme, expéditeur, famille, date ; objet en grand ;
## échéance et trois outils ronds (favori, lu, archiver).
static func _entete(card: Panel, app: Control, state: Dictionary, message: Dictionary, mark: Dictionary, titre_propre: bool) -> void:
	var service := Canvas._service(message)
	var couleur: Color = Messages.couleur(service)
	var degrade := Gradient.new()
	degrade.set_color(0, Color(couleur, .24))
	degrade.set_color(1, Color(couleur, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = degrade
	texture.fill_to = Vector2(0, 1)
	texture.width = 8
	texture.height = 64
	var teinte := TextureRect.new()
	teinte.name = "InboxHeadTint"
	teinte.texture = texture
	teinte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	teinte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(teinte)
	D.place(teinte, Rect2(0, 0, Canvas._w, ENTETE))
	D.rect(card, Rect2(0, 0, Canvas._w, 4), couleur).name = "InboxHeadRule"
	var date := Canvas._day(message)
	var when := Canvas._short_date(date, Canvas._today(app)) if not date.is_empty() else Canvas._date(message)
	var hour := str(message.get("hour", ""))
	if not hour.is_empty() and not when.is_empty(): when += ", " + hour
	# Presse : le nom du journal n'apparaît qu'une fois, sur la coupure ; l'en-tête dit seulement « Presse » et la date.
	var sender := service if not _press_mail(message).is_empty() else Canvas._sender(app, message)
	var cote := maxf(54.0, C.reach(54))
	var tools_x := Canvas._w - Canvas.PAD - (3.0 * cote + 20.0)
	# Agent de joueurs nommé (ui/agent_joueur.gd) : son portrait d'adulte, son nom cliquable (sa petite fenêtre), son agence.
	var agent := Canvas._mail_agent(app, message)
	var hx := Canvas.PAD + 104.0
	var ouvrir_agent := func(): AgentJoueur.ouvrir(app, Canvas._inbox_page(card), str(agent.id), str(message.get("club_mail", {}).get("joueur", "")))
	if not agent.is_empty():
		var portrait := AgentJoueur.poser_portrait(card, Rect2(Canvas.PAD, 25, 84, 84), agent, "InboxAgentPortrait", AgentJoueur.RANGS.get(str(agent.get("rang", "petite")), C.GOLD))
		Pieces.rendre_cliquable(portrait, Vector2(84, 84), ouvrir_agent, "InboxAgentPortraitLien", str(agent.get("nom", "")), str(agent.get("agence", "")), 8)
	else:
		Haut.visage_expediteur(card, app, message, Rect2(Canvas.PAD, 26, 82, 82))
	var ligne := 70.0 if titre_propre else 50.0
	var largeur_exp := C.font(700).get_string_size(sender, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(23)).x / C.density + 6.0
	largeur_exp = minf(largeur_exp, tools_x - hx - 360.0)
	var nom := D.text(card, hx, ligne, sender, 23, couleur.lightened(.2), 700, largeur_exp)
	nom.name = "InboxSenderName"
	if not agent.is_empty():
		Pieces.rendre_cliquable(nom, Vector2(largeur_exp, 32), ouvrir_agent, "InboxAgentNomLien", sender, str(agent.get("agence", "")), 6)
	var x := hx + largeur_exp + 10.0
	# La pastille de famille (couleur + mot) quand l'expéditeur ne dit pas déjà le service.
	if sender != service and agent.is_empty(): x += Haut.pastille_famille(card, message, x, ligne - 8.0) + 12.0
	D.text(card, x, ligne, "· " + when + ("" if agent.is_empty() else "  ·  " + str(agent.get("agence", ""))), 19, C.MUTED, 600, maxf(80.0, tools_x - x - 12.0))
	var due := Canvas._deadline(app, message, true)
	var fin_titre := tools_x - 18.0
	var pastille: Control = null
	# Fiche arbitrale ou bilan : leur propre échéance ; la coupure de presse n'en a pas, l'en-tête la porte.
	if not due.is_empty() and (not titre_propre or not _press_mail(message).is_empty()):
		var pill := _deadline_pill("À FAIRE · " + due, bool(Reading.status(message, app.model).get("urgent", false)))
		card.add_child(pill)
		# Largeur mesurée sur le texte réel (hors de l'arbre, la taille minimale est surestimée).
		var texte := C.font(700).get_string_size(C.Base.Accord.texte("À FAIRE · " + due), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(19)).x
		var dims := Vector2(texte + C.px(54), maxf(C.px(34), C.font(700).get_height(C.font_px(19)) + C.px(8)))
		# Alignée à droite sur sa largeur réelle, connue une fois posée : jamais sous les trois outils ronds.
		var bord := float(C.px(tools_x - 18.0))
		var poser := func():
			if is_instance_valid(pill): pill.position = Vector2(bord - pill.size.x, C.px(88.0) - pill.size.y / 2.0)
		pill.resized.connect(poser)
		pill.size = dims
		poser.call()
		poser.call_deferred()
		fin_titre -= maxf(dims.x, float(C.px(280.0))) / C.density + 16.0
		pastille = pill
	if not titre_propre:
		var subject := str(message.get("subject", Canvas._subject(str(message.text))))
		var place := fin_titre - hx
		var police: Font = C.Charte.TITRE_FICHE
		var une_ligne := police.get_string_size(subject.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(42)).x / C.density <= place - 4.0
		var objet_moteur := message.has("club_mail")
		var title := C.wrap("" if objet_moteur else subject.to_upper(), 42 if une_ligne else 28, C.IVORY, true, 800)
		if objet_moteur:
			title.text = subject
			title.uppercase = true
		title.name = "InboxTitle"
		title.add_theme_font_override("font", police)
		title.add_theme_constant_override("line_spacing", 0)
		title.max_lines_visible = 2
		card.add_child(title)
		D.place(title, Rect2(hx, 62 if une_ligne else 58, place, 66 if une_ligne else 74))
		if pastille != null:
			# La largeur de la pastille n’est exacte qu’une fois posée : l’objet se resserre alors sur son bord gauche.
			var ajuster := func():
				if not is_instance_valid(pastille) or not is_instance_valid(title): return
				var libre: float = minf(place, (pastille.position.x - float(C.px(hx))) / C.density - 16.0)
				if libre >= place: return
				var tient := police.get_string_size(subject.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(42)).x / C.density <= libre - 4.0
				title.add_theme_font_size_override("font_size", C.font_px(42 if tient else 28))
				D.place(title, Rect2(hx, 62 if tient else 58, libre, 66 if tient else 74))
			pastille.resized.connect(ajuster)
			ajuster.call_deferred()
	var y := 40.0
	_outil(card, Rect2(tools_x, y, cote, cote), "star", "InboxToggleFavorite", "Ne plus conserver cette lettre" if mark.get("favorite", false) else "Conserver cette lettre", bool(mark.get("favorite", false)), func():
		var garder: bool = not mark.get("favorite", false)
		Canvas._mark_members(state, message, "favorite", garder)
		Canvas.Memoire.etoiler(app, message, garder)
		Canvas._redraw(app, "InboxToggleFavorite"))
	if not mark.get("archived", false):
		_outil(card, Rect2(tools_x + cote + 10.0, y, cote, cote), "mail", "InboxToggleRead", "Marquer non lu" if mark.get("read", false) else "Marquer lu", false, func():
			Canvas._mark_members(state, message, "read", not mark.get("read", false))
			Canvas._redraw(app, "InboxToggleRead"))
	_outil(card, Rect2(tools_x + 2.0 * (cote + 10.0), y, cote, cote), "check", "InboxToggleArchive", "Désarchiver" if mark.get("archived", false) else "Archiver", bool(mark.get("archived", false)), func():
		Canvas._mark_members(state, message, "archived", not mark.get("archived", false))
		Canvas._redraw(app, "InboxFolder" + str(state.folder)))

## Outil rond (icône seule) ; `actif` : aplat crème (favori posé, courrier archivé).
static func _outil(card: Panel, zone: Rect2, icone: String, nom: String, libelle: String, actif: bool, action: Callable) -> void:
	var bouton := Button.new()
	bouton.name = nom
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.accessibility_name = libelle
	for etat in ["normal", "hover", "pressed", "focus"]:
		var fond := C.box(C.IVORY if actif else (C.Charte.PANNEAU_3 if etat != "normal" else Color(0, 0, 0, .22)), C.Charte.OR if etat == "focus" else C.Charte.FILET, floori(zone.size.x / 2.0) - 1, 0)
		C.Charte.sans_ombre(fond)
		bouton.add_theme_stylebox_override(etat, fond)
	bouton.pressed.connect(action)
	card.add_child(bouton)
	D.place(bouton, zone)
	var picto := C.icon(icone, C.px(26), C.Charte.PANNEAU if actif else C.IVORY)
	picto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bouton.add_child(picto)
	D.place(picto, Rect2((zone.size.x - 26) / 2.0, (zone.size.y - 26) / 2.0, 26, 26))

## Ouvre le prochain courrier non lu de la liste affichée (bouton « Courrier suivant non lu »).
static func _open_next(app: Control, current_id: String = "") -> void:
	if Canvas.open_next_unread(app, current_id): app._render()

## Une fois le contenu mis en page : si sa hauteur réelle dépasse la mesure, la zone de lecture grandit (dans la
## place libre au-dessus du rappel Espace) et le pied descend d'autant ; aucun défilement inutile.
static func _settle_reading(scroll: ScrollContainer, footer: Control, limit: float) -> void:
	if not is_instance_valid(scroll) or not scroll.is_inside_tree(): return
	var tree := scroll.get_tree()
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(scroll) or not is_instance_valid(footer) or scroll.get_child_count() == 0: return
	var content := scroll.get_child(0) as Control
	var missing := content.get_combined_minimum_size().y + 4.0 - scroll.size.y
	var spare := limit - (footer.position.y + footer.size.y)
	# Le dossier du courrier ne complète qu'un mail court : il cède sa place si le texte en a besoin.
	var extra := footer.get_node_or_null("InboxMailContext") as Control
	if missing > spare and extra != null:
		footer.size.y = maxf(0.0, extra.position.y - C.px(CONTEXT_GAP))
		footer.remove_child(extra)
		extra.queue_free()
		spare = limit - (footer.position.y + footer.size.y)
	var grow := minf(missing, spare)
	if grow > 0.5:
		scroll.size.y += grow
		footer.position.y += grow
	if _analyse_mail_ouvert(scroll): _indice_suite(scroll)
	# Scène de la lettre de l'ancien coach : quelques pixels de trop se prennent sur le bas du décor, pas sur une barre de défilement.
	var scene := scroll.find_child("InboxEnveloppe", true, false) as Control
	if scene != null:
		var trop := content.get_combined_minimum_size().y - scroll.size.y
		if trop > 0.0 and trop <= C.px(40): (scene.get_parent() as Control).custom_minimum_size.y -= ceilf(trop)

## Le message d'analyse est ouvert dans cette zone de lecture ?
static func _analyse_mail_ouvert(scroll: ScrollContainer) -> bool:
	return scroll.find_child("AnalysteMatch", true, false) != null

## Indice de défilement discret (jamais de texte, ni animation, ni son) : un petit chevron en bas de la zone, tant que
## le contenu continue sous la zone visible et que la zone n'a pas pu s'agrandir assez.
static func _indice_suite(scroll: ScrollContainer) -> void:
	var content := scroll.get_child(0) as Control
	var card := scroll.get_parent() as Control
	if content == null or card == null: return
	var indice := Polygon2D.new()
	indice.name = "InboxLectureSuite"
	indice.color = C.MUTED
	var t := C.px(7.0)
	indice.polygon = PackedVector2Array([Vector2(-2.0 * t, -t), Vector2(2.0 * t, -t), Vector2(0.0, t)])
	card.add_child(indice)
	var maj := func() -> void:
		if not is_instance_valid(scroll) or not is_instance_valid(indice) or not is_instance_valid(content): return
		var reste := content.get_combined_minimum_size().y - float(scroll.scroll_vertical) - scroll.size.y
		indice.visible = reste > C.px(6.0)
		indice.position = Vector2(scroll.position.x + scroll.size.x - C.px(34.0), scroll.position.y + scroll.size.y - C.px(18.0))
	scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: maj.call())
	maj.call()

## Hauteur (px) d'un contenu à largeur donnée, mesurée tout de suite (conteneurs triés hors de l'arbre) :
## les réponses se placent juste sous le contenu, sans attendre une image.
static func _measure(control: Control, width: float) -> float:
	for attempt in 3:
		control.size = Vector2(width, 0)
		_sort_now(control)
	return control.get_combined_minimum_size().y

## Hauteur (px) de la coupure de presse : somme de ses blocs, chaque texte mesuré à sa vraie largeur.
static func _clipping_height(paper: Control, width: float) -> float:
	var pad := C.px(34)
	var inner := width - 2.0 * pad
	var column := paper.get_child(0) as Container
	var gap := float(column.get_theme_constant("separation"))
	var total := 2.0 * pad + gap * maxf(0.0, column.get_child_count() - 1)
	for block: Node in column.get_children():
		if block.name == "InboxPressColumns":
			var texts: Array = block.get_children().filter(func(n: Node): return n is Label)
			var photo := block.find_child("InboxPressPhoto", false, false) as Control
			var spacing := float((block as Container).get_theme_constant("separation"))
			var photo_width := photo.custom_minimum_size.x if photo != null else 0.0
			var share := (inner - photo_width - spacing * maxf(0.0, block.get_child_count() - 1)) / maxf(1.0, texts.size())
			var tallest := photo.custom_minimum_size.y if photo != null else 0.0
			for text: Label in texts: tallest = maxf(tallest, _label_height(text, share))
			total += tallest
		elif block is Label: total += _label_height(block, inner)
		elif block is HBoxContainer:
			var tallest := 0.0
			for part: Node in block.get_children(): if part is Label: tallest = maxf(tallest, _label_height(part, inner / 2.0 if part.autowrap_mode != TextServer.AUTOWRAP_OFF else inner))
			total += tallest
		else: total += (block as Control).get_combined_minimum_size().y
	return total + C.px(8)

## Hauteur (px) de la colonne de lecture : texte mesuré à sa largeur, tableau sans retour à la ligne.
static func _column_height(column: Control, width: float) -> float:
	var total := float((column as Container).get_theme_constant("separation")) * maxf(0.0, column.get_child_count() - 1)
	for block: Node in column.get_children():
		if block is Label: total += _label_height(block, width)
		elif block.has_meta("hauteur_px"): total += float(block.get_meta("hauteur_px"))
		elif block is MarginContainer and block.get_child_count() == 1 and block.get_child(0).has_meta("hauteur_px"):
			# Lettre posée dans son support à marges (ombre de la charte) : sa hauteur connue plus les marges haute et basse.
			total += float(block.get_child(0).get_meta("hauteur_px")) + float(block.get_theme_constant("margin_top") + block.get_theme_constant("margin_bottom"))
		else: total += (block as Control).get_combined_minimum_size().y
	return total + C.px(6)

## Pastille d'échéance : aplat franc orange (intensif) ou rouge (perte) si urgent, jamais doré ; horloge, mot et date en encre.
static func _deadline_pill(words: String, urgent: bool = false) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.name = "InboxDeadline"
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style := C.box(C.Charte.PERTE if urgent else C.Charte.INTENSIF, Color.TRANSPARENT, C.Charte.RAYON_PETIT, 0)
	style.content_margin_left = C.px(12)
	style.content_margin_right = C.px(12)
	style.content_margin_top = C.px(2)
	style.content_margin_bottom = C.px(2)
	C.Charte.sans_ombre(style)
	pill.add_theme_stylebox_override("panel", style)
	var inner := C.h(8)
	pill.add_child(inner)
	var icon := C.icon("clock", 20, C.Charte.ENCRE)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(icon)
	inner.add_child(C.label(words, 19, C.Charte.ENCRE, true, 700))
	return pill

static func _label_height(label: Label, width: float) -> float:
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF: return label.get_minimum_size().y
	label.size = Vector2(width, 0)
	return label.get_minimum_size().y

static func _sort_now(node: Node) -> void:
	if node is Container: node.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for child in node.get_children(): _sort_now(child)

## Paragraphes aérés : une ligne vide entre deux paragraphes du moteur.
static func _airy(text: String) -> String:
	var lines := text.replace("\r", "").split("\n")
	var out: Array[String] = []
	for line in lines:
		if line.strip_edges().is_empty():
			if not out.is_empty() and out[-1] != "": out.append("")
		else: out.append(line)
	return "\n".join(PackedStringArray(out))

## Courrier de presse du club (catégorie « presse » du moteur) : vide sinon.
static func _press_mail(message: Dictionary) -> Dictionary:
	var mail: Dictionary = message.get("club_mail", {})
	# Arrivée dans un club : l'accueil de la presse et des supporters a sa fiche, pas une coupure.
	return mail if str(mail.get("categorie", "")) == "presse" and not Arrivee.est(mail) else {}
