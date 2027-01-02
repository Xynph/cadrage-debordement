extends RefCounted
## Revue de presse, morceau « nos joueurs » (30/12/2026) : ce que les rencontres du club ont de particulier (marqueurs, homme du match,
## débuts d'un jeune, série, derby, adieux…) et le sujet retenu pour chaque article, sans interface (testable seul).
## Tout se lit dans le modèle : notes de match (`clubLife.matchNotes`), mémoire des joueurs (`clubLife.memoireJoueurs`), courriers
## d'adieux, calendrier, résultats. Un fait qui ne s'y lit pas n'est pas écrit.
## Variété : les rencontres de la saison sont relues dans l'ordre ; un sujet ne sert jamais deux matchs de suite, un joueur mis en titre
## laisse la place aux autres, et une tournure ne revient qu'une fois toutes les autres servies (`usages`). Même partie = même texte.

const T = preload("res://ui/immersive08/revue_de_presse_textes.gd")
const A = preload("res://ui/immersive08/dans_le_monde_actus.gd")

## Poids d'un sujet : le rare passe devant l'ordinaire. « simple » (le résultat seul) reste possible : on ne force pas un héros.
const POIDS := {"adieux": 14.0, "premier_essai": 12.0, "debut": 10.0, "titulaire": 8.0, "derby": 9.0, "triple": 9.0, "fin_serie_noire": 8.5, "premiere_victoire": 8.5,
	"serie_marqueur": 6.0, "jalon_essais": 6.5, "recrue": 6.0, "retour": 6.0, "revanche": 6.0, "etanche": 6.0, "record_points": 6.0, "serie_d": 6.0,
	"tribune": 5.5, "serie_v": 5.5, "double": 5.5, "homme": 5.0, "invaincu": 5.0, "buteur": 5.0, "plaqueur": 4.5, "percees": 4.5, "simple": 4.0}

static func _n(v: Variant) -> int:
	return roundi(float(v)) if v is int or v is float else 0

static func _dico(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}

static func _liste(v: Variant) -> Array:
	return v if v is Array else []

## Nom de famille (mots en capitales du nom du jeu : « Tom VAN DYKE » → « VAN DYKE »), le nom entier s'il n'y en a pas.
static func _famille(nom: String) -> String:
	var mots: Array[String] = []
	for mot: String in nom.split(" ", false):
		if mot.length() > 1 and mot == mot.to_upper() and mot != mot.to_lower(): mots.append(mot)
	return " ".join(mots) if not mots.is_empty() else nom

## Identités connues : {id: {id, nom, court}}. Deux joueurs du même nom de famille gardent leur prénom.
static func _identites(c: Dictionary, lisible: Callable) -> Dictionary:
	var bruts := {}
	for f: Variant in _liste(_dico(_dico(c.model.get("clubLife")).get("memoireJoueurs")).get("fiches")):
		if f is Array and (f as Array).size() >= 2 and str(f[1]) != "": bruts[str(f[0])] = str(f[1])
	for p: Variant in _liste(c.model.get("squad")):
		if p is Dictionary and str(p.get("name", "")) != "": bruts[str(p.get("id"))] = str(p.name)
	var compte := {}
	for id: String in bruts: compte[_famille(bruts[id])] = int(compte.get(_famille(bruts[id]), 0)) + 1
	var out := {}
	for id: String in bruts:
		var nom: String = lisible.call(bruts[id])
		out[id] = {"id": id, "nom": nom, "court": lisible.call(_famille(bruts[id])) if int(compte[_famille(bruts[id])]) == 1 else nom}
	return out

## Rencontres officielles du club cette saison, de la plus ancienne à la plus récente.
static func rencontres(c: Dictionary) -> Array:
	var saison := _n(_dico(c.model.get("meta")).get("season", 0))
	var out: Array = []
	for r: Variant in _liste(c.model.get("history")):
		if not r is Dictionary or _liste(r.get("pair")).size() != 2 or _liste(r.get("score")).size() != 2 or str(r.get("date", "")).length() < 10: continue
		if r.has("season") and saison > 0 and _n(r.season) != saison: continue
		if str(r.get("competitionId", "")) == "amical": continue
		if A._cle_id(r.pair[0]) == c.nous or A._cle_id(r.pair[1]) == c.nous: out.append(r)
	out.sort_custom(func(x, y): return str(x.date) < str(y.date) or (str(x.date) == str(y.date) and str(x.get("fixtureId", "")) < str(y.get("fixtureId", ""))))
	return out

