extends RefCounted
## Réception, haut de la lettre (direction A choisie par Léo le 05/12/2026) : visage de l'expéditeur et pastille de sa
## famille dans l'en-tête ; dans la lettre, bandeau du joueur concerné (visage, numéro, drapeau, poste, âge, note) avec
## les faits en pastilles colorées, et les joueurs « à son poste » sous le texte quand il manque.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const G = preload("res://ui/game_skin.gd")
const Identity = preload("res://ui/player_identity.gd")
const Notation = preload("res://ui/notation_staff.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const Link = preload("res://ui/entity_link.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")
const Messages = preload("res://ui/immersive08/reception_messages.gd")

const BANDEAU := 88.0
const POSTE := 56.0

## Membre du staff du club qui signe le courrier (« Le médecin du club » → le médecin) ; vide sinon.
static func staff_expediteur(app: Control, message: Dictionary) -> Dictionary:
	var sender := Canvas._sender(app, message).to_lower()
	var familles := [
		[["médecin", "kiné", "infirm", "soigneur"], ["medical", "médical", "médec", "medec", "kiné", "kine", "physio", "doctor"]],
		[["préparateur", "physique"], ["prépar", "prepar", "physical", "conditioning", "athlét"]],
		[["analyste", "vidéo"], ["analys", "vidéo", "video"]],
		[["adjoint", "entraîneur"], ["adjoint", "assistant", "entraîneur", "entraineur", "coach"]],
		[["recrut", "directeur sportif"], ["recrut", "scout", "sportif"]],
		[["formation", "centre"], ["formation", "academy", "jeunes", "centre"]],
		[["président", "direction"], ["président", "president", "direction", "dirigeant"]],
	]
	var club_id := str(app.model.get("club", {}).get("id", ""))
	for team: Dictionary in app.model.get("staff", {}).get("teams", []):
		if str(team.get("id", "")) != club_id: continue
		var members: Array = team.get("members", [])
		for famille: Array in familles:
			if not (famille[0] as Array).any(func(mot: String) -> bool: return sender.contains(mot)): continue
			for member: Dictionary in members:
				var role := str(member.get("role", "")).to_lower()
				if (famille[1] as Array).any(func(mot: String) -> bool: return role.contains(mot)): return member
	return {}

## Visage de l'expéditeur : joueur ou membre du staff identifié, sinon pictogramme du service dans sa couleur.
static func visage_expediteur(parent: Control, app: Control, message: Dictionary, zone: Rect2) -> Control:
	var personne := Canvas._sender_player(app, message)
	if personne.is_empty(): personne = staff_expediteur(app, message)
	if not personne.is_empty():
		var cadre := D.rect(parent, zone, C.Charte.PANNEAU_3, ceili(zone.size.x / 2.0))
		cadre.name = "InboxSenderFace"
		cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var image: Control = G.portrait_lazy(int(personne.get("portraitIndex", 0)), C.px(zone.size.x), personne)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cadre.add_child(image)
		D.place(image, Rect2(0, zone.size.y * .04, zone.size.x, zone.size.y * 1.12))
		cadre.set_meta("person_id", str(personne.get("id", "")))
		return cadre
	var service := Canvas._service(message)
	var couleur: Color = Messages.couleur(service)
	var tuile := D.rect(parent, zone, Color(couleur, .14), ceili(zone.size.x / 2.0), Color(couleur, .6))
	tuile.name = "InboxSenderFace"
	Canvas._icon(tuile, Canvas.SERVICE_ICONS.get(service, "home"), Rect2(zone.size.x * .25, zone.size.y * .25, zone.size.x * .5, zone.size.y * .5), couleur)
	return tuile

## Pastille de famille (« MÉDICAL ») dans la couleur de la famille. Rend sa largeur.
static func pastille_famille(parent: Control, message: Dictionary, x: float, centre_y: float) -> float:
	var service := Canvas._service(message)
	var couleur: Color = Messages.couleur(service)
	var mot := service.to_upper()
	var largeur := C.font(700).get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(14)).x / C.density + 22.0
	var fond := D.rect(parent, Rect2(x, centre_y - 13, largeur, 26), Color(couleur, .18), 13, Color(couleur, .55))
	fond.name = "InboxFamilyPill"
	fond.set_meta("couleur", couleur)
	D.text(fond, 11, 18, mot, 14, couleur, 700, largeur - 18)
	return largeur

