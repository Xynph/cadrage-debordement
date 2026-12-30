extends RefCounted
## Revue de presse (onglet de Compétitions, décision de Léo du 30/11/2026, remplace l'écran Presse) : le numéro de la
## semaine et les archives de la saison, sans interface (testable seul).
## Sources, toutes du moteur et en lecture seule : celles de « Dans le monde » (dans_le_monde_actus.gd : résultats, classements,
## affiches, transferts, blessures, journalistes des médias de la région du club) et le journal de la presse du club
## (`clubLife.press` : indisponibilités du club, annuaire des journalistes, quatre jauges). Aucun article n'agit sur le jeu :
## le texte est composé ici à partir des faits ; ni effet, ni tonalité, ni relation n'est rattaché à un article.
## Un article : titre (celui de « Dans le monde »), rubrique, date, signature, image de la banque, chapeau, corps, citation.

const A = preload("res://ui/immersive08/dans_le_monde_actus.gd")
const J = preload("res://ui/immersive08/revue_de_presse_joueurs.gd")
const T = preload("res://ui/immersive08/revue_de_presse_textes.gd")

const JOURS := ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]
const JOURS_LONGS := ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const MOIS_LONGS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]

## Articles de la une, de la colonne du terrain, du bas de page et brèves.
const BAS := 2
const BREVES := 3
const SEMAINES_PAR_PAGE := 4
const PAR_SEMAINE := 3

const RUBRIQUES := {
	"victoire-large": "Match", "victoire-serree": "Match", "defaite-lourde": "Match", "defaite-courte": "Match", "essai": "Match",
	"melee": "Terrain", "touche": "Terrain", "penalite": "Terrain", "plaquage": "Terrain", "ballon-porte": "Terrain",
	"supporters": "Le club", "stade": "Affiche", "presse": "Classement", "transfert": "Mercato", "blessure": "Infirmerie",
	"entrainement": "Coulisses",
}

# ---- Dates ------------------------------------------------------------------------------------------------------------

static func _unix(d: String) -> int:
	if d.length() < 10: return 0
	return int(Time.get_unix_time_from_datetime_string(d.substr(0, 10) + "T12:00:00"))

## « ven. 18 sept. » ; vide si la date manque.
static func date_courte(d: String) -> String:
	var t := _unix(d)
	if t <= 0: return ""
	var x := Time.get_date_dict_from_unix_time(t)
	var jour := int(x.day)
	return "%s %s %s" % [JOURS[int(x.weekday)], "1er" if jour == 1 else str(jour), MOIS[int(x.month) - 1]]

## « Samedi 19 septembre 2026 ».
static func date_longue(d: String) -> String:
	var t := _unix(d)
	if t <= 0: return ""
	var x := Time.get_date_dict_from_unix_time(t)
	var jour := int(x.day)
	return "%s %s %s %d" % [str(JOURS_LONGS[int(x.weekday)]).capitalize(), "1er" if jour == 1 else str(jour), MOIS_LONGS[int(x.month) - 1], int(x.year)]

static func _ordinal(n: int) -> String:
	return "1re" if n == 1 else "%de" % n

static func _pluriel(n: int, un: String, plusieurs: String) -> String:
	return "%d %s" % [n, un if absi(n) <= 1 else plusieurs]

static func _entier(v: Variant) -> int:
	return int(A._n(v))

## Indice de la semaine (lundi à dimanche) d'une date, pour regrouper les rencontres d'une même journée.
static func _semaine_de(d: String) -> int:
	return int(floor((_unix(d) / 86400.0 + 3.0) / 7.0))

# ---- Contexte ---------------------------------------------------------------------------------------------------------

## Dernier rapport de match du club (`decisions.report`), vide s'il manque ou s'il est incomplet.
static func _rapport(model: Dictionary) -> Dictionary:
	var d: Variant = model.get("decisions")
	var rep: Variant = d.get("report") if d is Dictionary else null
	if not rep is Dictionary or not rep.get("pair") is Array or not rep.get("score") is Array or (rep.pair as Array).size() != 2 or (rep.score as Array).size() != 2: return {}
	return rep

## Minute de mi-temps du moteur (`analyse.miTemps` du rapport), -1 si elle n'est pas connue.
static func _mi_temps_rapport(rep: Dictionary) -> int:
	var an: Variant = rep.get("analyse")
	if not an is Dictionary: return -1
	var mt: Variant = an.get("miTemps")
	return roundi(float(mt)) if (mt is int or mt is float) and float(mt) > 0.0 else -1

## Essais du rapport au format de l'historique : [minute, côté, origine, zone, joueur].
static func _essais_rapport(rep: Dictionary) -> Array:
	var out: Array = []
	var liste: Variant = rep.get("essais")
	if not liste is Array: return out
	for x: Variant in liste:
		if not x is Dictionary: continue
		out.append([_entier(x.get("minute")), clampi(_entier(x.get("side")), 0, 1), str(x.get("origin", "j")), _entier(x.get("zone")), x.get("id")])
	return out

static func _cles_essais(liste: Array) -> Array:
	var out: Array = []
	for e: Variant in liste:
		if e is Array and (e as Array).size() >= 2: out.append("%d:%d" % [_entier(e[0]), _entier(e[1])])
	out.sort()
	return out

## Le rapport est-il celui de cette rencontre de l'historique (mêmes clubs, même score, mêmes essais) ?
static func _meme_rencontre(rep: Dictionary, r: Dictionary) -> bool:
	if A._cle_id(rep.pair[0]) != A._cle_id(r.pair[0]) or A._cle_id(rep.pair[1]) != A._cle_id(r.pair[1]): return false
	if _entier(rep.score[0]) != _entier(r.score[0]) or _entier(rep.score[1]) != _entier(r.score[1]): return false
	return _cles_essais(_essais_rapport(rep)) == _cles_essais(r.get("essais", []) if r.get("essais") is Array else [])

## Le match du club joué mais pas encore archivé (le soir d'un match, avant la clôture de la journée : l'historique et le classement ne
## le contiennent pas encore, mais le rapport du match et le calendrier du club oui) : une rencontre au format de l'historique,
## marquée `provisoire`, ou vide. Elle est retrouvée dans le calendrier du club (même affiche, pas dans l'historique, date passée).
static func _resultat_provisoire(model: Dictionary) -> Dictionary:
	var rep := _rapport(model)
	var cal: Variant = model.get("calendar")
	if rep.is_empty() or not cal is Array: return {}
	var joues := {}
	for r: Variant in model.get("history", []):
		if r is Dictionary: joues[str(r.get("fixtureId", ""))] = true
	var aujourdhui := A._aujourdhui(model)
	var choisi := {}
	for e: Variant in cal:
		if not e is Dictionary or joues.has(str(e.get("id", ""))) or str(e.get("date", "")).length() < 10: continue
		var dom: Variant = e.get("home")
		var ext: Variant = e.get("away")
		if not dom is Dictionary or not ext is Dictionary: continue
		if A._cle_id(dom.get("id")) != A._cle_id(rep.pair[0]) or A._cle_id(ext.get("id")) != A._cle_id(rep.pair[1]): continue
		if aujourdhui.length() >= 10 and str(e.date) > aujourdhui: continue
		if e.get("score") is Array and (e.score as Array).size() == 2 and (_entier(e.score[0]) != _entier(rep.score[0]) or _entier(e.score[1]) != _entier(rep.score[1])): continue
		if choisi.is_empty() or str(e.date) >= str(choisi.date): choisi = e
	if choisi.is_empty(): return {}
	var essais := _essais_rapport(rep)
	var tries: Array = [0, 0]
	for e: Array in essais: tries[int(e[1])] += 1
	var meteo: Variant = rep.get("weather")
	return {"pair": [rep.pair[0], rep.pair[1]], "score": [rep.score[0], rep.score[1]], "tries": tries, "essais": essais, "fixtureId": str(choisi.id),
		"competitionId": str(choisi.get("competitionId", choisi.get("leagueId", ""))), "leagueId": str(choisi.get("leagueId", choisi.get("competitionId", ""))),
		"season": _entier(model.get("meta", {}).get("season", 1)), "week": _entier(choisi.get("week")), "round": _entier(choisi.get("competitionRound")),
		"date": str(choisi.date), "phase": str(choisi.get("phase", "league")), "neutral": bool(choisi.get("neutral", false)), "poolId": null,
		"affluence": rep.get("affluence"), "weather": meteo if meteo is String else "", "stats": rep.get("stats") if rep.get("stats") is Array else [],
		"provisoire": true}

## Le modèle tel que le joueur le vit : l'historique reçoit le match du club joué mais pas encore archivé, pour que la une, l'article et
## la prochaine affiche parlent du dernier match réellement joué.
static func _effectif(model: Dictionary) -> Dictionary:
	var prov := _resultat_provisoire(model)
	if prov.is_empty(): return model
	var out := model.duplicate(false)
	var historique: Array = (model.get("history", []) as Array).duplicate() if model.get("history") is Array else []
	historique.append(prov)
	out["history"] = historique
	return out

static func _contexte(model_brut: Dictionary) -> Dictionary:
	var model := _effectif(model_brut)
	var club: Dictionary = model.get("club", {}) if model.get("club") is Dictionary else {}
	var lid := str(model.get("meta", {}).get("leagueId", ""))
	# Résultats de la compétition du club (phase régulière), du plus ancien au plus récent : base du classement à une date.
	var resultats: Array = []
	for r: Variant in model.get("history", []):
		if not r is Dictionary or not r.get("pair") is Array or not r.get("score") is Array or (r.pair as Array).size() < 2 or (r.score as Array).size() < 2: continue
		if str(r.get("leagueId", r.get("competitionId", ""))) != lid or str(r.get("date", "")).length() < 10: continue
		if str(r.get("phase", "league")) != "league": continue
		resultats.append(r)
	resultats.sort_custom(func(x, y): return str(x.date) < str(y.date) or (str(x.date) == str(y.date) and str(x.get("fixtureId", "")) < str(y.get("fixtureId", ""))))
	var derniers := {}
	for r: Dictionary in resultats:
		for k in 2: derniers[A._cle_id(r.pair[k])] = str(r.get("fixtureId", "?"))
	# Rencontres jouées (toutes compétitions), clubs dont le classement affiché ne contient pas encore le dernier match, mi-temps connues.
	var joues := {}
	var provisoires := {}
	var mi_temps := {}
	var rapport := _rapport(model)
	for r: Variant in model.get("history", []):
		if not r is Dictionary: continue
		joues[str(r.get("fixtureId", ""))] = true
		if r.get("pair") is Array and (r.pair as Array).size() == 2 and bool(r.get("provisoire", false)):
			for k in 2: provisoires[A._cle_id(r.pair[k])] = true
		if not rapport.is_empty() and r.get("pair") is Array and (r.pair as Array).size() == 2 and r.get("score") is Array and (r.score as Array).size() == 2 and _mi_temps_rapport(rapport) > 0 and _meme_rencontre(rapport, r):
			mi_temps[str(r.get("fixtureId", ""))] = _mi_temps_rapport(rapport)
	return {"model": model, "lid": lid, "nous": A._cle_id(club.get("id", "-")),
		"ligs": A.ligues(model), "clubs": A.index_clubs(model), "aujourdhui": A._aujourdhui(model), "compteurs": {},
		"resultats": resultats, "derniers": derniers, "cache_classement": {}, "fiable": null, "regle": [], "criteres": [], "jeux": [],
		"joues": joues, "provisoires": provisoires, "mi_temps": mi_temps, "decalage": 0, "exclus": [], "nos": null}

## Le classement affiché contient-il tous les matchs de ce club ? Non le soir d'un match : le sien n'y est qu'à la clôture de la journée.
static func _a_jour(c: Dictionary, id: Variant) -> bool:
	return not (c.provisoires as Dictionary).has(A._cle_id(id))

static func _ligne(c: Dictionary, lid: String, id: Variant) -> Dictionary:
	for l: Dictionary in c.ligs:
		if l.id != lid: continue
		var rang := 0
		for x: Dictionary in l.rows:
			rang += 1
			if A._cle_id(x.get("id")) == A._cle_id(id):
				var out := x.duplicate()
				# Rang du moteur (le même que l'onglet Classements : il départage à égalité de points par les victoires, etc.) ;
				# rang 0 quand un autre club est à égalité parfaite (points, victoires, différence, points marqués).
				var rang_moteur := _entier(x.get("rank")) if x.get("rank") != null and _entier(x.get("rank")) > 0 else rang
				out["rang"] = 0 if _egalite_parfaite(l.rows, x) else rang_moteur
				return out
	return {}

