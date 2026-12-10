extends Control
## Entretien (scène plein écran, charte du 20/11) : le sujet en titre court, la personne en pastilles (visage, nom,
## moral), les réponses en grandes cartes : un clic envoie la réponse (aucune confirmation). Jamais l'effet exact :
## le ton et l'approche (un mot) seulement. Un seul aplat doré : la sortie une fois la réponse donnée.
## Clic sur le nom = fiche complète posée sur la scène (Échap la ferme) ; (i) à côté du nom = mini-fiche après 0,5 s.
const S = preload("res://ui/contextual/skin.gd")
const Charte = preload("res://ui/charte.gd")
const LockerView = preload("res://ui/contextual/locker_view.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Nom = preload("res://ui/person_name.gd")
## Sujet de l'entretien (moteur scene-invitations.cjs, `topic`) : mot court, couleur de jeton, symbole.
const SUJETS := {
	"intro": ["PRISE DE FONCTIONS", Charte.MORAL, "●"], "role": ["SON RÔLE", Charte.CONFIANCE, "●"],
	"playtime": ["TEMPS DE JEU", Charte.INTENSIF, "▼"], "contract": ["FIN DE CONTRAT", Charte.INTENSIF, "●"],
	"morale": ["MORAL", Charte.MORAL, "●"], "load": ["CHARGE PHYSIQUE", Charte.REPOS, "▼"],
	"staff_alignment": ["TRAVAIL DU STAFF", Charte.CONFIANCE, "●"], "consolider": ["SÉRIE DE VICTOIRES", Charte.GAIN, "▲"],
	"repartir": ["SÉRIE DE DÉFAITES", Charte.PERTE, "▼"], "rebond": ["VICTOIRE DE REBOND", Charte.GAIN, "▲"]}
## Mot d'approche d'une réponse : son intention (`intent` du moteur), jamais l'effet (le moteur n'en donne aucun par
## réponse). Si deux réponses de la scène ont la même intention, chacune prend le mot de son ton (un mot par ton).
const MOTS_INTENTIONS := {"accountability": "RESPONSABILISER", "autonomy": "AUTONOMIE", "challenge": "DÉFI",
	"clarify_constraints": "CADRER", "clarify_role": "SON RÔLE", "cohesion": "COHÉSION", "debrief": "DÉBRIEF",
	"development": "PROGRESSION", "discipline": "DISCIPLINE", "focus": "CONCENTRATION", "raise_standards": "EXIGENCE",
	"recognition": "RECONNAISSANCE", "recovery": "RÉCUPÉRATION", "release_pressure": "DÉCOMPRESSER",
	"respect_opposition": "RESPECT", "support": "SOUTIEN", "tactical_focus": "PLAN DE JEU", "welfare": "BIEN-ÊTRE"}
const MOTS_TONS := {"calm": "APAISER", "demanding": "EXIGER", "warm": "ENCOURAGER", "furious": "SECOUER",
	"protective": "PROTÉGER", "assertive": "AFFIRMER", "reflective": "ÉCOUTER"}
## Suite indiquée par le reçu (`decision.nextStep`).
const SUITES := {"relationships": "RELATIONS", "training": "ENTRAÎNEMENT", "staff": "STAFF", "preparation": "PRÉPARATION"}
var director: Node
var app: Control
var model: Dictionary = {}
var invitation: Dictionary = {}
var selected_choice := ""
var ui: Control
var _fingerprint := ""
## Échelle : 1 en 1280 × 720, 1,5 en 1920 × 1080, 2 en 2560 × 1440.
var _k := 1.0
var _vp := Vector2.ZERO
var _page_fiche: Control

func _ready() -> void:
	name = "ContextualConversation"
	app = director.app
<<<<<<< HEAD
	# Le fil (10/12/2026) : plus de décor 3D derrière un entretien. Cet écran ne reste que le repli d'une invitation que le fil
	# ne peut pas tenir (réunion sans capitaine, ancienne partie) : un simple fond sombre.
	var fond := ColorRect.new()
	fond.name = "ConversationFond"
	fond.color = Color("121c1e")
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fond)
	S.full(fond)
=======
	var active: Dictionary = app.model.get("clubLife", {}).get("sceneInvitations", {}).get("active", {})
	S.room(self, "locker" if active.get("kind") == "team_meeting" else "office", app.model.get("club", {}), "", true)
>>>>>>> origin/claude/sans-decor-3d-1012
	get_viewport().size_changed.connect(_on_viewport_resized)

