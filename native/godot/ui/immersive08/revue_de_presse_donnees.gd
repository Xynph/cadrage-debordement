extends RefCounted
## Revue de presse (onglet de Compétitions, décision de Léo du 30/11/2026, remplace l'écran Presse) : le numéro de la
## semaine et les archives de la saison, sans interface (testable seul).
## Sources, toutes du moteur et en lecture seule : celles de « Dans le monde » (dans_le_monde_actus.gd : résultats, classements,
## affiches, transferts, blessures, journalistes des médias de la région du club) et le journal de la presse du club
## (`clubLife.press` : indisponibilités du club, annuaire des journalistes, quatre jauges). Aucun article n'agit sur le jeu :
## le texte est composé ici à partir des faits ; ni effet, ni tonalité, ni relation n'est rattaché à un article.
## Un article : titre (celui de « Dans le monde »), rubrique, date, signature, image de la banque, chapeau, corps, citation.

const A = preload("res://ui/immersive08/dans_le_monde_actus.gd")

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

static func _contexte(model: Dictionary) -> Dictionary:
	var club: Dictionary = model.get("club", {}) if model.get("club") is Dictionary else {}
	return {"model": model, "lid": str(model.get("meta", {}).get("leagueId", "")), "nous": A._cle_id(club.get("id", "-")),
		"ligs": A.ligues(model), "clubs": A.index_clubs(model), "aujourdhui": A._aujourdhui(model), "compteurs": {}}