static func _egalite_parfaite(rows: Array, x: Dictionary) -> bool:
	for y: Dictionary in rows:
		if A._cle_id(y.get("id")) == A._cle_id(x.get("id")): continue
		if _entier(y.get("points")) == _entier(x.get("points")) and _entier(y.get("won")) == _entier(x.get("won")) and _entier(y.get("pf")) - _entier(y.get("pa")) == _entier(x.get("pf")) - _entier(x.get("pa")) and _entier(y.get("pf")) == _entier(x.get("pf")): return true
	return false

static func _nom(c: Dictionary, id: Variant) -> String:
	return A._nom(c.clubs, id)

## Journaliste qui signe, repli « La rédaction » si le monde n'en a pas pour la compétition.
static func _signature(c: Dictionary, lid: String, theme: String, cle: String) -> Dictionary:
	var jn: Dictionary = A.journaliste(c.model, lid, theme, cle)
	if jn.is_empty(): return {"id": "redaction", "name": "La rédaction", "outlet": "Revue de presse", "style": "analyse"}
	return jn

# ---- Candidats --------------------------------------------------------------------------------------------------------

static func _concerne(a: Dictionary, nous: String) -> bool:
	for id: Variant in a.get("clubs", []):
		if A._cle_id(id) == nous: return true
	return false

## Prochaine rencontre d'un club : {adversaire, date, domicile}, vide sinon.
## Sans `apres` : la prochaine rencontre à jouer. Avec `apres` (date d'un article) : la rencontre qui suit immédiatement cette date dans le
## calendrier, seulement si elle n'est pas encore jouée ; sinon (doute, rencontre déjà jouée, calendrier muet) rien : mieux vaut ne pas
## annoncer de « prochain rendez-vous » que le sauter. Pour le club du joueur, le calendrier du club fait foi (la prochaine affiche du
## moteur saute le match joué ce soir et pas encore archivé).
static func _suite(c: Dictionary, id: Variant, apres: String = "") -> Dictionary:
	var cle := A._cle_id(id)
	var cal: Variant = c.model.get("calendar")
	if cle == c.nous and cal is Array and not (cal as Array).is_empty():
		var entrees: Array = (cal as Array).filter(func(e): return e is Dictionary and str(e.get("date", "")).length() >= 10 and e.get("home") is Dictionary and e.get("away") is Dictionary)
		entrees.sort_custom(func(x, y): return str(x.date) < str(y.date) or (str(x.date) == str(y.date) and str(x.get("id", "")) < str(y.get("id", ""))))
		for e: Dictionary in entrees:
			var joue: bool = bool(e.get("played", false)) or (c.joues as Dictionary).has(str(e.get("id", "")))
			if apres != "":
				if str(e.date) <= apres: continue
				if joue: return {}
			elif joue: continue
			var chez_nous: bool = A._cle_id(e.home.get("id")) == cle
			var adversaire: Dictionary = e.away if chez_nous else e.home
			return {"adversaire": adversaire, "date": str(e.date), "domicile": chez_nous and not bool(e.get("neutral", false)), "neutre": bool(e.get("neutral", false))}
		return {}
	# Club du joueur sans calendrier : la prochaine affiche du moteur ne suffit pas à vérifier l'ordre des rencontres (doute : rien).
	if cle == c.nous and apres != "": return {}
	var suite: Variant = c.model.get("clubNext", {}).get(cle)
	if not suite is Dictionary or not suite.get("opponent") is Dictionary: return {}
	if apres != "" and str(suite.get("date", "")) <= apres: return {}
	# Le moteur ne publie les résultats des autres clubs qu'à la clôture de la semaine : une affiche datée d'aujourd'hui ou avant est peut-être déjà
	# jouée. Un « prochain rendez-vous » n'est écrit que strictement après le jour du numéro.
	if cle != c.nous and str(c.aujourdhui).length() >= 10 and str(suite.get("date", "")) <= str(c.aujourdhui): return {}
	return {"adversaire": suite.opponent, "date": str(suite.get("date", "")), "domicile": bool(suite.get("home", false)), "neutre": bool(suite.get("neutral", false))}

## « réception de X, samedi 26 décembre » : la phrase d'une prochaine rencontre.
static func _phrase_suite(suite: Dictionary) -> String:
	var nom := str(suite.adversaire.get("name", ""))
	var lieu: String = "réception %s" % _de(nom)
	if not suite.domicile: lieu = ("rencontre face à %s sur terrain neutre" % nom) if suite.neutre else ("déplacement chez %s" % nom)
	return "Prochain rendez-vous : %s, %s." % [lieu, date_longue(str(suite.date)).to_lower()]

## Articles propres au club : sa prochaine rencontre, sa place au classement, ses indisponibilités.
static func _extras(c: Dictionary) -> Array:
	var out: Array = []
	var nous: String = c.nous
	var lid: String = c.lid
	var club_nom := _nom(c, nous)
	var suite := _suite(c, nous)
	if not suite.is_empty():
		var a_id: Variant = nous if suite.domicile else suite.adversaire.get("id")
		var b_id: Variant = suite.adversaire.get("id") if suite.domicile else nous
		var cle := "affiche:" + A._cle_id(a_id) + ":" + A._cle_id(b_id) + ":" + str(suite.date)
		var jn := _signature(c, lid, "stade", cle)
		out.append({"cle": cle, "prio": 6, "theme": "stade", "titre": A._titre("stade", str(jn.get("style", "")), _nom(c, a_id), _nom(c, b_id), ""),
			"ligue": lid, "resultat": {}, "clubs": [a_id, b_id], "personne": {}, "journaliste": jn, "date": suite.date,
			"pastilles": [], "cible": {"kind": "club", "id": A._cle_id(suite.adversaire.get("id"))}})
	var ligne := _ligne(c, lid, nous)
	if not ligne.is_empty() and _a_jour(c, nous) and _entier(ligne.get("played")) > 0 and int(ligne.rang) > 1:
		var cle2 := "rang:" + nous + ":" + str(ligne.rang) + ":" + str(_entier(ligne.get("points")))
		var jn2 := _signature(c, lid, "presse", cle2)
		out.append({"cle": cle2, "prio": 4, "theme": "presse", "titre": "%s à %s du classement" % [club_nom, _place(int(ligne.rang))],
			"ligue": lid, "resultat": {}, "clubs": [nous], "personne": {}, "journaliste": jn2, "pastilles": [], "cible": {"kind": "competition", "id": lid}})
	var presse: Dictionary = c.model.get("clubLife", {}).get("press", {}) if c.model.get("clubLife") is Dictionary else {}
	var nb := 0
	for division: Variant in presse.get("journal", {}).get("divisions", []):
		if not division is Dictionary: continue
		for b: Variant in division.get("injuries", []):
			if not b is Dictionary or A._cle_id(b.get("clubId")) != nous or nb >= 2: continue
			nb += 1
			var cle3 := "blessure-club:" + str(b.get("playerId", "")) + ":" + str(_entier(b.get("weeks")))
			var jn3 := _signature(c, lid, "blessure", cle3)
			var nom := str(b.get("playerName", ""))
			var article := {"cle": cle3, "prio": 5, "theme": "blessure", "titre": A._titre("blessure", str(jn3.get("style", "")), club_nom, nom, _entier(b.get("weeks"))),
				"ligue": lid, "resultat": {}, "clubs": [nous], "personne": {"id": str(b.get("playerId", "")), "name": nom}, "journaliste": jn3,
				"pastilles": [], "cible": {"kind": "club", "id": nous}, "semaines": _entier(b.get("weeks"))}
			# Lecture propre à chaque blessure (joueur et date, sans la durée : elle reste lue pendant la guérison ou une aggravation) ;
			# titre, signature et ordre gardent la clé d'origine.
			var depuis := _date_blessure(c.model, b.get("playerId"))
			if not depuis.is_empty(): article["lecture"] = "blessure-club:" + str(b.get("playerId", "")) + ":" + depuis
			out.append(article)
	return out

static func _date_blessure(model: Dictionary, joueur: Variant) -> String:
	var effectif: Variant = model.get("squad")
	if not effectif is Array: return ""
	for p: Variant in effectif:
		if p is Dictionary and A._cle_id(p.get("id")) == A._cle_id(joueur) and p.get("injuryDate") is String: return str(p.injuryDate)
	return ""

static func _date_article(a: Dictionary) -> String:
	var r: Variant = a.get("resultat")
	return str(r.get("date", "")) if r is Dictionary and not (r as Dictionary).is_empty() else str(a.get("date", ""))

## À priorité égale, le plus récent d'abord (la une est le dernier match joué), puis un ordre stable tiré de la clé.
## L'angle « mêlée » n'est gardé que si le club mis en avant domine réellement la conquête (part de mêlées gagnées supérieure à celle de
## l'adversaire) ; sinon l'article reprend la situation du score (large ou serrée), les chiffres de conquête restant dans le corps du texte.
static func _corriger_angles(liste: Array) -> void:
	for a: Dictionary in liste:
		if str(a.get("theme", "")) != "melee": continue
		var r: Variant = a.get("resultat")
		if r is Dictionary and not (r as Dictionary).is_empty() and (a.get("clubs", []) as Array).size() >= 2 and _conquete_dominee(r, a.clubs[0]): continue
		var ecart := 0
		if r is Dictionary and r.get("score") is Array and (r.score as Array).size() >= 2: ecart = absi(_entier(r.score[0]) - _entier(r.score[1]))
		a["theme"] = "victoire-large" if ecart >= 15 else "victoire-serree"

static func _conquete_dominee(r: Dictionary, id: Variant) -> bool:
	if not r.get("stats") is Array or (r.stats as Array).size() < 2 or not r.get("pair") is Array or (r.pair as Array).size() < 2: return false
	var k := 0 if A._cle_id(r.pair[0]) == A._cle_id(id) else 1
	if not r.stats[k] is Dictionary or not r.stats[1 - k] is Dictionary: return false
	var sc_f := _entier(r.stats[k].get("scrums"))
	var sc_a := _entier(r.stats[1 - k].get("scrums"))
	var g_f := _entier(r.stats[k].get("scrumsWon"))
	var g_a := _entier(r.stats[1 - k].get("scrumsWon"))
	if sc_f <= 0: return false
	if sc_a <= 0: return g_f > 0
	return g_f * sc_a > g_a * sc_f

static func _meilleur_par_sujet(liste: Array) -> Array:
	liste.sort_custom(func(a, b):
		if int(a.prio) != int(b.prio): return int(a.prio) > int(b.prio)
		var da := _date_article(a)
		var db := _date_article(b)
		if da != db: return da > db
		return A.graine(str(a.cle)) < A.graine(str(b.cle)))
	var vus := {}
	var out: Array = []
	for a: Dictionary in liste:
		var sujet := A._sujet(a)
		if vus.has(sujet): continue
		vus[sujet] = true
		out.append(a)
	return out

static func _habiller(a: Dictionary, c: Dictionary) -> void:
	a["rubrique"] = RUBRIQUES.get(str(a.theme), "Le club")
	# Un article d'affiche est publié aujourd'hui : sa date est celle du jour du jeu, la date du match reste dans le texte.
	if str(a.theme) == "stade":
		if not a.has("date_match"): a["date_match"] = str(a.get("date", ""))
		a["date"] = c.aujourdhui
	var r: Dictionary = a.get("resultat", {})
	if not r.is_empty() and str(r.get("date", "")) != "":
		a["date"] = str(r.date)
		a["semaine"] = _entier(r.get("week")) + 1
	elif not a.has("date") or str(a.get("date", "")) == "":
		a["date"] = c.aujourdhui
	a["date_courte"] = date_courte(str(a.date))
	var noms: Array = []
	for id: Variant in a.get("clubs", []): noms.append(_nom(c, id))
	a["noms"] = noms
	# Les articles de match sont signés par l'ensemble des journalistes de la compétition (plusieurs médias).
	if str(a.theme) in THEMES_RESULTAT:
		var presse: Dictionary = c.model.get("monde", {}).get("presse", {}) if c.model.get("monde") is Dictionary else {}
		var liste: Array = presse.get(str(a.ligue), [])
		if not liste.is_empty(): a["journaliste"] = liste[A.graine("revue:" + str(a.cle)) % liste.size()]
	var txt: Array = []
	# Nos matchs : l'article écrit une fois pour toutes, dans l'ordre de la saison (même texte au Journal et dans l'Historique).
	var notre: Dictionary = _nos_articles(c).get(str(r.get("fixtureId", "")), {}) if str(a.theme) in THEMES_RESULTAT else {}
	if not notre.is_empty():
		txt = notre.texte
		a["joueurs"] = notre.joueurs
		a["sujet_titre"] = notre.sujet
		c.exclus.append_array(notre.gabarits)
		if (c.exclus as Array).size() > 24: c.exclus = (c.exclus as Array).slice(-24)
	else: txt = rediger(a, c)
	a["titre"] = txt[0]
	a["chapo"] = txt[1]
	a["corps"] = txt[2]
	a["citation"] = txt[3]