## Faits du joueur en pastilles [texte, couleur, nom] : blessure, durée, retour, match manqué ; sinon son état.
static func faits(app: Control, player: Dictionary) -> Array:
	var semaines := float(player.get("injury", 0)) if (player.get("injury") is int or player.get("injury") is float) else 0.0
	var liste: Array = []
	if semaines > 0:
		var sem := ceili(semaines)
		liste.append([ClubMail.injury_label(app.model, player), C.Charte.PERTE, "InboxConcernedAvailability"])
		if ClubMail.retour_commotion(player).is_empty(): liste.append(["%d semaine%s" % [sem, "s" if sem > 1 else ""], C.Charte.INTENSIF, "InboxFactDuree"])
		var today := Canvas._today(app)
		if today.length() >= 10:
			var retour := Canvas._shift(today, sem * 7)
			var approx := "≈ "
			# Commotion : la date du protocole fait foi.
			var commotion: Variant = player.get("commotion")
			if commotion is Dictionary and bool(commotion.get("enCours", false)) and str(commotion.get("retour", "")).length() >= 10:
				retour = str(commotion.retour).substr(0, 10)
				approx = ""
			liste.append(["Retour " + approx + Canvas._short_date(retour, today, false), C.Charte.CONDITION, "InboxFactRetour"])
			var next: Variant = app.model.get("next")
			if next is Dictionary and str(next.get("date", "")).length() >= 10 and str(next.date).left(10) < retour:
				liste.append(["Absent " + Canvas._short_date(str(next.date).left(10), today), C.Charte.PERTE, "InboxFactAbsent"])
		return liste
	if P.player_in_recovery(app.model, str(player.get("id", ""))):
		liste.append(["En reprise", C.Charte.INTENSIF, "InboxConcernedAvailability"])
		return liste
	var etat := Canvas.Coupure.condition_label(player)
	liste.append([etat, C.Charte.INTENSIF if etat.begins_with("Incertain") else C.Charte.CONDITION, "InboxConcernedAvailability"])
	return liste

## Texte posé à sa taille réelle (mesurée, plancher de police compris) : jamais coupé ni débordant de son cadre.
static func _etiquette(parent: Node, texte: String, taille: int, couleur: Color, poids: int, nom: String = "") -> Label:
	var label := C.label(texte, taille, couleur, true, poids)
	if not nom.is_empty(): label.name = nom
	label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	label.clip_text = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	# Hors de l arbre, la taille minimale d un Label est fausse (police par défaut) : on mesure avec la police et le corps
	# réels, et on recale la taille une fois le texte affiché.
	var police: Font = label.get_theme_font("font")
	var corps := label.get_theme_font_size("font_size")
	var dim := Vector2(police.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x + 2.0, police.get_height(corps))
	label.set_meta("dim", dim)
	label.size = dim
	label.tree_entered.connect(func(): label.reset_size.call_deferred(), CONNECT_ONE_SHOT)
	return label

static func _dim(label: Label) -> Vector2:
	return label.get_meta("dim", label.size)