## La ligne de notes d'un joueur est-elle celle de cette rencontre (adversaire, compétition, score, semaine) ?
static func _ligne_du_match(h: Dictionary, r: Dictionary, k: int) -> bool:
	if A._cle_id(h.get("adversaireId")) != A._cle_id(r.pair[1 - k]) or str(h.get("competitionId", "")) != str(r.get("competitionId", "")): return false
	if absi(_n(h.get("semaine")) - _n(r.get("week"))) > 1: return false
	return h.get("scorePour") != null and _n(h.scorePour) == _n(r.score[k]) and _n(h.get("scoreContre")) == _n(r.score[1 - k])

## Prestations de nos joueurs par rencontre : {fixtureId: [{id, nom, court, essais, points, pied, plaquages, metres, minutes, homme, rang…}]}.
## `rang` : numéro de ce match parmi ceux du joueur au club cette saison ; `avant` : ses essais avant ce match ; `serie` : matchs de
## suite (les siens) avec un essai, celui-ci compris ; `absence` : semaines d'absence s'il revient de blessure ce jour-là.
static func _prestations(c: Dictionary, matchs: Array, noms: Dictionary) -> Dictionary:
	var out := {}
	for r: Dictionary in matchs: out[str(r.get("fixtureId", ""))] = []
	var vie := _dico(c.model.get("clubLife"))
	var retours := {}
	var saison := _n(_dico(c.model.get("meta")).get("season", 0))
	for f: Variant in _liste(_dico(vie.get("memoireJoueurs")).get("faits")):
		if f is Array and (f as Array).size() >= 5 and _n(f[1]) == 2 and _n(f[2]) == saison and f[4] != null:
			if not retours.has(str(f[0])): retours[str(f[0])] = []
			retours[str(f[0])].append([_n(f[3]), _n(f[4])])
	var joueurs := _dico(_dico(vie.get("matchNotes")).get("joueurs"))
	for id: Variant in joueurs:
		if not noms.has(str(id)): continue
		var fiche := _dico(joueurs[id])
		var lignes := _liste(fiche.get("historique")).duplicate()
		lignes.reverse()  # du plus ancien au plus récent
		var ancien := false
		for s: Variant in _liste(fiche.get("saisons")):
			if s is Dictionary and A._cle_id(s.get("clubId")) == c.nous: ancien = true
		var rang := 0
		var avant := 0
		var serie := 0
		var semaine_avant := -1
		for h: Variant in lignes:
			if not h is Dictionary or _n(h.get("minutes")) <= 0: continue
			rang += 1
			var essais := _n(h.get("essais"))
			serie = serie + 1 if essais > 0 else 0
			var absence := 0
			for x: Array in retours.get(str(id), []):
				if x[0] <= _n(h.get("semaine")) and x[0] > semaine_avant: absence = maxi(absence, x[1])
			for r: Dictionary in matchs:
				var k := 0 if A._cle_id(r.pair[0]) == c.nous else 1
				if not _ligne_du_match(h, r, k): continue
				var p: Dictionary = noms[str(id)].duplicate()
				p.merge({"essais": essais, "points": _n(h.get("points")), "pied": maxi(0, _n(h.get("points")) - 5 * essais), "plaquages": _n(h.get("plaquages")),
					"metres": _n(h.get("metres")), "minutes": _n(h.get("minutes")), "homme": bool(h.get("hommeDuMatch", false)), "franchissements": _n(h.get("franchissements")),
					"battus": _n(h.get("defenseursBattus")), "ballons": _n(h.get("recuperations")), "rang": rang, "avant": avant, "serie": serie, "absence": absence, "ancien": ancien})
				out[str(r.get("fixtureId", ""))].append(p)
				break
			avant += essais
			semaine_avant = _n(h.get("semaine"))
	for cle: String in out:
		(out[cle] as Array).sort_custom(func(x, y): return int(x.essais) > int(y.essais) or (int(x.essais) == int(y.essais) and str(x.nom) < str(y.nom)))
	return out

## Le meilleur d'une liste selon une mesure (égalité : ordre alphabétique), {} sous le seuil.
static func _meilleur(liste: Array, mesure: String, seuil: int) -> Dictionary:
	var out := {}
	for p: Dictionary in liste:
		if int(p[mesure]) >= seuil and (out.is_empty() or int(p[mesure]) > int(out[mesure])): out = p
	return out

