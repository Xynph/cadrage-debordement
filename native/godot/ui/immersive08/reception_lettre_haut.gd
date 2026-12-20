extends RefCounted
## Réception, haut du courrier ouvert : visage de l'expéditeur et pastille de sa famille dans l'en-tête, carte du joueur
## concerné (visage, numéro, drapeau, poste, âge, faits en pastilles, niveau, potentiel) et ses remplaçants au poste.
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
const PortraitGabi = preload("res://guide/coach_portrait.gd")

const Tableau = preload("res://ui/immersive08/reception_tableau.gd")

const BANDEAU := 164.0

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

## Visage de l'expéditeur : Gabi (son image), joueur ou membre du staff identifié, sinon pictogramme du service.
static func visage_expediteur(parent: Control, app: Control, message: Dictionary, zone: Rect2) -> Control:
	# « Gabi, ton adjoint » : jamais la photo de l'entraîneur adjoint du club.
	if Canvas._sender(app, message).begins_with("Gabi,"):
		var rond := D.rect(parent, zone, C.Charte.PANNEAU_3, ceili(zone.size.x / 2.0))
		rond.name = "InboxSenderFace"
		rond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var gabi := PortraitGabi.new()
		gabi.framing = "visage"
		rond.add_child(gabi)
		D.place(gabi, Rect2(Vector2.ZERO, zone.size))
		rond.set_meta("person_id", "gabi")
		return rond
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
	var tuile := D.rect(parent, zone, Color.TRANSPARENT)
	# Rond dessiné : un fond à coins arrondis translucide trace un trait au milieu du cercle.
	tuile.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	tuile.draw.connect(func():
		var centre := tuile.size / 2.0
		tuile.draw_circle(centre, centre.x - 1.0, Color(couleur, .14), true, -1.0, true)
		tuile.draw_arc(centre, centre.x - 1.0, 0.0, TAU, 64, Color(couleur, .6), 1.0, true))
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
	var mot := _etiquette(cadre, str(fait[0]), 17, C.IVORY, 700, str(fait[2]))
	var w := _dim(mot).x / C.density + 26.0
	var h := maxf(34.0, _dim(mot).y / C.density + 8.0)
	cadre.size = Vector2(w, h) * C.density
	mot.position = (cadre.size - _dim(mot)) / 2.0
	return [cadre, w, h]

