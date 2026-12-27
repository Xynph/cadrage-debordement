extends RefCounted
## Propositions visuelles (rien d'intégré au jeu) : compte rendu de presse, montées sur la vraie salle après une vraie conférence.
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const C = preload("res://ui/immersive08/components.gd")
const Cr = preload("res://ui/immersive08/compte_rendu_presse.gd")
const Fm = preload("res://ui/immersive08/conference_presse.gd")

static func _page(view: Control, outcome: Dictionary) -> Control:
	var page: Control = view.find_child("PressFmPage", true, false)
	for enfant in page.get_children():
		if enfant is Control and (enfant as Control).position.y > 175.0 * C.density: enfant.queue_free()
	return page

static func _fiches(view: Control) -> Array:
	return view.data.get("history", []).filter(func(f: Dictionary): return view._context_key(f) == view._context).slice(0, 4)

static func _joueur(view: Control, id: String) -> Dictionary:
	for p: Dictionary in view.app.model.get("squad", []):
		if str(p.id) == id: return p
	return {}

static func _ecart(parent: Control, droite: float, y: float, legende: String, v: float, taille := 40) -> void:
	var ton := Cr._ton(v, true)
	D.text(parent, droite - 250, y - taille, legende.to_upper(), 18, Charte.IVOIRE_3, 700, 160)
	D.text(parent, droite - 250, y + 6, "%+d" % roundi(v) if roundi(v) != 0 else "stable", taille, ton, 800, 170).add_theme_font_override("font", Charte.TITRE_FICHE)
	Cr._fleche(parent, Rect2(droite - 90, y - 30, 40, 33), v, true)

static func _question(carte: Control, x: float, l: float, haut: float, fiche: Dictionary) -> void:
	Fm._para(carte, Rect2(x, haut, l, 60), str(fiche.get("question", "")), 21, Charte.IVOIRE_2, 500)
	Fm._para(carte, Rect2(x, haut + 66, l, 110), str(fiche.get("answer", "")), 27, Charte.IVOIRE, 700)

## A · une bande par question (qui, quoi, ce que ça change), les joueurs en portraits à droite.
static func a(view: Control, outcome: Dictionary) -> void:
	var page := _page(view, outcome)
	var y := 264.0
	var h := 246.0
	var relations := {}
	for e: Dictionary in outcome.get("exchanges", []): relations[str(e.journalistId)] = float(e.get("delta", 0))
	for fiche: Dictionary in _fiches(view):
		var j: Dictionary = fiche.get("journalist", {})
		var v := float(relations.get(str(j.get("id", fiche.get("journalistId", ""))), 0))
		var ton := Cr._ton(v, true)
		var carte := D.rect(page, Rect2(0, y, 1580, h), Charte.PANNEAU, Charte.RAYON_CARTE)
		D.rect(carte, Rect2(0, 14, 6, h - 28), ton, 3)
		Fm._rond(carte, Rect2(32, 32, 92, 92), str(j.get("name", "")), Charte.DORE)
		D.text(carte, 32, 166, str(j.get("name", "")), 26, Charte.IVOIRE, 800, 280).add_theme_font_override("font", Charte.TITRE_FICHE)
		D.text(carte, 32, 198, str(j.get("outlet", "")), 20, Charte.IVOIRE_2, 600, 280)
		_question(carte, 330, 920, 34, fiche)
		_ecart(carte, 1560, 134, "Relation", v)
		y += h + 16
	y = 264.0
	for p: Dictionary in outcome.get("players", []):
		var v := float(p.get("delta", 0))
		var carte := D.rect(page, Rect2(1604, y, 644, h), Charte.PANNEAU, Charte.RAYON_CARTE)
		D.rect(carte, Rect2(0, 14, 6, h - 28), Cr._ton(v, true), 3)
		var joueur := _joueur(view, str(p.id))
		if not joueur.is_empty(): Fm.Visuel.portrait(carte, Rect2(32, 48, 150, 150), joueur, Charte.IVOIRE, true)
		D.text(carte, 210, 96, str(p.get("name", "")), 32, Charte.IVOIRE, 800, 410).add_theme_font_override("font", Charte.TITRE_FICHE)
		D.text(carte, 210, 130, str(joueur.get("pos", "")), 20, Charte.IVOIRE_2, 600, 400)
		D.text(carte, 210, 186, "MORAL", 18, Charte.IVOIRE_3, 700, 100)
		D.text(carte, 300, 192, "%+d" % roundi(v) if roundi(v) != 0 else "stable", 36, Cr._ton(v, true), 800, 130).add_theme_font_override("font", Charte.TITRE_FICHE)
		Cr._fleche(carte, Rect2(400, 162, 36, 30), v, true)
		y += h + 16

## B · les deux colonnes d'aujourd'hui, avec les visages, des fonds calmes et deux panneaux de même hauteur.
static func b(view: Control, outcome: Dictionary) -> void:
	var page := _page(view, outcome)
	var gauche := D.rect(page, Rect2(0, 264, 1060, 1036), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	var droite := D.rect(page, Rect2(1084, 264, 1164, 1036), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	var y := 24.0
	for groupe: Array in [["JOUEURS", outcome.get("players", []), "Moral"], ["JOURNALISTES", outcome.get("exchanges", []), "Relation"]]:
		D.text(gauche, 32, y + 22, groupe[0], 22, Charte.IVOIRE_2, 800, 400)
		y += 42
		for e: Dictionary in groupe[1]:
			var v := float(e.get("delta", 0))
			var ligne := D.rect(gauche, Rect2(24, y, 1012, 102), Charte.PANNEAU_2, Charte.RAYON_PETIT)
			D.rect(ligne, Rect2(0, 12, 6, 78), Cr._ton(v, true), 3)
			var nom := str(e.get("name", ""))
			var sous := ""
			if groupe[2] == "Relation":
				for personne: Dictionary in view.data.get("people", []):
					if personne.get("id") == e.get("journalistId"):
						nom = str(personne.get("name", ""))
						sous = str(personne.get("outlet", ""))
				Fm._rond(ligne, Rect2(26, 13, 76, 76), nom, Charte.DORE)
			else:
				var joueur := _joueur(view, str(e.id))
				sous = str(joueur.get("pos", ""))
				if not joueur.is_empty(): Fm.Visuel.portrait(ligne, Rect2(26, 13, 76, 76), joueur, Charte.IVOIRE, true)
			D.text(ligne, 124, 50, nom, 28, Charte.IVOIRE, 800, 480).add_theme_font_override("font", Charte.TITRE_FICHE)
			D.text(ligne, 124, 80, sous, 19, Charte.IVOIRE_2, 600, 480)
			D.text(ligne, 660, 60, groupe[2], 22, Charte.IVOIRE_2, 600, 130)
			D.text(ligne, 800, 62, "%+d" % roundi(v) if roundi(v) != 0 else "stable", 32, Cr._ton(v, true), 800, 110)
			Cr._fleche(ligne, Rect2(930, 37, 34, 28), v, true)
			y += 110
		y += 14
	y = 24.0
	for fiche: Dictionary in _fiches(view):
		var j: Dictionary = fiche.get("journalist", {})
		var carte := D.rect(droite, Rect2(24, y, 1116, 237), Charte.PANNEAU_2, Charte.RAYON_PETIT)
		D.rect(carte, Rect2(0, 14, 6, 209), Charte.DORE, 3)
		D.text(carte, 32, 44, str(j.get("name", "")) + " · " + str(j.get("outlet", "")), 24, Charte.DORE, 800, 1050)
		_question(carte, 32, 1050, 60, fiche)
		y += 250