static func _joueur_du(liste: Array, id: String) -> Dictionary:
	for p: Dictionary in liste:
		if str(p.id) == id: return p
	return {}

## Faits d'une rencontre : [{sujet, joueur, n…}], tous vérifiables.
static func _faits(c: Dictionary, matchs: Array, i: int, liste: Array, noms: Dictionary) -> Array:
	var r: Dictionary = matchs[i]
	var k := 0 if A._cle_id(r.pair[0]) == c.nous else 1
	var sf := _n(r.score[k])
	var sa := _n(r.score[1 - k])
	var essais := _liste(r.get("tries"))
	var saison := _n(_dico(c.model.get("meta")).get("season", 0))
	var vie := _dico(c.model.get("clubLife"))
	var memoire := _dico(vie.get("memoireJoueurs"))
	var out: Array = []
	# --- Joueurs
	# Adieux d'un cadre : lus dans les Légendes du club (la lettre, elle, quitte la boîte au bout de deux semaines).
	for scene: Variant in _liste(_dico(c.model.get("legendesClub")).get("scenes")):
		var fin := _dico(_dico(scene).get("match"))
		if fin.is_empty() or k != 0 or bool(r.get("neutral", false)) or _n(fin.get("pour")) != sf or _n(fin.get("contre")) != sa: continue
		if A._cle_id(_dico(fin.get("adversaire")).get("id")) != A._cle_id(r.pair[1]): continue
		var p := _joueur_du(liste, str(_dico(scene.get("joueur")).get("id", "")))
		if not p.is_empty(): out.append({"sujet": "adieux", "joueur": p})
	var debuts := {}
	for d: Variant in _liste(memoire.get("debuts")):
		if not d is Array or (d as Array).size() < 8 or _n(d[2]) != saison or absi(_n(d[3]) - _n(r.get("week"))) > 1: continue
		if A._cle_id(d[7]) != A._cle_id(r.pair[1 - k]) or _n(d[5]) != sf or _n(d[6]) != sa or not noms.has(str(d[0])): continue
		var fiche: Dictionary = _joueur_du(liste, str(d[0]))
		if not debuts.has(str(d[0])): debuts[str(d[0])] = {"moments": [], "joueur": fiche if not fiche.is_empty() else noms[str(d[0])]}
		debuts[str(d[0])].moments.append(_n(d[1]))
	for id: String in debuts:
		var x: Dictionary = debuts[id]
		# Une convocation sans entrée en jeu n'est pas un premier match ; un remplaçant déjà vu en jeu fête sa première titularisation.
		var premier_match: bool = int(x.joueur.rang) == 1 if x.joueur.has("rang") else (1 in x.moments and 2 in x.moments)
		if 3 in x.moments: out.append({"sujet": "premier_essai", "joueur": x.joueur})
		if premier_match: out.append({"sujet": "debut", "joueur": x.joueur})
		elif 2 in x.moments and x.joueur.has("rang"): out.append({"sujet": "titulaire", "joueur": x.joueur})
	for m: Variant in _liste(memoire.get("mouvements")):
		if not m is Array or (m as Array).size() < 7 or _n(m[0]) != saison or _n(m[1]) != 1 or not str(m[6]) in ["transfert", "libre"]: continue
		var p := _joueur_du(liste, str(m[2]))
		if not p.is_empty() and int(p.rang) == 1 and not bool(p.ancien): out.append({"sujet": "recrue", "joueur": p})
	var marqueur := _meilleur(liste, "essais", 2)
	if not marqueur.is_empty(): out.append({"sujet": "triple" if int(marqueur.essais) >= 3 else "double", "joueur": marqueur, "n": int(marqueur.essais)})
	for p: Dictionary in liste:
		if bool(p.homme): out.append({"sujet": "homme", "joueur": p})
		if int(p.serie) >= 3: out.append({"sujet": "serie_marqueur", "joueur": p, "n": int(p.serie)})
		for palier: int in [20, 15, 10, 5]:
			if int(p.avant) < palier and int(p.avant) + int(p.essais) >= palier:
				out.append({"sujet": "jalon_essais", "joueur": p, "n": int(p.avant) + int(p.essais)})
				break
		if int(p.absence) >= 6: out.append({"sujet": "retour", "joueur": p, "n": int(p.absence)})
	for x: Array in [["buteur", "pied", 11], ["plaqueur", "plaquages", 14], ["percees", "metres", 90]]:
		var p := _meilleur(liste, x[1], x[2])
		if not p.is_empty(): out.append({"sujet": x[0], "joueur": p, "n": int(p[x[1]])})
	# --- Équipe
	for e: Variant in _liste(c.model.get("calendar")):
		if e is Dictionary and str(e.get("id", "")) == str(r.get("fixtureId", "?")) and bool(e.get("derby", false)): out.append({"sujet": "derby"})
	var issues: Array[String] = []
	var domicile := 0
	var domicile_perdu := false
	var foule := -1
	var foules := 0
	var record := -1
	var perdu_contre := false
	for j in range(0, i + 1):
		var q: Dictionary = matchs[j]
		var kq := 0 if A._cle_id(q.pair[0]) == c.nous else 1
		var a := _n(q.score[kq])
		var b := _n(q.score[1 - kq])
		issues.append("v" if a > b else ("n" if a == b else "d"))
		var maison: bool = kq == 0 and not bool(q.get("neutral", false))
		if maison:
			domicile += 1
			if a < b: domicile_perdu = true
		if j == i: break
		record = maxi(record, a)
		if maison and q.get("affluence") != null:
			foules += 1
			foule = maxi(foule, _n(q.affluence))
		if A._cle_id(q.pair[1 - kq]) == A._cle_id(r.pair[1 - k]): perdu_contre = a < b
	var issue: String = issues[i]
	var v := 0
	while v <= i and issues[i - v] == "v": v += 1
	var d := 0
	while d <= i and issues[i - d] == "d": d += 1
	if v >= 3: out.append({"sujet": "serie_v", "n": v})
	if d >= 3: out.append({"sujet": "serie_d", "n": d})
	if issue == "v":
		var noires := 0
		while noires < i and issues[i - 1 - noires] == "d": noires += 1
		if i >= 2 and issues.count("v") == 1: out.append({"sujet": "premiere_victoire", "n": i})
		elif noires >= 3: out.append({"sujet": "fin_serie_noire", "n": noires})
		if perdu_contre: out.append({"sujet": "revanche"})
		if essais.size() == 2 and _n(essais[1 - k]) == 0: out.append({"sujet": "etanche"})
		if i >= 5 and sf > record: out.append({"sujet": "record_points"})
		if k == 0 and not bool(r.get("neutral", false)) and domicile >= 4 and not domicile_perdu: out.append({"sujet": "invaincu", "n": domicile})
	if k == 0 and not bool(r.get("neutral", false)) and foules >= 3 and r.get("affluence") != null and _n(r.affluence) > foule: out.append({"sujet": "tribune", "n": _n(r.affluence)})
	return out