static func _ligne(c: Dictionary, lid: String, id: Variant) -> Dictionary:
	for l: Dictionary in c.ligs:
		if l.id != lid: continue
		var rang := 0
		for x: Dictionary in l.rows:
			rang += 1
			if A._cle_id(x.get("id")) == A._cle_id(id):
				var out := x.duplicate()
				out["rang"] = rang
				return out
	return {}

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
static func _suite(c: Dictionary, id: Variant) -> Dictionary:
	var suite: Variant = c.model.get("clubNext", {}).get(A._cle_id(id))
	if not suite is Dictionary or not suite.get("opponent") is Dictionary: return {}
	return {"adversaire": suite.opponent, "date": str(suite.get("date", "")), "domicile": bool(suite.get("home", false))}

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
	if not ligne.is_empty() and _entier(ligne.get("played")) > 0 and int(ligne.rang) > 1:
		var cle2 := "rang:" + nous + ":" + str(ligne.rang) + ":" + str(_entier(ligne.get("points")))
		var jn2 := _signature(c, lid, "presse", cle2)
		out.append({"cle": cle2, "prio": 4, "theme": "presse", "titre": "%s, %s du classement" % [club_nom, _ordinal(int(ligne.rang))],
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
			out.append({"cle": cle3, "prio": 5, "theme": "blessure", "titre": A._titre("blessure", str(jn3.get("style", "")), club_nom, nom, _entier(b.get("weeks"))),
				"ligue": lid, "resultat": {}, "clubs": [nous], "personne": {"id": str(b.get("playerId", "")), "name": nom}, "journaliste": jn3,
				"pastilles": [], "cible": {"kind": "club", "id": nous}, "semaines": _entier(b.get("weeks"))})
	return out

static func _meilleur_par_sujet(liste: Array) -> Array:
	liste.sort_custom(func(a, b): return int(a.prio) > int(b.prio) or (int(a.prio) == int(b.prio) and A.graine(str(a.cle)) < A.graine(str(b.cle))))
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
	var txt := rediger(a, c)
	a["titre"] = txt[0]
	a["chapo"] = txt[1]
	a["corps"] = txt[2]
	a["citation"] = txt[3]

# ---- Le numéro --------------------------------------------------------------------------------------------------------

## Édition de la semaine : {vide, numero, saison, date, une, terrain, bas, breves, ordre, journaux, signatures}.
## `ordre` : les articles ouverts d'un clic, dans l'ordre de lecture (une, terrain, bas, puis les brèves).
static func numero(model: Dictionary) -> Dictionary:
	var c := _contexte(model)
	var pool: Array = []
	for a: Dictionary in A.candidats(model):
		if str(a.ligue) == c.lid or _concerne(a, c.nous): pool.append(a)
	pool.append_array(_extras(c))
	var tous := _meilleur_par_sujet(pool)
	# La une : notre actualité d'abord (résultat, affiche, absence), sinon le plus fort de la ligue.
	var une := -1
	for k in tous.size():
		if _concerne(tous[k], c.nous) and int(tous[k].prio) >= 5:
			une = k
			break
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
	A.images(model, ordre)
	for a: Dictionary in ordre: _habiller(a, c)
	var presse: Dictionary = model.get("clubLife", {}).get("press", {}) if model.get("clubLife") is Dictionary else {}
	var contexte: Dictionary = presse.get("context", {}) if presse.get("context") is Dictionary else {}
	var gens := signatures(model, ordre)
	return {"vide": ordre.is_empty(), "numero": _entier(contexte.get("week")) + 1, "saison": model.get("meta", {}).get("season", contexte.get("season", "")),
		"date": c.aujourdhui, "une": ordre[0] if not ordre.is_empty() else {},
		"terrain": ordre[1] if ordre.size() > 1 else {}, "bas": ordre.slice(2, 2 + BAS), "breves": ordre.slice(2 + BAS),
		"ordre": ordre, "journaux": journaux(model, ordre, gens), "signatures": gens}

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
	for r: Variant in model.get("history", []):
		if not r is Dictionary or not r.get("pair") is Array or not r.get("score") is Array: continue
		if str(r.get("leagueId", r.get("competitionId", ""))) != c.lid or str(r.get("date", "")).length() < 10: continue
		var k := _semaine_de(str(r.date))
		if not par_semaine.has(k): par_semaine[k] = []
		par_semaine[k].append(r)
	var cles := par_semaine.keys()
	cles.sort()
	var out: Array = []
	var numero_semaine := 0
	for k: Variant in cles:
		numero_semaine += 1
		var candidats: Array = []
		var derniere := ""
		for r: Dictionary in par_semaine[k]:
			if str(r.date) > derniere: derniere = str(r.date)
			candidats.append_array(A._articles_resultat(model, c.ligs, c.clubs, r, c.lid))
		var uniques := _meilleur_par_sujet(candidats)
		uniques.sort_custom(func(a, b): return _concerne(a, c.nous) and not _concerne(b, c.nous))
		out.append({"indice": int(k), "numero": numero_semaine, "date": derniere, "articles": uniques.slice(0, PAR_SEMAINE)})
	out.reverse()
	var ordre: Array = []
	for s: Dictionary in out: ordre.append_array(s.articles)
	A.images(model, ordre)
	for a: Dictionary in ordre: _habiller(a, c)
	return out

# ---- Rédaction --------------------------------------------------------------------------------------------------------
## Titres, chapeaux, corps et citations sont composés ici à partir des faits du moteur. Plusieurs gabarits par situation
## (victoire large, nette ou serrée, défaite large, nette ou serrée, nul…) tournent dans l'ordre de lecture : deux articles de
## la même situation ne reprennent jamais le même gabarit tant qu'il en reste un autre (compteur par situation dans `c`).

const THEMES_RESULTAT := ["victoire-large", "victoire-serree", "defaite-lourde", "defaite-courte", "essai", "melee", "touche", "penalite", "plaquage", "ballon-porte"]
const THEMES_ANGLE := ["essai", "melee", "touche", "penalite", "plaquage", "ballon-porte"]

static func _remplir(texte: String, v: Dictionary) -> String:
	var out := texte
	for k: Variant in v.keys(): out = out.replace("{" + str(k) + "}", str(v[k]))
	return out

static var _re_elision: RegEx = null

## Typographie finale : élisions (« de Albi » → « d'Albi ») et articles contractés (« à Le Havre » → « au Havre »).
static func _typo(texte: String) -> String:
	if _re_elision == null:
		_re_elision = RegEx.new()
		_re_elision.compile("(^|[^A-Za-zÀ-ÿ])([Dd])e (?=[AEIOUYÀÂÉÈÊÎÔÛaeiouyàâéèêîôû])")
	var t := _re_elision.sub(texte, "$1$2'", true)
	for paire: Array in [[" de Le ", " du "], [" de Les ", " des "], [" à Le ", " au "], [" à Les ", " aux "], ["De Le ", "Du "], ["À Le ", "Au "]]:
		t = t.replace(str(paire[0]), str(paire[1]))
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
				for m2: String in m1.split("'"): sous.append(m2.substr(0, 1).to_upper() + m2.substr(1).to_lower())
				morceaux.append("'".join(sous))
			mots.append("-".join(morceaux))
		else: mots.append(mot)
	return " ".join(mots)

static func _points(n: int) -> String:
	return "%d point%s" % [n, "" if absi(n) <= 1 else "s"]

static func _essais(n: int) -> String:
	return "aucun essai" if n <= 0 else ("un essai" if n == 1 else "%d essais" % n)

static func _penalites(n: int) -> String:
	return "%d pénalité%s" % [n, "" if n <= 1 else "s"]

static func _cartons(n: int) -> String:
	return "un carton jaune" if n == 1 else "%d cartons jaunes" % n

static func _place(n: int) -> String:
	return "la 1re place" if n == 1 else "la %de place" % n

static func _part(gagnes: int, total: int, singulier: String) -> String:
	if total <= 0: return "aucune %s" % singulier
	return "%d %s%s sur %d" % [gagnes, singulier, "" if gagnes <= 1 else "s", total]

## Gabarit suivant de la famille `famille` : tourne à chaque article de la même situation, du premier au dernier lu.
static func _suivant(c: Dictionary, famille: String, liste: Array) -> String:
	var compteurs: Dictionary = c.compteurs
	var n := int(compteurs.get(famille, 0))
	compteurs[famille] = n + 1
	return str(liste[(A.graine(famille) + n) % liste.size()])

const TITRES_SIT := {
	"large_v": ["{A} déroule face à {B}", "{A} écrase {B} ({sf}-{sa})", "Démonstration de {A} contre {B}", "{B} sans réponse face à {A}", "{A} règle son compte à {B} ({sf}-{sa})", "{A} ne fait pas de détail face à {B}", "{A} s'offre {B} ({sf}-{sa})"],
	"net_v": ["{A} s'impose face à {B} ({sf}-{sa})", "{A} prend le meilleur sur {B}", "{A} bat {B} {sf}-{sa}", "Victoire de {A} contre {B}", "{A} fait le métier face à {B}", "{A} garde la main sur {B} ({sf}-{sa})", "{B} cède devant {A}"],
	"serre_v": ["{A} s'impose d'un souffle face à {B} ({sf}-{sa})", "{A} arrache la victoire face à {B}", "{A} tient bon face à {B} ({sf}-{sa})", "{A} gagne au courage contre {B}", "Au finish, {A} dépasse {B}", "{A} sort vainqueur du suspense face à {B}", "{B} frôle l'exploit face à {A} ({sa}-{sf})"],
	"large_d": ["{A} sombre face à {B} ({sf}-{sa})", "{A} balayé par {B}", "Soirée noire pour {A} ({sf}-{sa})", "{B} écrase {A} ({sa}-{sf})", "{A} sans solution face à {B}", "{A} n'existe pas face à {B}", "{A} subit la loi de {B} ({sf}-{sa})"],
	"net_d": ["{A} s'incline face à {B} ({sf}-{sa})", "{A} battu par {B}", "{A} cède devant {B} ({sf}-{sa})", "Défaite de {A} contre {B}", "{B} prend le meilleur sur {A}", "{A} n'a pas la clé face à {B} ({sf}-{sa})", "{A} repart sans rien de chez {B}"],
	"serre_d": ["{A} échoue d'un rien face à {B} ({sf}-{sa})", "{A} passe à côté de l'exploit contre {B}", "{A} s'incline de peu face à {B}", "Cruel pour {A} : battu par {B} ({sf}-{sa})", "{A} tombe au bout du suspense face à {B}", "{B} s'en sort face à {A} ({sa}-{sf})", "Pour presque rien, {A} cède face à {B}"],
	"nul": ["{A} et {B} dos à dos ({sf}-{sa})", "Match nul entre {A} et {B} ({sf}-{sa})", "{A} et {B} se quittent sur un nul", "Rien ne sépare {A} et {B}", "{A} accroche {B} ({sf}-{sa})", "{A} et {B} se neutralisent"],
}

const TITRES_ANGLE := {
	"melee": ["{A} étouffe {B} en mêlée", "La mêlée de {A} fait la loi face à {B}", "Mêlée : {A} impose sa loi à {B}", "{A} fait reculer {B} devant"],
	"touche": ["{A} maître des airs face à {B}", "{A} vole la touche de {B}", "{B} privé de ballons de touche par {A}", "En touche, {A} domine {B}"],
	"penalite": ["Le pied de {A} fait plier {B}", "{A} s'en remet à son buteur face à {B}", "{B} puni au pied par {A}", "{A} gagne au pied contre {B}"],
	"plaquage": ["La défense de {A} muselle {B}", "{B} bute sur le mur de {A}", "{A} gagne en défendant face à {B}", "{A} ne laisse rien à {B}"],
	"ballon-porte": ["Le maul de {A} fait des dégâts face à {B}", "{A} avance en bloc contre {B}", "{B} impuissant face au maul de {A}", "{A} marque en force contre {B}"],
	"essai": ["Festival d'essais entre {A} et {B}", "{ess} essais entre {A} et {B}", "{A} et {B} enflamment la pelouse", "Pluie d'essais pour {A} – {B}"],
}

const CHAPO_SIT := {
	"large_v": ["{A} n'a laissé aucune chance à {B} : {sf}-{sa}, soit {pe} d'avance au coup de sifflet final.", "Démonstration {lieu} : {A} écrase {B} {sf} à {sa}.", "{B} n'a rien pu faire : {A} s'impose {sf}-{sa} {lieu} avec {pe} d'écart.", "Du début à la fin, {A} a dominé {B} ({sf}-{sa}).", "{A} a fait le break dès la première période et ne l'a plus lâché : {sf}-{sa} contre {B}.", "Large victoire de {A} {lieu} : {sf}-{sa} face à {B}."],
	"net_v": ["{A} s'impose {sf}-{sa} face à {B}, avec {pe} d'avance.", "Victoire {lieu} pour {A} : {sf}-{sa} contre {B}.", "{A} prend le meilleur sur {B} ({sf}-{sa}) sans trembler.", "Sérieux et efficace, {A} bat {B} {sf} à {sa}.", "{A} a fait la différence en seconde période pour battre {B} ({sf}-{sa}).", "{B} a poussé, {A} a tenu : {sf}-{sa}."],
	"serre_v": ["Il a fallu s'accrocher : {A} s'impose {sf}-{sa} face à {B}, à {pe} près.", "{A} sort vainqueur d'un match serré ({sf}-{sa}) contre {B}.", "Au bout du suspense, {A} bat {B} {sf} à {sa}.", "{pe} seulement séparent {A} de {B} au coup de sifflet final ({sf}-{sa}).", "{A} a tenu bon jusqu'au bout pour s'imposer {sf}-{sa} contre {B}.", "Victoire arrachée {lieu} : {A} {sf}, {B} {sa}."],
	"large_d": ["{A} a subi la loi de {B} : {sf}-{sa}, soit {pe} d'écart.", "Soirée à oublier {lieu} : {A} s'incline {sf}-{sa} face à {B}.", "{B} a dominé de bout en bout : {A} repart battu {sf}-{sa}.", "Rien n'a fonctionné pour {A} face à {B} ({sf}-{sa}).", "{A} a coulé {lieu} : {sf}-{sa} contre {B}.", "Lourde défaite de {A} {lieu} : {sf}-{sa} face à {B}."],
	"net_d": ["{A} s'incline {sf}-{sa} face à {B}, {pe} d'écart au final.", "Défaite {lieu} pour {A} : {sf}-{sa} contre {B}.", "{A} n'a pas trouvé la solution face à {B} ({sf}-{sa}).", "{B} a pris le meilleur sur {A} ({sa}-{sf}).", "{A} a couru après le score toute la rencontre ({sf}-{sa}).", "Un revers net {lieu} : {A} {sf}, {B} {sa}."],
	"serre_d": ["Si près, si loin : {A} s'incline {sf}-{sa} face à {B}, à {pe} près.", "{A} échoue d'un rien ({sf}-{sa}) contre {B}.", "La défaite fait mal : {B} s'impose {sa} à {sf} face à {A}.", "{pe} seulement ont manqué à {A} pour accrocher {B} ({sf}-{sa}).", "{A} a cru à l'exploit {lieu}, mais {B} l'emporte {sa}-{sf}.", "Cruelle défaite {lieu} : {A} {sf}, {B} {sa}."],
	"nul": ["{A} et {B} se quittent sur un nul, {sf} partout.", "Rien pour personne : {A} et {B} font match nul ({sf}-{sa}).", "{A} et {B} se neutralisent {lieu} ({sf}-{sa}).", "Le partage des points entre {A} et {B}, {sf} partout.", "{A} accroche {B} {lieu} : {sf}-{sa}."],
}

const CHAPO_SUITE := ["Au classement, {A} est {rang_t} avec {pts}.", "Cela place {A} en {rang} position avec {pts}.", "{A} pointe à {place} du championnat ({pts}).", "{A} occupe {place} avec {pts} en {joues}."]

const CITATIONS := {
	"v": ["Les points sont là, c'est le principal.", "Gagner comme ça, c'est gagner deux fois.", "Une victoire qui se construit devant, dans la conquête.", "Un succès qui en annonce d'autres.", "La confiance se gagne match après match."],
	"d": ["Il faudra répondre, et vite.", "Une défaite qui laisse des traces, mais pas de regrets.", "Tout se joue dans les détails, et ils ont manqué.", "Ce genre de soirée sert aussi à apprendre.", "Le groupe doit vite tourner la page."],
	"n": ["Un point qui ne satisfait personne.", "Un partage qui laisse chacun sur sa faim.", "Rien n'est perdu, mais rien n'est gagné."],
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
	var rang_n := int(ligne_a.get("rang", 0))
	v["rang"] = _ordinal(rang_n) if rang_n > 0 else ""
	v["rang_t"] = ("1re" if rang_n == 1 else "%de" % rang_n) if rang_n > 0 else ""
	v["place"] = _place(rang_n) if rang_n > 0 else ""
	v["pts"] = _points(_entier(ligne_a.get("points"))) if not ligne_a.is_empty() else ""
	v["joues"] = "%d match%s" % [_entier(ligne_a.get("played")), "" if _entier(ligne_a.get("played")) <= 1 else "s"] if not ligne_a.is_empty() else ""
	var r: Dictionary = a.get("resultat", {})
	var corps: Array = []
	var titre := ""
	var chapo := ""
	var citation := ""
	if not r.is_empty() and theme != "supporters":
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
		v["lieu"] = "à domicile" if k == 0 else "à l'extérieur"
		v["Lieu"] = "À domicile" if k == 0 else "À l'extérieur"
		# Titre : l'angle (mêlée, touche…) seulement quand le club mis en avant a gagné.
		var angle_ok: bool = theme in THEMES_ANGLE and sit.ends_with("_v")
		titre = _suivant(c, "titre:" + (theme if angle_ok else sit), TITRES_ANGLE[theme] if angle_ok else TITRES_SIT[sit])
		chapo = _suivant(c, "chapo:" + sit, CHAPO_SIT[sit])
		if not ligne_a.is_empty(): chapo += " " + _suivant(c, "suite", CHAPO_SUITE)
		# Corps : le match, la possession, la conquête, la discipline, la suite.
		var stat_f: Dictionary = r.stats[k] if r.get("stats") is Array and (r.stats as Array).size() == 2 and r.stats[k] is Dictionary else {}
		var stat_a: Dictionary = r.stats[1 - k] if r.get("stats") is Array and (r.stats as Array).size() == 2 and r.stats[1 - k] is Dictionary else {}
		var bilan := ""
		if ess_f > 0 and ess_a > 0: bilan = "{A} a marqué %s, {B} %s" % [_essais(ess_f), _essais(ess_a)]
		elif ess_f > 0: bilan = "{A} a marqué %s sans en concéder" % _essais(ess_f)
		elif ess_a > 0: bilan = "{A} n'a pas trouvé l'en-but, {B} a marqué %s" % _essais(ess_a)
		else: bilan = "aucun essai n'a été marqué"
		var affl: Variant = r.get("affluence")
		var foule := "" if affl == null else " %s spectateurs étaient dans les tribunes." % A._milliers(_entier(affl))
		var entrees := ["{Lieu}, %s.%s", "Sur la pelouse, %s.%s", "Au tableau d'affichage : %s.%s", "Côté essais, %s.%s", "Le match en bref : %s.%s"]
		corps.append(_cap(_remplir(_suivant(c, "p-match", entrees) % [bilan, foule], v)))
		if not stat_f.is_empty() and not stat_a.is_empty():
			var poss := _entier(stat_f.get("possession"))
			var texte_poss := ""
			if poss == 50: texte_poss = "La possession a été partagée : 50 % partout."
			else:
				var maitre: String = "{A}" if poss > 50 else "{B}"
				var haut := maxi(poss, 100 - poss)
				texte_poss = _suivant(c, "p-poss", ["La possession a penché du côté de %s : %d %% contre %d %%.", "%s a gardé le ballon plus longtemps : %d %% de possession contre %d %%.", "Au rayon de la possession, %s a eu l'avantage (%d %% - %d %%)."]) % [maitre, haut, 100 - haut]
			corps.append(_remplir(texte_poss, v))
			var conq_f := "%s et %s" % [_part(_entier(stat_f.get("scrumsWon")), _entier(stat_f.get("scrums")), "mêlée"), _part(_entier(stat_f.get("lineoutsWon")), _entier(stat_f.get("lineouts")), "touche")]
			var conq_a := "%s et %s" % [_part(_entier(stat_a.get("scrumsWon")), _entier(stat_a.get("scrums")), "mêlée"), _part(_entier(stat_a.get("lineoutsWon")), _entier(stat_a.get("lineouts")), "touche")]
			corps.append(_remplir(_suivant(c, "p-conq", ["En conquête, {A} a gagné %s ; {B}, %s.", "Devant, {A} a conservé %s, contre %s pour {B}."]) % [conq_f, conq_a], v))
			var pf := _entier(stat_f.get("penalties"))
			var pa := _entier(stat_a.get("penalties"))
			var jf := _entier(stat_f.get("yellows"))
			var ja := _entier(stat_a.get("yellows"))
			var cart := ""
			if jf > 0 and ja > 0: cart = " {A} a reçu %s, {B} %s." % [_cartons(jf), _cartons(ja)]
			elif jf > 0: cart = " {A} a reçu %s." % _cartons(jf)
			elif ja > 0: cart = " {B} a reçu %s." % _cartons(ja)
			corps.append(_remplir(_suivant(c, "p-disc", ["L'arbitre a sifflé %s contre {A} et %s contre {B}.%s", "Discipline : %s pour {A}, %s pour {B}.%s"]) % [_penalites(pf), _penalites(pa), cart], v))
		var suite := _suite(c, id_a)
		var fin := ""
		var forme_a := _forme(ligne_a)
		if not forme_a.is_empty(): fin = _suivant(c, "p-forme", ["{A} compte %s sur ses derniers matchs.", "Sur ses derniers matchs, {A} totalise %s."]) % forme_a
		if not suite.is_empty() and str(suite.date) != "":
			fin += " Prochain rendez-vous : %s, %s." % [("réception %s" % _de(str(suite.adversaire.get("name", "")))) if suite.domicile else ("déplacement chez %s" % str(suite.adversaire.get("name", ""))), date_longue(str(suite.date)).to_lower()]
		if not fin.is_empty(): corps.append(_remplir(fin.strip_edges(), v))
		var famille := "v" if sit.ends_with("_v") else ("d" if sit.ends_with("_d") else "n")
		citation = _suivant(c, "cit:" + famille, CITATIONS[famille])
	else:
		match theme:
			"supporters":
				var aff := A._milliers(_entier(r.get("affluence"))) if not r.is_empty() else ""
				v["n"] = aff
				titre = _suivant(c, "titre:foule", ["{n} spectateurs pour {A} – {B}", "Les tribunes ont fait le plein pour {A} – {B}", "{n} fidèles pour {A} – {B}", "{A} – {B} : {n} spectateurs", "Stade plein pour {A}"])
				chapo = _suivant(c, "chapo:foule", ["Les tribunes de {A} ont fait le plein : {n} spectateurs pour la venue de {B}.", "{A} – {B} a rassemblé {n} spectateurs, la plus belle affluence de la semaine.", "Un public record pour {A} et {B} : {n} personnes dans les tribunes."])
				if not r.is_empty():
					var kk := 0 if A._cle_id(r.pair[0]) == A._cle_id(id_a) else 1
					corps.append(_remplir("Le score final : {A} %d, {B} %d." % [_entier(r.score[kk]), _entier(r.score[1 - kk])], v))
				citation = _suivant(c, "cit:foule", ["Un stade plein, c'est déjà une victoire.", "Le public a répondu présent.", "Rien ne remplace une tribune qui chante."])
			"stade":
				var date: String = str(a.get("date", ""))
				titre = _suivant(c, "titre:stade", ["{A} reçoit {B}", "Choc à venir : {A} – {B}", "{A} attend {B} de pied ferme", "{A} – {B}, l'affiche de la semaine", "Tous les yeux sur {A} – {B}", "Rendez-vous pris entre {A} et {B}"])
				chapo = _suivant(c, "chapo:stade", ["{A} reçoit {B} : l'affiche de la semaine.", "{A} – {B} : tous les regards se tournent vers cette rencontre.", "Rendez-vous est pris : {A} attend {B}.", "{B} se déplace pour défier {A}."])
				var ligne_b := _ligne(c, str(a.ligue), id_b) if id_b != null else {}
				var rangs := ""
				if not ligne_a.is_empty() and not ligne_b.is_empty(): rangs = " {A} est %s au classement, {B} %s." % [v.rang, _ordinal(int(ligne_b.rang))]
				corps.append(_remplir("Le coup d'envoi est prévu %s.%s" % [date_longue(date).to_lower(), rangs], v))
				var forme := _forme(ligne_a)
				if not forme.is_empty(): corps.append(_remplir("{A} compte %s sur ses derniers matchs." % forme, v))
				var forme_b := _forme(ligne_b)
				if not forme_b.is_empty(): corps.append(_remplir("{B} en compte %s." % forme_b, v))
				citation = _suivant(c, "cit:stade", ["Une affiche à ne pas manquer.", "Ce genre de rencontre se prépare toute la semaine.", "Tout le monde attend ce rendez-vous."])
			"presse":
				var leader := rang_n == 1
				titre = _suivant(c, "titre:" + ("leader" if leader else "rang"), ["{A} en tête avec {pts}", "{A} tient la corde ({pts})", "{A}, patron du championnat", "{A} garde la tête", "{A} leader avec {pts}"] if leader else ["{A}, {rang} du classement", "{A} occupe {place}", "{A} : {pts} et {place}", "{A} cherche à grimper, {rang} pour l'instant", "Classement : {A} {rang_t}"])
				chapo = _suivant(c, "chapo:presse", ["{A} occupe {place} avec {pts} après {joues}.", "Au classement, {A} est {rang_t} : {pts} en {joues}.", "{A}, {rang_t} du championnat avec {pts}.", "{pts} en {joues} : {A} pointe à {place}."])
				if not ligne_a.is_empty():
					corps.append(_remplir("%s, %s, %s : le bilan de la saison à ce stade, pour %d points marqués et %d encaissés." % [_pluriel(_entier(ligne_a.get("won")), "victoire", "victoires"), _pluriel(_entier(ligne_a.get("drawn")), "nul", "nuls"), _pluriel(_entier(ligne_a.get("lost")), "défaite", "défaites"), _entier(ligne_a.get("pf")), _entier(ligne_a.get("pa"))], v))
					var f2 := _forme(ligne_a)
					if not f2.is_empty(): corps.append(_remplir("{A} compte %s sur ses derniers matchs." % f2, v))
					var suite2 := _suite(c, id_a)
					if not suite2.is_empty() and str(suite2.date) != "":
						corps.append("Prochain rendez-vous : %s, %s." % [("réception %s" % _de(str(suite2.adversaire.get("name", "")))) if suite2.domicile else ("déplacement chez %s" % str(suite2.adversaire.get("name", ""))), date_longue(str(suite2.date)).to_lower()])
				citation = _suivant(c, "cit:classement", ["Le classement ne ment jamais longtemps.", "Une place qui se mérite semaine après semaine.", "La régularité fait les saisons."])
			"transfert":
				var x: Dictionary = a.get("transfert", {})
				var montant := _entier(x.get("montant"))
				var joueur := _nom_joueur(str(x.get("nom", "")))
				v["J"] = joueur
				v["aA"] = _a_nom(v.A)
				var poste := str(x.get("pos", "joueur")).to_lower()
				titre = _suivant(c, "titre:transfert", ["{J} rejoint {A}", "{A} recrute {J}", "Mercato : {J} file {aA}", "{J} signe {aA}", "Le coup de {A} : {J}"])
				chapo = _suivant(c, "chapo:transfert", ["{J} ({poste}) change de club : cap sur {A}.".replace("{poste}", poste), "Mercato : {A} s'offre {J}, %s." % poste, "{A} a trouvé son renfort : {J}, %s." % poste])
				var vendeur := _nom(c, x.get("vendeurId")) if x.get("vendeurId") != null else ""
				var vend_txt := "son club" if vendeur.is_empty() else vendeur
				corps.append(_remplir("Le transfert est conclu%s. Le %s quitte %s pour {A}." % [" pour %s" % A._montant(montant) if montant > 0 else ", sans indemnité", poste, vend_txt], v))
				citation = _suivant(c, "cit:transfert", ["Un renfort qui change la hiérarchie du poste.", "Le marché ne dort jamais.", "Une signature qui en dit long sur les ambitions."])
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
				v["deA"] = _de(v.A)
				titre = _suivant(c, "titre:blessure", ["{J} ({A}) absent {n}", "Coup dur pour {A} : {J} blessé", "{A} privé {deJ}", "{A} sans {J} pour {n}", "{J} indisponible {n}"])
				chapo = _suivant(c, "chapo:blessure", ["{J} sera absent {n} : le groupe {deA} devra s'adapter.", "Coup dur pour {A} : {J} est écarté pour {n}.", "{A} sans {J} pendant {n}.", "{J} manquera les prochaines rencontres : {n} d'absence."])
				corps.append(_remplir("L'indisponibilité %s est annoncée pour {n}. Le staff %s devra revoir ses options." % [_de(joueur2), v.deA], v))
				citation = _suivant(c, "cit:blessure", ["Une absence qui oblige à repenser le groupe.", "Les blessures font aussi les effectifs.", "Il faudra trouver des solutions en interne."])
			"entrainement":
				var n2 := 3
				for p2: Variant in a.get("pastilles", []):
					if str(p2[0]).contains("défaite"): n2 = int(str(p2[0]).split(" ")[0])
				v["n"] = n2
				titre = _suivant(c, "titre:serie", ["{A} dans le dur : {n} défaites de suite", "{A} doit réagir", "{A} cherche la sortie ({n} revers de suite)", "Série noire pour {A}", "{A} au pied du mur après {n} défaites"])
				chapo = _suivant(c, "chapo:serie", ["{A} cherche la sortie d'une mauvaise série : {n} défaites de suite.", "La série noire se poursuit pour {A}.", "{A} doit réagir sans attendre après {n} revers."])
				if not ligne_a.is_empty(): corps.append(_remplir("{A} est {rang_t} du classement avec {pts} en {joues}. Une série qu'il faut stopper au plus vite.", v))
				citation = _suivant(c, "cit:serie", ["Les séries se brisent d'abord à l'entraînement.", "Un déclic est attendu.", "Le groupe devra se serrer les coudes."])
			_:
				titre = str(a.get("titre", ""))
				chapo = "{A} fait l'actualité de la semaine."
				citation = "Une semaine à suivre."
	var texte_corps: Array = []
	for paragraphe: Variant in corps: texte_corps.append(_typo(str(paragraphe)))
	return [_typo(_remplir(titre, v)), _typo(_remplir(chapo, v)), texte_corps, citation]

## « une victoire, un nul et une défaite » : bilan des derniers matchs d'une ligne de classement (champ `form`).
static func _forme(ligne: Dictionary) -> String:
	var f: Array = ligne.get("form", []) if ligne.get("form") is Array else []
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
