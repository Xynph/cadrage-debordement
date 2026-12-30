extends RefCounted
## Base des joueurs : la liste unique (notre effectif, les libres, les joueurs des autres clubs) et ses filtres. Rien
## n'est calculé ici que le moteur ne donne : nationalité, JIFF et blessure viennent de la lecture
## `base_joueurs` (model.baseJoueurs). Une seule note par joueur : celle que le staff connaît (la même que sur la
## fiche) ; un joueur jamais observé n'en a aucune (comme FM). Le potentiel n'existe que pour les nôtres et les observés.
const Notation = preload("res://ui/notation_staff.gd")
const G = preload("res://ui/game_skin.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Etoile = preload("res://ui/immersive08/etoile_suivi.gd")

const COMMANDE := "base_joueurs"
## « Pas encore de lecture » : toujours le même objet, pour que la liste gardée reste valable.
const SANS_FEUILLE := {}
## Pastilles de poste : [libellé, postes du jeu, indice dans Plan.POSTES (recherche du recruteur)].
const POSTES := [
	["Pilier", ["Pilier gauche", "Pilier droit"], 0], ["Talonneur", ["Talonneur"], 1], ["2e ligne", ["Deuxième ligne"], 3],
	["3e ligne", ["Troisième ligne"], 4], ["N° 8", ["Numéro 8"], 5], ["Mêlée", ["Demi de mêlée"], 6],
	["Ouverture", ["Demi d’ouverture"], 7], ["Centre", ["Centre"], 8], ["Ailier", ["Ailier"], 9], ["Arrière", ["Arrière"], 10]]
## Seuils « au moins » en indices de Notation.LETTRES (D, C, B-, B, B+, A-, A, S).
const NIVEAUX := [-1, 4, 7, 9, 10, 11, 12, 13, 16]
const POTENTIELS := [-1, 7, 10, 13, 16]
const AGE_MIN := 16
const AGE_MAX := 40
const SALAIRE_MAX := 20000
const PRIX_MAX := 2000000

static func filtres_vides() -> Dictionary:
	return {"q": "", "postes": [], "cote": "", "age_min": AGE_MIN, "age_max": AGE_MAX, "niveau": -1, "pot": -1, "salaire": SALAIRE_MAX,
		"prix": PRIX_MAX, "fin": "", "championnat": "", "nation": "", "suivis": false, "observes": false, "apte": false, "jiff": false}

static func filtres(app: Control) -> Dictionary:
	var etat: Dictionary = app.management_ui.market
	if not etat.get("base") is Dictionary: etat.base = filtres_vides()
	return etat.base

# ---------------------------------------------------------------- lecture du moteur

## Le moteur « comme FM » est là : il répond à `base_joueurs`.
static func moteur(app: Control) -> bool:
	return app.model.get("clubLife", {}).get("rechercheCiblee", {}).get("regles") is Dictionary

static func _instant(app: Control) -> String:
	var meta: Dictionary = app.model.get("meta", {})
	return "%s|%s|%d|%d" % [meta.get("season", ""), meta.get("calendarToday", ""), int(app.model.get("club", {}).get("id", -1)), (app.model.get("squad", []) as Array).size()]

## Lignes de `base_joueurs` gardées : la dernière lecture reste affichée pendant qu'on en redemande une.
static func feuille(app: Control) -> Dictionary:
	var recue: Variant = app.model.get("baseJoueurs")
	if recue is Dictionary: app.set_meta("base_joueurs", {"instant": _instant(app), "feuille": recue})
	var garde: Dictionary = app.get_meta("base_joueurs", {})
	if moteur(app) and garde.get("instant", "") != _instant(app): _demander(app)
	return garde.get("feuille", SANS_FEUILLE)

static func _demander(app: Control) -> void:
	var cle := _instant(app)
	if app.get_meta("base_joueurs_demande", "") == cle or app.waiting or not app._live().is_empty(): return
	app.set_meta("base_joueurs_demande", cle)
	app.call_deferred("_command", COMMANDE, {})

# ---------------------------------------------------------------- la liste

static func _nombre(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

## Noms pliés gardés : ils ne changent pas, et la liste se reconstruit à chaque réponse du moteur.
static var _plies: Dictionary = {}

static func plier(texte: String) -> String:
	var garde: Variant = _plies.get(texte)
	if garde != null: return garde
	var t := texte.to_lower()
	for paire: Array in [["é", "e"], ["è", "e"], ["ê", "e"], ["ë", "e"], ["à", "a"], ["â", "a"], ["á", "a"], ["ã", "a"], ["î", "i"], ["ï", "i"], ["í", "i"], ["ô", "o"], ["ö", "o"], ["ó", "o"], ["ù", "u"], ["û", "u"], ["ü", "u"], ["ú", "u"], ["ç", "c"], ["ñ", "n"], ["’", "'"]]:
		t = t.replace(paire[0], paire[1])
	if _plies.size() > 40000: _plies.clear()
	_plies[texte] = t
	return t

## Ce que `_entree` lit du modèle (l'estimation du staff comprise : notation_staff.gd). Une réponse du moteur garde les
## sections qu'elle ne change pas (engine_bridge.gd) : la liste de plusieurs milliers de joueurs ne se refait que si l'une d'elles change.
static func _lues(app: Control, lu: Dictionary) -> Array:
	return [app.model.get("squad"), app.model.get("market"), app.model.get("clubLife", {}).get("interclubMarket"), Notation.jugement(app.model), app.model.get("club"), app.model.get("meta", {}).get("niveauDivision"), lu]

## Toutes les entrées, mémorisées pour les sections du modèle et la lecture courantes.
static func entrees(app: Control) -> Array:
	var lu := feuille(app)
	var garde: Dictionary = app.get_meta("base_entrees", {})
	var lues := _lues(app, lu)
	if garde.has("lues") and range(lues.size()).all(func(i: int) -> bool: return is_same(garde.lues[i], lues[i])): return garde.liste
	var infos := {}
	var colonnes: Array = lu.get("colonnes", [])
	for ligne: Variant in lu.get("lignes", []):
		if not ligne is Array or (ligne as Array).size() < colonnes.size(): continue
		var d := {}
		for i in colonnes.size(): d[str(colonnes[i])] = ligne[i]
		infos[str(d.get("id", ""))] = d
	var clubs: Dictionary = lu.get("clubs", {})
	var liste: Array = []
	var vus := {}
	var sources := [[app.model.get("squad", []), true, false], [app.model.get("market", []), false, true],
		[app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", []), false, false]]
	for source: Array in sources:
		for p: Variant in source[0]:
			if not p is Dictionary: continue
			var id := str(p.get("playerId", p.get("id", "")))
			if id.is_empty() or vus.has(id): continue
			vus[id] = true
			liste.append(_entree(app, p, id, bool(source[1]), bool(source[2]), infos.get(id, {}), clubs))
	app.set_meta("base_entrees", {"lues": lues, "liste": liste})
	return liste

static func _entree(app: Control, p: Dictionary, id: String, notre: bool, libre: bool, info: Dictionary, clubs: Dictionary) -> Dictionary:
	# Jamais observé (la grande majorité des autres clubs) : aucune note, comme FM (décision de Léo, 17/12/2026).
	# Observé : l'estimation du staff (fourchette de la connaissance), la même lettre que partout ailleurs.
	var connaissance: Dictionary = p.get("knowledge", {}) if p.get("knowledge") is Dictionary else {}
	var observe: bool = str(connaissance.get("stage", "")) in ["observed", "deep"]
	var niveau := -1
	var pot := -1
	var niveau_note := {"bas": -1, "haut": -1}
	var pot_note := {"bas": -1, "haut": -1}
	if notre or observe:
		niveau_note = Notation.note_affichee(app.model, p, notre)
		niveau = int(niveau_note.bas)
		var resume := Notation.resume(app.model, p, notre)
		pot_note = resume.potentiel_note
		pot = int(resume.potentiel)
	var scouting: Dictionary = p.get("scouting", {}) if p.get("scouting") is Dictionary else {}
	var semaines := -1
	if scouting.get("pending", false):
		var job: Variant = scouting.get("job")
		semaines = int(job.get("remainingWeeks", 0)) if job is Dictionary and _nombre(job.get("remainingWeeks")) else 0
	var club_id := str(int(info.club)) if _nombre(info.get("club")) else ""
	if club_id.is_empty() and _nombre(p.get("clubId")): club_id = str(int(p.clubId))
	var club := str(app.model.get("club", {}).get("name", "")) if notre else "Libre" if libre else str(p.get("club", ""))
	var salaire: Variant = p.get("salary", p.get("sourceSalary"))
	var fin := G.contract_year(p.get("contractEnd")) if not libre else ""
	var nom := str(p.get("name", ""))
	return {"id": id, "p": p, "nom": nom, "cle": plier(nom + " " + club), "club": club, "pos": str(p.get("pos", "")),
		"age": int(p.get("age", 0)) if _nombre(p.get("age")) else 0, "niveau": niveau, "pot": pot, "niveau_note": niveau_note, "pot_note": pot_note,
		"salaire": int(salaire) if _nombre(salaire) else -1, "prix": -1 if notre else 0 if libre else int(p.get("fee", 0)),
		"fin": fin, "libre": libre, "notre": notre, "observe": observe, "semaines": semaines,
		"championnat": str(clubs.get(club_id, {}).get("championnat", "")) if clubs.get(club_id) is Dictionary else "",
		"nation": str(info.get("nation", p.get("nationality", ""))), "jiff": int(info.get("jiff", 0)) == 1 if _nombre(info.get("jiff")) else false,
		"blesse": float(info.get("blesse", p.get("injury", 0))) if _nombre(info.get("blesse", p.get("injury", 0))) else 0.0}

# ---------------------------------------------------------------- filtres et tri

static func passe(app: Control, e: Dictionary, f: Dictionary, suivis: Dictionary) -> bool:
	if not str(f.q).is_empty():
		for mot: String in plier(str(f.q)).split(" ", false):
			if not (e.cle as String).contains(mot): return false
	if not (f.postes as Array).is_empty():
		var trouve := false
		for i: int in f.postes:
			if e.pos in POSTES[i][1]: trouve = true
		if not trouve: return false
		# Conseil du recruteur : « Pilier droit » ne liste pas les gauchers.
		if not str(f.get("cote", "")).is_empty() and e.pos != str(f.cote): return false
	if (int(f.age_min) > AGE_MIN and int(e.age) < int(f.age_min)) or (int(f.age_max) < AGE_MAX and int(e.age) > int(f.age_max)): return false
	if int(f.niveau) >= 0 and int(e.niveau) < int(f.niveau): return false
	if int(f.pot) >= 0 and int(e.pot) < int(f.pot): return false
	if int(f.salaire) < SALAIRE_MAX and (int(e.salaire) < 0 or int(e.salaire) > int(f.salaire)): return false
	if int(f.prix) < PRIX_MAX and (int(e.prix) < 0 or int(e.prix) > int(f.prix)): return false
	if str(f.fin) == "libre":
		if not e.libre: return false
	elif not str(f.fin).is_empty() and str(e.fin) != str(f.fin): return false
	if not str(f.championnat).is_empty() and e.championnat != f.championnat: return false
	if not str(f.nation).is_empty() and e.nation != f.nation: return false
	if f.suivis and not suivis.has(e.id): return false
	if f.observes and not e.observe: return false
	if f.apte and float(e.blesse) > 0.0: return false
	if f.jiff and not e.jiff: return false
	return true

## Liste filtrée et triée. `tri` : nom, age, niveau, pot, salaire, prix ; `croissant`. À égalité : le nom.
static func liste(app: Control, f: Dictionary, tri: String, croissant: bool) -> Array:
	var suivis := {}
	for id: Variant in Etoile.ids(app): suivis[str(id)] = true
	for id: Variant in app.management_ui.shortlist: suivis[str(id)] = true
	return _triees(app, tri, croissant).filter(func(e: Dictionary): return passe(app, e, f, suivis))

## Les mêmes entrées, triées une fois par tri : filtrer (et taper dans la recherche) ne retrie pas les milliers de joueurs.
static func _triees(app: Control, tri: String, croissant: bool) -> Array:
	var source := entrees(app)
	var garde: Dictionary = app.get_meta("base_triees", {})
	var cle := tri + str(croissant)
	if garde.has("source") and is_same(garde.source, source) and garde.cle == cle: return garde.liste
	var out: Array = source.duplicate()
	var note := tri in ["niveau", "pot"]
	out.sort_custom(func(a: Dictionary, b: Dictionary):
		var x: Variant = a.cle if tri == "nom" else a[tri]
		var y: Variant = b.cle if tri == "nom" else b[tri]
		# Sans note (jamais observé) : toujours en fin de liste, entre eux par nom, dans les deux sens.
		if note and (int(x) < 0) != (int(y) < 0): return int(y) < 0
		if x != y: return (x < y) if croissant else (x > y)
		return a.cle < b.cle)
	app.set_meta("base_triees", {"source": source, "cle": cle, "liste": out})
	return out

## Puces des filtres actifs : [[libellé, clés à remettre, valeur retirée]].
static func puces(f: Dictionary, lu: Dictionary) -> Array:
	var out: Array = []
	var vide := filtres_vides()
	for i: int in f.postes: out.append([str(f.cote) if not str(f.get("cote", "")).is_empty() else str(POSTES[i][0]), "postes", i])
	if f.age_min > AGE_MIN and f.age_max < AGE_MAX: out.append(["%d à %d ans" % [f.age_min, f.age_max], "age", null])
	elif f.age_max < AGE_MAX: out.append(["%d ans et moins" % f.age_max, "age", null])
	elif f.age_min > AGE_MIN: out.append(["%d ans et plus" % f.age_min, "age", null])
	if f.niveau >= 0: out.append(["Niveau %s et plus" % Notation.texte_lettre(int(f.niveau)).trim_suffix("-" if int(f.niveau) in [4, 7, 16] else ""), "niveau", null])
	if f.pot >= 0: out.append(["Potentiel %s et plus" % Notation.texte_lettre(int(f.pot)).trim_suffix("-" if int(f.pot) in [7, 16] else ""), "pot", null])
	if f.salaire < SALAIRE_MAX: out.append(["Salaire ≤ %s" % G.euros(f.salaire), "salaire", null])
	if f.prix < PRIX_MAX: out.append(["Indemnité ≤ %s" % G.euros(f.prix) if f.prix > 0 else "Sans indemnité", "prix", null])
	if not str(f.fin).is_empty(): out.append(["Déjà libre" if f.fin == "libre" else "Fin %s" % f.fin, "fin", null])
	if not str(f.championnat).is_empty(): out.append([str(lu.get("championnats", {}).get(f.championnat, f.championnat)), "championnat", null])
	if not str(f.nation).is_empty(): out.append([str(lu.get("nations", {}).get(f.nation, f.nation)), "nation", null])
	for cle: Array in [["suivis", "Suivis"], ["observes", "Observés"], ["apte", "Sans blessure"], ["jiff", "JIFF"]]:
		if f[cle[0]] != vide[cle[0]]: out.append([cle[1], cle[0], null])
	return out

static func retirer(f: Dictionary, cle: String, valeur: Variant) -> void:
	var vide := filtres_vides()
	if cle == "postes":
		(f.postes as Array).erase(valeur)
		f.cote = ""
	elif cle == "age":
		f.age_min = vide.age_min
		f.age_max = vide.age_max
	else: f[cle] = vide[cle]