## Articles des matchs du club, composés dans l'ordre de la saison avec leurs propres compteurs : {fixtureId: {texte, joueurs, sujet,
## gabarits}}. Une tournure ne revient donc qu'après toutes les autres, d'une semaine à l'autre.
static func _nos_articles(c: Dictionary) -> Dictionary:
	if c.get("nos") is Dictionary: return c.nos
	var out := {}
	c["nos"] = out
	var garde := {"compteurs": c.compteurs, "decalage": c.decalage, "exclus": c.exclus}
	c.compteurs = {}
	c.decalage = A.graine("saison:%s:%s" % [str(c.nous), str(_entier(c.model.get("meta", {}).get("season", 0)))]) % 97
	for s: Dictionary in J.sujets(c, _nom_joueur):
		var r: Dictionary = s.r
		var autre: Variant = r.pair[1] if A._cle_id(r.pair[0]) == c.nous else r.pair[0]
		var ecart := absi(_entier(r.score[0]) - _entier(r.score[1]))
		var theme: String = {"v": "victoire-large" if ecart >= 15 else "victoire-serree", "d": "defaite-lourde" if ecart >= 15 else "defaite-courte"}.get(s.issue, "victoire-serree")
		var nous_id: Variant = r.pair[0] if A._cle_id(r.pair[0]) == c.nous else r.pair[1]
		var a := {"theme": theme, "ligue": str(r.get("leagueId", r.get("competitionId", ""))), "clubs": [nous_id, autre], "resultat": r, "notre": s, "cites": []}
		c.exclus = []
		c["gabarits"] = []
		var texte := rediger(a, c)
		out[str(r.get("fixtureId", ""))] = {"texte": texte, "joueurs": a.cites, "sujet": s.fait.sujet, "gabarits": c.gabarits}
	c.erase("gabarits")
	c.compteurs = garde.compteurs
	c.decalage = garde.decalage
	c.exclus = garde.exclus
	return out

# ---- Le numéro --------------------------------------------------------------------------------------------------------

static func disponible(model: Dictionary) -> bool:
	var vie: Variant = model.get("clubLife")
	var presse: Variant = vie.get("press") if vie is Dictionary else null
	return presse is Dictionary and not presse.is_empty()

## Clé de lecture d'un article (mémoire de « Continuer ») : sa clé, sauf lecture propre (blessure).
static func cle_lecture(article: Dictionary) -> String:
	return str(article.get("lecture", article.cle))

static func cles_articles(articles: Array) -> Array:
	return articles.map(func(article: Dictionary): return cle_lecture(article))

## `sans_provisoires` : sans le compte rendu du match pas encore archivé (il reparaît à l'archivage avec la même clé).
static func cles_du_journal(model: Dictionary, sans_resultats: bool = false, sans_provisoires: bool = false) -> Array:
	if not disponible(model): return []
	var contexte := _contexte(model)
	var articles := _selection(contexte, _candidats(contexte))
	if sans_resultats: articles = articles.filter(func(article: Dictionary): return article.get("resultat", {}).is_empty())
	if sans_provisoires: articles = articles.filter(func(article: Dictionary): return not bool(article.get("resultat", {}).get("provisoire", false)))
	return cles_articles(articles)

## Retrouve les angles encore éligibles des rencontres présentes dans l'ancienne mémoire.
static func cles_resultats_lus(model: Dictionary, resultats: Array) -> Array:
	var ids := {}
	for resultat: Variant in resultats:
		if not resultat is Dictionary: continue
		var id: Variant = resultat.get("fixtureId", resultat.get("id"))
		if id is String and not id.is_empty(): ids[id] = true
	var cles: Array = []
	if ids.is_empty() or not disponible(model): return cles
	for article: Dictionary in _candidats(_contexte(model)):
		var resultat: Dictionary = article.get("resultat", {})
		if ids.has(resultat.get("fixtureId")): cles.append(cle_lecture(article))
	return cles

static func _candidats(c: Dictionary) -> Array:
	var pool: Array = []
	for a: Dictionary in A.candidats(c.model):
		if str(a.ligue) != c.lid and not _concerne(a, c.nous): continue
		# Classement et série lus sur le tableau affiché : pas pour un club dont le dernier match n'y est pas encore.
		if str(a.theme) in ["presse", "entrainement"] and not (a.get("clubs", []) as Array).is_empty() and not _a_jour(c, a.clubs[0]): continue
		pool.append(a)
	pool.append_array(_extras(c))
	_corriger_angles(pool)
	return pool

static func _selection(c: Dictionary, pool: Array) -> Array:
	var tous := _meilleur_par_sujet(pool)
	# La une : notre actualité d'abord (résultat, affiche, absence), sinon le plus fort de la ligue.
	var une := -1
	for k in tous.size():
		if _concerne(tous[k], c.nous) and int(tous[k].prio) >= 5:
			une = k
			break
	# Le dernier match du club fait la une, coupe et match nul compris (sinon la une de la semaine passée revenait).
	var recente := ""
	for k in tous.size():
		if not str(tous[k].theme) in THEMES_RESULTAT or not _concerne(tous[k], c.nous) or _date_article(tous[k]) <= recente: continue
		recente = _date_article(tous[k])
		une = k
	if une < 0 and not tous.is_empty(): une = 0
	var ordre: Array = []
	if une >= 0: ordre.append(tous.pop_at(une))
	# Un thème n'apparaît pas deux fois d'affilée en première page tant qu'un autre reste.
	var vus := {}
	if not ordre.is_empty(): vus[ordre[0].theme] = 1
	var reste := tous.duplicate()
	while ordre.size() < 1 + 1 + BAS + BREVES and not reste.is_empty():
		var choix := 0
		for k in reste.size():
			if not vus.has(reste[k].theme):
				choix = k
				break
		var a: Dictionary = reste.pop_at(choix)
		vus[a.theme] = int(vus.get(a.theme, 0)) + 1
		ordre.append(a)
	return ordre

## Les titres qui motivent une arrivée doivent tenir dans les emplacements toujours affichés.
static func _rendre_visibles(ordre: Array, articles: Array) -> void:
	var garantis := 2 + BAS + 1
	for i in range(garantis, ordre.size()):
		if cle_lecture(ordre[i]) not in articles: continue
		for j in range(garantis - 1, 0, -1):
			if cle_lecture(ordre[j]) in articles: continue
			var deplace: Dictionary = ordre[j]
			ordre[j] = ordre[i]
			ordre[i] = deplace
			break

## Édition de la semaine : {vide, numero, saison, date, une, terrain, bas, breves, ordre, journaux, signatures, eligibles}.
## `ordre` : les articles du Journal dans l'ordre de lecture (une, terrain, bas, puis les brèves).
static func numero(model: Dictionary, articles_arrivee: Array = []) -> Dictionary:
	var c := _contexte(model)
	var pool := _candidats(c)
	var ordre := _selection(c, pool)
	A.images(c.model, ordre)
	# D'une semaine à l'autre, chaque situation part d'une autre tournure.
	c.decalage = _entier(model.get("meta", {}).get("week", 0))
	for a: Dictionary in ordre: _habiller(a, c)
	var presse: Dictionary = model.get("clubLife", {}).get("press", {}) if model.get("clubLife") is Dictionary else {}
	var contexte: Dictionary = presse.get("context", {}) if presse.get("context") is Dictionary else {}
	var gens := signatures(model, ordre)
	var manchette := journaux(model, ordre, gens)
	_rendre_visibles(ordre, articles_arrivee)
	return {"vide": ordre.is_empty(), "numero": _entier(contexte.get("week")) + 1, "saison": model.get("meta", {}).get("season", contexte.get("season", "")),
		"date": c.aujourdhui, "une": ordre[0] if not ordre.is_empty() else {},
		"terrain": ordre[1] if ordre.size() > 1 else {}, "bas": ordre.slice(2, 2 + BAS), "breves": ordre.slice(2 + BAS),
		"ordre": ordre, "journaux": manchette, "signatures": gens, "eligibles": cles_articles(pool)}

## Journalistes de la région du club (annuaire de la presse du club), avec leurs articles du numéro ou des archives.
static func signatures(model: Dictionary, articles: Array) -> Array:
	var presse: Dictionary = model.get("clubLife", {}).get("press", {}) if model.get("clubLife") is Dictionary else {}
	var gens: Array = []
	for p: Variant in presse.get("people", []):
		if p is Dictionary: gens.append({"id": str(p.get("id", "")), "name": str(p.get("name", "")), "outlet": str(p.get("outlet", "")), "style": str(p.get("style", "")),
			"specialites": p.get("specialties", [])})
	# Annuaire absent (jeu hors presse du club) : les signatures lues sur les articles.
	if gens.is_empty():
		var vus := {}
		for a: Dictionary in articles:
			var jn: Dictionary = a.get("journaliste", {})
			if jn.is_empty() or vus.has(str(jn.get("id", jn.get("name", "")))): continue
			vus[str(jn.get("id", jn.get("name", "")))] = true
			gens.append({"id": str(jn.get("id", "")), "name": str(jn.get("name", "")), "outlet": str(jn.get("outlet", "")), "style": str(jn.get("style", "")), "specialites": []})
	return gens

## Les deux médias de la manchette : ceux qui signent le plus d'articles du numéro ; {nom, genre}.
static func journaux(model: Dictionary, articles: Array, gens: Array) -> Array:
	var compte := {}
	for a: Dictionary in articles:
		var o := str(a.get("journaliste", {}).get("outlet", ""))
		if not o.is_empty(): compte[o] = int(compte.get(o, 0)) + 1
	for g: Dictionary in gens:
		if not compte.has(g.outlet) and not str(g.outlet).is_empty(): compte[g.outlet] = 0
	var noms := compte.keys()
	noms.sort_custom(func(a, b): return int(compte[a]) > int(compte[b]) or (int(compte[a]) == int(compte[b]) and str(a) < str(b)))
	var out: Array = []
	for n: Variant in noms.slice(0, 2): out.append({"nom": str(n), "genre": genre_du_media(str(n))})
	return out

static func genre_du_media(nom: String) -> String:
	var m := nom.to_lower()
	if m.contains("radio"): return "radio"
	if m.contains("hebdo"): return "hebdomadaire"
	return "quotidien"

## Journaliste d'une signature (annuaire) par identifiant ou par nom.
static func journaliste_de(gens: Array, jn: Dictionary) -> Dictionary:
	for g: Dictionary in gens:
		if (str(jn.get("id", "")) != "" and g.id == str(jn.get("id", ""))) or g.name == str(jn.get("name", "")): return g
	return {"id": str(jn.get("id", "")), "name": str(jn.get("name", "")), "outlet": str(jn.get("outlet", "")), "style": str(jn.get("style", "")), "specialites": []}

# ---- Les quatre jauges (ambiance : jamais reliées à un article) ---------------------------------------------------------

## [{id, titre, valeur, mot, couleur_id}] ; valeur -1 si la mesure manque.
static func jauges(model: Dictionary) -> Array:
	var presse: Dictionary = model.get("clubLife", {}).get("press", {}) if model.get("clubLife") is Dictionary else {}
	var m: Dictionary = presse.get("metrics", {}) if presse.get("metrics") is Dictionary else {}
	return [
		_jauge("medias", "Médias", m.get("mediaTrust"), ["hostiles", "méfiants", "corrects", "favorables"], [30, 50, 70]),
		_jauge("supporters", "Supporters", m.get("fanTrust"), ["mécontents", "inquiets", "confiants", "fervents"], [30, 50, 70]),
		_jauge("pression", "Pression", m.get("boardPressure"), ["calme", "sous tension", "tempête"], [50, 70]),
		_jauge("direction", "Direction", m.get("trust"), ["hostile", "réservée", "mitigée", "confiante", "acquise"], [20, 40, 60, 80]),
	]