## Pastille d'un fait (couleur franche + mot) ; rend [cadre, largeur, hauteur] en unités de la toile.
static func _pastille_fait(parent: Control, fait: Array) -> Array:
	var couleur: Color = fait[1]
	var cadre := D.rect(parent, Rect2(0, 0, 10, 10), Color(couleur, .2), 999, couleur)
	C.Charte.sans_ombre(cadre.get_theme_stylebox("panel") as StyleBoxFlat)
	cadre.name = str(fait[2]) + "Pastille"
	cadre.set_meta("couleur", couleur)
	var mot := _etiquette(cadre, str(fait[0]), 17, C.Charte.ENCRE, 700, str(fait[2]))
	var w := _dim(mot).x / C.density + 26.0
	var h := maxf(34.0, _dim(mot).y / C.density + 8.0)
	cadre.size = Vector2(w, h) * C.density
	mot.position = (cadre.size - _dim(mot)) / 2.0
	return [cadre, w, h]

## Bandeau du joueur concerné, posé dans la lettre (papier) : hauteur connue (meta « hauteur_px »).
## Identité (numéro, nom en lien, drapeau, poste, âge) mesurée sur les vrais textes, puis note, puis faits en pastilles
## qui passent à la ligne si la place manque.
static func bandeau_joueur(app: Control, message: Dictionary, player: Dictionary, largeur: float) -> Control:
	var bandeau := Control.new()
	bandeau.name = "InboxPlayerBanner"
	bandeau.set_meta("player_id", str(player.get("id", "")))
	var fond := D.rect(bandeau, Rect2(0, 0, 10, 10), Color(C.Charte.ENCRE, .07), C.Charte.RAYON_PETIT)
	fond.name = "InboxPlayerBannerFond"
	C.Charte.sans_ombre(fond.get_theme_stylebox("panel") as StyleBoxFlat)
	var visage := D.rect(bandeau, Rect2(12, 0, 64, 64), C.Charte.PANNEAU_3, 8)
	visage.name = "InboxPlayerFace"
	visage.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image: Control = G.portrait_lazy(int(player.get("portraitIndex", 0)), C.px(64), player)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visage.add_child(image)
	D.place(image, Rect2(0, 2, 64, 70))
	# Identité : deux lignes mesurées.
	var x0 := 90.0
	var nom := str(player.get("name", ""))
	var numero: Variant = player.get("shirtNumber")
	var n_label: Label = _etiquette(bandeau, str(int(numero)), 22, C.Charte.ENCRE_2, 800, "InboxPlayerNumber") if (numero is int or numero is float) else null
	var nx := x0 + (_dim(n_label).x / C.density + 8.0 if n_label != null else 0.0)
	var essai := _etiquette(bandeau, nom, 21, C.Charte.ENCRE, 700)
	var nom_w := _dim(essai).x / C.density + 16.0
	var ligne1 := _dim(essai).y / C.density
	bandeau.remove_child(essai)
	essai.free()
	var info_w := 30.0
	var faits_joueur: Dictionary = player.get("playerFacts", {}) if player.get("playerFacts") is Dictionary else {}
	var code_drapeau: Variant = faits_joueur.get("flagCode", player.get("flagCode"))
	var drapeau := Identity.flag_texture(str(code_drapeau) if code_drapeau is String else "")
	var morceaux: Array[String] = []
	if not str(player.get("pos", "")).is_empty(): morceaux.append(str(player.pos))
	if player.get("age") is int or player.get("age") is float: morceaux.append("%d ans" % int(player.age))
	var role := _etiquette(bandeau, " · ".join(morceaux), 17, C.Charte.ENCRE_2, 600, "InboxPlayerRole")
	var rx := x0 + (30.0 if drapeau != null else 0.0)
	var ligne2 := _dim(role).y / C.density
	var identite := maxf(nx - x0 + nom_w + info_w, rx - x0 + _dim(role).x / C.density) + 16.0
	var note: Dictionary = Notation.resume(app.model, player, true).niveau_note
	var note_w := Notation.largeur_note(note, 34)
	# Faits : à droite de la note ; à la ligne si la place manque.
	var fx0 := x0 + identite + note_w + 20.0
	var pastilles: Array = []
	for fait: Array in faits(app, player): pastilles.append(_pastille_fait(bandeau, fait))
	var lignes: Array = [[]]
	var cursor := fx0
	for p: Array in pastilles:
		if cursor > fx0 and cursor + float(p[1]) > largeur - 12.0:
			lignes.append([])
			cursor = fx0
		(lignes[-1] as Array).append(p)
		cursor += float(p[1]) + 10.0
	var h_pastille := 34.0
	for p: Array in pastilles: h_pastille = maxf(h_pastille, float(p[2]))
	var h_faits := lignes.size() * h_pastille + (lignes.size() - 1) * 8.0
	var h_identite := ligne1 + 10.0 + ligne2
	var hauteur := maxf(BANDEAU, maxf(h_faits, h_identite) + 20.0)
	# Placement.
	bandeau.custom_minimum_size = Vector2(0, C.px(hauteur))
	bandeau.set_meta("hauteur_px", float(C.px(hauteur)))
	D.place(fond, Rect2(0, 0, largeur, hauteur))
	D.place(visage, Rect2(12, (hauteur - 64) / 2.0, 64, 64))
	var haut := (hauteur - h_identite) / 2.0
	if n_label != null: n_label.position = Vector2(C.px(x0), C.px(haut) + (C.px(ligne1) - _dim(n_label).y) / 2.0)
	var lien := _nom_joueur(app, message, bandeau, Rect2(nx - 6, haut - 4.0, nom_w, ligne1 + 10.0), player, nom)
	CarteSurvol.lier_info(app, lien, str(player.get("id", "")), "squad", Callable(), false)
	var y2 := haut + ligne1 + 10.0
	if drapeau != null:
		var tex := TextureRect.new()
		tex.name = "InboxPlayerFlag"
		tex.texture = drapeau
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bandeau.add_child(tex)
		D.place(tex, Rect2(x0, y2 + (ligne2 - 16.0) / 2.0, 24, 16))
	role.position = Vector2(C.px(rx), C.px(y2))
	# Note : une seule, celle que le staff donne (même pastille que l'Effectif).
	var pastille := Notation.pastille_note(bandeau, x0 + identite, hauteur / 2.0, note, 34, "InboxPlayerNote")
	pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var y := (hauteur - h_faits) / 2.0
	for ligne: Array in lignes:
		var fx := fx0
		for p: Array in ligne:
			(p[0] as Control).position = Vector2(C.px(fx), C.px(y + (h_pastille - float(p[2])) / 2.0))
			fx += float(p[1]) + 10.0
		y += h_pastille + 8.0
	return bandeau