func _on_viewport_resized() -> void:
	if get_viewport_rect().size != _vp and not invitation.is_empty():
		_fingerprint = ""
		_draw()

func update_frame(value: Dictionary, data: Dictionary) -> void:
	model = value
	invitation = data
	var fingerprint := JSON.stringify([data, value.get("squad", []), value.get("staff", {})])
	if fingerprint == _fingerprint: return
	_fingerprint = fingerprint
	_draw()

func px(value: float) -> int:
	return int(round(value * _k))

func _draw() -> void:
	var fiche_ouverte := is_instance_valid(_page_fiche)
	close_full_sheet()
	if is_instance_valid(ui): remove_child(ui); ui.queue_free()
	_vp = get_viewport_rect().size
	_k = clampf(minf(_vp.y / 720.0, _vp.x / 1280.0), 1.0, 2.0)
	ui = Control.new()
	S.full(ui)
	add_child(ui)
	var column := S.frame(ui, px(16))
	column.add_theme_constant_override("separation", px(10))
	var sujet: Array = SUJETS.get(str(invitation.get("topic", "")), [])
	# En-tête : écusson, le type d'entretien (Anton) et le sujet en titre court.
	var head := S.G.h(px(14))
	column.add_child(head)
	head.add_child(S.G.crest(model.get("club", {}), px(42)))
	var words := S.G.v(px(1))
	S.G.fill(words)
	head.add_child(words)
	words.add_child(_text(str(invitation.get("title", "Entretien")).to_upper(), px(23), S.TEXT, Charte.TITRE_FICHE))
	if not sujet.is_empty(): words.add_child(_text(str(sujet[0]), px(13), S.MUTED, Charte.TITRE_GRAS))
	var center := S.G.h(px(20))
	S.G.fill(center, true)
	column.add_child(center)
	var room_space := Control.new()
	room_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.G.fill(room_space)
	center.add_child(room_space)
	var surface := S.panel(center, px(16))
	surface.name = "ConversationPanel"
	surface.add_theme_constant_override("separation", px(10))
	surface.get_parent().get_parent().custom_minimum_size.x = px(500)
	# Au plus ~40 % de la largeur : la salle reste visible à gauche.
	surface.get_parent().get_parent().size_flags_horizontal = Control.SIZE_SHRINK_END
	# Le panneau épouse son contenu, centré en hauteur sur la salle (pas de grand vide sous les réponses).
	surface.get_parent().get_parent().size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_personne(surface)
	var decision: Variant = invitation.get("decision")
	if decision is Dictionary: _recu(surface, decision)
	else: _reponses(surface)
	if fiche_ouverte and _personne_id() != "": open_full_sheet(_personne_id())
	director._refresh_controls()

