extends RefCounted
## « Mon effectif sait-il jouer le style que je veux ? » (choix de Léo du 07/12/2026, maquette A). Calcul pur et statique,
## en LECTURE SEULE : rien n'est changé au moteur, aux sauvegardes ni au match. Il ne lit que le modèle projeté
## (squad, market, attributesV2 / attributesV2Range, lineup, tactics) : il ne voit donc que ce que le joueur a le droit de
## voir ; des qualités non publiées donnent « inconnu », jamais une valeur inventée.
## Qualités par style et par famille de poste, d'après ce que le moteur de match utilise (tactical-plans.js `tacticalEdge`,
## opposition.js `styleScores` / `strategicPlayerScore`) : large = passe et vitesse ; au près = mêlée, touche, puissance ;
## occupation = pied et lecture du jeu ; équilibré = passe, puissance, plaquage.
## Estimation du STAFF comme les lettres (notation_staff.gd) : bruit fixe par joueur et par style, plus faible si le staff
## est bon. Écart = qualités du joueur, comparées à ce qu'un joueur de ce poste montre d'habitude à notre niveau
## (référence des lettres : moyenne estimée de nos 15 meilleurs). Aucun chiffre n'est jamais montré à l'écran.
const Notation = preload("res://ui/notation_staff.gd")
const K = preload("res://ui/player_knowledge_text.gd")
const U = preload("res://ui/management_state.gd")

const STYLES := [
	{"id": "large", "nom": "Jeu au large", "couleur": Color("4da3ff")},
	{"id": "conquete", "nom": "Jeu au près", "couleur": Color("ff8c42")},
	{"id": "occupation", "nom": "Occupation", "couleur": Color("b27cff")},
	{"id": "equilibre", "nom": "Équilibré", "couleur": Color("4dd9c9")},
]
## Lignes de la page Style de jeu : nom, numéros de maillot, indice du poste dans le Planificateur (recherche du recruteur).
const RANGEES := [
	{"nom": "Pilier gauche", "n": [1], "plan": [0]},
	{"nom": "Talonneur", "n": [2], "plan": [1]},
	{"nom": "Pilier droit", "n": [3], "plan": [2]},
	{"nom": "2e ligne", "n": [4, 5], "plan": [3, 3]},
	{"nom": "3e ligne", "n": [6, 7, 8], "plan": [4, 4, 5]},
	{"nom": "Demi de mêlée", "n": [9], "plan": [6]},
	{"nom": "Ouverture", "n": [10], "plan": [7]},
	{"nom": "Centres", "n": [12, 13], "plan": [8, 8]},
	{"nom": "Ailiers", "n": [11, 14], "plan": [9, 9]},
	{"nom": "Arrière", "n": [15], "plan": [10]},
]
const FAMILLES := {1: "pilier", 2: "talon", 3: "pilier", 4: "deux", 5: "deux", 6: "trois", 7: "trois", 8: "trois", 9: "melee",
	10: "ouverture", 11: "ailier", 12: "centre", 13: "centre", 14: "ailier", 15: "arriere"}