static func _jauge(id: String, titre: String, brut: Variant, mots: Array, seuils: Array) -> Dictionary:
	if not (brut is int or brut is float): return {"id": id, "titre": titre, "valeur": -1.0, "mot": "—"}
	var v := float(brut)
	var palier := 0
	for s: Variant in seuils:
		if v >= float(s): palier += 1
	return {"id": id, "titre": titre, "valeur": v, "mot": str(mots[mini(palier, mots.size() - 1)])}

# ---- Archives ---------------------------------------------------------------------------------------------------------

## Archives de la saison : semaines de la plus récente à la plus ancienne, {indice, numero, date, articles}.
## Une rencontre du club d'abord, puis les plus marquantes de la semaine (PAR_SEMAINE au plus).
static func archives(model: Dictionary) -> Array:
	var c := _contexte(model)
	var par_semaine := {}
	for r: Dictionary in c.resultats:
		# Semaine du moteur (la même que dans la petite fenêtre de l'article) ; repli : semaine du calendrier.
		var k := _entier(r.get("week")) + 1 if r.has("week") else 1000 + _semaine_de(str(r.date))
		if not par_semaine.has(k): par_semaine[k] = []
		par_semaine[k].append(r)
	var cles := par_semaine.keys()
	cles.sort()
	var out: Array = []
	for k: Variant in cles:
		var candidats: Array = []
		var derniere := ""
		for r: Dictionary in par_semaine[k]:
			if str(r.date) > derniere: derniere = str(r.date)
			candidats.append_array(A._articles_resultat(c.model, c.ligs, c.clubs, r, c.lid))
		_corriger_angles(candidats)
		var uniques := _meilleur_par_sujet(candidats)
		uniques.sort_custom(func(a, b): return _concerne(a, c.nous) and not _concerne(b, c.nous))
		out.append({"indice": int(k), "numero": int(k), "date": derniere, "articles": uniques.slice(0, PAR_SEMAINE)})
	out.reverse()
	var ordre: Array = []
	for s: Dictionary in out: ordre.append_array(s.articles)
	A.images(c.model, ordre)
	for a: Dictionary in ordre: _habiller(a, c)
	return out

## Archives restreintes par média (`filtre`, « » = tous) et par titre (`recherche`, sans accent ni casse), sur TOUTES les semaines :
## les semaines sans article restant disparaissent, la pagination s'applique ensuite. `rubrique` (« » = toutes) : Match, Terrain…
static func filtrer(archives: Array, filtre: String, recherche: String, rubrique: String = "") -> Array:
	var q := _sans_accent(recherche.strip_edges().to_lower())
	var out: Array = []
	for s: Dictionary in archives:
		var gardes: Array = []
		for a: Dictionary in s.articles:
			if filtre != "" and str(a.get("journaliste", {}).get("outlet", "")) != filtre: continue
			if rubrique != "" and str(a.get("rubrique", "")) != rubrique: continue
			if q != "" and not _sans_accent(str(a.titre).to_lower()).contains(q): continue
			gardes.append(a)
		if gardes.is_empty(): continue
		var copie := s.duplicate()
		copie["articles"] = gardes
		out.append(copie)
	return out

static func _sans_accent(texte: String) -> String:
	var t := texte
	for paire: Array in [["à", "a"], ["â", "a"], ["ä", "a"], ["é", "e"], ["è", "e"], ["ê", "e"], ["ë", "e"], ["î", "i"], ["ï", "i"], ["ô", "o"], ["ö", "o"], ["ù", "u"], ["û", "u"], ["ü", "u"], ["ç", "c"], ["œ", "oe"]]:
		t = t.replace(str(paire[0]), str(paire[1]))
	return t

# ---- Rédaction --------------------------------------------------------------------------------------------------------
## Titres, chapeaux, corps et citations sont composés ici à partir des faits du moteur, et d'eux seuls : un fait (essais, période,
## possession, pénalités, cartons, série, affluence, classement) n'est écrit que s'il se lit dans les données du match ou du
## classement À LA DATE de l'article. Plusieurs gabarits par situation (victoire large, nette ou serrée, défaite large, nette ou
## serrée, nul…) tournent dans l'ordre de lecture : deux articles de la même situation ne reprennent jamais le même gabarit tant
## qu'il en reste un autre (compteur par situation dans `c`).

const THEMES_RESULTAT := ["victoire-large", "victoire-serree", "defaite-lourde", "defaite-courte", "essai", "melee", "touche", "penalite", "plaquage", "ballon-porte"]
const THEMES_ANGLE := ["essai", "melee", "touche", "penalite", "plaquage", "ballon-porte"]
const NBSP := " "

static func _remplir(texte: String, v: Dictionary) -> String:
	var out := texte
	for k: Variant in v.keys(): out = out.replace("{" + str(k) + "}", str(v[k]))
	return out

static var _re_elision: RegEx = null
static var _re_milliers: RegEx = null
static var _re_unite: RegEx = null

## Typographie finale : élisions (« de Albi » → « d'Albi »), articles contractés (« à Le Havre » → « au Havre »), espaces
## insécables entre un nombre et son unité et dans les milliers (« 2 340 spectateurs » ne se coupe jamais).
static func _typo(texte: String) -> String:
	if _re_elision == null:
		_re_elision = RegEx.new()
		_re_elision.compile("(^|[^A-Za-zÀ-ÿ])([Dd])e (?=[AEIOUÀÂÉÈÊÎÔÛaeiouàâéèêîôû]|[Yy][^aeiouAEIOU]|H(ippolyte|enri|ugo|ubert|ervé|onoré|adrien|ector|élie)( |$))")
		_re_milliers = RegEx.new()
		_re_milliers.compile("([0-9]) (?=[0-9][0-9][0-9]([^0-9]|$))")
		_re_unite = RegEx.new()
		_re_unite.compile("([0-9]) (?=(spectateurs|points?|pénalités?|pénalité|essais?|matchs?|mêlées?|touches?|cartons?|victoires?|défaites?|nuls?|semaines?|%|ballons?))")
	var t := _re_elision.sub(texte, "$1$2'", true)
	for paire: Array in [[" de Le ", " du "], [" de Les ", " des "], [" à Le ", " au "], [" à Les ", " aux "], ["De Le ", "Du "], ["À Le ", "Au "]]:
		t = t.replace(str(paire[0]), str(paire[1]))
	t = _re_milliers.sub(t, "$1" + NBSP, true)
	t = _re_unite.sub(t, "$1" + NBSP, true)
	return t

static func _cap(texte: String) -> String:
	return texte.substr(0, 1).to_upper() + texte.substr(1) if not texte.is_empty() else texte

static func _voyelle(mot: String) -> bool:
	return not mot.is_empty() and mot.substr(0, 1).to_lower() in ["a", "e", "i", "o", "u", "y", "à", "â", "é", "è", "ê", "î", "ô", "û", "œ"]

## « de Rennes », « d'Albi », « du Havre », « des Bleus » : élision et articles contractés d'un nom de club.
static func _de(nom: String) -> String:
	if nom.begins_with("Le "): return "du " + nom.substr(3)
	if nom.begins_with("Les "): return "des " + nom.substr(4)
	return ("d'" if _voyelle(nom) else "de ") + nom

## « à Rennes », « au Havre », « aux Bleus ».
static func _a_nom(nom: String) -> String:
	if nom.begins_with("Le "): return "au " + nom.substr(3)
	if nom.begins_with("Les "): return "aux " + nom.substr(4)
	return "à " + nom

## « Arthur BLOOMFIELD » devient « Arthur Bloomfield » (noms composés et apostrophes compris).
static func _nom_joueur(nom: String) -> String:
	var mots: Array[String] = []
	for mot: String in nom.split(" ", false):
		if mot.length() > 1 and mot == mot.to_upper():
			var morceaux: Array[String] = []
			for m1: String in mot.split("-"):
				var sous: Array[String] = []
				for m2: String in m1.split("'"):
					if m2.begins_with("MC") and m2.length() > 3: sous.append("Mc" + m2.substr(2, 1) + m2.substr(3).to_lower())
					else: sous.append(m2.substr(0, 1).to_upper() + m2.substr(1).to_lower())
				morceaux.append("'".join(sous))
			mots.append("-".join(morceaux))
		else: mots.append(mot)
	return " ".join(mots)

static func _points(n: int) -> String:
	return "%d point%s" % [n, "" if absi(n) <= 1 else "s"]

static func _essais(n: int) -> String:
	return "aucun essai" if n <= 0 else ("un essai" if n == 1 else "%d essais" % n)

static func _essais_chiffre(n: int) -> String:
	return "aucun essai" if n <= 0 else ("1 essai" if n == 1 else "%d essais" % n)

static func _penalites(n: int) -> String:
	return "%d pénalité%s" % [n, "" if n <= 1 else "s"]

static func _cartons(n: int) -> String:
	return "un carton jaune" if n == 1 else "%d cartons jaunes" % n

static func _place(n: int) -> String:
	return "la 1re place" if n == 1 else "la %de place" % n

static func _part(gagnes: int, total: int, singulier: String) -> String:
	if total <= 0: return "aucune %s" % singulier
	return "%d %s%s sur %d" % [gagnes, singulier, "" if gagnes <= 1 else "s", total]

## Gabarit suivant de la famille `famille` : tourne à chaque article de la même situation, du premier au dernier lu ; part d'une autre
## tournure chaque semaine (`decalage`) et saute celles que nos propres articles affichent déjà (`exclus`).
static func _suivant(c: Dictionary, famille: String, liste: Array) -> String:
	var compteurs: Dictionary = c.compteurs
	var n := int(compteurs.get(famille, 0))
	var depart := A.graine(famille) + int(c.get("decalage", 0))
	var exclus: Array = c.get("exclus", [])
	for essai in liste.size():
		if not str(liste[(depart + n) % liste.size()]) in exclus: break
		n += 1
	compteurs[famille] = n + 1
	var choix := str(liste[(depart + n) % liste.size()])
	if c.has("gabarits"): c.gabarits.append(choix)
	return choix

# ---- Classement et forme à la date d'un article --------------------------------------------------------------------------

## Barèmes de bonus essayés, dans l'ordre : [bonus offensif, bonus défensif]. Offensif : « essais4 » (quatre essais), « essais5 »
## (cinq essais), « diff3 » (trois essais de plus que l'adversaire). Défensif : défaite de sept points ou moins. La victoire vaut 4 points,
## le nul 2. Le barème retenu est celui qui retrouve exactement le classement affiché (il change d'une compétition à l'autre).
const REGLES_BONUS := [["essais4", true], ["diff3", true], ["essais5", true], ["essais4", false], ["diff3", false]]

static func _points_match(sf: int, sa: int, ef: int, ea: int, regle: Array) -> int:
	var p := 4 if sf > sa else (2 if sf == sa else 0)
	match str(regle[0]):
		"essais4": if ef >= 4: p += 1
		"essais5": if ef >= 5: p += 1
		"diff3": if ef - ea >= 3: p += 1
	if bool(regle[1]) and sf < sa and sa - sf <= 7: p += 1
	return p

## Critères de départage essayés, dans l'ordre (le moteur de la compétition du club : points, victoires, différence, points marqués).
const CRITERES_TRI := [["points", "won", "diff", "pf"], ["points", "diff", "pf"], ["points", "won", "diff"], ["points", "diff"]]

static func _valeur_critere(e: Dictionary, critere: String) -> int:
	match critere:
		"points": return int(e.points)
		"won": return int(e.won)
		"diff": return int(e.pf) - int(e.pa)
		_: return int(e.pf)

static func _avant(x: Dictionary, y: Dictionary, criteres: Array) -> bool:
	for crit: Variant in criteres:
		var vx := _valeur_critere(x, str(crit))
		var vy := _valeur_critere(y, str(crit))
		if vx != vy: return vx > vy
	var ix := int(x.id) if str(x.id).is_valid_int() else 0
	var iy := int(y.id) if str(y.id).is_valid_int() else 0
	return ix < iy