## La personne : visage, nom (clic = fiche complète, (i) = mini-fiche), poste ou rôle, puis les pastilles
## (sujet en couleur, moral et satisfaction en chiffres). La raison du moteur reste en infobulle du sujet.
func _personne(parent: VBoxContainer) -> void:
	var row := S.G.h(px(12))
	row.name = "ConversationPerson"
	parent.add_child(row)
	var person := _person()
	var team: bool = invitation.get("kind") == "team_meeting"
	if team: row.add_child(S.G.crest(model.get("club", {}), px(64)))
	elif not person.is_empty(): row.add_child(_portrait(person, px(64)))
	var words := S.G.v(px(4))
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	S.G.fill(words)
	row.add_child(words)
	if team: words.add_child(_text("LE GROUPE", px(24), S.TEXT, Charte.TITRE_GRAS))
	elif person.is_empty(): words.add_child(_text("PARTICIPANT INDISPONIBLE", px(20), S.MUTED, Charte.TITRE_GRAS))
	elif invitation.get("kind") == "private_player":
		var nom_ligne := S.G.h(0)
		words.add_child(nom_ligne)
		var nom := S.button(Nom.surname(str(person.get("name", ""))).to_upper(), func(): open_full_sheet(str(person.get("id", ""))))
		nom.name = "ConversationPersonName"
		nom.tooltip_text = str(person.get("name", ""))
		nom.custom_minimum_size = Vector2(0, px(34))
		nom.add_theme_font_override("font", Charte.TITRE_GRAS)
		nom.add_theme_font_size_override("font_size", px(24))
		# Lien sobre : pas de pilule au repos, un fond léger au survol (le nom se lit comme un nom, il reste cliquable).
		for state in ["normal", "disabled"]: nom.add_theme_stylebox_override(state, Charte.style_pilule(Color.TRANSPARENT, Color.TRANSPARENT, 0, px(2)))
		for state in ["hover", "pressed"]: nom.add_theme_stylebox_override(state, Charte.style_pilule(Charte.PANNEAU_2, Color.TRANSPARENT, 0, px(2)))
		nom.add_theme_color_override("font_color", S.TEXT)
		nom_ligne.add_child(nom)
		CarteSurvol.lier_info(app, nom, str(person.get("id", "")), "squad")
	else:
		words.add_child(_text(Nom.surname(str(person.get("name", ""))).to_upper(), px(24), S.TEXT, Charte.TITRE_GRAS))
	var role := str(person.get("roleLabel", person.get("role", person.get("pos", person.get("position", ""))))) if not person.is_empty() else ""
	if not role.is_empty(): words.add_child(_text(role, px(14), S.MUTED))
	var pills := HFlowContainer.new()
	pills.name = "ConversationPills"
	pills.add_theme_constant_override("h_separation", px(8))
	pills.add_theme_constant_override("v_separation", px(6))
	parent.add_child(pills)
	var sujet: Array = SUJETS.get(str(invitation.get("topic", "")), [])
	if not sujet.is_empty():
		var pill := _pastille(str(sujet[2]) + "  " + str(sujet[0]), sujet[1])
		pill.name = "ConversationTopic"
		pill.tooltip_text = str(invitation.get("reason", ""))
		pill.mouse_filter = Control.MOUSE_FILTER_PASS
		pills.add_child(pill)
	if invitation.get("kind") == "private_player" and not person.is_empty():
		var moral: Variant = _moral(person)
		if moral != null: pills.add_child(_pastille("MORAL  %d" % roundi(float(moral)), Charte.MORAL, "ConversationMorale"))
		var satisfaction: Variant = person.get("satisfaction", {}).get("score") if person.get("satisfaction") is Dictionary else null
		if satisfaction is int or satisfaction is float:
			pills.add_child(_pastille("SATISFACTION  %d" % roundi(float(satisfaction)), Charte.CONFIANCE, "ConversationSatisfaction"))

## Avant la réponse : une grande carte par réponse (ton, phrase, approche) ; un clic l'envoie. Sorties neutres.
func _reponses(parent: VBoxContainer) -> void:
	var cards := S.G.v(px(8))
	cards.name = "ConversationChoices"
	parent.add_child(cards)
	var available: bool = invitation.get("available", true)
	for option: Dictionary in invitation.get("options", []):
		cards.add_child(_carte(option, available))
	var actions := S.G.h(px(8))
	actions.name = "ConversationActions"
	parent.add_child(actions)
	var back := _action("REVENIR AU COURRIER", _close, "ConversationBack")
	actions.add_child(back)
	actions.add_child(LockerView._hspace())
	var decline := _action("DÉCLINER L’INVITATION", func(): director.command("scene_invitation_close", {"id":invitation.id, "dismiss":true}), "ConversationDecline")
	actions.add_child(decline)

## Après la réponse : la carte retenue, une pastille « réponse consignée » + la suite, et la sortie dorée.
func _recu(parent: VBoxContainer, decision: Dictionary) -> void:
	for option: Dictionary in invitation.get("options", []):
		if str(option.get("id", "")) == str(decision.get("choiceId", "")):
			var chosen := _carte(option, false, true)
			parent.add_child(chosen)
	var pills := HFlowContainer.new()
	pills.name = "ConversationReceipt"
	pills.add_theme_constant_override("h_separation", px(8))
	parent.add_child(pills)
	var done := _pastille("✓  RÉPONSE CONSIGNÉE", Charte.GAIN, "ConversationReceiptDone")
	done.tooltip_text = str(decision.get("summary", ""))
	done.mouse_filter = Control.MOUSE_FILTER_PASS
	pills.add_child(done)
	var suite := str(SUITES.get(str(decision.get("nextStep", "")), ""))
	if not suite.is_empty(): pills.add_child(_pastille("→  " + suite, Charte.MORAL, "ConversationNextStep"))
	var go_on := S.button("RETOURNER AU COURRIER   →", _close, true, true)
	go_on.name = "ConversationContinue"
	go_on.custom_minimum_size.y = maxi(48, px(52))
	go_on.add_theme_font_override("font", Charte.TITRE_GRAS)
	go_on.add_theme_font_size_override("font_size", maxi(18, px(18)))
	parent.add_child(go_on)
	call_deferred("_focus", go_on)