const QUALITES := {
	"large": {"pilier": ["passing", "acceleration"], "talon": ["passing", "acceleration"], "deux": ["passing", "acceleration"],
		"trois": ["passing", "topSpeed"], "melee": ["passing", "acceleration"], "ouverture": ["passing", "vision"],
		"centre": ["passing", "topSpeed"], "ailier": ["topSpeed", "acceleration"], "arriere": ["topSpeed", "passing"]},
	"conquete": {"pilier": ["scrumTechnique", "strength"], "talon": ["scrumTechnique", "lineoutThrow"], "deux": ["lineoutJump", "strength"],
		"trois": ["strength", "ballCarry"], "melee": ["tackling", "decisions"], "ouverture": ["tackling", "decisions"],
		"centre": ["strength", "tackling"], "ailier": ["strength", "tackling"], "arriere": ["tackling", "aerialAbility"]},
	"occupation": {"pilier": ["tackling", "decisions"], "talon": ["lineoutThrow", "decisions"], "deux": ["lineoutJump", "tackling"],
		"trois": ["tackling", "decisions"], "melee": ["kickAccuracy", "decisions"], "ouverture": ["kickDistance", "kickAccuracy"],
		"centre": ["decisions", "kickChase"], "ailier": ["kickChase", "aerialAbility"], "arriere": ["kickDistance", "aerialAbility"]},
	"equilibre": {"pilier": ["tackling", "ballCarry"], "talon": ["tackling", "passing"], "deux": ["tackling", "ballCarry"],
		"trois": ["tackling", "ballCarry"], "melee": ["passing", "tackling"], "ouverture": ["passing", "decisions"],
		"centre": ["ballCarry", "tackling"], "ailier": ["ballCarry", "tackling"], "arriere": ["passing", "tackling"]},
}
## Écart habituel (qualité − Niveau) d'un joueur de cette famille, mesuré le 07/12/2026 sur 330 joueurs de la carrière
## Monde (effectifs et marché de quatre clubs). Un pilier n'est pas « en manque » parce qu'il passe moins qu'un ouvreur.
const USUEL := {
	"pilier": {"passing": -21, "acceleration": -29, "scrumTechnique": 10, "strength": 10, "tackling": -2, "decisions": -6, "ballCarry": -2},
	"talon": {"passing": -11, "acceleration": -15, "scrumTechnique": 1, "lineoutThrow": 10, "tackling": 0, "decisions": -4},
	"deux": {"passing": -19, "acceleration": -22, "lineoutJump": 6, "strength": 4, "tackling": -2, "ballCarry": -5},
	"trois": {"passing": -12, "topSpeed": -7, "strength": 2, "ballCarry": -1, "tackling": 2, "decisions": -2},
	"melee": {"passing": 4, "acceleration": -1, "tackling": -9, "decisions": 1, "kickAccuracy": -2},
	"ouverture": {"passing": 3, "vision": 4, "tackling": -14, "decisions": 2, "kickDistance": 2, "kickAccuracy": 2},
	"centre": {"passing": -4, "topSpeed": 2, "strength": 0, "tackling": -1, "decisions": -3, "kickChase": -4, "ballCarry": 1},
	"ailier": {"topSpeed": 9, "acceleration": 7, "strength": -10, "tackling": -13, "kickChase": 6, "aerialAbility": 0, "ballCarry": -3},
	"arriere": {"topSpeed": 2, "passing": -5, "tackling": -9, "aerialAbility": 4, "kickDistance": 0},
}
## Poids de chaque famille dans la lettre du style (ce que le moteur regarde pour ce style).
const POIDS := {
	"large": {"pilier": .3, "talon": .3, "deux": .3, "trois": .5, "melee": 1.0, "ouverture": 1.0, "centre": 1.0, "ailier": 1.0, "arriere": 1.0},
	"conquete": {"pilier": 1.0, "talon": 1.0, "deux": 1.0, "trois": 1.0, "melee": .3, "ouverture": .2, "centre": .2, "ailier": .2, "arriere": .2},
	"occupation": {"pilier": .3, "talon": .3, "deux": .4, "trois": .4, "melee": 1.0, "ouverture": 1.5, "centre": .4, "ailier": .6, "arriere": 1.5},
	"equilibre": {"pilier": 1.0, "talon": 1.0, "deux": 1.0, "trois": 1.0, "melee": 1.0, "ouverture": 1.0, "centre": 1.0, "ailier": 1.0, "arriere": 1.0},
}
## Le XV aligné tourne un à deux points sous la moyenne de nos 15 meilleurs (référence des lettres) : on le compare à
## son niveau habituel, pour que chaque club voie des forces autant que des manques.
const MARGE_XV := 2.0
const CRANS := 1.5     ## lettre d’un style : crans par point d’écart moyen (la moyenne de quinze joueurs resserre tout)
const SEUIL := 2.5      ## atout au-dessus, manque en dessous (points de qualité, autour de notre niveau habituel)
const SEUIL_FORT := 6.0 ## ▲▲
const SEUIL_DUEL := 2.0 ## recrue contre notre titulaire : « = » entre les deux