## Nom du joueur en lien (fiche) ; mêmes règles que la rangée « Concerné » (pas de faux lien).
static func _nom_joueur(app: Control, message: Dictionary, parent: Control, zone: Rect2, player: Dictionary, nom: String) -> Control:
	var id := str(player.get("id", ""))
	if not Link.available(app, "player", id):
		var inerte := D.text(parent, zone.position.x + 6, zone.position.y + 26, nom, 21, C.Charte.ENCRE, 700, zone.size.x)
		inerte.name = "InboxConcernedName"
		return inerte
	var bouton := C.button(nom, func(): pass)
	bouton.name = "InboxConcernedName"
	Link.bind(bouton, app, Link.target("player", id), nom)
	C.style_bouton_lien(bouton, 21, false)
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		bouton.add_theme_color_override(etat, C.Charte.ENCRE)
	bouton.clip_text = true
	bouton.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bouton.accessibility_name = "Ouvrir la fiche de " + nom
	parent.add_child(bouton)
	D.place(bouton, zone)
	return bouton

## Joueurs « à son poste » (même poste, disponibles), de la meilleure lettre à la moins bonne, puis par nom : 3 au plus.
static func remplacants(app: Control, player: Dictionary) -> Array:
	var poste := str(player.get("pos", ""))
	if poste.is_empty(): return []
	var id := str(player.get("id", ""))
	var liste: Array = (app.model.get("squad", []) as Array).filter(func(p: Dictionary) -> bool:
		var blesse := float(p.get("injury", 0)) if (p.get("injury") is int or p.get("injury") is float) else 0.0
		return str(p.get("id", "")) != id and str(p.get("pos", "")) == poste and blesse <= 0.0)
	# Tri sur la lettre affichée (jamais sur la note exacte du moteur), puis sur le nom : l'ordre ne trahit rien de plus que la lettre.
	var rang := func(p: Dictionary) -> float: return Notation.rang_lettre(Notation.resume(app.model, p, true).niveau_note)
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: float = rang.call(a)
		var rb: float = rang.call(b)
		return ra > rb if ra != rb else str(a.get("name", "")) < str(b.get("name", "")))
	return liste.slice(0, 3)

