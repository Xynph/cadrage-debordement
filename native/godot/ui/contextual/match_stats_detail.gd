extends RefCounted
## Fenêtre des statistiques détaillées du match, tout sur une page (présentation B, choix de Léo) : mêlée côté par
## côté, jeu au pied sur le terrain, touche par sauteur, rucks par zone et fautes au ruck. Ouverte par-dessus le match
## 2D (lien « Stats » de la barre), le match continue derrière et les chiffres suivent l'image.
##
## Chiffres : uniquement les faits du journal du moteur déjà montrés par l'image (borne tenue par
## live_view_fenetres.gd, elle ne recule jamais). Deux répartitions seulement sont déduites, sans tirage et sans rien
## renvoyer au moteur : le côté de la mêlée (gauche / droite) d'une pénalité de mêlée et le sauteur d'une touche,
## d'après les qualités d'avant-match (figées pour le match) des joueurs sur le terrain au moment du fait ; un fait
## attribué ne change plus. Leurs totaux sont ceux du journal. Coordonnées en unités du gabarit (2248 × 1230).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")

const NOM := "MatchStatsDetail"
const LARGEUR := 2080.0
const HAUTEUR := 1150.0
## Encres du fond anthracite (match_menu_joueur.gd, PAL).
const ENCRE := Color("f2ecdc")
const ENCRE2 := Color("b9c0c4")
const ENCRE3 := Color("9aa2a7")
const FILET := Color(1, 1, 1, .10)
const VERT := Color("7fbf7a")
const ROUGE := Color("e0614c")
const BLEU := Color("55a6ee")
const OR := Color("e8b64c")
const HERBE := Color("1f5236")
const HERBE2 := Color("245c3d")
const CRAIE := Color(1, 1, 1, .45)
## Issue d'un coup de pied : couleur et mot.
const ISSUES := {"repris": [VERT, "Repris"], "5022": [OR, "50:22"], "touche": [BLEU, "Touche"], "rendu": [ROUGE, "Rendu"]}
## Fautes au ruck : `detail` de la pénalité (dist/arbitrage.js) et libellé.
const FAUTES_RUCK := [["ruck-offside", "Hors-jeu"], ["ruck-side-entry", "Entrée sur le côté"], ["ruck-hands", "Mains au sol"],
	["holding", "Ballon tenu"], ["not-release", "Non libéré"], ["sealing", "Couché sur le ballon"]]
## Sorties en touche jouées au pied (`cause` du fait « touch ») ; « carry-touch » (porteur poussé) n'en est pas une.
const TOUCHES_AU_PIED := ["direct-touch", "indirect-touch", "penalty-touch", "period-end"]
## Sauteurs (numéro → poids de départ) : les deux deuxièmes lignes d'abord, puis les troisièmes lignes.
const SAUTEURS := {4: 1.0, 5: 1.0, 6: 0.55, 7: 0.3, 8: 0.35}
## Qualités lues pour les deux répartitions déduites ; inconnues : valeur moyenne.
const QUALITES := {"saut": ["lineoutJump", "jumping"], "melee": ["scrumTechnique", "strength"]}
const MOYENNE := 60.0
## Faits sans effet sur une phase de conquête en cours (lus entre l'annonce et son issue).
const NEUTRES := ["sub", "tactic", "advantage", "card", "break"]

# --- Relevé (faits du journal → chiffres) ---------------------------------------------------------------------------

## Abscisse vue de notre côté : notre en-but à 0, le leur à 100 (le camp 0 du moteur attaque vers 100).
static func _x(v: Variant, nous: int) -> float:
	var x := clampf(float(v), 0.0, 100.0)
	return x if nous == 0 else 100.0 - x

static func _zone(x: float) -> int:
	return 0 if x < 22.0 else 1 if x < 50.0 else 2 if x < 78.0 else 3

static func _point(s: Dictionary, cle: String) -> float:
	var p: Variant = s.get(cle)
	return float((p as Dictionary).get("x", 50.0)) if p is Dictionary else 50.0

## Qualités d'une ligne de joueur (effectif ou fiche d'un club) : {saut, melee} ; fourchette = son milieu.
static func valeurs_de(joueur: Dictionary) -> Dictionary:
	var exactes: Dictionary = joueur.get("attributesV2") if joueur.get("attributesV2") is Dictionary else {}
	var plages: Dictionary = joueur.get("attributesV2Range") if joueur.get("attributesV2Range") is Dictionary else {}
	var sortie := {}
	for cle: String in QUALITES:
		var total := 0.0
		var n := 0
		for q: String in QUALITES[cle]:
			var v: Variant = exactes.get(q)
			var p: Variant = plages.get(q)
			if v is float or v is int:
				total += float(v)
				n += 1
			elif p is Dictionary and p.has("min") and p.has("max"):
				total += (float(p.min) + float(p.max)) / 2.0
				n += 1
		sortie[cle] = total / n if n > 0 else MOYENNE
	return sortie

static func id_texte(v: Variant) -> String:
	if v == null: return ""
	return str(int(v)) if v is float and v == floorf(v) else str(v)

static func _valeur(valeurs: Dictionary, id: String, cle: String) -> float:
	var v: Variant = valeurs.get(id)
	return float(v.get(cle, MOYENNE)) if v is Dictionary else MOYENNE

