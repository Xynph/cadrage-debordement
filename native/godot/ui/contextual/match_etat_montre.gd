extends RefCounted
## État montré du match : la source unique de tout ce qui, à l'écran, peut dire un essai, des points, un carton ou une
## blessure. Le moteur a de l'avance sur l'image (terrain 2D qui rejoue les faits, temps fort 3D) : score, phrase,
## listes, classement en direct, chiffres, notes et conseils changent ensemble, quand l'image arrive au fait.
## Affichage seulement : rien n'est renvoyé au moteur, les commandes lisent le direct brut.
##
## `limite` : premier indice du journal que l'image n'a pas encore montré. Tant qu'un fait marquant reste à montrer,
## les chiffres viennent du dernier relevé du direct qui ne le contenait pas.

## Remplacements dus à une blessure (texte du moteur, `type` « sub » comme un changement du manager).
const BLESSURES := ["Blessure :", "Saignement", "saignement", "HIA", "ommotion"]
## Chiffres du direct repris du relevé d'avant le fait à montrer.
const CUMULS := ["tableau", "chiffres", "notes", "cartons", "statsRows", "periodes", "domination", "zone22", "adversaire",
	"bonus", "hommeDuMatch", "pourquoi", "marques", "feuille", "journee", "elan", "echantillon", "lois", "traces"]
## Le direct courant reste la source de la mise en scène (images à jouer, temps forts, réglages).
const COURANTS := ["deroule", "borne", "niveau", "niveaux", "tempsFort", "camp", "rencontre", "arret", "horloge", "horlogeMontree"]
## Avis du staff tirés de l'état du moteur (joueur blessé ou exclu, plan à revoir).
const AVIS := ["conseilChangement", "staff", "planAvis"]
const RELEVES_MAX := 80

var _releves: Array = []
var _rencontre := ""

## Genre d'un fait du journal qui ne doit pas être annoncé avant l'image : "score", "carton", "blessure" ou "".
static func marque(evenement: Variant) -> String:
	if not evenement is Dictionary: return ""
	var type := str(evenement.get("type", ""))
	var scene: Dictionary = evenement.get("scene") if evenement.get("scene") is Dictionary else {}
	var kind := str(scene.get("kind", ""))
	if type in ["try", "goal"] or kind in ["try", "goal"] or str(scene.get("loi", "")) in ["essai-penalite", "drop-reussi"]: return "score"
	if (type == "card" or kind == "card") and scene.get("incident") == true: return "carton"
	if type == "sub":
		var texte := str(evenement.get("text", ""))
		for mot: String in BLESSURES:
			if texte.contains(mot): return "blessure"
	return ""

## Relevé du direct tel que le moteur l'envoie (`conseil` : l'avis de l'adjoint du modèle).
func recevoir(live: Dictionary, direct: Dictionary, conseil: Variant) -> void:
	var events: Array = live.get("events", []) if live.get("events") is Array else []
	var rencontre := str(direct.get("rencontre", ""))
	if rencontre != _rencontre or (not _releves.is_empty() and int(_releves[-1].n) > events.size()):
		_releves.clear()
		_rencontre = rencontre
	var dernier := events.size() - 1
	while dernier >= 0 and marque(events[dernier]).is_empty(): dernier -= 1
	var releve := {"n": events.size(), "marque": dernier, "score": compte(events, int(direct.get("borne", events.size()))), "minute": int(live.get("minute", 0)), "live": live, "direct": direct, "conseil": conseil}
	if not _releves.is_empty() and int(_releves[-1].n) == events.size(): _releves[-1] = releve
	else: _releves.append(releve)
	while _releves.size() > RELEVES_MAX: _releves.remove_at(0)

## Score (ou essais, `cle` « tries ») après le dernier fait montré.
static func compte(events: Array, limite: int, cle: String = "score") -> Array:
	for i in range(mini(limite, events.size()) - 1, -1, -1):
		var scene: Variant = events[i].get("scene") if events[i] is Dictionary else null
		if scene is Dictionary and scene.get(cle) is Array and (scene[cle] as Array).size() == 2: return [int(scene[cle][0]), int(scene[cle][1])]
	return [0, 0]