## Carte de réponse : pictogramme et mot du ton, la phrase, l'approche en pastille. Choisie : contour à la couleur du ton.
func _carte(option: Dictionary, enabled: bool, chosen: bool = false) -> Button:
	var tone := str(option.get("tone", ""))
	var teinte := _tone_color(tone)
	var card := S.button("", func(): _choose(option), enabled)
	card.name = "ConversationChoice_" + str(option.get("id", "")).validate_node_name()
	card.set_meta("choice_id", str(option.get("id", "")))
	card.tooltip_text = str(option.get("text", ""))
	card.custom_minimum_size = Vector2(0, px(56))
	var fond := Charte.PANNEAU_2.lerp(teinte, .30 if chosen else .12)
	for state in ["normal", "disabled"]: card.add_theme_stylebox_override(state, _card_style(fond, teinte if chosen else Color.TRANSPARENT))
	for state in ["hover", "pressed"]: card.add_theme_stylebox_override(state, _card_style(Charte.PANNEAU_2.lerp(teinte, .24), Color.TRANSPARENT))
	var focus := _card_style(Color.TRANSPARENT, Charte.CREME)
	focus.draw_center = false
	card.add_theme_stylebox_override("focus", focus)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]: margin.add_theme_constant_override("margin_" + side, px(12))
	for side in ["top", "bottom"]: margin.add_theme_constant_override("margin_" + side, px(8))
	S.full(margin)
	card.add_child(margin)
	var row := S.G.h(px(10))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	var icon := TextureRect.new()
	icon.texture = LockerView.tone_icon(tone if LockerView.ICONES_TONS.has(tone) else "calm", teinte)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * px(26)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var words := S.G.v(px(2))
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.G.fill(words)
	row.add_child(words)
	var tone_label := _text(_tone_label(option).to_upper(), px(15), teinte.lerp(Charte.CREME, .35), Charte.TITRE_GRAS)
	tone_label.name = "ConversationChoiceTone"
	words.add_child(tone_label)
	var sentence := _text(str(option.get("text", "")), px(14), S.TEXT)
	sentence.name = "ConversationChoiceText"
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sentence.max_lines_visible = 3
	S.G.fill(sentence)
	words.add_child(sentence)
	var approche := str(_mots_approche().get(str(option.get("id", "")), ""))
	if not approche.is_empty():
		var pill := _pastille(approche, teinte, "ConversationChoiceApproach")
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pill)
	var hauteur := px(56)
	margin.minimum_size_changed.connect(func(): if is_instance_valid(card): card.custom_minimum_size.y = maxf(hauteur, margin.get_combined_minimum_size().y))
	return card

## Bouton de sortie neutre (contour), taille à l'échelle, cible ≥ 24 px en 720p.
func _action(text: String, callback: Callable, node_name: String) -> Button:
	var button := S.button(text, callback)
	button.name = node_name
	button.custom_minimum_size = Vector2(px(200), px(38))
	button.add_theme_font_override("font", Charte.TITRE_GRAS)
	button.add_theme_font_size_override("font_size", px(14))
	return button