## Carte du joueur concerné, en tête du courrier : hauteur connue (meta « hauteur_px »). Visage, numéro, nom en lien,
## drapeau, poste, âge, faits en pastilles ; à droite Niveau et Potentiel du staff (masquages compris).
static func bandeau_joueur(app: Control, message: Dictionary, player: Dictionary, largeur: float) -> Control:
	var bandeau := Control.new()
	bandeau.name = "InboxPlayerBanner"
	bandeau.set_meta("player_id", str(player.get("id", "")))
	var id := str(player.get("id", ""))
	var fond := D.rect(bandeau, Rect2(0, 0, 10, 10), C.Charte.PANNEAU_2, 12)
	fond.name = "InboxPlayerBannerFond"
	C.Charte.sans_ombre(fond.get_theme_stylebox("panel") as StyleBoxFlat)
	var couleur: Color = Messages.couleur(Canvas._service(message))
	var visage := D.rect(bandeau, Rect2(24, 0, 128, 128), C.Charte.PANNEAU_3, 63, couleur)
	C.Charte.sans_ombre(visage.get_theme_stylebox("panel") as StyleBoxFlat)
	visage.name = "InboxPlayerFace"
	visage.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image: Control = G.portrait_lazy(int(player.get("portraitIndex", 0)), C.px(128), player)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visage.add_child(image)
	D.place(image, Rect2(0, 4, 128, 141))
	# Niveau et Potentiel, à droite.
	var notre: bool = Tableau._notre(app, id)
	var resume: Dictionary = Notation.resume(app.model, player, notre)
	var droite := largeur - 360.0
	var x0 := 178.0
	var nom := str(player.get("name", ""))
	var numero: Variant = player.get("shirtNumber")
	var n_label: Label = _etiquette(bandeau, str(int(numero)), 30, C.MUTED, 800, "InboxPlayerNumber") if (numero is int or numero is float) else null
	var nx := x0 + (_dim(n_label).x / C.density + 12.0 if n_label != null else 0.0)
	var essai := _etiquette(bandeau, nom, 36, C.IVORY, 800)
	essai.add_theme_font_override("font", C.Charte.TITRE_FICHE)
	var corps := essai.get_theme_font_size("font_size")
	var nom_w := minf(droite - nx - 50.0, C.Charte.TITRE_FICHE.get_string_size(essai.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x / C.density + 24.0)
	var ligne1 := C.Charte.TITRE_FICHE.get_height(corps) / C.density
	bandeau.remove_child(essai)
	essai.free()
	var drapeau := Tableau.drapeau_joueur(player)
	var morceaux: Array[String] = []
	if not str(player.get("pos", "")).is_empty(): morceaux.append(str(player.pos))
	if player.get("age") is int or player.get("age") is float: morceaux.append("%d ans" % int(player.age))
	var role := _etiquette(bandeau, " · ".join(morceaux), 20, C.MUTED, 600, "InboxPlayerRole")
	var rx := x0 + (40.0 if drapeau != null else 0.0)
	var ligne2 := _dim(role).y / C.density
	# Faits : sous l'identité ; à la ligne si la place manque.
	var pastilles: Array = []
	for fait: Array in faits(app, player): pastilles.append(_pastille_fait(bandeau, fait))
	var lignes: Array = [[]]
	var cursor := x0
	for p: Array in pastilles:
		if cursor > x0 and cursor + float(p[1]) > droite - 20.0:
			lignes.append([])
			cursor = x0
		(lignes[-1] as Array).append(p)
		cursor += float(p[1]) + 10.0
	var h_pastille := 34.0
	for p: Array in pastilles: h_pastille = maxf(h_pastille, float(p[2]))
	var h_faits := lignes.size() * h_pastille + (lignes.size() - 1) * 8.0
	var contenu := ligne1 + 6.0 + ligne2 + 12.0 + h_faits
	var hauteur := maxf(BANDEAU, contenu + 36.0)
	# Placement.
	bandeau.custom_minimum_size = Vector2(0, C.px(hauteur))
	bandeau.set_meta("hauteur_px", float(C.px(hauteur)))
	D.place(fond, Rect2(0, 0, largeur, hauteur))
	D.place(visage, Rect2(24, (hauteur - 128) / 2.0, 128, 128))
	var haut := (hauteur - contenu) / 2.0
	if n_label != null: n_label.position = Vector2(C.px(x0), C.px(haut) + (C.px(ligne1) - _dim(n_label).y) / 2.0)
	var lien := _nom_joueur(app, message, bandeau, Rect2(nx - 6, haut, nom_w, ligne1), player, nom)
	CarteSurvol.lier_info(app, lien, id, "squad", Callable(), false)
	var y2 := haut + ligne1 + 6.0
	if drapeau != null:
		var tex := TextureRect.new()
		tex.name = "InboxPlayerFlag"
		tex.texture = drapeau
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bandeau.add_child(tex)
		D.place(tex, Rect2(x0, y2 + (ligne2 - 22.0) / 2.0, 32, 22))
	role.position = Vector2(C.px(rx), C.px(y2))
	var y := y2 + ligne2 + 12.0
	for ligne: Array in lignes:
		var fx := x0
		for p: Array in ligne:
			(p[0] as Control).position = Vector2(C.px(fx), C.px(y + (h_pastille - float(p[2])) / 2.0))
			fx += float(p[1]) + 10.0
		y += h_pastille + 8.0
	var milieu := hauteur / 2.0
	D.text(bandeau, droite + 70, milieu - 42, "NIVEAU", 17, C.MUTED, 800, 130, HORIZONTAL_ALIGNMENT_CENTER)
	var note: Dictionary = resume.niveau_note
	var pastille := Notation.pastille_note(bandeau, droite + 70 - Notation.largeur_note(note, 68) / 2.0, milieu + 12, note, 68, "InboxPlayerNote")
	pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Marge de progression : un mot vague du staff, jamais une lettre (20/12/2026) ; rien si le staff ne sait pas.
	var avis := Notation.appreciation(app.model, player, Tableau._notre(app, str(player.get("id", ""))))
	if not avis.is_empty():
		D.text(bandeau, droite + 245, milieu - 42, "MARGE", 17, C.MUTED, 800, 180, HORIZONTAL_ALIGNMENT_CENTER)
		var potentiel := D.text(bandeau, droite + 245, milieu + 6, str(avis.mot), 24, avis.couleur, 800, 180, HORIZONTAL_ALIGNMENT_CENTER)
		potentiel.name = "InboxPlayerPotential"
	return bandeau


## Carte d'un joueur suivi parti du circuit (lettre du responsable du recrutement, `club_mail.cartes`) : même carte que le
## bandeau du joueur concerné (visage, nom en police de fiche, poste et âge, pastille de Niveau du staff), sans lien, sans
## bulle ni son au survol (le joueur n'existe plus dans le jeu), une seule note. Hauteur connue (meta « hauteur_px »).
const CARTE_PARTANT := 120.0
static func carte_partant(message: Dictionary, carte: Dictionary, largeur: float) -> Control:
	var joueur: Dictionary = carte.duplicate()
	if carte.get("look") is Dictionary: joueur.merge(carte.look, false)
	var id := str(carte.get("id", ""))
	var bloc := Control.new()
	bloc.name = "InboxDepartCarte_" + id.replace(":", "_")
	bloc.set_meta("player_id", id)
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := D.rect(bloc, Rect2(0, 0, 10, 10), C.Charte.PANNEAU_2, 12)
	fond.name = "InboxDepartFond"
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.Charte.sans_ombre(fond.get_theme_stylebox("panel") as StyleBoxFlat)
	var couleur: Color = Messages.couleur(Canvas._service(message))
	var visage := D.rect(bloc, Rect2(20, 0, 88, 88), C.Charte.PANNEAU_3, 44, couleur)
	visage.name = "InboxDepartVisage"
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.Charte.sans_ombre(visage.get_theme_stylebox("panel") as StyleBoxFlat)
	visage.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image: Control = G.portrait_lazy(int(joueur.get("portraitIndex", 0)), C.px(88), joueur)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visage.add_child(image)
	D.place(image, Rect2(0, 3, 88, 97))
	var morceaux: Array[String] = []
	if not str(carte.get("pos", "")).is_empty(): morceaux.append(str(carte.pos))
	if (carte.get("age") is int or carte.get("age") is float) and int(carte.age) > 0: morceaux.append("%d ans" % int(carte.age))
	var x0 := 132.0
	var droite := largeur - 150.0
	var nom_label := _etiquette(bloc, str(carte.get("name", "")), 34, C.IVORY, 800, "InboxDepartNom")
	nom_label.add_theme_font_override("font", C.Charte.TITRE_FICHE)
	var ligne1: float = C.Charte.TITRE_FICHE.get_height(nom_label.get_theme_font_size("font_size")) / C.density
	var role := _etiquette(bloc, " · ".join(morceaux), 20, C.MUTED, 600, "InboxDepartRole")
	var ligne2 := _dim(role).y / C.density
	var haut := (CARTE_PARTANT - (ligne1 + 6.0 + ligne2)) / 2.0
	bloc.custom_minimum_size = Vector2(0, C.px(CARTE_PARTANT))
	bloc.set_meta("hauteur_px", float(C.px(CARTE_PARTANT)))
	D.place(fond, Rect2(0, 0, largeur, CARTE_PARTANT))
	D.place(visage, Rect2(20, (CARTE_PARTANT - 88.0) / 2.0, 88, 88))
	nom_label.position = Vector2(C.px(x0), C.px(haut))
	role.position = Vector2(C.px(x0), C.px(haut + ligne1 + 6.0))
	var milieu := CARTE_PARTANT / 2.0
	D.text(bloc, droite + 25, milieu - 14, "NIVEAU", 17, C.MUTED, 800, 130, HORIZONTAL_ALIGNMENT_CENTER)
	var note: Dictionary = Notation.lettre_champ(joueur, "rating", false)
	var pastille := Notation.pastille_note(bloc, droite + 25 - Notation.largeur_note(note, 52) / 2.0, milieu + 24, note, 52, "InboxDepartNote")
	pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Aucune bulle au survol : ni sur les textes posés par D.text, ni sur le portrait (qui porte le nom du joueur).
	for enfant: Node in bloc.find_children("*", "Control", true, false): (enfant as Control).tooltip_text = ""
	return bloc


## Nom du joueur en lien (fiche) ; mêmes règles que la rangée « Concerné » (pas de faux lien).
static func _nom_joueur(app: Control, message: Dictionary, parent: Control, zone: Rect2, player: Dictionary, nom: String) -> Control:
	var id := str(player.get("id", ""))
	if not Link.available(app, "player", id):
		var inerte := D.text(parent, zone.position.x + 6, zone.position.y + 40, nom, 36, C.IVORY, 800, zone.size.x)
		inerte.add_theme_font_override("font", C.Charte.TITRE_FICHE)
		inerte.name = "InboxConcernedName"
		return inerte
	var bouton := C.button(nom, func(): pass)
	bouton.name = "InboxConcernedName"
	Link.bind(bouton, app, Link.target("player", id), nom)
	C.style_bouton_lien(bouton, 36, false)
	bouton.add_theme_font_override("font", C.Charte.TITRE_FICHE)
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