## Rangée « À SON POSTE » sous le texte, quand le joueur concerné manque : visages, noms, note ; clic = fiche.
static func a_son_poste(app: Control, message: Dictionary, player: Dictionary, largeur: float) -> Control:
	var semaines := float(player.get("injury", 0)) if (player.get("injury") is int or player.get("injury") is float) else 0.0
	if semaines <= 0.0: return null
	var liste := remplacants(app, player)
	if liste.is_empty(): return null
	var rangee := Control.new()
	rangee.name = "InboxSamePosition"
	rangee.custom_minimum_size = Vector2(0, C.px(POSTE))
	rangee.set_meta("hauteur_px", float(C.px(POSTE)))
	var titre := _etiquette(rangee, "À SON POSTE", 15, C.Charte.ENCRE_2, 700, "InboxSamePositionTitle")
	titre.position = Vector2(0, C.px(4) + (C.px(48) - _dim(titre).y) / 2.0)
	var x := _dim(titre).x / C.density + 16.0
	for index in liste.size():
		var p: Dictionary = liste[index]
		var nom := str(p.get("name", ""))
		var note: Dictionary = Notation.resume(app.model, p, true).niveau_note
		var w_note := Notation.largeur_note(note, 26)
		var police: Font = C.font(700)
		var w_nom := police.get_string_size(C.Base.Accord.texte(nom), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(17)).x / C.density + 10.0
		var w := 6.0 + 36.0 + 8.0 + w_nom + w_note + 12.0
		if x + w > largeur: break
		var puce := Button.new()
		puce.name = "InboxSamePosition_%d" % index
		puce.set_meta("player_id", str(p.get("id", "")))
		puce.flat = true
		puce.focus_mode = Control.FOCUS_ALL
		puce.accessibility_name = "Ouvrir la fiche de " + nom
		var style := C.box(Color(C.Charte.ENCRE, .07), Color.TRANSPARENT, 26, 0)
		C.Charte.sans_ombre(style)
		for etat in ["normal", "hover", "pressed", "focus"]: puce.add_theme_stylebox_override(etat, style if etat != "hover" else C.Charte.sans_ombre(C.box(Color(C.Charte.ENCRE, .14), Color.TRANSPARENT, 26, 0)))
		rangee.add_child(puce)
		D.place(puce, Rect2(x, 4, w, 48))
		var id := str(p.get("id", ""))
		puce.pressed.connect(func():
			if is_instance_valid(app.navigation_controller): Canvas._open_related(app, message, func(): app.navigation_controller.open_entity({"kind":"player", "id":id})))
		var visage := D.rect(puce, Rect2(6, 6, 36, 36), C.Charte.PANNEAU_3, 18)
		visage.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var image: Control = G.portrait_lazy(int(p.get("portraitIndex", 0)), C.px(36), p)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		visage.add_child(image)
		D.place(image, Rect2(0, 1, 36, 40))
		var etiquette := _etiquette(puce, nom, 17, C.Charte.ENCRE, 700)
		etiquette.position = Vector2(C.px(50), (C.px(48) - _dim(etiquette).y) / 2.0)
		var pastille := Notation.pastille_note(puce, 50 + w_nom, 24, note, 26, "InboxSamePositionNote")
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		x += w + 10.0
	return rangee