func _card_style(fond: Color, contour: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.set_corner_radius_all(px(Charte.RAYON_CARTE))
	style.anti_aliasing = true
	if contour.a > 0:
		style.border_color = contour
		style.set_border_width_all(maxi(1, px(1.5)))
	return Charte.ombrer(style, Charte.RAYON_CARTE) if fond.a > 0 else style

## Pastille : fond teinté, mot en couleur franche (jamais la couleur seule).
func _pastille(texte: String, teinte: Color, node_name: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	if not node_name.is_empty(): p.name = node_name
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.add_theme_stylebox_override("panel", Charte.style_pilule(Charte.PANNEAU_2.lerp(teinte, .22), Color.TRANSPARENT, px(10), px(4)))
	var mot := _text(texte, px(13), teinte.lerp(Charte.CREME, .35), Charte.TITRE_GRAS)
	mot.name = "PillText"
	p.add_child(mot)
	return p

## Un clic sur une carte envoie la réponse aussitôt (aucun bouton de confirmation).
func _choose(option: Dictionary) -> void:
	if app.waiting or invitation.get("decision") is Dictionary or not invitation.get("available", true): return
	selected_choice = str(option.get("id", ""))
	_reply()

func _reply() -> void:
	if selected_choice.is_empty(): return
	director.command("scene_invitation_reply", {"id":invitation.id, "choiceId":selected_choice})

func _close() -> void:
	director.command("scene_invitation_close", {"id":invitation.id})

## Fiche complète du joueur posée sur la scène (on ne quitte pas l'entretien) ; Échap ou Retour la referme.
func open_full_sheet(id: String) -> void:
	close_full_sheet()
	if id.is_empty() or not is_instance_valid(ui): return
	var trouve: Dictionary = load("res://ui/immersive08/fiche_commune.gd").trouver(app, id, "squad")
	if trouve.is_empty(): return
	var page := Control.new()
	page.name = "ConversationPlayerSheet"
	S.full(page)
	ui.add_child(page)
	_page_fiche = page
	PetiteFenetre.enregistrer(page, close_full_sheet)
	var fond := ColorRect.new()
	fond.color = Charte.FOND
	S.full(fond)
	page.add_child(fond)
	var column := S.frame(page, px(16))
	var back := S.button("←   RETOUR À L’ENTRETIEN", close_full_sheet)
	back.name = "ConversationPlayerSheetBack"
	back.custom_minimum_size.y = px(40)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.add_theme_font_override("font", Charte.TITRE_GRAS)
	back.add_theme_font_size_override("font_size", px(15))
	column.add_child(back)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	S.G.fill(scroll, true)
	column.add_child(scroll)
	var fiche: Control = load("res://ui/immersive08/player_canvas.gd").build(app, trouve.joueur, "squad")
	fiche.name = "ConversationPlayerSheetCanvas"
	scroll.add_child(fiche)
	# Les actions de gestion de la fiche attendent la fin de l'entretien (lecture seule, comme au vestiaire).
	load("res://ui/contextual/live_view.gd").neutraliser(fiche)
	call_deferred("_focus", back)

## Focus clavier différé, seulement si le bouton est toujours affiché (la scène se redessine à chaque image du moteur).
func _focus(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree(): button.grab_focus()

func close_full_sheet() -> void:
	if is_instance_valid(_page_fiche): _page_fiche.queue_free()
	_page_fiche = null

func _person() -> Dictionary:
	var person := S.person(model, invitation.get("participantId"))
	if person.is_empty() and invitation.has("participantSourceId"): person = S.person(model, invitation.participantSourceId)
	return person

func _personne_id() -> String:
	return str(_person().get("id", "")) if invitation.get("kind") == "private_player" else ""

## Moral du joueur : sa note de relation avec le staff (clubLife.relationships.players), comme au vestiaire.
func _moral(player: Dictionary) -> Variant:
	var life: Variant = model.get("clubLife", {})
	var relations: Variant = life.get("relationships", {}) if life is Dictionary else null
	var members: Variant = relations.get("players", []) if relations is Dictionary else null
	if not members is Array: return null
	for member: Variant in members:
		if member is Dictionary and str(member.get("id", "")) == str(player.get("id", "")):
			var score: Variant = member.get("score")
			return score if score is int or score is float else null
	return null

## Mot d'approche de chaque réponse de la scène (id -> mot), sans doublon : intentions si elles sont toutes distinctes,
## sinon le mot du ton ; un mot qui resterait en double n'est pas affiché.
func _mots_approche() -> Dictionary:
	var options: Array = invitation.get("options", [])
	var mots := {}
	for source: Callable in [func(o: Dictionary) -> String: return str(MOTS_INTENTIONS.get(str(o.get("intent", "")), "")),
			func(o: Dictionary) -> String: return str(MOTS_TONS.get(str(o.get("tone", "")), ""))]:
		mots.clear()
		var vus := {}
		for option: Dictionary in options:
			var mot: String = source.call(option)
			mots[str(option.get("id", ""))] = mot
			vus[mot] = int(vus.get(mot, 0)) + 1
		if not vus.has("") and vus.size() == options.size(): return mots
	for id: String in mots.keys():
		if mots.values().count(mots[id]) > 1 or str(mots[id]).is_empty(): mots[id] = ""
	return mots

func _tone_color(tone: String) -> Color:
	if tone == "reflective": return Charte.VERT_CLAIR
	return LockerView.tone_color(tone)

func _tone_label(option: Dictionary) -> String:
	if str(option.get("tone", "")) == "reflective" and str(option.get("toneLabel", "")).is_empty(): return "Réfléchi"
	return LockerView.tone_label(option)

func _portrait(person: Dictionary, size: int) -> TextureRect:
	var portrait := S.G.portrait(int(person.get("portraitIndex", 0)), size, person)
	portrait.name = "ConversationPortrait"
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return portrait

static func _text(value: Variant, size: int, color: Color = S.TEXT, font: Font = null) -> Label:
	return LockerView._text(value, size, color, font)