static func _issue(c: Dictionary, r: Dictionary) -> String:
	var k := 0 if A._cle_id(r.pair[0]) == c.nous else 1
	return "v" if _n(r.score[k]) > _n(r.score[1 - k]) else ("n" if _n(r.score[k]) == _n(r.score[1 - k]) else "d")

## Banque d'un sujet pour une issue (« v », « d », « n »), repli sur « x » (toutes issues) ; vide : le sujet ne fait pas de titre.
static func banque(table: Dictionary, sujet: String, issue: String) -> Array:
	var t: Dictionary = table.get(sujet, {})
	return t.get(issue, t.get("x", []))

## Sujet de chaque article de match du club : {fixtureId: {sujet, fait, second, issue, joueurs}}, dans l'ordre de la saison.
static func sujets(c: Dictionary, lisible: Callable) -> Array:
	var matchs := rencontres(c)
	var noms := _identites(c, lisible)
	var prestations := _prestations(c, matchs, noms)
	var out: Array = []
	var dernier := {}      # sujet → rang du dernier match où il a fait le titre
	var dernier_second := {}
	var emplois := {}
	var vedettes := {}     # joueur → rang du dernier match où il a fait le titre
	for i in matchs.size():
		var r: Dictionary = matchs[i]
		var fid := str(r.get("fixtureId", ""))
		var issue := _issue(c, r)
		var liste: Array = prestations.get(fid, [])
		var faits := _faits(c, matchs, i, liste, noms)
		var choix := {}
		var meilleur := -99.0
		for f: Dictionary in faits + [{"sujet": "simple"}]:
			var s: String = f.sujet
			if s != "simple" and banque(T.TITRES, s, issue).is_empty(): continue
			var note: float = POIDS[s]
			var ecart: int = i - int(dernier.get(s, -99))
			if ecart == 1: note -= 6.0
			elif ecart <= 4: note -= 5.0 - ecart
			if f.has("joueur"):
				var ecart_j: int = i - int(vedettes.get(str(f.joueur.id), -99))
				if ecart_j <= 3: note -= 5.0 - ecart_j
			# Un sujet déjà beaucoup servi cette saison laisse sa chance aux autres.
			note -= 0.7 * int(emplois.get(s, 0))
			note += float(A.graine("sujet:" + fid + ":" + s) % 100) / 100.0
			if note > meilleur:
				meilleur = note
				choix = f
		dernier[choix.sujet] = i
		emplois[choix.sujet] = int(emplois.get(choix.sujet, 0)) + 1
		if choix.has("joueur"): vedettes[str(choix.joueur.id)] = i
		# Un second fait dans le corps, d'un autre sujet et d'un autre joueur, qui tourne lui aussi.
		var second := {}
		meilleur = -99.0
		for f: Dictionary in faits:
			var s2: String = f.sujet
			if s2 == choix.sujet or banque(T.SECONDS, s2, issue).is_empty(): continue
			if f.has("joueur") and choix.has("joueur") and str(f.joueur.id) == str(choix.joueur.id): continue
			if s2 in ["serie_v", "fin_serie_noire", "premiere_victoire", "serie_d"] and choix.sujet in ["serie_v", "fin_serie_noire", "premiere_victoire", "serie_d"]: continue
			var note2: float = POIDS[s2] + float(A.graine("second:" + fid + ":" + s2) % 100) / 100.0
			var ecart2: int = i - int(dernier_second.get(s2, -99))
			if ecart2 <= 4: note2 -= 6.0 - ecart2
			if note2 > meilleur:
				meilleur = note2
				second = f
		if not second.is_empty(): dernier_second[second.sujet] = i
		out.append({"r": r, "issue": issue, "fait": choix, "second": second, "liste": liste, "rang": i})
	return out