## Chiffres du match d'après les faits `events` (déjà bornés à l'image). `nous` : camp du moteur du club dirigé ;
## `valeurs` : {id: {saut, melee}} d'avant-match ; `attribues` : répartitions déjà faites (complété ici, jamais réécrit) ;
## `deduire` faux tant que les qualités ne sont pas lues ; `depart` : les deux XV avant le premier fait.
## Camps du résultat : 0 = le camp `nous` demandé, 1 = l'autre (la fenêtre demande 0 : l'ordre du bandeau).
static func releve(events: Array, nous: int, valeurs: Dictionary = {}, attribues: Dictionary = {}, deduire: bool = true, depart: Array = []) -> Dictionary:
	var r := {"melee": {"total": [[0, 0], [0, 0]], "pen": [0, 0], "liste": []},
		"touche": {"total": [[0, 0], [0, 0]], "lanceur": [[0, 0, 0], [0, 0, 0]], "lanceurs": [{}, {}]},
		"pied": [], "rucks": {"contacts": [[0, 0, 0, 0], [0, 0, 0, 0]], "grattes": [[0, 0, 0, 0], [0, 0, 0, 0]], "fautes": []}}
	var fautes := {}
	for f: Array in FAUTES_RUCK: fautes[f[0]] = [0, 0]
	# Qui est à chaque poste au fait lu (`scene.on`) ; un exclu garde son nom, marqué absent.
	var postes: Array = [[], []]
	var presents: Array = [[], []]
	for camp in 2:
		var xv: Array = depart[camp] if camp < depart.size() and depart[camp] is Array else []
		for n in 15:
			postes[camp].append(str(xv[n]) if n < xv.size() else "")
			presents[camp].append(not str(postes[camp][n]).is_empty())
	var etat := {"postes": postes, "presents": presents, "valeurs": valeurs, "attribues": attribues, "deduire": deduire,
		"balles": [{}, {}], "parts": [{}, {}], "cotes": [[0, 0], [0, 0]]}
	var attente := {}
	for i in events.size():
		var e: Variant = events[i]
		if not e is Dictionary or not (e as Dictionary).get("scene") is Dictionary: continue
		var s: Dictionary = e.scene
		_suivre_postes(etat, s.get("on"), nous)
		var kind := str(s.get("kind", ""))
		var type := str(e.get("type", ""))
		var t := int(s.get("team", -1))
		var k := 0 if t == nous else 1
		var minute := int(e.get("min", 0))
		# Annonce d'une mêlée ou d'une touche : son issue est le fait suivant.
		if kind in ["scrum", "lineout"] and type == "setup":
			attente = {"kind": kind, "k": k, "x": _x(_point(s, "from"), nous), "min": minute}
			continue
		# Mêlée non disputée : gagnée par l'équipe qui introduit (après son annonce, ou seule).
		if kind == "scrum" and type == "play":
			var x := float(attente.get("x", _x(_point(s, "from"), nous))) if str(attente.get("kind", "")) == "scrum" else _x(_point(s, "from"), nous)
			_melee(r, k, x, "gagnee", minute)
			attente = {}
			continue
		if not attente.is_empty():
			var issue := ""
			if kind == "setpiece-win": issue = "gagnee"
			elif kind == "setpiece-loss": issue = "pas_droit" if str(s.get("detail", "")) == "not-straight" else "volee"
			elif type == "penalty" or kind == "penalty": issue = "pen_nous" if k == 0 else "pen_eux"
			elif kind == "message" and str(s.get("loi", "")) == "coup-franc": issue = "coup_franc"
			if not issue.is_empty():
				var a := int(attente.k)
				if str(attente.kind) == "scrum":
					_melee(r, a, float(attente.x), issue, int(attente.min), e.has("obtenue"))
					if issue in ["pen_nous", "pen_eux"]: _cote_melee(etat, i, 0 if issue == "pen_nous" else 1)
				else:
					r.touche.total[a][0] += 1
					r.touche.lanceur[a][1] += 1
					# Lancer du talonneur sur le terrain à ce moment-là.
					var lanceur := str(postes[a][1]) if presents[a][1] else ""
					var sien: Array = r.touche.lanceurs[a].get(lanceur, [0, 0])
					sien[1] += 1
					# Pénalité ou coup franc obtenu sur son lancer : gagné, comme au moteur.
					if e.has("obtenue"):
						r.touche.total[a][1] += 1
						r.touche.lanceur[a][0] += 1
						sien[0] += 1
					match issue:
						"gagnee":
							r.touche.total[a][1] += 1
							r.touche.lanceur[a][0] += 1
							sien[0] += 1
							_sauter(etat, i, a, 1)
						"volee":
							_sauter(etat, i, a, 2)
							_sauter(etat, i, 1 - a, 3)
						"pas_droit": r.touche.lanceur[a][2] += 1
					if not lanceur.is_empty(): r.touche.lanceurs[a][lanceur] = sien
				attente = {}
			elif not kind in NEUTRES and kind != "message": attente = {}
			elif kind == "message" and not str(s.get("loi", "")).is_empty(): attente = {}
		match kind:
			"kick":
				var repris := s.get("possession") != null and int(s.possession) == t
				r.pied.append([k, 0, _x(_point(s, "from"), nous), _x(_point(s, "to"), nous), "repris" if repris else "rendu"])
			"touch":
				var cause := str(s.get("cause", ""))
				if cause == "50-22" or cause in TOUCHES_AU_PIED:
					r.pied.append([k, 0, _x(_point(s, "from"), nous), _x(_point(s, "to"), nous), "5022" if cause == "50-22" else "touche"])
			"carry": r.rucks.contacts[k][_zone(_x(_point(s, "to"), nous))] += 1
			"turnover": r.rucks.grattes[k][_zone(_x(_point(s, "from"), nous))] += 1
			"penalty":
				var detail := str(s.get("detail", ""))
				# Pénalité pour `k` : la faute est de l'autre camp.
				if fautes.has(detail): fautes[detail][1 - k] += 1
	for f: Array in FAUTES_RUCK: r.rucks.fautes.append([f[1], fautes[f[0]][0], fautes[f[0]][1]])
	r.melee["gauche"] = [etat.cotes[0][0], etat.cotes[0][1]]
	r.melee["droite"] = [etat.cotes[1][0], etat.cotes[1][1]]
	r.touche["sauteurs"] = [_lignes_sauteurs(etat, 0), _lignes_sauteurs(etat, 1)]
	r["postes"] = postes
	r["presents"] = presents
	return r

