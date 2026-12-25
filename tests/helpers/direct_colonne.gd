extends RefCounted
## Colonne de droite de l'écran 2D du direct (classement et autres matchs, ou fil du match et chiffres) : défauts vus par le
## joueur. Un panneau sorti de l'écran, vide sous son titre, un texte coupé ou hors de son panneau, une liste presque vide de place.

static func panneaux(between: Control) -> Array:
	var colonne := between.find_child("MatchBetweenStandingsColumn", true, false) as Control
	return colonne.get_children().filter(func(n: Node): return n is Control and (n as Control).is_visible_in_tree()) if colonne != null else []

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
		if mots.size() < 3: trouves.append("%s vide sous son titre" % panneau.name)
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
