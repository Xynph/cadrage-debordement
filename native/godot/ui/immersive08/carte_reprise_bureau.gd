extends "res://ui/immersive08/office_precedemment.gd"
## Bande « Reprise » du Bureau : prolonge la ligne « Précédemment » (même place, même coque, mêmes composants : panneau du Bureau,
## pastilles V/N/D, écussons, visages en cercle, lignes cliquables vers leur écran). Liste « ce qui a bougé » : lignes à pastille
## de catégorie, écusson ou visages, flèche vers l'écran (structure choisie par Léo, 19/12/2026).
## Aucune phrase : noms, chiffres, pastilles. Aucun aplat doré (le doré du Bureau reste « Préparation »). Rien n'est écrit.
## Données : carte_reprise.gd (`resume`). Prend la place de « Précédemment » quand il y a quelque chose à dire.
const Carte = preload("res://ui/immersive08/carte_reprise.gd")
const Visage = preload("res://ui/immersive08/office_priorites_groupe.gd")
const LETTRES := {"victoire": "V", "nul": "N", "defaite": "D"}

static func hauteur(r: Dictionary) -> float:
	return atteinte(float(_rangees(r)) * pas_ligne() + 62.0)

## Deux colonnes : jamais plus de trois rangées (la bande reste basse, le Bureau garde ses blocs aux petites tailles).
static func _rangees(r: Dictionary) -> int:
	return mini(3, ceili(float(_lignes(r).size()) / 2.0)) if _lignes(r).size() > 3 else _lignes(r).size()

static func pas_ligne() -> float:
	return atteinte(maxf(42.0, lh(22) + 14.0))

static func _couleur(issue: String) -> Color:
	return Charte.GAIN if issue == "victoire" else Charte.PERTE if issue == "defaite" else Charte.INTENSIF

static func _voile(issue: String) -> Color:
	return Charte.VOILE_VERT if issue == "victoire" else VOILE_D if issue == "defaite" else VOILE_N

## Texte posé à mi-hauteur de `cy`.
static func _tc(card: Control, x: float, cy: float, texte: String, u: float, couleur: Color = Charte.IVOIRE, poids: int = 700, largeur: float = 0.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return _t(card, x, cy - lh(u, poids) / 2.0 + asc(u, poids) - decal(u), texte, u, couleur, poids, largeur, align)

static func _pil(card: Control, x: float, cy: float, texte: String, couleur: Color, voile: Color, u: float = 19.0) -> float:
	var w := lw(texte, u, 800) + 24.0
	var h := lh(u) + 10.0
	D.rect(card, Rect2(x, cy - h / 2.0, w, h), voile, 999)
	_tc(card, x + w / 2.0, cy, texte, u, couleur, 800, w, HORIZONTAL_ALIGNMENT_CENTER)
	return w

static func _ecusson(card: Control, club: Dictionary, x: float, cy: float, cote: float) -> void:
	if club.is_empty(): return
	var image := G.crest(club, C.px(cote), 9999.0)
	card.add_child(image)
	D.place(image, Rect2(x, cy - cote / 2.0, cote, cote))

static func _clic(card: Control, app: Control, rect: Rect2, page: String, id: String, aide: String) -> void:
	_ligne(card, rect, func(): app._navigate(page), id, aide).tooltip_text = ""

## Les lignes de la liste C (et les faits des autres) : [clé, catégorie, couleur, texte, page, club, joueurs].
static func _lignes(r: Dictionary) -> Array:
	var l: Array = []
	if not r.dernier.is_empty():
		l.append(["dernier", "RÉSULTAT", _couleur(str(r.dernier.issue)), Carte.dernier_texte(r.dernier), "Calendrier", r.get("dernier_club", {}), []])
	if not r.prochain.is_empty():
		l.append(["prochain", "MATCH", Charte.IVOIRE_2, Carte.prochain_texte(r.prochain), "Calendrier", r.get("adversaire_club", {}), []])
	for x: Dictionary in r.attente:
		var cle := str(x.cle)
		var texte := "%d %s" % [int(x.n), x.un if int(x.n) == 1 else x.plusieurs]
		if cle == "courrier": l.append([cle, "COURRIER", Charte.DORE, texte, "Réception", {}, []])
		elif cle == "offre": l.append([cle, "OFFRE", Charte.DORE, texte, "Transferts", {}, []])
		else: l.append([cle, "INFIRMERIE", Charte.PERTE, texte, "Effectif", {}, r.get("blesses", [])])
	if not str(r.get("souvenir", "")).is_empty(): l.append(["souvenir", "SOUVENIR", Charte.DORE, str(r.souvenir), "Réception", {}, []])
	return l

static func bande(page: Control, app: Control, rect: Rect2, r: Dictionary) -> void:
	var card := Panel.new()
	card.name = "OfficeReprise"
	card.add_theme_stylebox_override("panel", Charte.style_panneau(PANNEAU_BUREAU, maxi(3, C.px(20)), 0))
	page.add_child(card)
	D.place(card, rect)
	_liste(card, app, rect.size, r)

# ---------------------------------------------------------------------------------------------------------
# Liste « ce qui a bougé »
# ---------------------------------------------------------------------------------------------------------
static func _liste(card: Control, app: Control, taille: Vector2, r: Dictionary) -> void:
	var marge := 22.0
	_tc(card, marge, 18.0 + lh(19) / 2.0, "REPRISE", 19, Charte.IVOIRE_2, 800, 300)
	var lignes := _lignes(r)
	var rangees := _rangees(r)
	var colonnes := 2 if lignes.size() > 3 else 1
	var pas := pas_ligne()
	var top := 18.0 + lh(19) + 10.0
	var cw := (taille.x - marge * 2.0 - 28.0 * float(colonnes - 1)) / float(colonnes)
	for i in lignes.size():
		var l: Array = lignes[i]
		var col := i / rangees
		var rang := i % rangees
		var x0 := marge + float(col) * (cw + 28.0)
		var cy := top + pas * (float(rang) + .5)
		if rang > 0: D.rect(card, Rect2(x0, cy - pas / 2.0, cw, 1), Color(Charte.IVOIRE, .08))
		var px := x0
		var wcat := 150.0
		D.rect(card, Rect2(px, cy - (lh(19) + 10.0) / 2.0, wcat, lh(19) + 10.0), Charte.PANNEAU_3, 999)
		_tc(card, px + wcat / 2.0, cy, str(l[1]), 19, l[2], 800, wcat, HORIZONTAL_ALIGNMENT_CENTER)
		px += wcat + 18.0
		var cote := minf(pas - 8.0, 36.0)
		if not (l[6] as Array).is_empty():
			for p: Dictionary in l[6]:
				Visage._portrait_cercle(card, Rect2(px, cy - cote / 2.0, cote, cote), p)
				px += cote * .78
			px += cote * .22 + 10.0
		elif not (l[5] as Dictionary).is_empty():
			_ecusson(card, l[5], px, cy, cote)
			px += cote + 12.0
		_tc(card, px, cy, str(l[3]), 22, Charte.IVOIRE, 700, x0 + cw - px - 40.0)
		_tc(card, x0 + cw - 24.0, cy, "→", 22, Charte.IVOIRE_2, 700, 30.0, HORIZONTAL_ALIGNMENT_RIGHT)
		_clic(card, app, Rect2(x0, cy - pas / 2.0, cw, pas), str(l[4]), "OfficeReprise_" + str(l[0]), str(l[1]))