static func _suivre_postes(etat: Dictionary, on: Variant, nous: int) -> void:
	if not on is Array or (on as Array).size() < 2: return
	for camp in 2:
		var liste: Variant = on[nous if camp == 0 else 1 - nous]
		if not liste is Array: continue
		for n in mini(15, (liste as Array).size()):
			var id := id_texte(liste[n])
			etat.presents[camp][n] = not id.is_empty()
			if not id.is_empty(): etat.postes[camp][n] = id

## Ballon de touche du fait `i` (colonne 1 pris, 2 perdu, 3 contré) : au sauteur sur le terrain le plus en retard sur
## la part de son maillot (poids du poste × qualités de saut), dans l'ordre du match.
static func _sauter(etat: Dictionary, i: int, camp: int, colonne: int) -> void:
	var cle := "t%d:%d" % [i, camp]
	var choix: Array = etat.attribues.get(cle, [])
	if choix.is_empty():
		if not etat.deduire: return
		var nums: Array = []
		var poids: Array = []
		var parts: Array = []
		for num: int in SAUTEURS:
			if not etat.presents[camp][num - 1]: continue
			nums.append(num)
			poids.append(float(SAUTEURS[num]) * pow(_valeur(etat.valeurs, str(etat.postes[camp][num - 1]), "saut") / MOYENNE, 3.0))
			parts.append(int(etat.parts[camp].get(num, 0)))
		if nums.is_empty(): return
		var j := _suivant(poids, parts)
		choix = [str(etat.postes[camp][nums[j] - 1]), nums[j]]
		etat.attribues[cle] = choix
	var num := int(choix[1])
	etat.parts[camp][num] = int(etat.parts[camp].get(num, 0)) + 1
	var balles: Array = etat.balles[camp].get(str(choix[0]), [num, 0, 0, 0])
	balles[colonne] += 1
	etat.balles[camp][str(choix[0])] = balles

## Côté d'une pénalité de mêlée (`pour` : 0 pour nous, 1 contre) : notre 1 face à leur 3 à gauche, notre 3 face à leur 1
## à droite ; elle va du côté où notre pilier domine le plus (pour) ou est le plus dominé (contre).
static func _cote_melee(etat: Dictionary, i: int, pour: int) -> void:
	var cle := "m%d" % i
	var cote := int(etat.attribues.get(cle, -1))
	if cote < 0:
		if not etat.deduire: return
		var v := func(camp: int, n: int) -> float: return _valeur(etat.valeurs, str(etat.postes[camp][n]), "melee") if etat.presents[camp][n] else MOYENNE
		var signe := 1.0 if pour == 0 else -1.0
		var gauche: float = (v.call(0, 0) - v.call(1, 2)) / 10.0
		var droite: float = (v.call(0, 2) - v.call(1, 0)) / 10.0
		cote = _suivant([maxf(.2, 1.0 + signe * gauche), maxf(.2, 1.0 + signe * droite)], [etat.cotes[0][pour], etat.cotes[1][pour]])
		etat.attribues[cle] = cote
	etat.cotes[cote][pour] += 1

## Lignes de la touche d'un camp : [maillot, pris, perdus, contrés, id, sur le terrain] ; les cinq postes de sauteurs, puis
## tout joueur sorti qui a pris des ballons (ils restent à lui).
static func _lignes_sauteurs(etat: Dictionary, camp: int) -> Array:
	var la := {}
	for n in 15:
		if etat.presents[camp][n]: la[str(etat.postes[camp][n])] = true
	var lignes: Array = []
	var vus := {}
	for num: int in SAUTEURS:
		var id := str(etat.postes[camp][num - 1])
		var b: Array = [num, 0, 0, 0] if vus.has(id) else etat.balles[camp].get(id, [num, 0, 0, 0])
		lignes.append([num, b[1], b[2], b[3], id, bool(etat.presents[camp][num - 1])])
		vus[id] = true
	for id: String in etat.balles[camp]:
		if vus.has(id): continue
		var b: Array = etat.balles[camp][id]
		lignes.append([b[0], b[1], b[2], b[3], id, la.has(id)])
	lignes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[5] and not b[5]))
	return lignes

static func _melee(r: Dictionary, k: int, x: float, issue: String, minute: int, obtenue := false) -> void:
	r.melee.total[k][0] += 1
	if issue == "gagnee" or obtenue: r.melee.total[k][1] += 1
	if issue == "pen_nous": r.melee.pen[0] += 1
	if issue == "pen_eux": r.melee.pen[1] += 1
	r.melee.liste.append([x, k, issue, minute])

## Rang qui reçoit l'unité suivante : le plus fort quotient poids / (parts + 1), le premier à égalité.
static func _suivant(poids: Array, parts: Array) -> int:
	var meilleur := 0
	for j in poids.size():
		if float(poids[j]) / (parts[j] + 1.0) > float(poids[meilleur]) / (parts[meilleur] + 1.0): meilleur = j
	return meilleur

## Empreinte de ce que la fenêtre montre : elle se redessine seulement quand un chiffre ou un nom change.
static func signature(d: Dictionary) -> String:
	return str(hash(JSON.stringify([d.limite, d.minute, d.decision, d.melee, d.touche, d.pied, d.rucks, d.ids, d.noms, d.presents])))

# --- Dessin ----------------------------------------------------------------------------------------------------------