## Le capitaine du club s'il a joué cette rencontre : prestation, {} sinon. Le modèle ne dit que le capitaine du jour : réservé à la
## dernière rencontre du club.
static func capitaine(c: Dictionary, liste: Array) -> Dictionary:
	var vie := _dico(c.model.get("clubLife"))
	var id: Variant = _dico(vie.get("consignesCapitaine")).get("capitaine")
	if id == null: id = _dico(_dico(_dico(vie.get("memoireClub")).get("courant")).get("capitaine")).get("id")
	return _joueur_du(liste, str(id)) if id != null else {}

## « Forbes (2), Sutcliffe et Booth » : [liste, nombre d'essais connus, nombre de marqueurs].
static func marqueurs(liste: Array) -> Array:
	var noms: Array[String] = []
	var total := 0
	for p: Dictionary in liste:
		if int(p.essais) <= 0: continue
		total += int(p.essais)
		noms.append(str(p.nom) + (" (%d)" % int(p.essais) if int(p.essais) > 1 else ""))
	return [enumerer(noms), total, noms.size()]

static func enumerer(noms: Array) -> String:
	if noms.size() <= 1: return str(noms[0]) if noms.size() == 1 else ""
	return ", ".join(noms.slice(0, noms.size() - 1)) + " et " + str(noms[-1])

## Ce qu'un joueur a fait d'autre que marquer (les marqueurs ont déjà leur phrase) : « 12 plaquages et 84 mètres ballon en main », sans le
## chiffre déjà cité ; vide si rien de notable.
static func prestation(p: Dictionary, sauf: String = "") -> String:
	var morceaux: Array[String] = []
	if sauf != "pied" and int(p.get("pied", 0)) >= 5: morceaux.append("%d points au pied" % int(p.pied))
	if sauf != "plaquages" and int(p.get("plaquages", 0)) >= 8: morceaux.append("%d plaquages" % int(p.plaquages))
	if sauf != "metres" and int(p.get("metres", 0)) >= 40: morceaux.append("%d mètres ballon en main" % int(p.metres))
	if int(p.get("franchissements", 0)) >= 2: morceaux.append("%d franchissements" % int(p.franchissements))
	if int(p.get("battus", 0)) >= 4: morceaux.append("%d défenseurs battus" % int(p.battus))
	if int(p.get("ballons", 0)) >= 2: morceaux.append("%d ballons récupérés" % int(p.ballons))
	return enumerer(morceaux.slice(0, 3))