## Classement après les rencontres jouées jusqu'à `date` incluse (« » : toutes) selon le barème de bonus `regle` et les critères de
## départage `criteres` : id → {rang (0 si égalité parfaite avec un autre club), rang_min, rang_max, points, played}.
static func _tableau(c: Dictionary, date: String, regle: Array, criteres: Array, sans_provisoire: bool = false) -> Dictionary:
	var tab := {}
	# Tous les clubs de la compétition comptent, même ceux qui n'ont pas encore joué (0 point, 0 match) : ils sont devant un club qui vient de
	# perdre 20-57 et n'a toujours aucun point.
	for l: Dictionary in c.ligs:
		if l.id != c.lid: continue
		for x: Dictionary in l.rows:
			var id0 := A._cle_id(x.get("id"))
			tab[id0] = {"id": id0, "points": 0, "played": 0, "won": 0, "pf": 0, "pa": 0}
	for r: Dictionary in c.resultats:
		if date != "" and str(r.date) > date: break
		# Le match joué ce soir mais pas encore archivé n'est pas dans le classement affiché (il sert à lire le barème, pas à le comparer).
		if sans_provisoire and bool(r.get("provisoire", false)): continue
		var t: Array = r.get("tries", [0, 0]) if r.get("tries") is Array else [0, 0]
		for k in 2:
			var id := A._cle_id(r.pair[k])
			var e: Dictionary = tab.get(id, {"id": id, "points": 0, "played": 0, "won": 0, "pf": 0, "pa": 0})
			var sf := _entier(r.score[k])
			var sa := _entier(r.score[1 - k])
			e.points += _points_match(sf, sa, _entier(t[k]), _entier(t[1 - k]), regle)
			e.played += 1
			if sf > sa: e.won += 1
			e.pf += sf
			e.pa += sa
			tab[id] = e
	var liste := tab.values()
	liste.sort_custom(func(x, y): return _avant(x, y, criteres))
	var out := {}
	var i := 0
	while i < liste.size():
		# Groupe d'égalité parfaite : mêmes valeurs sur tous les critères.
		var fin := i
		while fin + 1 < liste.size() and _meme_rang(liste[i], liste[fin + 1], criteres): fin += 1
		for k in range(i, fin + 1):
			out[liste[k].id] = {"rang": (i + 1) if fin == i else 0, "rang_min": i + 1, "rang_max": fin + 1, "points": liste[k].points, "played": liste[k].played}
		i = fin + 1
	# Journée incomplète (des clubs ont joué moins de matchs que les autres : leur match n'est pas encore joué) : la place d'un club qui
	# dépend d'eux n'est pas connue. Un retardataire peut rejoindre ou dépasser un club à moins de MAX_POINTS_MATCH points derrière lui
	# (ou à égalité) ; il reste devant un club qui a moins de points, et loin derrière un club qui en a plus de MAX_POINTS_MATCH de plus.
	var max_joues := 0
	for e: Dictionary in liste: max_joues = maxi(max_joues, int(e.played))
	var retardataires: Array = liste.filter(func(e): return int(e.played) < max_joues)
	if not retardataires.is_empty():
		for e: Dictionary in liste:
			var sur: bool = int(e.played) >= max_joues
			if sur:
				for u: Dictionary in retardataires:
					var ecart := int(e.points) - int(u.points)
					if ecart >= 0 and ecart <= MAX_POINTS_MATCH:
						sur = false
						break
			if not sur: out[e.id]["rang"] = 0
	return out

## Maximum de points d'un match (victoire 4 + bonus offensif 1) : au-delà, un club qui n'a pas encore joué ne peut plus rejoindre.
const MAX_POINTS_MATCH := 5

static func _meme_rang(x: Dictionary, y: Dictionary, criteres: Array) -> bool:
	for crit: Variant in criteres:
		if _valeur_critere(x, str(crit)) != _valeur_critere(y, str(crit)): return false
	return true

static func _classement_au(c: Dictionary, date: String) -> Dictionary:
	if not _recalcul_fiable(c): return {}
	var caches: Dictionary = c.cache_classement
	if not caches.has(date):
		# Tous les barèmes qui retrouvent le classement affiché : tant que ce classement ne les départage pas (début de saison), un nombre de
		# points ou une place sur lesquels ils divergent est inconnu (points = -1, rang 0), jamais deviné.
		var jeux: Array = c.jeux
		var base := _tableau(c, date, jeux[0][0], jeux[0][1])
		for k in range(1, jeux.size()):
			var autre := _tableau(c, date, jeux[k][0], jeux[k][1])
			for id: Variant in base.keys():
				var e: Dictionary = base[id]
				var o: Dictionary = autre.get(id, {})
				if _entier(o.get("points", -1)) != _entier(e.points): e["points"] = -1
				if _entier(o.get("rang", -1)) != _entier(e.rang): e["rang"] = 0
		caches[date] = base
	return caches[date]

## Le recalcul retrouve-t-il exactement le classement affiché aujourd'hui (points, matchs et RANG DU MOTEUR de chaque club, un club à
## égalité parfaite pouvant occuper n'importe quelle place de son groupe) avec l'un des barèmes de bonus et l'un des critères de
## départage connus ? Sinon aucun rang d'un article ancien n'est écrit : mieux vaut se taire que se tromper.
static func _recalcul_fiable(c: Dictionary) -> bool:
	if c.fiable != null: return bool(c.fiable)
	c["fiable"] = false
	if (c.resultats as Array).is_empty(): return false
	for regle: Array in REGLES_BONUS:
		for criteres: Array in CRITERES_TRI:
			var tab := _tableau(c, "", regle, criteres, true)
			var ok := true
			for l: Dictionary in c.ligs:
				if l.id != c.lid: continue
				var index := 0
				for x: Dictionary in l.rows:
					index += 1
					var e: Dictionary = tab.get(A._cle_id(x.get("id")), {})
					var joues := _entier(e.get("played", 0))
					var rang_moteur := _entier(x.get("rank")) if x.get("rank") != null and _entier(x.get("rank")) > 0 else index
					if joues != _entier(x.get("played")) or _entier(e.get("points", 0)) != _entier(x.get("points")): ok = false
					elif joues > 0 and (rang_moteur < int(e.rang_min) or rang_moteur > int(e.rang_max)): ok = false
			if ok:
				if not c.fiable:
					c["regle"] = regle
					c["criteres"] = criteres
					c["fiable"] = true
				(c.jeux as Array).append([regle, criteres])
	return bool(c.fiable)

## Série de défaites en cours d'un club, lue dans les résultats publiés de sa compétition : {n, rompue}. `rompue` : la série s'arrête sur un
## match non perdu (sinon l'historique s'arrête avant la fin de la série et `n` est un minimum).
static func _serie_defaites(c: Dictionary, id: Variant) -> Dictionary:
	var cle := A._cle_id(id)
	var n := 0
	var liste: Array = c.resultats
	for i in range(liste.size() - 1, -1, -1):
		var r: Dictionary = liste[i]
		var k := -1
		for j in 2:
			if A._cle_id(r.pair[j]) == cle: k = j
		if k < 0: continue
		if _entier(r.score[k]) < _entier(r.score[1 - k]): n += 1
		else: return {"n": n, "rompue": true}
	return {"n": n, "rompue": false}

## Lettres V/N/D des cinq dernières rencontres du club jusqu'à `date` incluse.
static func _forme_a(c: Dictionary, id: Variant, date: String) -> Array:
	var lettres: Array = []
	var cle := A._cle_id(id)
	for r: Dictionary in c.resultats:
		if str(r.date) > date: break
		for k in 2:
			if A._cle_id(r.pair[k]) != cle: continue
			var sf := _entier(r.score[k])
			var sa := _entier(r.score[1 - k])
			lettres.append("V" if sf > sa else ("N" if sf == sa else "D"))
	return lettres.slice(maxi(0, lettres.size() - 5))

## Contexte d'un résultat à sa date : classement du club ce jour-là (vide si le recalcul n'est pas fiable), forme, et si c'est
## encore sa dernière rencontre (alors seulement la prochaine affiche du moteur lui correspond).
static func _contexte_resultat(c: Dictionary, r: Dictionary, id: Variant) -> Dictionary:
	var date := str(r.get("date", ""))
	# Résultat sans date (ancien format) : on ne dit rien du classement ni de la forme.
	if date.length() < 10: return {"ligne": {}, "forme": "", "courant": false}
	var ligne := {}
	var e: Dictionary = _classement_au(c, date).get(A._cle_id(id), {})
	if not e.is_empty(): ligne = e.duplicate()
	# Barème de bonus que le classement affiché ne départage pas encore (début de saison) : les points du club ne sont pas écrits.
	if not ligne.is_empty() and _entier(ligne.get("points", 0)) < 0:
		ligne.erase("points")
		ligne["points_inconnus"] = true
	# Match joué ce soir, pas encore dans le classement affiché : les points et le nombre de matchs sont exacts, la place n'est pas
	# vérifiable (les autres matchs de la journée manquent) : aucune place écrite.
	if bool(r.get("provisoire", false)) and not ligne.is_empty(): ligne["rang"] = 0
	var courant: bool = str(c.derniers.get(A._cle_id(id), "")) == str(r.get("fixtureId", "?"))
	return {"ligne": ligne, "forme": _forme_de(_forme_a(c, id, date)), "courant": courant}

# ---- Gabarits -----------------------------------------------------------------------------------------------------------

const TITRES_SIT := {
	"large_v": ["{A} déroule face à {B}", "{A} écrase {B} ({sf}-{sa})", "Démonstration de {A} contre {B}", "{B} sans réponse face à {A}", "{A} règle son compte à {B} ({sf}-{sa})", "{A} ne fait pas de détail face à {B}", "{A} s'offre {B} ({sf}-{sa})", "Il n'y a pas eu match entre {A} et {B}"],
	"net_v": ["{A} s'impose face à {B} ({sf}-{sa})", "{A} prend le meilleur sur {B}", "{A} bat {B} {sf}-{sa}", "Victoire de {A} contre {B}", "{A} fait le métier face à {B}", "{A} garde la main sur {B} ({sf}-{sa})", "{B} cède devant {A}", "Mission accomplie pour {A} contre {B}", "{A} fait plier {B} ({sf}-{sa})"],
	"serre_v": ["{A} s'impose d'un souffle face à {B} ({sf}-{sa})", "{A} arrache la victoire face à {B}", "{A} gagne de peu contre {B} ({sf}-{sa})", "{A} l'emporte de justesse face à {B}", "{B} frôle l'exploit face à {A} ({sa}-{sf})", "{A} passe {B} d'un cheveu ({sf}-{sa})", "Victoire serrée de {A} contre {B}", "{A} serre les dents et bat {B}", "Ouf de soulagement pour {A} face à {B}"],
	"large_d": ["{A} sombre face à {B} ({sf}-{sa})", "{A} balayé par {B}", "Jour noir pour {A} face à {B}", "{B} écrase {A} ({sa}-{sf})", "{A} sans solution face à {B}", "Lourde défaite de {A} contre {B}", "{A} subit la loi de {B} ({sf}-{sa})", "Une claque pour {A} contre {B}"],
	"net_d": ["{A} s'incline face à {B} ({sf}-{sa})", "{A} battu par {B}", "{A} cède devant {B} ({sf}-{sa})", "Défaite de {A} contre {B}", "{B} prend le meilleur sur {A}", "{A} n'a pas la clé face à {B} ({sf}-{sa})", "{B} trop fort pour {A}", "{A} tombe sur plus fort que lui : {B}", "Pas de miracle pour {A} face à {B}"],
	"serre_d": ["{A} échoue d'un rien face à {B} ({sf}-{sa})", "{A} passe à côté de l'exploit contre {B}", "{A} s'incline de peu face à {B}", "Dur pour {A} : battu par {B} ({sf}-{sa})", "{B} s'en sort face à {A} ({sa}-{sf})", "Pour presque rien, {A} cède face à {B}", "{A} s'incline d'un cheveu devant {B}", "Si près, si loin : {A} battu par {B}"],
	"nul": ["{A} et {B} dos à dos ({sf}-{sa})", "Match nul entre {A} et {B} ({sf}-{sa})", "{A} et {B} se quittent sur un nul", "Rien ne sépare {A} et {B}", "{A} accroche {B} ({sf}-{sa})", "{A} et {B} se neutralisent", "Un nul et des questions entre {A} et {B}", "{A} – {B} : match nul, balle au centre"],
}

const TITRES_ANGLE := {
	"melee": ["{A} étouffe {B} en mêlée", "La mêlée de {A} fait la loi face à {B}", "Mêlée : {A} impose sa loi à {B}", "{A} fait reculer {B} devant"],
	"touche": ["{A} maître des airs face à {B}", "{A} vole la touche de {B}", "{B} privé de ballons de touche par {A}", "En touche, {A} domine {B}"],
	"penalite": ["Le pied de {A} fait plier {B}", "{A} s'en remet à son buteur face à {B}", "{B} puni au pied par {A}", "{A} gagne au pied contre {B}"],
	"plaquage": ["La défense de {A} muselle {B}", "{B} bute sur le mur de {A}", "{A} gagne en défendant face à {B}", "{A} ne laisse rien à {B}"],
	"ballon-porte": ["Le maul de {A} fait des dégâts face à {B}", "{A} avance en bloc contre {B}", "{B} impuissant face au maul de {A}", "{A} marque en force contre {B}"],
	"essai": ["Festival d'essais entre {A} et {B}", "{essn} entre {A} et {B}","{A} et {B} enflamment la pelouse", "Pluie d'essais pour {A} – {B}"],
}