## {live, direct, conseil, attente} : le direct tel que l'image le permet. `retard` : le terrain rejoue encore des
## faits (ni mi-temps ni fin annoncées, minute du dernier fait montré).
func vue(live: Dictionary, direct: Dictionary, conseil: Variant, limite: int, retard: bool) -> Dictionary:
	var events: Array = live.get("events", []) if live.get("events") is Array else []
	limite = clampi(limite, 0, events.size())
	var genres := {}
	for i in range(limite, events.size()):
		var genre := marque(events[i])
		if not genre.is_empty(): genres[genre] = true
	if limite >= events.size() and not retard:
		return {"live": live, "direct": direct, "conseil": conseil, "attente": false}
	var l := live.duplicate()
	var d := direct.duplicate()
	l["events"] = events.slice(0, limite)
	var minute := int(live.get("minute", 0))
	if retard:
		if limite > 0 and events[limite - 1] is Dictionary: minute = mini(minute, int(events[limite - 1].get("min", minute)))
		l["minute"] = minute
		l["finished"] = false
		l["atBreak"] = false
	# Le score et les essais : ceux du dernier fait montré (sans fait chiffré au journal, ceux du direct).
	if limite < events.size() and _chiffre(events, "score"):
		l["score"] = compte(events, limite)
		d["score"] = l["score"]
		if _chiffre(events, "tries"): l["tries"] = compte(events, limite, "tries")
	for cle: String in ["fil", "reperes"]:
		if d.get(cle) is Array: d[cle] = (d[cle] as Array).filter(func(f: Variant): return f is Dictionary and int(f.get("i", -1)) < limite)
	var choix: Variant = l.get("incidentChoix")
	if choix is Dictionary and int(choix.get("evenement", -1)) >= limite: l["incidentChoix"] = null
	var avant := _avant(limite, minute)
	if not genres.is_empty():
		var ancien: Dictionary = avant.get("direct", {})
		for cle: String in CUMULS:
			if ancien.has(cle):
				d[cle] = ancien[cle]
			else:
				d.erase(cle)
		var vieux: Dictionary = avant.get("live", {})
		for cle: String in ["stats", "statsRows", "incidents"]:
			if vieux.has(cle): l[cle] = vieux[cle]
			else: l.erase(cle)
		conseil = avant.get("conseil")
		# Composition du moteur : gardée à jour (les changements du manager se voient tout de suite), sauf tant qu'un
		# carton ou une blessure reste à montrer.
		if (genres.has("carton") or genres.has("blessure")) and not vieux.is_empty():
			for cle: String in ["lineup", "reserves", "substitutions", "remplacementsRestants"]:
				if vieux.has(cle): l[cle] = vieux[cle]
		if l.get("pilotage") is Dictionary:
			var pilotage: Dictionary = (l.pilotage as Dictionary).duplicate()
			var ancien_pilotage: Dictionary = vieux.get("pilotage") if vieux.get("pilotage") is Dictionary else {}
			for cle: String in AVIS:
				if ancien_pilotage.has(cle): pilotage[cle] = ancien_pilotage[cle]
				else: pilotage.erase(cle)
			# Brassard : il ne passe au suivant qu'une fois le carton ou la blessure du porteur montré.
			if (genres.has("carton") or genres.has("blessure")) and ancien_pilotage.has("brassard"): pilotage["brassard"] = ancien_pilotage["brassard"]
			l["pilotage"] = pilotage
	# Classement en direct et autres matchs : au score montré, au plus près de la minute montrée.
	var journee: Variant = _journee(compte(events, limite), minute)
	if journee != null: d["journee"] = journee
	l["direct"] = d
	return {"live": l, "direct": d, "conseil": conseil, "attente": not genres.is_empty()}

static func _chiffre(events: Array, cle: String) -> bool:
	for e: Variant in events:
		if e is Dictionary and e.get("scene") is Dictionary and e.scene.get(cle) is Array: return true
	return false

## Journée (classement, autres matchs) d'un envoi du moteur fait à ce score ; null si aucun ne l'était.
func _journee(score: Array, minute: int) -> Variant:
	var choisie: Variant = null
	for releve: Dictionary in _releves:
		if releve.score != score or not releve.direct.has("journee"): continue
		if choisie == null or int(releve.minute) <= minute: choisie = releve.direct.journee
	return choisie

## Dernier relevé sans fait marquant à montrer, au plus près de la minute montrée.
func _avant(limite: int, minute: int) -> Dictionary:
	var choisi: Dictionary = {}
	for releve: Dictionary in _releves:
		if int(releve.marque) >= limite: continue
		if choisi.is_empty() or int(releve.minute) <= minute: choisi = releve
	return choisi
