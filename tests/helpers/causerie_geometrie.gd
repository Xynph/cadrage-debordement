extends RefCounted
## Contrôles communs de la causerie « en cercle » (godot-contextual-ui et godot-contextual-flow) : tout tient sur une
## page, sans défilement ni recouvrement, et rien n'annonce une réaction avant la parole.

static func joueurs(view: Control) -> Array:
	return view.find_children("Participant_*", "Button", true, false).filter(func(b: Node) -> bool: return b.has_meta("participant_id"))

static func _zone(view: Control, nom: String) -> Rect2:
	var node: Control = view.find_child(nom, true, false)
	return node.get_global_rect() if node != null and node.is_visible_in_tree() else Rect2()

static func page(suite: SceneTree, view: Control, taille: Vector2, contexte: String) -> void:
	var ecran := Rect2(Vector2.ZERO, taille).grow(1)
	var hors: Array = []
	var petits: Array = []
	var cibles: Array = []
	var coupes: Array = []
	for node: Node in view.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree(): continue
		var texte: bool = c is Label and not (c as Label).text.is_empty()
		if not texte and not c is BaseButton: continue
		var r := c.get_global_rect()
		if not ecran.encloses(r): hors.append("%s %s" % [c.name, r])
		if texte and (c as Label).get_theme_font_size("font_size") < 11: petits.append(str(c.name))
		if texte and (c.name == "ParticipantName" or str(c.get_parent().name) == "TalkMiniName"):
			var label := c as Label
			if label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x > label.size.x + 1.0: coupes.append(label.text)
		if c is BaseButton and (r.size.x < 24.0 or r.size.y < 24.0): cibles.append("%s %s" % [c.name, r.size])
	suite.check(hors.is_empty(), "%s : tout tient dans la page %s %s" % [contexte, taille, hors])
	suite.check(petits.is_empty(), "%s : aucun texte sous 11 px %s" % [contexte, petits])
	suite.check(cibles.is_empty(), "%s : cibles d'au moins 24 px %s" % [contexte, cibles])
	suite.check(coupes.is_empty(), "%s : aucun nom coupé %s" % [contexte, coupes])
	suite.check(view.find_children("*", "ScrollContainer", true, false).is_empty(), contexte + " : aucun défilement")
	var cartes := joueurs(view)
	var chocs: Array = []
	var autour := ["TalkHeader", "TalkContextColumn", "TalkColumn", "TalkDeclarations", "TalkResult", "TalkContinue"]
	for i in cartes.size():
		var a: Control = cartes[i]
		var ra := a.get_global_rect().grow(-1)
		for j in range(i + 1, cartes.size()):
			if ra.intersects((cartes[j] as Control).get_global_rect()): chocs.append("%s/%s" % [a.name, cartes[j].name])
		if int(str(a.name).get_slice("_", 1)) > 15:
			# Banc : la ligne tient tout son contenu (nom, poste, jauge, état, note).
			if (a.get_child(0) as Control).get_combined_minimum_size().x > a.size.x + 1.0: chocs.append("%s déborde" % a.name)
			continue
		if ra.intersects(_zone(view, "TalkCentre")): chocs.append("%s/centre" % a.name)
		for nom: String in autour:
			var z := _zone(view, nom)
			if z.has_area() and ra.intersects(z): chocs.append("%s/%s" % [a.name, nom])
	for i in autour.size():
		for j in range(i + 1, autour.size()):
			var a := _zone(view, autour[i])
			var b := _zone(view, autour[j])
			if a.has_area() and b.has_area() and a.grow(-1).intersects(b): chocs.append("%s/%s" % [autour[i], autour[j]])
	suite.check(chocs.is_empty(), "%s : aucun recouvrement %s %s" % [contexte, taille, chocs])

## Profondeur de dessin réelle d'un nœud (z_index cumulés).
static func _z(node: Node) -> int:
	var z := 0
	while node is CanvasItem:
		z += (node as CanvasItem).z_index
		if not (node as CanvasItem).z_as_relative: break
		node = node.get_parent()
	return z

## La petite fenêtre et la fiche complète se dessinent par-dessus les ronds (i) du cercle et du banc.
static func au_dessus(suite: SceneTree, view: Control, nom: String) -> void:
	var calque: Node = view.find_child(nom, true, false)
	var ronds: Array = view.find_children("CarteJoueurInfo_*", "", true, false).filter(func(i: Node) -> bool:
		return calque != null and not calque.is_ancestor_of(i) and (i as CanvasItem).is_visible_in_tree())
	var devant: Array = ronds.filter(func(i: Node) -> bool: return _z(i) > _z(calque))
	suite.check(calque != null and not ronds.is_empty() and devant.is_empty(), "%s recouvre les ronds (i) (%d devant sur %d)" % [nom, devant.size(), ronds.size()])

## Les mots des compteurs se lisent en entier (ni points de suspension, ni ligne cachée).
static func compteurs_entiers(suite: SceneTree, view: Control, attendus: int, contexte: String) -> void:
	var mots: Array = view.find_children("TalkCountLabel", "Label", true, false)
	var coupes: Array = []
	for label: Label in mots:
		var entier: bool = label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and not label.clip_text \
			and label.get_visible_line_count() == label.get_line_count()
		for mot: String in label.text.split(" ", false):
			if label.get_theme_font("font").get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x > label.size.x + 1.0: entier = false
		if not entier: coupes.append("%s (%s)" % [label.text, label.size.x])
	suite.check(mots.size() == attendus and coupes.is_empty(), "%s : %d compteurs aux mots entiers %s" % [contexte, mots.size(), coupes])

## Avant la parole : ni réaction, ni compteur, ni effet sur le moral, ni teinte de réaction sur un joueur.
static func avant_la_parole(suite: SceneTree, view: Control, contexte: String) -> void:
	for motif: String in ["ParticipantReaction", "TalkDecision*", "TalkCount*", "TalkResult*", "TalkOffended", "TalkContinue"]:
		suite.check(view.find_children(motif, "", true, false).is_empty(), "%s : rien d'annoncé avant la parole (%s)" % [contexte, motif])
	suite.check(joueurs(view).all(func(b: Node) -> bool: return not b.has_meta("teinte")), contexte + " : aucun joueur teinté avant la parole")

## Après la parole : chaque joueur concerné porte le symbole et la couleur de sa réaction, et le mot est écrit sous le
## compteur du même symbole. Rend le nombre de joueurs conformes.
static func reactions_portees(view: Control, decision: Dictionary) -> int:
	var conformes := 0
	var legendes: Array = view.find_children("TalkCountLabel", "Label", true, false).map(func(l: Label) -> String: return l.text)
	for carte: Node in joueurs(view):
		var reaction: Dictionary = view.reaction_of(decision, carte.get_meta("participant_id"))
		if str(reaction.get("label", "")).is_empty(): continue
		var badge: Label = carte.find_child("ParticipantReaction", true, false)
		var symbole: String = view.symbole_reaction(reaction)
		var teinte: Color = view.couleur_reaction(reaction)
		var fond: StyleBoxFlat = badge.get_theme_stylebox("normal") as StyleBoxFlat if badge != null else null
		var anneau: Control = carte.find_child("ParticipantRing", true, false)
		if badge != null and badge.text == symbole and str(badge.get_meta("reaction", "")) == str(reaction.label) \
			and fond != null and fond.bg_color.is_equal_approx(teinte) \
			and (anneau == null or (anneau.couleur as Color).is_equal_approx(teinte)) \
			and "%s %s" % [symbole, str(reaction.label).to_upper()] in legendes: conformes += 1
	return conformes