## Chapeaux : le score, l'écart, le lieu et rien d'autre (aucun fait de déroulé qui ne se lise dans les données).
const CHAPO_SIT := {
	"large_v": ["{A} n'a laissé aucune chance à {B} : {sf}-{sa}, soit {pe} d'avance au coup de sifflet final.", "Démonstration {lieu} : {A} écrase {B} {sf} à {sa}.", "{B} n'a rien pu faire : {A} s'impose {sf}-{sa} {lieu} avec {pe} d'écart.", "{A} domine {B} {sf} à {sa}, {pe} d'écart au final.", "Large victoire de {A} {lieu} : {sf}-{sa} face à {B}."],
	"net_v": ["{A} s'impose {sf}-{sa} face à {B}, avec {pe} d'avance.", "Victoire {lieu} pour {A} : {sf}-{sa} contre {B}.", "{A} prend le meilleur sur {B} ({sf}-{sa}).", "{A} bat {B} {sf} à {sa}.", "{A} l'emporte {sf}-{sa} {lieu} contre {B}, {pe} d'écart."],
	"serre_v": ["{A} s'impose {sf}-{sa} face à {B}, à {pe} près.", "{A} sort vainqueur d'un match serré ({sf}-{sa}) contre {B}.", "{A} bat {B} {sf} à {sa}, {pe} d'écart seulement.", "Seulement {pe} d'écart entre {A} et {B} au coup de sifflet final ({sf}-{sa}).","Victoire serrée {lieu} : {A} {sf}, {B} {sa}."],
	"large_d": ["{A} s'incline {sf}-{sa} face à {B}, soit {pe} d'écart.", "{A} perd {sf}-{sa} {lieu} contre {B}, {pe} d'écart.", "Lourde défaite {deA} {lieu} : {sf}-{sa} face à {B}.", "{B} s'impose {sa} à {sf} face à {A}, {pe} d'avance.", "Large défaite {lieu} : {A} {sf}, {B} {sa}."],
	"net_d": ["{A} s'incline {sf}-{sa} face à {B}, {pe} d'écart au final.", "Défaite {lieu} pour {A} : {sf}-{sa} contre {B}.", "{B} prend le meilleur sur {A} ({sa}-{sf}).", "{A} perd {sf}-{sa} contre {B}.", "Un revers {lieu} : {A} {sf}, {B} {sa}."],
	"serre_d": ["{A} s'incline {sf}-{sa} face à {B}, à {pe} près.", "{A} échoue d'un rien ({sf}-{sa}) contre {B}.", "{B} s'impose {sa} à {sf} face à {A}, {pe} d'écart seulement.", "Il a manqué {pe} seulement à {A} pour accrocher {B} ({sf}-{sa}).","Défaite serrée {lieu} : {A} {sf}, {B} {sa}."],
	"nul": ["{A} et {B} se quittent sur un nul, {sf} partout.", "Rien pour personne : {A} et {B} font match nul ({sf}-{sa}).", "{A} et {B} se neutralisent {lieu} ({sf}-{sa}).", "Le partage des points entre {A} et {B}, {sf} partout.", "{A} accroche {B} {lieu} : {sf}-{sa}."],
}

const CHAPO_SUITE := ["Au classement, {A} est à {place} avec {pts}.", "Cela place {A} en {rang} position avec {pts}.", "{A} pointe à {place} du championnat ({pts}).", "{A} occupe {place} avec {pts} en {joues}.", "Bilan comptable : {pts} et {place}.", "Voilà {A} à {place}, {pts} au compteur.", "Avec {pts}, {A} occupe {place}.", "{pts} après {joues} : {A} est à {place}."]
## Place connue, points inconnus (barème de bonus pas encore tranché par le classement) : la place seulement.
const CHAPO_SUITE_RANG := ["Au classement, {A} est à {place}.", "{A} pointe à {place} du championnat.", "{A} occupe {place}."]
## Sans rang net (égalité parfaite avec un autre club) : les points seulement.
const CHAPO_SUITE_SANS_RANG := ["{A} compte {pts} en {joues}.", "{A} totalise {pts} en {joues}.", "Total au championnat : {pts} en {joues}.", "Cela fait {pts} en {joues} pour {A}.", "{A} refait ses comptes : {pts} en {joues}.", "Au compteur {deA} : {pts} en {joues}."]

## Citations : des réflexions de journaliste, jamais un fait du match.
const CITATIONS := {
	"v": ["Les points sont là, c'est le principal.", "La confiance se gagne match après match.", "Gagner sans tout réussir, c'est aussi une qualité.", "Le vestiaire a dû chanter.", "On juge une équipe sur ce qu'elle fait après une victoire.", "Les supporters rentreront par le chemin le plus long.", "Une victoire, cela se savoure jusqu'au lundi matin.", "Les bonnes habitudes commencent comme cela.", "Il y a des succès qui valent plus que leur score.", "Le travail de la semaine s'est vu."],
	"d": ["Il faudra répondre, et vite.", "Tout se joue dans les détails.", "On apprend plus d'une défaite, à condition de la regarder en face.", "Le groupe doit vite tourner la page.", "La vidéo de lundi sera longue.", "Une défaite n'est grave que si elle se répète.", "Le vestiaire a dû être bien silencieux.", "Il n'y a pas de honte à perdre, il y en aurait à ne rien changer.", "Les supporters attendent une réaction.", "Le staff a de quoi remplir son tableau blanc."],
	"n": ["Un nul qui ne satisfait personne.", "Un partage qui laisse chacun sur sa faim.", "Rien n'est perdu, mais rien n'est gagné.", "Un nul, c'est un match dont on refait la fin toute la semaine.", "Chacun repart avec sa version de l'histoire."],
	"autre": ["Une semaine à suivre.", "Un rendez-vous à ne pas manquer.", "Le championnat n'attend personne."],
}