static func nombre(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

static func style(id: String) -> Dictionary:
	for s: Dictionary in STYLES:
		if s.id == id: return s
	return STYLES[3]

## Style du plan de jeu actuel (S.tactic, projeté en model.tactics.attack).
static func plan(model: Dictionary) -> String:
	var t: Variant = model.get("tactics")
	var id := str((t as Dictionary).get("attack", "")) if t is Dictionary else ""
	return str(style(id).id)

## Qualité publiée d'un joueur : milieu de la fourchette publiée, sinon valeur exacte ; null si le staff ne la voit pas.
static func valeur(p: Dictionary, cle: String, notre: bool) -> Variant:
	if not K.qualities_visible(p, notre): return null
	var plages: Variant = p.get("attributesV2Range")
	var plage: Variant = (plages as Dictionary).get(cle) if plages is Dictionary else null
	if plage is Dictionary and nombre(plage.get("min")) and nombre(plage.get("max")): return (float(plage.min) + float(plage.max)) / 2.0
	if not K.exact(p, notre): return null
	var attributs: Variant = p.get("attributesV2")
	var v: Variant = (attributs as Dictionary).get(cle) if attributs is Dictionary else null
	return float(v) if nombre(v) else null

## Lecture d'un joueur dans un style, au maillot `numero` : {ecart, qualites: [{cle, ecart}]} ; {} si inconnu.
static func lecture(model: Dictionary, p: Dictionary, id_style: String, numero: int, notre: bool) -> Dictionary:
	if p.is_empty() or not FAMILLES.has(numero) or not QUALITES.has(id_style): return {}
	var famille: String = FAMILLES[numero]
	var ref := Notation.reference_effectif(model) - MARGE_XV
	var bruit := Notation.erreur(model) * Notation._empreinte(str(model.get("club", {}).get("id", "")) + "|" + str(p.get("id", "")) + "|style|" + id_style)
	var qualites: Array = []
	var total := 0.0
	for cle: String in QUALITES[id_style][famille]:
		var v: Variant = valeur(p, cle, notre)
		if v == null: return {}
		var ecart := float(v) - float(USUEL[famille].get(cle, 0)) - ref + bruit
		qualites.append({"cle": cle, "ecart": ecart})
		total += ecart
	return {"ecart": total / qualites.size(), "qualites": qualites}

static func etat(ecart: float) -> String:
	if ecart >= SEUIL: return "atout"
	return "manque" if ecart <= -SEUIL else "correct"

## Signe d'un écart au niveau de notre XV : ▲▲ ▲ = ▼ ; « — » sans lecture.
static func signe(l: Dictionary) -> String:
	if l.is_empty(): return "—"
	var e := float(l.ecart)
	if e >= SEUIL_FORT: return "▲▲"
	if e >= SEUIL: return "▲"
	return "▼" if e <= -SEUIL else "="

## Recrue contre notre titulaire au même poste : {signe, ecart} ; signe « — » si l'un des deux est inconnu.
static func duel(model: Dictionary, recrue: Dictionary, id_style: String, numero: int) -> Dictionary:
	var a := lecture(model, recrue, id_style, numero, false)
	var b := lecture(model, titulaire(model, numero), id_style, numero, true)
	if a.is_empty() or b.is_empty(): return {"signe": "—", "ecart": null}
	var d := float(a.ecart) - float(b.ecart)
	var s := "="
	if d >= SEUIL_FORT: s = "▲▲"
	elif d >= SEUIL_DUEL: s = "▲"
	elif d <= -SEUIL_DUEL: s = "▼"
	return {"signe": s, "ecart": d}

static func joueur(model: Dictionary, id: String) -> Dictionary:
	if id.is_empty(): return {}
	for p: Variant in model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == id: return p
	return {}

static func _postes(p: Dictionary) -> Array:
	var principaux: Variant = p.get("primaryPositions")
	if principaux is Array and not (principaux as Array).is_empty(): return (principaux as Array).filter(nombre).map(func(v: Variant): return int(v))
	return [int(p.primaryPosition)] if nombre(p.get("primaryPosition")) else []

## XV lu par la page : la composition actuelle ; une place encore vide (feuille pas faite) prend le meilleur disponible à
## ce poste d'après le staff (lettre au poste). Rien n'est écrit dans la composition. Mémorisé par réponse du moteur.
static var _cache_squad: Variant = null
static var _cache_lineup := 0
static var _cache_xv: Array = []

static func xv(model: Dictionary) -> Array:
	var effectif: Variant = model.get("squad", [])
	var feuille: Variant = model.get("lineup", [])
	if _cache_squad != null and is_same(_cache_squad, effectif) and _cache_lineup == hash(feuille) and _cache_xv.size() == 15: return _cache_xv
	var sortie: Array = []
	var pris := {}
	for i in 15:
		var id := str(feuille[i]) if feuille is Array and i < (feuille as Array).size() and feuille[i] != null else ""
		var p := joueur(model, id)
		sortie.append(p)
		if not p.is_empty(): pris[id] = true
	for cle: String in ["primaryPositions", "secondaryPositions"]:
		for i in 15:
			if not (sortie[i] as Dictionary).is_empty(): continue
			var meilleur: Dictionary = {}
			var rang := -INF
			for p: Variant in model.get("squad", []):
				if not p is Dictionary or pris.has(str(p.get("id", ""))) or not U.indisponibilite(p).is_empty(): continue
				var postes: Array = _postes(p) if cle == "primaryPositions" else (p.get(cle) if p.get(cle) is Array else [])
				if not postes.any(func(n: Variant): return nombre(n) and int(n) == i + 1): continue
				var r := Notation.rang_lettre(Notation.lettre_poste(model, p, i + 1, true))
				if r > rang or (r == rang and Notation.nom_avant(p, meilleur)):
					rang = r
					meilleur = p
			if not meilleur.is_empty():
				sortie[i] = meilleur
				pris[str(meilleur.id)] = true
	_cache_squad = effectif
	_cache_lineup = hash(feuille)
	_cache_xv = sortie
	return sortie

## Titulaire au maillot `numero` ({} si personne ne peut tenir la place).
static func titulaire(model: Dictionary, numero: int) -> Dictionary:
	return xv(model)[numero - 1] if numero >= 1 and numero <= 15 else {}

## Doublure d'une ligne : un joueur de ce poste hors du XV, d'abord sur le banc, puis la meilleure lettre au poste.
static func doublure(model: Dictionary, numeros: Array) -> Dictionary:
	var titulaires: Array = xv(model).map(func(p: Dictionary): return str(p.get("id", "")))
	var banc: Array = model.get("reserves") if model.get("reserves") is Array else []
	var meilleur: Dictionary = {}
	var rang := -INF
	for p: Variant in model.get("squad", []):
		if not p is Dictionary or str(p.get("id", "")) in titulaires: continue
		if not _postes(p).any(func(n: int): return n in numeros): continue
		var r := Notation.rang_lettre(Notation.lettre_poste(model, p, int(numeros[0]), true))
		if str(p.get("id", "")) in banc: r += 100.0
		if r > rang or (r == rang and Notation.nom_avant(p, meilleur)):
			rang = r
			meilleur = p
	return meilleur

## Une ligne d'un style : {etat: atout|correct|manque|inconnu, ecart, qualites: [{cle, ecart}] (2 au plus), plan}.
## `plan` : indice du Planificateur du titulaire le moins à l'aise (poste à recruter).
static func ligne(model: Dictionary, rangee: Dictionary, id_style: String) -> Dictionary:
	var total := 0.0
	var n := 0
	var cumul := {}
	var ordre: Array = []
	var pire := INF
	var indice := int(rangee.plan[0])
	for i in (rangee.n as Array).size():
		var numero := int(rangee.n[i])
		var l := lecture(model, titulaire(model, numero), id_style, numero, true)
		if l.is_empty():
			if pire > -INF: pire = -INF; indice = int(rangee.plan[i])
			continue
		total += float(l.ecart)
		n += 1
		if float(l.ecart) < pire: pire = float(l.ecart); indice = int(rangee.plan[i])
		for q: Dictionary in l.qualites:
			if not cumul.has(q.cle): cumul[q.cle] = []; ordre.append(q.cle)
			cumul[q.cle].append(float(q.ecart))
	if n == 0: return {"etat": "inconnu", "ecart": null, "qualites": [], "plan": indice}
	var moyenne := total / n
	var e := etat(moyenne)
	var qualites: Array = []
	for cle: String in ordre:
		var somme := 0.0
		for v: float in cumul[cle]: somme += v
		qualites.append({"cle": cle, "ecart": somme / cumul[cle].size()})
	# Les qualités qui disent l'état : les fortes d'un atout, les faibles d'un manque, la meilleure d'un « correct ».
	qualites.sort_custom(func(a: Dictionary, b: Dictionary): return a.ecart < b.ecart if e == "manque" else a.ecart > b.ecart)
	var gardees: Array = []
	for q: Dictionary in qualites:
		if gardees.is_empty() or (e == "atout" and q.ecart > 0.0) or (e == "manque" and q.ecart < 0.0): gardees.append(q)
		if gardees.size() == 2: break
	return {"etat": e, "ecart": moyenne, "qualites": gardees, "plan": indice}

## Lettre unique du XV titulaire dans un style (indice de Notation.LETTRES, -1 si inconnue). B = notre niveau habituel.
static func lettre_style(model: Dictionary, id_style: String) -> int:
	var total := 0.0
	var poids := 0.0
	for numero in range(1, 16):
		var l := lecture(model, titulaire(model, numero), id_style, numero, true)
		if l.is_empty(): continue
		var w := float(POIDS[id_style][FAMILLES[numero]])
		total += float(l.ecart) * w
		poids += w
	if poids <= 0.0: return -1
	return clampi(Notation.REFERENCE + roundi(total / poids * CRANS), 0, Notation.LETTRES.size() - 1)
