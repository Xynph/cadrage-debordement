extends RefCounted
## Récap et encadré à points de l'écran 2D du direct (classement, autres matchs, chiffres ou domination) : défauts vus par le
## joueur. Un panneau sorti de l'écran, vide sous son titre, un texte coupé ou hors de son panneau, une liste presque vide de place.

static func panneaux(between: Control) -> Array:
	# Récap en haut, puis l'onglet ouvert de l'encadré à points (disposition F, 29/12).
	var liste: Array = [between.fil_droite_panneau] + between.panneaux_direct + [between.chiffres_droite_panneau, between.find_child("MatchBetweenDominationTile", true, false)]
	return liste.filter(func(n: Variant): return is_instance_valid(n) and (n as Control).is_visible_in_tree())

static func textes(sous: Node) -> Array:
	return sous.find_children("*", "Label", true, false).filter(func(l: Label): return l.is_visible_in_tree() and not l.text.strip_edges().is_empty() and _alpha(l, sous) > 0.05)

static func _alpha(n: Node, haut: Node) -> float:
	var a := 1.0
	while n != null and n != haut:
		if n is CanvasItem: a *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a

static func defauts(between: Control, taille: Vector2i) -> Array[String]:
	var trouves: Array[String] = []
	var ecran := Rect2(Vector2.ZERO, Vector2(taille)).grow(1.0)
	var liste := panneaux(between)
	if liste.is_empty(): trouves.append("colonne vide")
	for panneau: Control in liste:
		var cadre := panneau.get_global_rect().grow(1.0)
		if not ecran.encloses(cadre.grow(-1.0)): trouves.append("%s hors de l'écran %s" % [panneau.name, str(cadre)])
		var mots := textes(panneau)
		# La domination dessine sa courbe elle-même : son panneau est plein quand la courbe a sa place sous le titre.
		if panneau.name == "MatchBetweenDominationTile":
			var courbe := between.get("domination") as Control
			if courbe == null or not courbe.is_visible_in_tree() or courbe.size.y < 40.0 or not cadre.encloses(courbe.get_global_rect()): trouves.append("%s vide sous son titre" % panneau.name)
		elif mots.size() < 3: trouves.append("%s vide sous son titre" % panneau.name)
		for l: Label in mots:
			if not cadre.encloses(l.get_global_rect()) and l.find_parent("MatchBetweenMultiplexScroll") == null: trouves.append("%s : « %s » sort du cadre" % [panneau.name, l.text])
			if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
				if l.get_visible_line_count() < l.get_line_count(): trouves.append("%s : « %s » coupé (%d lignes sur %d)" % [panneau.name, l.text, l.get_visible_line_count(), l.get_line_count()])
			elif l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 2.0: trouves.append("%s : « %s » coupé" % [panneau.name, l.text])
			# Sigle d'un écusson : trois lettres plus larges que le dessin s'écrivent sur le nom du club.
			var dessin := l.get_parent() as Control
			if dessin != null and dessin.name.begins_with("ClubCrestRecolored") and l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > dessin.size.x * 0.85: trouves.append("%s : le sigle « %s » déborde de son écusson" % [panneau.name, l.text])
			if l.get_theme_font_size("font_size") < 12: trouves.append("%s : « %s » sous 12 px" % [panneau.name, l.text])
	return trouves

static func resume(between: Control) -> String:
	return " ; ".join(panneaux(between).map(func(p: Control): return "%s %s : %s" % [p.name, str(p.get_global_rect()), " / ".join(textes(p).map(func(l: Label): return l.text))]))

## La page du direct tient dans son cadre : une page trop pleine grandit au-delà et pousse Mon XV sous le bas de l'écran (le bas
## de la bande coupé à 1280 × 720, 25/12/2026). Bande entière : ses cartes et la marge sous elle.
static func page_defauts(between: Control) -> Array[String]:
	var trouves: Array[String] = []
	var page := between.find_child("MatchBetweenPage", true, false) as Control
	if page == null: return ["page absente"]
	var attendu := between.size.y - page.offset_top + page.offset_bottom
	if page.size.y > attendu + 1.0: trouves.append("page de %.0f px dans %.0f" % [page.size.y, attendu])
	var bande := between.find_child("MatchBetweenSquadBar", true, false) as Control
	if bande == null: return trouves + ["bande Mon XV absente"]
	var bas := between.get_global_rect().end.y + page.offset_bottom
	if bande.get_global_rect().end.y > bas + 1.0: trouves.append("bas de Mon XV à %.0f pour %.0f" % [bande.get_global_rect().end.y, bas])
	return trouves

## Gabi au plus bavard : deux conseils aux noms longs, sur deux lignes chacun (le cas du 25/12/2026), par le chemin du modèle.
static func conseils_longs(between: Control) -> void:
	var live: Dictionary = between._brut[1].duplicate(true)
	var pilotage: Dictionary = live.get("pilotage", {}) if live.get("pilotage") is Dictionary else {}
	var ligne := func(axe: String, nom: String, avant: String, apres: String, raison: String) -> Dictionary:
		return {"axe": axe, "valeur": axe + "-essai", "label": nom, "actuelLabel": avant, "valeurLabel": apres, "raison": raison}
	pilotage["conseilChangement"] = null
	pilotage["staff"] = {"minute": int(live.get("minute", 0)), "propositions": [ligne.call("rythme", "Rythme", "Équilibré", "Accélérer franchement", "Ils reculent."), ligne.call("pied", "Jeu au pied", "Équilibré", "Occuper le camp adverse", "Ils reculent.")]}
	pilotage["planAvis"] = [ligne.call("attaque", "Plan de jeu", "Équilibré", "Jeu au large", "Leur aile est ouverte."), ligne.call("defense", "Système", "Équilibrée", "Montée agressive", "Ils cherchent le large.")]
	live["pilotage"] = pilotage
	between.update_frame(between._brut[0], live, between._brut[2], between._brut[3])

static func bulles(between: Control) -> int:
	return between.find_children("MatchBetweenAdviceBubble_*", "Button", true, false).filter(func(b: Button): return b.is_visible_in_tree()).size()

## Petits terrains des deux XV : ni note, ni nom, ni numéro d'un joueur sur ceux d'un autre.
static func compos_defauts(between: Control) -> Array[String]:
	var trouves: Array[String] = []
	var montres: Array = between.compos_fm.filter(func(c: Control): return c.is_visible_in_tree())
	# Les deux XV restent toujours à l'écran (Léo, 29/12).
	if montres.size() != 2: trouves.append("%d petits terrains montrés (les deux XV attendus)" % montres.size())
	for terrain: Control in montres:
		var zones: Array = terrain.zones
		if zones.size() < 15: trouves.append("%s : %d repères" % [terrain.name, zones.size()])
		var cadre := Rect2(Vector2.ZERO, terrain.size)
		for i in zones.size():
			if not cadre.encloses(zones[i]): trouves.append("%s : repère %d hors du terrain" % [terrain.name, i])
			for j in range(i + 1, zones.size()):
				var commun: Rect2 = (zones[i] as Rect2).grow(-1.0).intersection((zones[j] as Rect2).grow(-1.0))
				if commun.get_area() > 0.0: trouves.append("%s : repères %d et %d l'un sur l'autre" % [terrain.name, i, j])
	return trouves