## [titre, chapo, [paragraphes], citation] d'un article, composés à partir de ses faits.
static func rediger(a: Dictionary, c: Dictionary) -> Array:
	var theme := str(a.theme)
	var clubs: Array = a.get("clubs", [])
	var id_a: Variant = clubs[0] if clubs.size() > 0 else null
	var id_b: Variant = clubs[1] if clubs.size() > 1 else null
	var ligne_a := _ligne(c, str(a.ligue), id_a) if id_a != null else {}
	var v := {"A": _nom(c, id_a) if id_a != null else "", "B": _nom(c, id_b) if id_b != null else ""}
	v["deA"] = _de(v.A)
	var r: Dictionary = a.get("resultat", {})
	var est_match := not r.is_empty() and theme != "supporters"
	var contexte := {}
	if est_match:
		# Un article de match cite le classement, la forme et la prochaine affiche tels qu'ils étaient à sa date.
		contexte = _contexte_resultat(c, r, id_a)
		ligne_a = contexte.ligne
	var rang_n := int(ligne_a.get("rang", 0))
	v["rang"] = _ordinal(rang_n) if rang_n > 0 else ""
	v["place"] = _place(rang_n) if rang_n > 0 else ""
	var pts_connus: bool = not ligne_a.is_empty() and not bool(ligne_a.get("points_inconnus", false))
	v["pts"] = _points(_entier(ligne_a.get("points"))) if pts_connus else ""
	v["joues"] = "%d match%s" % [_entier(ligne_a.get("played")), "" if _entier(ligne_a.get("played")) <= 1 else "s"] if not ligne_a.is_empty() else ""
	var corps: Array = []
	var titre := ""
	var chapo := ""
	var citation := ""
	if est_match:
		var k := 0 if A._cle_id(r.pair[0]) == A._cle_id(id_a) else 1
		var sf := _entier(r.score[k])
		var sa := _entier(r.score[1 - k])
		var ecart := absi(sf - sa)
		var sit := "nul"
		if sf != sa:
			var vic := sf > sa
			sit = ("large" if ecart >= 15 else ("serre" if ecart <= 7 else "net")) + ("_v" if vic else "_d")
		var t: Array = r.get("tries", [0, 0]) if r.get("tries") is Array else [0, 0]
		var ess_f := _entier(t[k])
		var ess_a := _entier(t[1 - k])
		v["sf"] = sf
		v["sa"] = sa
		v["pe"] = _points(ecart)
		v["ess"] = ess_f + ess_a
		v["essn"] = _essais_chiffre(ess_f + ess_a)
		v["lieu"] = "à domicile" if k == 0 else "à l'extérieur"
		v["Lieu"] = "À domicile" if k == 0 else "À l'extérieur"
		# Titre : l'angle (mêlée, touche…) seulement quand le club mis en avant a gagné.
		var angle_ok: bool = theme in THEMES_ANGLE and sit.ends_with("_v")
		# Notre match : le sujet du jour (un joueur, une série, un derby…) quand il y en a un ; sinon le résultat, comme pour les autres.
		var notre: Dictionary = a.get("notre", {})
		var fait: Dictionary = notre.get("fait", {})
		var sujet := str(fait.get("sujet", "simple"))
		if sujet != "simple":
			var issue: String = notre.issue
			var cle_issue: String = issue if T.TITRES[sujet].has(issue) else "x"
			v.merge(_valeurs_fait(fait, v, r), true)
			titre = _suivant(c, "titre:%s:%s" % [sujet, cle_issue], J.banque(T.TITRES, sujet, issue))
			chapo = _suivant(c, "chapo:%s:%s" % [sujet, issue if T.CHAPOS[sujet].has(issue) else "x"], J.banque(T.CHAPOS, sujet, issue))
		else:
			titre = _suivant(c, "titre:" + (theme if angle_ok else sit), TITRES_ANGLE[theme] if angle_ok else TITRES_SIT[sit])
			chapo = _suivant(c, "chapo:" + sit, CHAPO_SIT[sit])
		if pts_connus: chapo += " " + (_suivant(c, "suite", CHAPO_SUITE) if rang_n > 0 else _suivant(c, "suite-sans-rang", CHAPO_SUITE_SANS_RANG))
		elif not ligne_a.is_empty() and rang_n > 0: chapo += " " + _suivant(c, "suite-rang", CHAPO_SUITE_RANG)
		# Corps : le match, les essais par période, la possession, la conquête, la discipline, la forme et la suite.
		var stat_f: Dictionary = r.stats[k] if r.get("stats") is Array and (r.stats as Array).size() == 2 and r.stats[k] is Dictionary else {}
		var stat_a: Dictionary = r.stats[1 - k] if r.get("stats") is Array and (r.stats as Array).size() == 2 and r.stats[1 - k] is Dictionary else {}
		var bilan := ""
		if ess_f > 0 and ess_a > 0: bilan = "{A} a marqué %s, {B} %s" % [_essais(ess_f), _essais(ess_a)]
		elif ess_f > 0: bilan = "{A} a marqué %s sans en concéder" % _essais(ess_f)
		elif ess_a > 0: bilan = "{A} n'a pas trouvé l'en-but, {B} a marqué %s" % _essais(ess_a)
		else: bilan = "aucun essai n'a été marqué"
		var affl: Variant = r.get("affluence")
		var foule := "" if affl == null else " %s spectateurs étaient dans les tribunes." % A._milliers(_entier(affl))
		var entrees := ["{Lieu}, %s.%s", "Sur la pelouse, %s.%s", "Au tableau d'affichage : %s.%s", "Côté essais, %s.%s", "Le match en bref : %s.%s", "Au bout du compte, %s.%s", "Ce qu'il faut retenir du score : %s.%s", "Les comptes sont vite faits : %s.%s"]
		corps.append(_cap(_remplir(_suivant(c, "p-match", entrees) % [bilan, foule], v)))
		var nos_joueurs: bool = not notre.is_empty() and not (notre.liste as Array).is_empty()
		if not notre.is_empty(): corps.append_array(_paragraphes_joueurs(a, c, notre, v, ess_f, stat_f))
		var chiffres: Array = []
		# Essais par période, lus dans les minutes du moteur et coupés à la minute de mi-temps RÉELLE du match (`analyse.miTemps`, souvent
		# après la 40e : temps additionnel). Mi-temps inconnue (le moteur ne la garde que pour le dernier match du club) : pas de phrase,
		# jamais de coupe supposée.
		var par_periode := [0, 0, 0, 0]
		var essais_lus: Variant = r.get("essais")
		var mi_temps: int = int(c.mi_temps.get(str(r.get("fixtureId", "")), -1))
		if mi_temps > 0 and essais_lus is Array and not (essais_lus as Array).is_empty() and ess_f + ess_a > 0:
			for e: Variant in essais_lus:
				if not e is Array or (e as Array).size() < 2: continue
				var cote := _entier(e[1])
				var seconde := 0 if _entier(e[0]) <= mi_temps else 2
				par_periode[seconde + (0 if cote == k else 1)] += 1
			if par_periode[0] + par_periode[1] + par_periode[2] + par_periode[3] == ess_f + ess_a:
				chiffres.append(_remplir(_suivant(c, "p-periode", ["Première période : {A} %s, {B} %s. Seconde période : {A} %s, {B} %s.", "En première période, {A} %s et {B} %s ; en seconde, {A} %s et {B} %s."]) % _args_periode(par_periode, c), v))
		if not stat_f.is_empty() and not stat_a.is_empty() and stat_f.has("possession"):
			var poss := _possession_part(r, k)
			if poss >= 0:
				# Écart net (au moins 4 points de part) : « avantage » ; en deçà (et à 50-50) : possession équilibrée.
				var texte_poss := ""
				if absi(2 * poss - 100) < POSSESSION_ECART_NET:
					texte_poss = _suivant(c, "p-poss-eq", ["La possession a été équilibrée : {A} %d %%, {B} %d %%.", "Possession partagée entre {A} (%d %%) et {B} (%d %%).", "Personne n'a confisqué le ballon : %d %% de possession pour {A}, %d %% pour {B}.", "Le ballon a changé de mains sans choisir : possession de %d %% pour {A} et de %d %% pour {B}.", "Aucun des deux n'a monopolisé le ballon : {A} %d %% de possession, {B} %d %%."]) % [poss, 100 - poss]
				else:
					var maitre: String = "{A}" if poss > 50 else "{B}"
					var haut := maxi(poss, 100 - poss)
					texte_poss = _suivant(c, "p-poss", ["La possession a penché du côté de %s : %d %% contre %d %%.", "%s a gardé le ballon plus longtemps : %d %% de possession contre %d %%.", "Au rayon de la possession, %s a eu l'avantage (%d %% - %d %%).", "Le ballon a surtout été dans les mains de %s : possession de %d %% contre %d %%.", "Question possession, c'est %s qui a tenu le ballon : %d %% à %d %%.", "%s a eu la possession pour lui : %d %% à %d %%.", "Le chronomètre du ballon donne raison à %s : %d %% de possession contre %d %%.", "Avec le ballon, on a surtout vu %s : %d %% de possession, contre %d %%."]) % [maitre, haut, 100 - haut]
				chiffres.append(_remplir(texte_poss, v))
			var conq_f := "%s et %s" % [_part(_entier(stat_f.get("scrumsWon")), _entier(stat_f.get("scrums")), "mêlée"), _part(_entier(stat_f.get("lineoutsWon")), _entier(stat_f.get("lineouts")), "touche")]
			var conq_a := "%s et %s" % [_part(_entier(stat_a.get("scrumsWon")), _entier(stat_a.get("scrums")), "mêlée"), _part(_entier(stat_a.get("lineoutsWon")), _entier(stat_a.get("lineouts")), "touche")]
			chiffres.append(_remplir(_suivant(c, "p-conq", ["En conquête, {A} a gagné %s ; {B}, %s.", "Devant, {A} a conservé %s, contre %s pour {B}.", "Mêlées et touches gagnées : %s pour {A} ; %s pour {B}.", "Le bilan de la conquête : %s pour {A}, %s pour {B}.", "Sur les phases statiques, {A} a pris %s, et {B} %s.", "Chez les avants, on retiendra %s pour {A} et %s pour {B}.", "La bataille des gros donne ceci : %s côté {A}, %s côté {B}.", "{A} a assuré %s ; en face, {B} compte %s."]) % [conq_f, conq_a], v))
			var pf := _entier(stat_f.get("penalties"))
			var pa := _entier(stat_a.get("penalties"))
			var jf := _entier(stat_f.get("yellows"))
			var ja := _entier(stat_a.get("yellows"))
			var cart := ""
			if jf > 0 and ja > 0: cart = " {A} a reçu %s, {B} %s." % [_cartons(jf), _cartons(ja)]
			elif jf > 0: cart = " {A} a reçu %s." % _cartons(jf)
			elif ja > 0: cart = " {B} a reçu %s." % _cartons(ja)
			chiffres.append(_remplir(_suivant(c, "p-disc", ["L'arbitre a sifflé %s contre {A} et %s contre {B}.%s", "Côté discipline, l'arbitre a sifflé %s contre {A} et %s contre {B}.%s", "Au sifflet : %s contre {A}, %s contre {B}.%s", "Les fautes : %s contre {A}, %s contre {B}.%s", "{A} a été sanctionné de %s, {B} de %s.%s", "Le carnet de l'arbitre : %s contre {A}, %s contre {B}.%s", "{A} a concédé %s, {B} %s.%s", "Question sagesse, on a compté %s contre {A} et %s contre {B}.%s"]) % [_penalites(pf), _penalites(pa), cart], v))
		# Quand l'article parle déjà de nos joueurs, deux paragraphes de chiffres suffisent, et ce ne sont pas toujours les mêmes.
		if nos_joueurs and chiffres.size() > 2:
			var saute: int = int(notre.rang) % chiffres.size()
			chiffres = [chiffres[saute], chiffres[(saute + 1) % chiffres.size()]]
		corps.append_array(chiffres)
		var fin := ""
		var forme_a: String = contexte.forme
		if not forme_a.is_empty(): fin = _suivant(c, "p-forme", ["Après ce match, {A} compte %s sur ses derniers matchs.", "Sur ses derniers matchs, {A} totalise %s.", "La forme récente {deA} : %s.", "Les derniers résultats {deA} donnent %s.", "Ces derniers temps, {A} tourne à %s.", "{A} reste sur %s.", "Le bilan récent {deA} se lit ainsi : %s.", "{A} affiche %s sur ses dernières sorties."]) % forme_a
		# Un « prochain rendez-vous » n'est écrit que si ce match est la dernière rencontre du club ET que la rencontre suivante du calendrier
		# (la première après la date de l'article) n'est pas encore jouée ; en cas de doute, rien.
		var suite := _suite(c, id_a, str(r.get("date", ""))) if contexte.courant else {}
		if not suite.is_empty() and str(suite.date) != "": fin += " " + _phrase_suite(suite)
		if not fin.strip_edges().is_empty(): corps.append(_remplir(fin.strip_edges(), v))
		var famille := "v" if sit.ends_with("_v") else ("d" if sit.ends_with("_d") else "n")
		# Une fois sur deux, la citation suit le sujet du jour.
		if sujet != "simple" and int(notre.rang) % 2 == 0: citation = _suivant(c, "cit:" + sujet, T.CITATIONS[sujet])
		else: citation = _suivant(c, "cit:" + famille, CITATIONS[famille])
	else:
		match theme:
			"supporters":
				var aff := A._milliers(_entier(r.get("affluence"))) if not r.is_empty() else ""
				v["n"] = aff
				titre = _suivant(c, "titre:foule", ["{n} spectateurs pour {A} – {B}", "{A} – {B} : {n} spectateurs", "{n} fidèles pour {A} – {B}", "Belle affluence pour {A} – {B} ({n})", "{n} personnes dans les tribunes de {A}"])
				chapo = _suivant(c, "chapo:foule", ["{A} – {B} a rassemblé {n} spectateurs, la plus forte affluence des dernières journées.", "{n} spectateurs dans les tribunes pour la venue de {B} chez {A}.", "Affluence de {n} spectateurs pour {A} – {B}."])
				if not r.is_empty():
					var kk := 0 if A._cle_id(r.pair[0]) == A._cle_id(id_a) else 1
					corps.append(_remplir("Le score final : {A} %d, {B} %d." % [_entier(r.score[kk]), _entier(r.score[1 - kk])], v))
				citation = _suivant(c, "cit:foule", ["Le public a répondu présent.", "Rien ne remplace une tribune qui chante.", "Un rendez-vous qui compte pour les supporters."])
			"stade":
				var date: String = str(a.get("date_match", a.get("date", "")))
				titre = _suivant(c, "titre:stade", ["{A} reçoit {B}", "Choc à venir : {A} – {B}", "{A} attend {B} de pied ferme", "{A} – {B}, au programme", "Tous les yeux sur {A} – {B}", "Rendez-vous pris entre {A} et {B}", "{B} sur la route {deA}", "{A} – {B} : à qui le tour ?", "{A} se prépare à recevoir {B}"])
				chapo = _suivant(c, "chapo:stade", ["{A} reçoit {B} : au programme de la semaine.", "{A} – {B} : tous les regards se tournent vers cette rencontre.", "Rendez-vous est pris : {A} reçoit {B}.", "{B} se déplace pour défier {A}.", "Prochain visiteur {deA} : {B}.", "{A} aura {B} en face, devant son public.", "{B} est attendu chez {A}.", "Les regards se tournent déjà vers {A} – {B}."])
				var ligne_b := _ligne(c, str(a.ligue), id_b) if id_b != null else {}
				var rangs := ""
				# Classement et forme lus sur le tableau affiché : pas pour un club dont le dernier match n'y est pas encore.
				var a_jour_a: bool = id_a != null and _a_jour(c, id_a)
				var a_jour_b: bool = id_b != null and _a_jour(c, id_b)
				if a_jour_a and a_jour_b and int(ligne_a.get("rang", 0)) > 0 and int(ligne_b.get("rang", 0)) > 0: rangs = " {A} est à %s, {B} à %s." % [_place(int(ligne_a.rang)), _place(int(ligne_b.rang))]
				corps.append(_remplir("Le coup d'envoi est prévu %s.%s" % [date_longue(date).to_lower(), rangs], v))
				var forme := _forme(ligne_a) if a_jour_a else ""
				if not forme.is_empty(): corps.append(_remplir("{A} affiche %s sur ses derniers matchs." % forme, v))
				var forme_b := _forme(ligne_b) if a_jour_b else ""
				if not forme_b.is_empty(): corps.append(_remplir("{B} affiche %s sur ses derniers matchs." % forme_b, v))
				citation = _suivant(c, "cit:stade", ["Une affiche à ne pas manquer.", "Ce genre de rencontre se prépare toute la semaine.", "Tout le monde attend ce rendez-vous.", "Les plus beaux matchs commencent par une semaine sérieuse.", "On en saura plus au coup d'envoi.", "Les pronostics sont faits pour être démentis.", "À chacun de choisir son camp.", "Le terrain tranchera."])
			"presse":
				var leader := rang_n == 1
				var pool_titre: Array = ["{A} en tête avec {pts}", "{A} tient la corde ({pts})", "{A}, patron du championnat", "{A} en tête du classement", "{A} leader avec {pts}"] if leader else (["{A} occupe {place}", "{A} : {pts} et {place}", "{A} pointe à {place}", "Classement : {A} à {place}", "{A} à {place} du classement", "Où en est {A} ? À {place}", "Avec {pts}, {A} à {place}", "{A}, {place} et {pts}"] if rang_n > 0 else ["{A} : {pts} en {joues}", "{A} compte {pts}", "{A} totalise {pts}"])
				titre = _suivant(c, "titre:" + ("leader" if leader else ("rang" if rang_n > 0 else "sans-rang")), pool_titre)
				chapo = _suivant(c, "chapo:presse" if rang_n > 0 else "chapo:presse-sans-rang", ["{A} occupe {place} avec {pts} après {joues}.", "Au classement, {A} est à {place} : {pts} en {joues}.", "{A}, à {place} du championnat avec {pts}.", "{pts} en {joues} : {A} pointe à {place}."] if rang_n > 0 else ["{A} compte {pts} après {joues}.", "{A} totalise {pts} en {joues}."])
				if not ligne_a.is_empty():
					corps.append(_remplir("%s, %s, %s : le bilan de la saison à ce stade, pour %s et %s." % [_pluriel(_entier(ligne_a.get("won")), "victoire", "victoires"), _pluriel(_entier(ligne_a.get("drawn")), "nul", "nuls"), _pluriel(_entier(ligne_a.get("lost")), "défaite", "défaites"), _pluriel(_entier(ligne_a.get("pf")), "point marqué", "points marqués"), _pluriel(_entier(ligne_a.get("pa")), "point encaissé", "points encaissés")], v))
					var f2 := _forme(ligne_a)
					if not f2.is_empty(): corps.append(_remplir("{A} compte %s sur ses derniers matchs." % f2, v))
					var suite2 := _suite(c, id_a)
					if not suite2.is_empty() and str(suite2.date) != "": corps.append(_phrase_suite(suite2))
				citation = _suivant(c, "cit:classement", ["Le classement ne ment jamais longtemps.", "Une place qui se mérite semaine après semaine.", "La régularité fait les saisons.", "On regarde le classement en cachette, puis on dit qu'on ne le regarde pas.", "Rien n'est joué tant que tout n'est pas joué.", "Chaque point compte, surtout ceux qu'on a laissés filer.", "Un classement, c'est une photo, pas un destin.", "Les comptes se font à la fin."])
			"transfert":
				var x: Dictionary = a.get("transfert", {})
				var montant := _entier(x.get("montant"))
				var joueur := _nom_joueur(str(x.get("nom", "")))
				v["J"] = joueur
				v["aA"] = _a_nom(v.A)
				var poste := str(x.get("pos", "joueur")).to_lower()
				titre = _suivant(c, "titre:transfert", ["{J} rejoint {A}", "{A} recrute {J}", "Mercato : {J} file {aA}", "{J} signe {aA}", "Le coup de {A} : {J}"])
				chapo = _suivant(c, "chapo:transfert", ["{J} ({poste}) change de club : cap sur {A}.".replace("{poste}", poste), "Mercato : {A} s'offre {J}, %s." % poste, "{J}, %s, rejoint {A}." % poste])
				var vendeur := _nom(c, x.get("vendeurId")) if x.get("vendeurId") != null else ""
				var vend_txt := "son club" if vendeur.is_empty() else vendeur
				corps.append(_remplir("Le transfert est conclu%s. Le %s quitte %s pour {A}." % [" pour %s" % A._montant(montant) if montant > 0 else ", sans indemnité", poste, vend_txt], v))
				citation = _suivant(c, "cit:transfert", ["Le marché ne dort jamais.", "Une signature qui en dit long sur les ambitions.", "Un renfort attendu."])
			"blessure":
				var n := _entier(a.get("semaines", 0))
				var pers: Dictionary = a.get("personne", {})
				if n == 0:
					for p: Variant in a.get("pastilles", []):
						if str(p[0]).contains("semaine"): n = int(str(p[0]).split(" ")[0])
				var joueur2 := _nom_joueur(str(pers.get("name", "")))
				v["J"] = joueur2
				v["deJ"] = _de(joueur2)
				v["n"] = _pluriel(n, "semaine", "semaines")
				titre = _suivant(c, "titre:blessure", ["{J} ({A}) absent {n}", "Coup dur pour {A} : {J} blessé", "{A} privé {deJ}", "{A} sans {J} pour {n}", "{J} indisponible {n}", "{A} devra faire sans {J}", "{J} à l'infirmerie pour {n}", "{A} perd {J}"])
				chapo = _suivant(c, "chapo:blessure", ["{J} sera absent {n} : coup dur pour {A}.", "Coup dur pour {A} : {J} est écarté pour {n}.", "{A} sans {J} pendant {n}.", "{J} manquera les prochaines rencontres : {n} d'absence."])
				corps.append(_remplir("L'indisponibilité %s est annoncée pour {n}." % _de(joueur2), v))
				citation = _suivant(c, "cit:blessure", ["Une absence qui oblige à repenser le groupe.", "Les blessures font aussi les effectifs.", "Il faudra trouver des solutions en interne.", "L'absence de l'un fait la chance de l'autre.", "Le plus dur, pour un blessé, c'est le jour du match.", "Mieux vaut un retour lent qu'une rechute.", "On ne mesure un joueur que quand il manque.", "Le banc va devoir parler."])
			"entrainement":
				var n2 := 3
				for p2: Variant in a.get("pastilles", []):
					if str(p2[0]).contains("défaite"): n2 = int(str(p2[0]).split(" ")[0])
				# La pastille du moteur est plafonnée à ses cinq lettres de forme : la vraie série se lit dans les résultats publiés.
				if id_a != null:
					var serie := _serie_defaites(c, id_a)
					if int(serie.n) > 0: n2 = int(serie.n) if bool(serie.rompue) else maxi(n2, int(serie.n))
				v["n"] = n2
				titre = _suivant(c, "titre:serie", ["{A} dans le dur : {n} défaites de suite", "{A} doit réagir", "{A} cherche la sortie ({n} revers de suite)", "Série noire pour {A}", "{A} au pied du mur après {n} défaites"])
				chapo = _suivant(c, "chapo:serie", ["{A} reste sur {n} défaites de suite.", "La série noire se poursuit pour {A} : {n} défaites consécutives.", "{A} doit réagir après {n} revers."])
				if not ligne_a.is_empty(): corps.append(_remplir("{A} est à {place} du classement avec {pts} en {joues}." if rang_n > 0 else "{A} compte {pts} en {joues}.", v))
				citation = _suivant(c, "cit:serie", ["Les séries se brisent d'abord à l'entraînement.", "Un déclic est attendu.", "Le groupe devra se serrer les coudes."])
			_:
				titre = str(a.get("titre", ""))
				chapo = "{A} fait l'actualité de la semaine."
				citation = "Une semaine à suivre."
	var texte_corps: Array = []
	for paragraphe: Variant in corps: texte_corps.append(_typo(str(paragraphe)))
	return [_typo(_remplir(titre, v)), _typo(_remplir(chapo, v)), texte_corps, _typo(_remplir(citation, v))]