## Dessin des formes (coordonnées du gabarit).
class Toile extends Control:
	var ops: Array = []
	func _draw() -> void:
		var k: float = preload("res://ui/immersive08/components.gd").density
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		for o: Array in ops:
			match str(o[0]):
				"rect": draw_rect(o[1], o[2])
				"boite":
					var s := StyleBoxFlat.new()
					s.bg_color = o[2]
					s.set_corner_radius_all(int(o[3]))
					s.anti_aliasing = true
					draw_style_box(s, o[1])
				"ligne": draw_line(o[1], o[2], o[3], o[4], true)
				"tirets": draw_dashed_line(o[1], o[2], o[3], o[4], 10.0, true, true)
				"rond": draw_circle(o[1], o[2], o[3], true, -1.0, true)
				"anneau": draw_arc(o[1], o[2], o[4], o[5], 48, o[3], o[6], true)
				"forme": draw_colored_polygon(o[1], o[2])
				"courbe": draw_polyline(o[1], o[2], o[3], true)

static func _toile(parent: Node, zone: Rect2) -> Toile:
	var t := Toile.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	D.place(t, zone)
	return t

static func _texte(parent: Node, x: float, y: float, valeur: Variant, taille: int, couleur: Color = ENCRE, poids: int = 600, largeur: float = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, y, valeur, taille, couleur, poids, largeur, align)
	l.tooltip_text = ""
	return l