## Valeurs d'un fait pour ses gabarits : joueur, chiffre, score vu de notre côté.
static func _valeurs_fait(fait: Dictionary, v: Dictionary, r: Dictionary) -> Dictionary:
	var out := {"N": v.A, "O": v.B, "S": "%s-%s" % [str(v.sf), str(v.sa)], "p": _points(_entier(v.sf))}
	var n := _entier(fait.get("n", 0))
	out["n"] = A._milliers(n) if n >= 1000 else str(n)
	out["t"] = _pluriel(n + 1, "match", "matchs")
	if fait.has("joueur"):
		out["J"] = fait.joueur.nom
		out["j"] = fait.joueur.court
		out["m"] = _pluriel(int(fait.joueur.get("rang", 0)), "match", "matchs")
	return out

## Nos joueurs dans le corps de l'article : marqueurs d'essais, reste du match du joueur mis en titre, second fait, capitaine. Les joueurs
## nommés sont notés dans `a.cites` (liens vers leur fiche).
static func _paragraphes_joueurs(a: Dictionary, c: Dictionary, notre: Dictionary, v: Dictionary, essais: int, stat: Dictionary) -> Array:
	var out: Array = []
	var fait: Dictionary = notre.fait
	var vedette: Dictionary = fait.get("joueur", {})
	if not vedette.is_empty(): _citer(a, vedette)
	var second: Dictionary = notre.second
	# Marqueurs : la liste n'est dite complète que si elle rend compte de tous les essais (essais de pénalité à part).
	var m: Array = J.marqueurs(notre.liste)
	var a_marquer := essais - _entier(stat.get("penaltyTries", 0))
	var base := {"N": v.A, "O": v.B, "L": m[0]}
	if int(m[2]) > 0:
		var premier: Dictionary = notre.liste[0]
		base["J"] = premier.nom
		if int(m[1]) != a_marquer: out.append(_remplir(_suivant(c, "p-marqueurs-partie", T.MARQUEURS_PARTIE), base))
		elif int(m[2]) == 1 and essais == 1: out.append(_remplir(_suivant(c, "p-marqueur-un", T.MARQUEUR_UN), base))
		elif int(m[2]) == 1 and a_marquer == essais: out.append(_remplir(_suivant(c, "p-marqueur-seul", T.MARQUEUR_SEUL), base))
		elif int(m[2]) == 1: out.append(_remplir(_suivant(c, "p-marqueurs-partie", T.MARQUEURS_PARTIE), base))
		else: out.append(_remplir(_suivant(c, "p-marqueurs", T.MARQUEURS_TOUS), base))
		if a_marquer < essais and int(m[1]) == a_marquer: out[-1] += " S'y ajoute un essai de pénalité." if essais - a_marquer == 1 else " S'y ajoutent %d essais de pénalité." % (essais - a_marquer)
	var phrases: Array[String] = []
	var deja: String = {"buteur": "pied", "plaqueur": "plaquages", "percees": "metres"}.get(str(fait.sujet), "")
	var reste := J.prestation(vedette, deja) if not vedette.is_empty() else ""
	if not reste.is_empty(): phrases.append(_cap(_remplir(_suivant(c, "p-detail", T.DETAILS), {"J": vedette.nom, "j": vedette.court, "P": reste})))
	if not second.is_empty():
		var cle: String = notre.issue if T.SECONDS[second.sujet].has(notre.issue) else "x"
		phrases.append(_remplir(_suivant(c, "p-second:%s:%s" % [second.sujet, cle], J.banque(T.SECONDS, second.sujet, notre.issue)), _valeurs_fait(second, v, a.resultat)))
		if second.has("joueur"): _citer(a, second.joueur)
	# Le capitaine : une semaine sur trois, au dernier match seulement (le modèle ne garde pas le capitaine des matchs passés).
	if int(notre.rang) % 3 == 1 and str(c.derniers.get(c.nous, "")) == str(a.resultat.get("fixtureId", "?")):
		var chef := J.capitaine(c, notre.liste)
		var fait_chef := J.prestation(chef) if not chef.is_empty() else ""
		if not fait_chef.is_empty() and not (a.cites as Array).any(func(x): return x.id == chef.id):
			c.compteurs["p-capitaine"] = int(notre.rang) / 3
			phrases.append(_cap(_remplir(_suivant(c, "p-capitaine", T.SECONDS.capitaine.x), {"J": chef.nom, "N": v.A, "P": fait_chef})))
			_citer(a, chef)
	for p: Dictionary in notre.liste:
		if int(p.essais) > 0: _citer(a, p)
	if not phrases.is_empty(): out.append(" ".join(phrases))
	return out

static func _citer(a: Dictionary, p: Dictionary) -> void:
	for x: Dictionary in a.cites:
		if str(x.id) == str(p.id): return
	a.cites.append({"id": str(p.id), "nom": str(p.nom)})

## Écart de possession (en points de part du total, 2 × part − 100) à partir duquel on parle d'avantage : 4 points, soit une part de 52 % ou plus ;
## en deçà, la différence est dans l'arrondi des chiffres affichés et on écrit « équilibrée ».
const POSSESSION_ECART_NET := 4

## Part de possession du côté `k` du match, CALCULÉE COMME L'ÉCRAN DES STATISTIQUES (compte_rendu_carte.gd : arrondi de 100 × a / (a + b)
## pour le domicile, 100 moins cela pour l'extérieur) : le moteur stocke des nombres bruts qui ne font pas 100. -1 sans donnée.
static func _possession_part(r: Dictionary, k: int) -> int:
	var s: Variant = r.get("stats")
	if not s is Array or (s as Array).size() != 2 or not s[0] is Dictionary or not s[1] is Dictionary: return -1
	var total := float(A._n(s[0].get("possession")) + A._n(s[1].get("possession")))
	if total <= 0.0: return -1
	var domicile := roundi(100.0 * A._n(s[0].get("possession")) / total)
	return domicile if k == 0 else 100 - domicile

## Arguments de la phrase « essais par période » dans l'ordre de ses deux gabarits (essais de {A} puis de {B}, période après période).
static func _args_periode(p: Array, _c: Dictionary) -> Array:
	return [_essais_chiffre(p[0]), _essais_chiffre(p[1]), _essais_chiffre(p[2]), _essais_chiffre(p[3])]

## « une victoire, un nul et une défaite » : bilan des derniers matchs d'une ligne de classement (champ `form`).
static func _forme(ligne: Dictionary) -> String:
	return _forme_de(ligne.get("form", []) if ligne.get("form") is Array else [])

static func _forme_de(f: Array) -> String:
	if f.is_empty(): return ""
	var v := 0
	var d := 0
	var n := 0
	for x: Variant in f:
		match str(x):
			"V", "W": v += 1
			"D", "L": d += 1
			_: n += 1
	var parts: Array[String] = []
	if v > 0: parts.append(_pluriel(v, "victoire", "victoires"))
	if n > 0: parts.append(_pluriel(n, "nul", "nuls"))
	if d > 0: parts.append(_pluriel(d, "défaite", "défaites"))
	return " et ".join(parts) if parts.size() < 3 else "%s, %s et %s" % [parts[0], parts[1], parts[2]]