static func _gros(parent: Node, x: float, y: float, valeur: Variant, taille: int, couleur: Color = ENCRE, largeur: float = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := _texte(parent, x, y, valeur, taille, couleur, 800, largeur, align)
	l.add_theme_font_override("font", Charte.TITRE_EXTRA)
	return l

static func _centre(parent: Node, x: float, y: float, valeur: Variant, taille: int, couleur: Color = ENCRE, poids: int = 700, largeur: float = 200) -> Label:
	return _texte(parent, x, y, valeur, taille, couleur, poids, largeur, HORIZONTAL_ALIGNMENT_CENTER)

static func _encre_sur(c: Color) -> Color:
	return Color("14181a") if c.get_luminance() > 0.55 else Color.WHITE

## Nom d'un joueur : un clic ouvre (ou referme) sa mini-fiche, comme ailleurs en match. `zone` : rectangle du nom.
static func _nom_cliquable(corps: Control, d: Dictionary, camp: int, id: String, nom: String, nom_noeud: String, zone: Rect2) -> void:
	var clic: Callable = d.get("clic", Callable())
	if id.is_empty() or not clic.is_valid(): return
	var b := Button.new()
	b.name = NOM + nom_noeud
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for etat: String in ["normal", "focus", "hover", "pressed"]: b.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	b.accessibility_name = nom
	b.set_meta("player_id", id)
	b.pressed.connect(func(): clic.call(id, "squad" if camp == int(d.get("nous", 0)) else "adverse", b))
	corps.add_child(b)
	D.place(b, zone)

## Maillot rond d'un joueur : disque à la couleur du club, numéro.
static func _pion(toile: Toile, parent: Node, centre: Vector2, rayon: float, teinte: Color, numero: int) -> void:
	toile.ops.append(["rond", centre + Vector2(0, 4), rayon, Color(0, 0, 0, .35)])
	toile.ops.append(["rond", centre, rayon, teinte])
	toile.ops.append(["anneau", centre, rayon, Color(1, 1, 1, .8), 0.0, TAU, 2.5])
	var taille := int(rayon * 1.05)
	_gros(parent, centre.x, centre.y + taille * 0.36, str(numero), taille, _encre_sur(teinte), rayon * 2.2, HORIZONTAL_ALIGNMENT_CENTER)

static func nom_court(complet: String) -> String:
	var mots := complet.split(" ", false)
	return " ".join(mots.slice(1)) if mots.size() > 1 else complet

## Pose la fenêtre dans le panneau `fond` (données : `donnees`).
static func construire(fond: Panel, d: Dictionary) -> void:
	var corps := Control.new()
	corps.name = NOM + "Corps"
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(corps)
	D.place(corps, Rect2(0, 0, LARGEUR, HAUTEUR))
	_entete(corps, d)
	_page(corps, d)
	fond.set_meta("stats", d)

## Redessine le contenu (l'image a avancé) ; la croix reste au-dessus.
static func actualiser(fond: Panel, d: Dictionary) -> void:
	var ancien := fond.get_node_or_null(NOM + "Corps")
	if ancien != null:
		fond.remove_child(ancien)
		ancien.queue_free()
	construire(fond, d)
	var croix := fond.find_child(NOM + "Fermer", false, false)
	if croix != null: fond.move_child(croix, -1)

## Données de la fenêtre : relevé du match montré, noms et identifiants des deux XV, couleurs, minute.
## `xv` : [[15 × {nom, id}], [15 × …]] (nous, eux) ; `clic(id, source, ancre)` : mini-fiche ; `suite` : {valeurs,
## attribues, deduire, noms {id: nom}, decision, fermer}.
static func donnees(events: Array, nous: int, xv: Array, teintes: Array, clubs: Array, minute: String, clic: Callable = Callable(), suite: Dictionary = {}) -> Dictionary:
	# Ordre du bandeau : l'équipe qui reçoit (camp 0 du moteur) à gauche, même quand c'est l'adversaire. `nous` : la
	# colonne du club dirigé, pour les « pour / contre » et les mini-fiches.
	if nous == 1:
		xv = [xv[1], xv[0]]
		teintes = [teintes[1], teintes[0]]
		clubs = [clubs[1], clubs[0]]
	var depart: Array = [[], []]
	var connus: Dictionary = (suite.get("noms", {}) as Dictionary).duplicate()
	for camp in 2:
		var liste: Array = xv[camp] if camp < xv.size() and xv[camp] is Array else []
		for n in 15:
			var j: Dictionary = liste[n] if n < liste.size() and liste[n] is Dictionary else {}
			var id := id_texte(j.get("id"))
			depart[camp].append(id)
			if not id.is_empty() and str(connus.get(id, "")).is_empty(): connus[id] = str(j.get("nom", ""))
	var d := releve(events, 0, suite.get("valeurs", {}), suite.get("attribues", {}), suite.get("deduire", true), depart)
	var noms: Array = [[], []]
	var ids: Array = [[], []]
	for camp in 2:
		for n in 15:
			ids[camp].append(str(d.postes[camp][n]))
			noms[camp].append(nom_court(str(connus.get(str(d.postes[camp][n]), ""))))
	var courts := {}
	for id: String in connus: courts[id] = nom_court(str(connus[id]))
	d.merge({"noms": noms, "ids": ids, "courts": courts, "teintes": teintes, "clubs": clubs, "minute": minute, "clic": clic,
		"limite": events.size(), "nous": nous, "decision": suite.get("decision", false), "fermer": suite.get("fermer", Callable())}, true)
	return d

static func _entete(corps: Control, d: Dictionary) -> void:
	var titre := _gros(corps, 36, 64, "STATISTIQUES", 44)
	titre.name = NOM + "TitreTexte"
	var t := _toile(corps, Rect2(0, 0, LARGEUR, 100))
	t.ops.append(["boite", Rect2(300, 28, 92, 44), Color("2e3438"), 22])
	var minute := _centre(corps, 346, 60, str(d.minute), 28, ENCRE, 800, 90)
	minute.name = NOM + "Minute"
	# Un choix attend derrière la fenêtre : pastille or, un clic la ferme et le panneau de choix apparaît.
	if d.decision:
		t.ops.append(["boite", Rect2(416, 26, 178, 48), OR, 24])
		_centre(corps, 505, 60, "Décision", 28, Color("14181a"), 800, 170)
		var b := Button.new()
		b.name = NOM + "Decision"
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for etat: String in ["normal", "focus", "hover", "pressed"]: b.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
		b.accessibility_name = "Décision"
		var fermer: Callable = d.fermer
		b.pressed.connect(func(): if fermer.is_valid(): fermer.call_deferred())
		corps.add_child(b)
		D.place(b, Rect2(416, 26, 178, 48))
	var x := LARGEUR - 120.0
	for k in [1, 0]:
		var nom := str(d.clubs[k])
		var large := Charte.TITRE_EXTRA.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x * 0.32 + 6.0
		x -= large
		_gros(corps, x, 62, nom, 32, ENCRE)
		x -= 40.0
		t.ops.append(["boite", Rect2(x, 36, 28, 28), d.teintes[k], 6])
		x -= 44.0

## Terrain vu de dessus, couché : l'en-but de qui reçoit à gauche. Renvoie la fonction x (0..100) → unités.
static func _terrain(t: Toile, parent: Node, zone: Rect2) -> Callable:
	var en_but := zone.size.x * 0.045
	var x0 := zone.position.x + en_but
	var w := zone.size.x - 2.0 * en_but
	var px := func(x: float) -> float: return x0 + w * x / 100.0
	t.ops.append(["boite", zone, Color("17402a"), 14])
	for i in 10: t.ops.append(["rect", Rect2(x0 + w * i / 10.0, zone.position.y, w / 10.0, zone.size.y), HERBE if i % 2 == 0 else HERBE2])
	for x: float in [0.0, 22.0, 50.0, 78.0, 100.0]:
		t.ops.append(["ligne", Vector2(px.call(x), zone.position.y), Vector2(px.call(x), zone.end.y), CRAIE, 3.0 if x in [0.0, 50.0, 100.0] else 2.0])
	for x: float in [40.0, 60.0]: t.ops.append(["tirets", Vector2(px.call(x), zone.position.y), Vector2(px.call(x), zone.end.y), Color(1, 1, 1, .22), 2.0])
	for r: Array in [[0.0, "EN-BUT"], [22.0, "22"], [50.0, "50"], [78.0, "22"], [100.0, "EN-BUT"]]:
		var x: float = px.call(float(r[0]))
		if float(r[0]) == 0.0: x -= en_but / 2.0
		if float(r[0]) == 100.0: x += en_but / 2.0
		_centre(parent, x, zone.end.y + 26, str(r[1]), 18, ENCRE3, 700, 100)
	return px

static func _croix(t: Toile, c: Vector2, r: float, couleur: Color, epaisseur: float = 4.0) -> void:
	t.ops.append(["ligne", c + Vector2(-r, -r), c + Vector2(r, r), couleur, epaisseur])
	t.ops.append(["ligne", c + Vector2(-r, r), c + Vector2(r, -r), couleur, epaisseur])

## Flèche courbe d'un coup de pied, du départ à l'arrivée (longueur réelle ; la hauteur n'est qu'un dessin).
static func _vol(t: Toile, de: Vector2, vers: Vector2, hauteur: float, couleur: Color, epaisseur: float = 5.0) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var u := i / 32.0
		pts.append(de.lerp(vers, u) + Vector2(0, -hauteur * 4.0 * u * (1.0 - u)))
	t.ops.append(["courbe", pts, couleur, epaisseur])
	t.ops.append(["rond", de, epaisseur * 1.1, couleur])
	var dir := (pts[32] - pts[28]).normalized()
	if dir == Vector2.ZERO: dir = Vector2.RIGHT
	var n := Vector2(-dir.y, dir.x)
	t.ops.append(["forme", PackedVector2Array([vers + dir * 6.0, vers - dir * 14.0 + n * 10.0, vers - dir * 14.0 - n * 10.0]), couleur])

static func _legende(corps: Control, t: Toile, x: float, y: float, elements: Array) -> void:
	for e: Array in elements:
		match str(e[0]):
			"rond": t.ops.append(["rond", Vector2(x + 11, y - 8), 11.0, e[1]])
			"creux": t.ops.append(["anneau", Vector2(x + 11, y - 8), 10.0, e[1], 0.0, TAU, 4.0])
			"croix": _croix(t, Vector2(x + 11, y - 8), 8.0, e[1])
			"trait": t.ops.append(["boite", Rect2(x, y - 12, 26, 8), e[1], 4])
		_texte(corps, x + 36, y, str(e[2]), 22, ENCRE2, 700)
		x += 36.0 + Charte.TITRE_GRAS.get_string_size(str(e[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x * 0.22 + 44.0

## Premières lignes vues de dessus : qui reçoit en bas, le visiteur en haut (le 1 face au 3 à gauche). `cx`, `cy` : impact.
static func _face_a_face(t: Toile, corps: Control, d: Dictionary, cx: float, cy: float, e: float, noms_taille: int) -> void:
	var ecart := 190.0 * e
	var r := 56.0 * e
	for i in 3:
		var x := cx + (i - 1) * ecart
		_pion(t, corps, Vector2(x, cy + r + 6.0), r, d.teintes[0], i + 1)
		_pion(t, corps, Vector2(x, cy - r - 6.0), r, d.teintes[1], 3 - i)
	for i in 3:
		for camp in 2:
			var y := cy + (r * 2.0 + 40.0) * (1.0 if camp == 0 else -1.0)
			_plaque(t, corps, d, camp, i if camp == 0 else 2 - i, cx + (i - 1) * ecart, y, ecart - 12.0, noms_taille)

## Nom d'un joueur de première ligne, souligné à la couleur de son camp ; `cy` : milieu de la plaque.
static func _plaque(t: Toile, corps: Control, d: Dictionary, camp: int, rang: int, cx: float, cy: float, largeur: float, taille: int) -> void:
	var lh := taille + 16.0
	var y := cy - lh / 2.0
	t.ops.append(["boite", Rect2(cx - largeur / 2.0, y, largeur, lh), Color("14181a"), 10])
	t.ops.append(["boite", Rect2(cx - largeur / 2.0, y if camp == 1 else y + lh - 5, largeur, 5), d.teintes[camp], 2])
	_centre(corps, cx, y + taille + 4, str(d.noms[camp][rang]), taille, ENCRE, 800, largeur - 8)
	_nom_cliquable(corps, d, camp, str(d.ids[camp][rang]), str(d.noms[camp][rang]), "Nom_%d_%d" % [camp, rang + 1], Rect2(cx - largeur / 2.0, y, largeur, lh))

## Ballons d'un sauteur : pleins verts (pris), rouges (perdus), or (contrés chez eux).
static func _ballons(t: Toile, cx: float, y: float, prises: int, perdues: int, contres: int, r: float) -> void:
	var liste: Array = []
	for i in prises: liste.append(VERT)
	for i in contres: liste.append(OR)
	for i in perdues: liste.append(ROUGE)
	var x := cx - (liste.size() - 1) * (r * 2.4) / 2.0
	for c: Color in liste:
		var pts := PackedVector2Array()
		for i in 24:
			var a := TAU * i / 24.0
			pts.append(Vector2(x + cos(a) * r, y + sin(a) * r * 1.35))
		t.ops.append(["forme", pts, c])
		x += r * 2.4

## Alignement d'un camp : le lanceur, puis les sauteurs ; un joueur sorti ou exclu garde sa ligne et ses ballons (grisé).
static func _touche_camp(t: Toile, corps: Control, d: Dictionary, camp: int, cx: float) -> void:
	var teinte: Color = d.teintes[camp]
	t.ops.append(["boite", Rect2(cx - 128, 160, 256, 482), HERBE if camp == 0 else HERBE2, 14])
	t.ops.append(["ligne", Vector2(cx - 128, 244), Vector2(cx + 128, 244), Color.WHITE, 5.0])
	var talon := str(d.ids[camp][1])
	_pion(t, corps, Vector2(cx - 86, 206), 26.0, teinte if d.presents[camp][1] else teinte.darkened(.45), 2)
	var nom := _texte(corps, cx - 52, 204, str(d.noms[camp][1]), 22, ENCRE if d.presents[camp][1] else ENCRE3, 800, 172)
	nom.name = NOM + "Talonneur_%d" % camp
	_nom_cliquable(corps, d, camp, talon, str(d.noms[camp][1]), "Nom_%d_2" % camp, Rect2(cx - 54, 180, 176, 30))
	var sien: Array = d.touche.lanceurs[camp].get(talon, [0, 0])
	var detail := "%d/%d lancers" % sien
	# Un autre talonneur a lancé avant lui : ses lancers restent à son nom.
	for id: String in d.touche.lanceurs[camp]:
		if id == talon: continue
		var autre: Array = d.touche.lanceurs[camp][id]
		detail = "%d/%d · %s %d/%d" % [sien[0], sien[1], str(d.courts.get(id, "")), autre[0], autre[1]]
	var lancers := _texte(corps, cx - 52, 232, detail, 18, ENCRE2, 700, 172)
	lancers.name = NOM + "Lancers_%d" % camp
	var lignes: Array = d.touche.sauteurs[camp]
	var pas := minf(74.0, 322.0 / maxf(1.0, lignes.size() - 1.0))
	var e := minf(1.0, pas / 60.0)
	for i in lignes.size():
		var s: Array = lignes[i]
		var num := int(s[0])
		var id := str(s[4])
		var y := 288.0 + i * pas
		var n := int(s[1]) + int(s[2]) + int(s[3])
		var la: bool = s[5]
		var qui := str(d.courts.get(id, ""))
		_pion(t, corps, Vector2(cx - 92, y), 28.0 * e, teinte if la and n > 0 else teinte.darkened(.45), num)
		var texte := _texte(corps, cx - 54, y - 4, qui if la or id.is_empty() else "↓ " + qui, int(22.0 * maxf(.8, e)), ENCRE if la and n > 0 else ENCRE3, 800, 176)
		texte.name = NOM + "Sauteur_%d_%d" % [camp, i]
		var principal := id == str(d.ids[camp][num - 1])
		_nom_cliquable(corps, d, camp, id, qui, ("Nom_%d_%d" % [camp, num]) if principal else ("Sorti_%d_%d" % [camp, i]), Rect2(cx - 56, y - 28 * e, 180, 30 * e))
		if n > 0:
			# Au-delà de dix ballons, ils se resserrent pour rester dans la colonne.
			var r := minf(8.0 * maxf(.75, e), 72.0 / (n * 1.2))
			_ballons(t, cx - 54 + r + (n - 1) * r * 1.2, y + 20.0 * maxf(.7, e), int(s[1]), int(s[2]), int(s[3]), r)

## Zones des rucks : colonnes miroir (nous au-dessus de l'axe, eux en dessous), ballons récupérés en pastilles or.
static func _zones_rucks(t: Toile, corps: Control, d: Dictionary, zone: Rect2, e: float) -> void:
	var px := _terrain(t, corps, zone)
	var bornes := [0.0, 22.0, 50.0, 78.0, 100.0]
	var maxi := 1.0
	for camp in 2:
		for v: Variant in d.rucks.contacts[camp]: maxi = maxf(maxi, float(v))
	var axe := zone.position.y + zone.size.y / 2.0
	t.ops.append(["ligne", Vector2(zone.position.x, axe), Vector2(zone.end.x, axe), Color(0, 0, 0, .5), 4.0])
	var libre := zone.size.y / 2.0 - 78.0 * e
	for z in 4:
		var a: float = px.call(bornes[z])
		var b: float = px.call(bornes[z + 1])
		var cx := (a + b) / 2.0
		var large := minf(150.0 * e, (b - a) * 0.55)
		for camp in 2:
			var n := int(d.rucks.contacts[camp][z])
			var h := maxf(8.0, libre * n / maxi)
			var haut := axe - 4.0 - h if camp == 0 else axe + 4.0
			t.ops.append(["boite", Rect2(cx - large / 2.0, haut, large, h), d.teintes[camp], 8])
			var chiffre := _gros(corps, cx, haut - 10 if camp == 0 else haut + h + 46 * e, str(n), int(48 * e), ENCRE, 160, HORIZONTAL_ALIGNMENT_CENTER)
			chiffre.name = NOM + "Ruck_%d_%d" % [camp, z]
			var g := int(d.rucks.grattes[camp][z])
			# Au-delà de quatre, une pastille portant le nombre.
			for i in mini(g, 4):
				var p := Vector2(cx + large / 2.0 + 24 * e, (axe - 28 * e - i * 36 * e) if camp == 0 else (axe + 28 * e + i * 36 * e))
				t.ops.append(["rond", p, 15.0 * e, OR])
				_centre(corps, p.x, p.y + 7 * e, str(g) if g > 4 and i == 3 else "↺", int(22 * e), Color("14181a"), 800, 40)

## Fautes au ruck en barres miroir : commises par nous à gauche, par eux à droite.
static func _fautes_rucks(t: Toile, corps: Control, d: Dictionary, x: float, y: float, w: float, pas: float, taille: int) -> void:
	var cx := x + w / 2.0
	var milieu := w * 0.40
	var maxi := 3.0
	for f: Array in d.rucks.fautes: maxi = maxf(maxi, maxf(float(f[1]), float(f[2])))
	var unite := (w / 2.0 - milieu / 2.0 - 50.0) / maxi
	var i := 0
	for f: Array in d.rucks.fautes:
		var yy := y + i * pas
		_centre(corps, cx, yy + taille * 0.85, str(f[0]), taille, ENCRE, 700, milieu)
		for camp in 2:
			var n := int(f[1 + camp])
			var l := unite * n
			var bx := cx - milieu / 2.0 - l if camp == 0 else cx + milieu / 2.0
			if n > 0: t.ops.append(["boite", Rect2(bx, yy, l, taille + 6), d.teintes[camp], 6])
			var chiffre := _gros(corps, bx - 28 if camp == 0 else bx + l + 28, yy + taille, str(n), taille + 6, ENCRE if n > 0 else ENCRE3, 44, HORIZONTAL_ALIGNMENT_CENTER)
			chiffre.name = NOM + "Faute_%d_%d" % [i, camp]
		i += 1

## Tout sur une page : la mêlée à gauche, le jeu au pied au centre, la touche à droite ; rucks et fautes dessous.
static func _page(corps: Control, d: Dictionary) -> void:
	var t := _toile(corps, Rect2(0, 0, LARGEUR, HAUTEUR))
	# Colonne gauche : la mêlée.
	_gros(corps, 36, 134, "MÊLÉE", 34)
	for camp in 2:
		var total := _gros(corps, 460 + camp * 100, 134, "%d/%d" % [d.melee.total[camp][1], d.melee.total[camp][0]], 34, d.teintes[camp].lightened(.25), 100, HORIZONTAL_ALIGNMENT_RIGHT)
		total.name = NOM + "Melee_%d" % camp
	_face_a_face(t, corps, d, 298, 340, 0.8, 24)
	for c: Array in [[155.0, "GAUCHE", d.melee.gauche], [441.0, "DROITE", d.melee.droite]]:
		_centre(corps, c[0], 540, str(c[1]), 22, ENCRE2, 800, 200)
		var pour := _gros(corps, c[0] - 56, 604, str(c[2][0]), 66, d.teintes[0].lightened(.25), 90, HORIZONTAL_ALIGNMENT_CENTER)
		pour.name = NOM + "Cote_%s_0" % str(c[1]).to_lower()
		_centre(corps, c[0], 592, "–", 36, ENCRE3, 800, 30)
		var contre := _gros(corps, c[0] + 56, 604, str(c[2][1]), 66, d.teintes[1].lightened(.15), 90, HORIZONTAL_ALIGNMENT_CENTER)
		contre.name = NOM + "Cote_%s_1" % str(c[1]).to_lower()
	_centre(corps, 298, 632, "PÉNALITÉS", 18, ENCRE3, 800, 200)
	t.ops.append(["ligne", Vector2(600, 108), Vector2(600, 1118), FILET, 2.0])
	# Colonne droite : la touche, de la ligne (en haut) vers le fond.
	var xt := LARGEUR - 560.0
	t.ops.append(["ligne", Vector2(xt - 24, 108), Vector2(xt - 24, 1118), FILET, 2.0])
	_gros(corps, xt, 134, "TOUCHE", 34)
	for camp in 2:
		var total := _gros(corps, LARGEUR - 136 + camp * 100, 134, "%d/%d" % [d.touche.total[camp][1], d.touche.total[camp][0]], 34, d.teintes[camp].lightened(.25), 100, HORIZONTAL_ALIGNMENT_RIGHT)
		total.name = NOM + "Touche_%d" % camp
	for camp in 2: _touche_camp(t, corps, d, camp, xt + 130.0 + camp * 272.0)
	_legende(corps, t, xt + 4, 668, [["rond", VERT, "Prise"], ["rond", OR, "Contre"], ["rond", ROUGE, "Perdue"]])
	# Centre : le jeu au pied sur le terrain.
	var largeur := xt - 24 - 600 - 48
	_gros(corps, 624, 134, "JEU AU PIED", 34)
	var leg: Array = []
	for cle: String in ISSUES: leg.append(["trait", ISSUES[cle][0], ISSUES[cle][1]])
	_legende(corps, t, 848, 132, leg)
	var zone := Rect2(624, 160, largeur, 486)
	var px := _terrain(t, corps, zone)
	var milieu := zone.position.y + zone.size.y / 2.0
	t.ops.append(["ligne", Vector2(zone.position.x, milieu), Vector2(zone.end.x, milieu), Color(0, 0, 0, .45), 4.0])
	for camp in 2:
		var haut := zone.position.y + camp * zone.size.y / 2.0
		t.ops.append(["boite", Rect2(zone.position.x + 10 if camp == 0 else zone.end.x - 190, haut + 10, 180, 34), d.teintes[camp], 17])
		_centre(corps, zone.position.x + 100 if camp == 0 else zone.end.x - 100, haut + 34, ("%s ▶" % d.clubs[0]) if camp == 0 else ("◀ %s" % d.clubs[1]), 19, _encre_sur(d.teintes[camp]), 800, 170)
		var rang := 0
		for k: Array in (d.pied as Array).filter(func(k: Array) -> bool: return int(k[0]) == camp):
			var y := haut + 86.0 + (rang % 5) * 36.0
			_vol(t, Vector2(px.call(float(k[2])), y), Vector2(px.call(float(k[3])), y), 30.0 + (rang % 3) * 10.0, ISSUES[k[4]][0], 4.0)
			rang += 1
		var nombre := _gros(corps, zone.position.x + 210 if camp == 0 else zone.end.x - 236, haut + 38, str(rang), 26, ENCRE, 40, HORIZONTAL_ALIGNMENT_CENTER)
		nombre.name = NOM + "Pied_%d" % camp
	# Bas : rucks (zones puis fautes) et mêlées sur la longueur.
	t.ops.append(["ligne", Vector2(624, 694), Vector2(624 + largeur, 694), FILET, 2.0])
	var contact := _gros(corps, 624, 742, "AU CONTACT", 34)
	contact.name = NOM + "AuContact"
	_zones_rucks(t, corps, d, Rect2(624, 766, largeur, 318), 0.7)
	_gros(corps, xt, 742, "FAUTES AU RUCK", 28)
	_fautes_rucks(t, corps, d, xt - 6, 776, 548, 52, 20)
	_gros(corps, 36, 700, "OÙ SE JOUENT LES MÊLÉES", 24, ENCRE2)
	# Terrain debout : l'en-but du visiteur en haut, les introductions de qui reçoit à gauche, les autres à droite.
	var m := Rect2(148, 726, 300, 380)
	t.ops.append(["boite", m, HERBE, 12])
	var py := func(x: float) -> float: return m.end.y - 16.0 - (m.size.y - 32.0) * x / 100.0
	for x: float in [0.0, 22.0, 50.0, 78.0, 100.0]:
		t.ops.append(["ligne", Vector2(m.position.x, py.call(x)), Vector2(m.end.x, py.call(x)), CRAIE, 2.0])
		if x > 0.0 and x < 100.0: _texte(corps, m.end.x + 10, py.call(x) + 7, "50" if x == 50.0 else "22", 18, ENCRE3, 800)
	for k: Array in d.melee.liste:
		var camp := int(k[1])
		var c := Vector2(m.position.x + (90.0 if camp == 0 else 210.0), py.call(float(k[0])))
		match str(k[2]):
			"gagnee": t.ops.append(["rond", c, 14.0, d.teintes[camp]])
			"volee": _croix(t, c, 11.0, ROUGE if camp == int(d.nous) else VERT, 5.0)
			# « pen_nous » : pénalité pour la colonne de gauche ; la couleur, elle, se lit toujours de notre côté.
			"pen_nous", "pen_eux": t.ops.append(["anneau", c, 13.0, VERT if (0 if str(k[2]) == "pen_nous" else 1) == int(d.nous) else ROUGE, 0.0, TAU, 5.0])
			_: t.ops.append(["anneau", c, 13.0, ENCRE3, 0.0, TAU, 3.0])
	_legende(corps, t, 36, 1136, [["creux", VERT, "Pénalité pour"], ["creux", ROUGE, "contre"], ["croix", ROUGE, "Volée"]])
	_legende(corps, t, 624, 1136, [["rond", OR, "Ballon récupéré"]])
