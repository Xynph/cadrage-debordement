extends RefCounted
## « Ton avis, Gabi ? » : l'avis de Gaston Darroux, l'adjoint de confiance, sur l'écran affiché.
## Tout vient du modèle projeté par le moteur (ce que le manager voit) : jamais d'information cachée.
## Les joueurs du marché non observés n'ont ni note ni attributs dans le modèle (couche connaissance) ;
## Gabi le dit au lieu de deviner. Déterministe : mêmes données, même avis (la variante de phrase dépend
## de la semaine, pour ne pas radoter d'une semaine à l'autre). Son avis suit la situation (âge, adversaire, état) et
## peut aller contre le réflexe (garder deux cadres un peu justes avant un gros match) : retour testeur, 16/12/2026.
## Ton : bienveillant, franc, imagé, un brin têtu sur la conquête, prudent avec les jeunes. 1 à 3 phrases.

const G = preload("res://ui/game_skin.gd")
const Knowledge = preload("res://ui/player_knowledge_text.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")

const POSITIF := "positif"
const NEUTRE := "neutre"
const NEGATIF := "negatif"
## Écart minimal (points de note au poste, forme et fraîcheur comprises) pour proposer un changement.
const SEUIL_CHANGEMENT := 4.0
## Un jeune (20 ans ou moins) ne remplace un titulaire que pour un écart nettement plus grand.
const SEUIL_JEUNE := 8.0
const AGE_JEUNE := 20
const CHANGEMENTS_MAX := 2

## Écran principal (clé d'avis) d'une route du jeu.
static func ecran(route: String, model: Dictionary = {}) -> String:
	match route:
		"Réception": return "reception"
		"Bureau": return "bureau"
		"Effectif", "Vestiaire": return "effectif"
		"Composition", "Plan de jeu", "Match": return "composition"
		"Préparation": return "entrainement"
		"Recrutement": return "recrutement"
		"Club", "Staff", "Travail du club", "Stratégie": return "club"
		"Finances": return "finances"
		"Classements", "Calendrier", "Rivalités": return "competitions"
		"Formation", "Centre", "Suivi des jeunes": return "formation"
	return ""

## Avis sur l'écran : {texte, categorie (gabi_moments), ton, action (facultative)}.
## `focus` : identifiant d'un joueur du marché ouvert à l'écran Recrutement (dossier affiché).
static func avis(route: String, model: Dictionary, focus: String = "") -> Dictionary:
	if not model.get("club") is Dictionary: return {}
	match ecran(route, model):
		"reception": return _reception(model)
		"bureau": return _bureau(model)
		"effectif": return _effectif(model)
		"composition": return composition(model)
		"entrainement": return _entrainement(model)
		"recrutement":
			var cible := marche(model, focus)
			return recrutement(model, cible) if not cible.is_empty() else _besoins(model)
		"club": return _club(model)
		"finances": return _finances(model)
		"competitions": return _competitions(model)
		"formation": return _formation(model)
	return {}

# --- Lecture du modèle -------------------------------------------------------------------------------

static func _nombre(value: Variant, defaut: float = 0.0) -> float:
	return float(value) if (value is int or value is float) and is_finite(float(value)) else defaut

static func _semaine(model: Dictionary) -> int:
	return int(_nombre(model.get("meta", {}).get("week", 0)))

## Rang du jour : avance d'un cran par jour et de 22 de plus par semaine (29 d'un samedi à l'autre : premier avec toutes les
## longueurs de liste, le même jour de la semaine ne ramène donc pas la même phrase). Même jour rechargé, même phrase.
static func _rang(model: Dictionary) -> int:
	var meta: Dictionary = model.get("meta", {}) if model.get("meta") is Dictionary else {}
	var jour := str(meta.get("calendarToday", "")).left(10)
	return _semaine(model) * 22 + (int(Time.get_unix_time_from_datetime_string(jour + "T00:00:00") / 86400.0) if jour.length() == 10 else 0)

static func _variante(model: Dictionary, choix: Array) -> String:
	return str(choix[posmod(_rang(model), choix.size())])

static func _variante_rang(semaine: int, choix: Array) -> String:
	return str(choix[posmod(semaine / 5, choix.size())])

static func _nom(joueur: Dictionary) -> String:
	var complet := str(joueur.get("name", "")).strip_edges()
	var morceaux := complet.split(" ", false)
	if morceaux.size() < 2: return complet
	var famille := " ".join(morceaux.slice(1))
	return famille.capitalize() if famille == famille.to_upper() else famille

static func _virgule(value: float) -> String:
	return ("%.1f" % value).replace(".", ",")

static func squad(model: Dictionary) -> Array:
	return model.get("squad", []) if model.get("squad") is Array else []

static func joueur(model: Dictionary, id: String) -> Dictionary:
	for person: Variant in squad(model):
		if person is Dictionary and str(person.get("id", "")) == id: return person
	return {}

static func marche(model: Dictionary, id: String) -> Dictionary:
	if id.is_empty(): return {}
	for person: Variant in model.get("market", []) if model.get("market") is Array else []:
		if person is Dictionary and str(person.get("id", "")) == id: return person
	return {}

## Notes de match enregistrées (dernières d'abord) pour un joueur du club.
static func notes(model: Dictionary, id: String) -> Array:
	var fiche: Variant = model.get("clubLife", {}).get("matchNotes", {}).get("joueurs", {}).get(id)
	if not fiche is Dictionary: return []
	var forme: Array = fiche.get("forme", []) if fiche.get("forme") is Array else []
	return forme.filter(func(v: Variant) -> bool: return v is int or v is float)

static func forme(model: Dictionary, id: String) -> Variant:
	var recentes := notes(model, id)
	if recentes.is_empty(): return null
	var dernieres := recentes.slice(maxi(0, recentes.size() - 3))
	var total := 0.0
	for value: Variant in dernieres: total += float(value)
	return total / dernieres.size()

static func condition(joueur_: Dictionary) -> float:
	return _nombre(joueur_.get("condition"), 100.0)

static func blesse(joueur_: Dictionary) -> bool:
	return _nombre(joueur_.get("injury")) > 0

## Dernier résultat du club : {issue: victoire|defaite|nul, pour, contre, adversaire, semaine}.
static func dernier_resultat(model: Dictionary) -> Dictionary:
	var club_id := str(model.get("club", {}).get("id", ""))
	var history: Array = model.get("history", []) if model.get("history") is Array else []
	for index in range(history.size() - 1, -1, -1):
		var match_: Variant = history[index]
		if not match_ is Dictionary or not match_.get("pair") is Array or not match_.get("score") is Array: continue
		var pair: Array = match_.pair
		var score: Array = match_.score
		if pair.size() != 2 or score.size() != 2: continue
		var side := 0 if str(pair[0]) == club_id else (1 if str(pair[1]) == club_id else -1)
		if side < 0: continue
		var ours := _nombre(score[side])
		var theirs := _nombre(score[1 - side])
		return {"issue": "victoire" if ours > theirs else ("defaite" if ours < theirs else "nul"), "pour": int(ours), "contre": int(theirs), "adversaire": _club_nom(model, pair[1 - side]), "semaine": int(_nombre(match_.get("week"), -1)), "saison": int(_nombre(match_.get("season"), -1))}
	return {}

## Série en cours du club (« victoire » ou « defaite »), en nombre de matchs.
static func serie(model: Dictionary) -> Dictionary:
	var club_id := str(model.get("club", {}).get("id", ""))
	var history: Array = model.get("history", []) if model.get("history") is Array else []
	var kind := ""
	var count := 0
	for index in range(history.size() - 1, -1, -1):
		var match_: Variant = history[index]
		if not match_ is Dictionary or not match_.get("pair") is Array or not match_.get("score") is Array: continue
		var pair: Array = match_.pair
		var side := 0 if str(pair[0]) == club_id else (1 if pair.size() > 1 and str(pair[1]) == club_id else -1)
		if side < 0: continue
		var score: Array = match_.score
		var issue := "victoire" if _nombre(score[side]) > _nombre(score[1 - side]) else ("defaite" if _nombre(score[side]) < _nombre(score[1 - side]) else "nul")
		if kind.is_empty(): kind = issue
		if issue != kind: break
		count += 1
	return {"issue": kind, "nombre": count}

static func _club_nom(model: Dictionary, id: Variant) -> String:
	for club: Variant in model.get("league", []) if model.get("league") is Array else []:
		if club is Dictionary and str(club.get("id", "")) == str(id): return G.club_name(club)
	var next: Variant = model.get("next")
	if next is Dictionary:
		for side in ["home", "away"]:
			var club: Variant = next.get(side)
			if club is Dictionary and str(club.get("id", "")) == str(id): return G.club_name(club)
	return "l'adversaire"

static func adversaire(model: Dictionary) -> String:
	var next: Variant = model.get("next")
	if not next is Dictionary: return ""
	var own := str(model.get("club", {}).get("id", ""))
	for side in ["home", "away"]:
		var club: Variant = next.get(side)
		if club is Dictionary and str(club.get("id", "")) != own: return G.club_name(club)
	return ""

static func _jour_de_match(model: Dictionary) -> bool:
	var cadence: Variant = model.get("meta", {}).get("calendarCadence")
	return model.get("next") is Dictionary and (not cadence is Dictionary or cadence.get("matchReady", false))

static func _marge(model: Dictionary) -> float:
	var finance: Variant = model.get("clubLife", {}).get("clubStrategy", {}).get("finance")
	if finance is Dictionary and finance.has("weeklyIncome"):
		return _nombre(finance.weeklyIncome) - _nombre(finance.get("weeklyCosts", finance.get("weeklyWages", 0)))
	return 0.0

static func _resultat(texte: String, categorie: String, ton: String, action: Dictionary = {}) -> Dictionary:
	return {"texte": texte, "categorie": categorie, "ton": ton, "action": action}

# --- Écrans -------------------------------------------------------------------------------------------

static func _reception(model: Dictionary) -> Dictionary:
	var dernier := dernier_resultat(model)
	if not dernier.is_empty() and dernier.issue == "defaite":
		return _resultat(_variante(model, [
			"Le courrier ne rattrape pas un %d-%d. Lis ce qui concerne le groupe d'abord, la presse attendra : elle sait déjà ce qu'elle va écrire.",
			"Après un %d-%d, les lettres ont toutes le même ton. Garde celles du staff, le reste peut dormir un peu.",
			"%d-%d, ça se lit dans l'épaisseur du courrier. Réponds aux joueurs avant tout le monde.",
			"Je sais, tu repenses au %d-%d. Ouvre le courrier du staff, ça occupe la tête utilement.",
			"Un %d-%d, tout le monde a un avis dessus. Dans la pile, cherche ceux qui étaient au bord du terrain.",
		]) % [dernier.pour, dernier.contre], "mauvaise_nouvelle", NEGATIF)
	if not dernier.is_empty() and dernier.issue == "victoire":
		return _resultat(_variante(model, [
			"Une victoire, ça remplit la boîte aux lettres. Profites-en, mais garde un œil sur les messages du staff : c'est là que se cachent les vrais soucis.",
			"Après une victoire, tout le monde t'écrit. Les plus utiles sont rarement les plus aimables.",
			"On a gagné, les compliments arrivent. Lis-les en dernier, ils tiennent bien au frais.",
			"Bonne semaine pour ouvrir le courrier : on a gagné. Commence quand même par le médecin.",
			"Les gars ont fait le travail sur le terrain. À toi le bureau : le staff d'abord, le reste ensuite.",
		]), "bonne_nouvelle", POSITIF)
	return _resultat(_variante(model, [
		"Trie comme à l'atelier : ce qui touche les joueurs avant ce qui touche les papiers.",
		"Commence par les messages du staff : une décision sur le groupe mérite ton attention avant le courrier des partenaires.",
		"Une lettre sans réponse, ça devient une rumeur. Vide la pile, même en deux mots.",
		"Le courrier, c'est comme les rucks : plus on arrive tard, plus c'est compliqué.",
		"Si un joueur t'écrit, réponds-lui le jour même. Il ne l'a pas fait pour passer le temps.",
		"Ouvre d'abord ce qui attend une décision. Ce qui se lit peut se lire ce soir.",
	]), "consigne", NEUTRE)

static func _bureau(model: Dictionary) -> Dictionary:
	var trust := _nombre(model.get("meta", {}).get("trust"), -1.0)
	var morale := _nombre(model.get("meta", {}).get("morale"), -1.0)
	var opponent := adversaire(model)
	# Jour de match, feuille perfectible : le même conseil précis que le carnet de la semaine (avec « Suivre le
	# conseil »), avant tout le reste, comme dans le carnet.
	var precis := conseil_jour_de_match(model)
	if not precis.is_empty(): return precis
	# Série de défaites : Gabi a posé son point de crise au courrier, sa réplique reprend ce que les chiffres y disent.
	var crise_ := point_crise(model)
	if not crise_.is_empty():
		# Un jour sur trois, le constat du courrier mot pour mot ; les autres jours, ce qu'on en fait.
		var mot := str(crise_.get("gabi", ""))
		var suite := int(_nombre(crise_.get("defaites"), 0))
		var jour := _rang(model)
		var texte_crise := "%s C'est dans le courrier." % mot
		if posmod(jour, 3) != 0 and suite >= 2: texte_crise = str([
			"%d défaites de suite. J'ai mis mes chiffres dans le courrier, choisis un seul chantier.",
			"%d matchs perdus d'affilée. Le courrier dit pourquoi, l'entraînement dira comment.",
			"%d défaites. Reprends mon mot dans le courrier, et parle au capitaine avant de parler au groupe.",
			"Série de %d défaites. Une seule victoire, même moche, et tout le monde respire.",
			"%d défaites d'affilée. Ne change pas tout : le courrier montre ce qui tient encore.",
			"Ça fait %d défaites. Les gars attendent que tu leur dises quoi faire, pas que tu leur dises que c'est grave.",
		][posmod(int(floorf(jour / 3.0)) * 2 + posmod(jour, 3) - 1, 6)]) % suite
		return _resultat(texte_crise, "mauvaise_nouvelle", NEGATIF)
	if trust >= 0 and trust < 45:
		return _resultat(_variante(model, [
			"La confiance des dirigeants est à %d sur 100. Ne promets rien cette semaine : montre-leur un groupe qui se bat.",
			"%d sur 100 de confiance là-haut. Un résultat vaudra mieux qu'un discours.",
			"Les dirigeants doutent : confiance à %d sur 100. Occupe-toi du terrain, c'est là qu'on les rassure.",
			"Confiance du conseil : %d sur 100. Pas de coup d'éclat, du solide.",
		]) % int(trust), "mise_en_garde", NEGATIF)
	if not opponent.is_empty() and _jour_de_match(model):
		return _resultat(_variante(model, [
			"C'est jour de match contre %s. Vérifie la feuille, la fraîcheur des avants, et laisse les gars respirer.",
			"C'est jour de match, et c'est %s. Un dernier regard sur le banc, c'est lui qui finit les matchs.",
			"Un jour de match contre %s, ça se sent dès l'entrée. Trouve la phrase juste pour la causerie, le reste est fait.",
			"Jour de match, et %s en face. Les gars ont mangé, dormi, révisé. À toi de jouer.",
			"%s en face, jour de match pour nous. Regarde qui a la tête à ça, ça se voit dès le matin.",
			"Un jour de match, contre %s, on ne change plus rien sans une bonne raison.",
		]) % opponent, "consigne", NEUTRE)
	if not opponent.is_empty():
		var texte := "Prochain rendez-vous : %s. " % opponent
		if morale >= 75:
			texte += _variante(model, [
				"Le moral est haut (%d), ne le gaspille pas en séances de trop." % int(morale),
				"Les gars ont le sourire (%d de moral) : c'est le moment de leur demander un peu plus." % int(morale),
				"Moral à %d. Ne t'endors pas dessus, c'est là qu'on se fait surprendre." % int(morale),
				"Ça rigole aux vestiaires (moral à %d). C'est là qu'on peut travailler ce qui les ennuie." % int(morale),
				"Avec un moral à %d, ils croient à ce que tu leur dis. Choisis bien tes mots." % int(morale),
				"Moral à %d. Donne leur chance à ceux qui attendent, le groupe est prêt à les aider." % int(morale),
			])
		elif morale >= 0 and morale < 50:
			texte += _variante(model, [
				"Le moral est bas (%d) : une séance légère et un mot à chacun, ça vaut mieux qu'un discours." % int(morale),
				"Moral à %d. Fais-les jouer à l'entraînement, des petits matchs : on se parle mieux après." % int(morale),
				"Ça parle peu au petit déjeuner (moral à %d). Va voir les anciens, ils savent pourquoi." % int(morale),
				"Moral à %d. Un repas ensemble fera plus qu'une séance vidéo." % int(morale),
			])
		else:
			texte += _variante(model, [
				"Procède dans l'ordre : l'effectif, la composition, puis le plan de jeu.",
				"Regarde d'abord leur dernier match, on choisira les hommes ensuite.",
				"La semaine est ouverte : un point fort à travailler, pas trois.",
				"Demande-toi qui les gênerait le plus, et mets-le sur la feuille.",
				"Commence par le banc : c'est là qu'on se trompe le plus souvent.",
				"Fais parler ceux qui les ont déjà joués, ils voient des choses que la vidéo ne montre pas.",
				"Garde une idée pour la fin de match. Tout le monde prépare le début.",
			])
		return _resultat(texte, "consigne", POSITIF if morale >= 75 else NEUTRE)
	return _resultat(_variante(model, [
			"Pas de match à l'horizon immédiat. C'est le moment de régler les dossiers qui traînent : contrats, staff, jeunes.",
			"Rien au calendrier pour l'instant. Passe au centre, les gamins ne te voient jamais.",
			"Pas de match en vue. Les bons effectifs se construisent dans ces semaines-là.",
			"Le calendrier souffle, profites-en : un contrat, un café avec le staff, une vraie nuit.",
			"Pas de match à préparer aujourd'hui. Va voir ceux qui ne jouent pas, ils ont des choses à dire.",
			"Rien à l'affiche. Demande au médecin qui triche avec ses douleurs.",
			"Le week-end est passé, le suivant est loin. Range ton bureau, ou fais semblant.",
			"Du temps devant nous. Pense à un poste où tu n'es pas tranquille, et règle-le.",
		]), "consigne", NEUTRE)

static func _effectif(model: Dictionary) -> Dictionary:
	var injured: Array = []
	var tired: Array = []
	var expiring: Array = []
	var best := {}
	var best_form := -1.0
	for person: Variant in squad(model):
		if not person is Dictionary: continue
		if blesse(person): injured.append(person)
		elif condition(person) < 75 and _nombre(person.get("suspension")) <= 0 and not _en_selection(person): tired.append(person)
		if int(_nombre(person.get("contractEnd"), 9)) <= 1: expiring.append(person)
		var f: Variant = forme(model, str(person.get("id", "")))
		if f != null and float(f) > best_form: best_form = float(f); best = person
	tired.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return condition(a) < condition(b))
	if injured.size() >= 3:
		return _resultat("%d blessés dans le groupe. %s" % [injured.size(), _variante(model, [
			"Ne tire pas sur ceux qui restent : à force d'user les mêmes, on finit en demi-finale avec des fantômes.",
			"Va voir qui pousse au centre : il faudra peut-être lancer un gamin plus tôt que prévu.",
			"Fais tourner à l'entraînement, et garde tes forces pour le match.",
			"Regarde les postes un par un : c'est toujours le même qui manque au pire moment.",
			"Parle au médecin avant de faire ta feuille, pas après.",
			"C'est le moment de savoir qui peut jouer à deux postes.",
		])], "mauvaise_nouvelle", NEGATIF)
	if not tired.is_empty():
		var tired_player: Dictionary = tired[0]
		var texte := "%s est à %d %% de condition" % [_nom(tired_player), int(condition(tired_player))]
		texte += " et il n'est pas le seul (%d sous 75 %%). " % tired.size() if tired.size() > 1 else ". "
		var age := int(_nombre(tired_player.get("age"), 26))
		if condition(tired_player) >= 62 and gros_match(model) and age < 33 and _aligne(model, tired_player):
			texte += "Mais avec %s qui arrive, je ne le sortirais pas : ménage-le à l'entraînement, et qu'il joue." % adversaire(model)
			return _resultat(texte, "consigne", NEUTRE)
		# Très bas, l'âge ne rassure plus : aucune phrase légère.
		if condition(tired_player) < 55 and age < 31:
			texte += _variante(model, [
				"Il est à plat : au repos, sans discuter.",
				"Là, on ne tire plus dessus : deux jours au calme.",
				"Je ne le ferais pas courir avant qu'il ait récupéré.",
			])
		elif age <= 22:
			texte += _variante(model, [
				"À son âge ça repart vite : un jour au calme et je le relance.",
				"Les jeunes jambes pardonnent : je ne m'affolerais pas.",
			])
		elif age >= 31:
			texte += _variante(model, [
				"À son âge, je ne discute pas : au repos.",
				"Un ancien ne récupère pas en courant : donne-lui deux jours.",
			])
		else:
			texte += _variante(model, [
				"Allège sa charge, ou il te lâchera au mauvais moment.",
				"Une séance sans contact et il devrait repartir.",
				"S'il y a quelqu'un de frais derrière, c'est le moment de le montrer.",
				"Rien d'alarmant à mon sens, mais pas de zèle non plus.",
			].slice(0, 4 if condition(tired_player) >= 65 else 3))
		return _resultat(texte, "mise_en_garde", NEUTRE)
	if expiring.size() >= 5:
		return _resultat(_variante(model, [
			"%d contrats s'arrêtent à la fin de la saison. Prolonge ceux qui portent le maillot, pas ceux qui portent les beaux discours.",
			"%d joueurs en fin de contrat. Fais deux piles : ceux que tu veux, ceux que tu peux payer.",
			"%d contrats finissent avec la saison. Commence par le poste où on n'a personne derrière.",
			"%d fins de contrat, autant de conversations. La première est la plus facile, lance-toi.",
		]) % expiring.size(), "mise_en_garde", NEUTRE)
	if not best.is_empty() and best_form >= 7.5:
		return _resultat(_variante(model, [
			"%s tourne à %s de moyenne sur ses derniers matchs. Dis-le-lui : un compliment au bon moment, ça vaut une semaine d'entraînement.",
			"%s, %s de moyenne ces derniers matchs. Les autres le regardent, sers-t'en.",
			"En ce moment, %s joue juste : %s de moyenne. Ne lui demande rien de plus, laisse-le faire.",
			"%s est sur un nuage (%s de moyenne). Pense à le ménager avant qu'il n'en descende.",
		]) % [_nom(best), _virgule(best_form)], "bonne_nouvelle", POSITIF)
	return _resultat(_variante(model, [
			"Le groupe est sain, personne ne tire la langue. Profite du calme pour regarder qui pousse derrière les titulaires.",
			"Tout le monde est debout. C'est rare, alors donne du temps de jeu à ceux qui n'en ont pas.",
			"Rien à signaler dans le groupe. Demande-toi quand même qui remplace qui, poste par poste.",
			"Effectif en bonne santé. C'est dans ces moments-là qu'on voit qui a vraiment envie.",
			"Le groupe va bien. Un mot à ceux qui ne jouent pas : ils tiennent l'entraînement à bout de bras.",
		]), "approbation", POSITIF)

static func _entrainement(model: Dictionary) -> Dictionary:
	var heavy := 0
	var low := 0
	for person: Variant in squad(model):
		if not person is Dictionary or blesse(person): continue
		if _nombre(person.get("physicalLoad")) >= 70: heavy += 1
		if condition(person) < 80: low += 1
	if heavy >= 3:
		return _resultat(_variante(model, [
			"%d joueurs sont dans le rouge côté charge. Une séance de conquête courte, sans plaquages, et tout le monde au bain froid.",
			"%d joueurs trop chargés. Coupe les courses longues, garde le ballon.",
			"Charge trop haute pour %d gars. Une journée à la piscine n'a jamais fait perdre un match.",
			"%d joueurs tirent trop sur la machine. Travaille avec les autres et laisse-les au vélo.",
		]) % heavy, "mise_en_garde", NEUTRE)
	if _jour_de_match(model):
		return _resultat(_variante(model, [
			"Veille ou jour de match : pas de charge. On répète les lancements de touche à vide, on rentre tôt.",
			"Plus rien à gagner à l'entraînement aujourd'hui. Des passes, deux lancements, et au calme.",
			"Laisse-les tranquilles : ce qui n'est pas appris ne le sera pas ce soir.",
			"Du ballon, des rires, vingt minutes. Un jour comme ça, on range les plots.",
			"Les annonces de touche une dernière fois, sans sauter. Et on rentre.",
		]), "consigne", NEUTRE)
	if low >= 4:
		return _resultat("%d joueurs sous 80 %% de condition. %s" % [low, _variante(model, [
			"Tu peux travailler, mais la conquête d'abord et le physique léger : un pilier cuit ne pousse plus.",
			"Vidéo et lancements cette semaine, les contacts attendront.",
			"Je couperais les séances en deux : les frais chargent, les autres récupèrent.",
			"Des séances courtes et nettes : quarante minutes bien faites valent deux heures en traînant.",
			"Garde l'intensité, enlève du volume. Ils ont besoin de jambes, pas de kilomètres.",
		])], "mise_en_garde", NEUTRE)
	return _resultat(_variante(model, [
		"Les organismes vont bien. Mets de la mêlée cette semaine : on n'a jamais perdu un match pour avoir trop poussé à l'entraînement.",
		"Le groupe est frais. Une bonne séance de touche, les sauteurs et les lanceurs ensemble : c'est là qu'on gagne les ballons qui comptent.",
		"Les gars sont en forme. Travaille la défense près de la ligne, personne n'aime ça et tout le monde en a besoin.",
		"De l'énergie plein les jambes : une opposition à quinze, et regarde qui parle.",
		"Bonne fraîcheur. Profites-en pour les sorties de camp, on n'y pense qu'après s'être fait punir.",
		"Tout le monde suit. Mets les jeunes avec les anciens sur les ateliers, ils apprennent plus vite.",
	]), "consigne", POSITIF)

static func _besoins(model: Dictionary) -> Dictionary:
	var data: Dictionary = model.get("decisions", {}).get("recruitment", {}) if model.get("decisions", {}).get("recruitment") is Dictionary else {}
	var places := int(_nombre(data.get("places"), 0))
	var needs: Array = data.get("needs", []) if data.get("needs") is Array else []
	var urgent: Array = needs.filter(func(need: Variant) -> bool: return need is Dictionary and need.get("need", false))
	if places <= 0:
		return _resultat(_variante(model, [
			"L'effectif est plein. Avant d'acheter, il faut libérer une place : on ne rentre pas une armoire dans une pièce déjà meublée.",
			"Plus une place dans l'effectif. Regarde d'abord qui peut partir, ensuite qui peut venir.",
			"On est au complet. Fais ta liste quand même : quand une place se libère, il faut être prêt.",
			"Effectif plein. Un prêt pour un jeune, et tu retrouves de l'air.",
		]), "mise_en_garde", NEUTRE)
	if not urgent.is_empty():
		var need: Dictionary = urgent[0]
		return _resultat(_variante(model, [
			"Le vrai trou, c'est au poste de %s. Ouvre un dossier et dis-moi qui tu regardes : j'ai mon avis.",
			"Au poste de %s, on est courts. Une blessure et on bricole : cherche là en premier.",
			"S'il ne fallait signer qu'un joueur, je le prendrais au poste de %s.",
			"Poste de %s : c'est notre priorité. Mieux vaut un gars solide maintenant qu'une vedette trop tard.",
		]) % str(need.get("pos", "?")).to_lower(), "mise_en_garde", NEUTRE)
	if not needs.is_empty():
		var first: Dictionary = needs[0]
		return _resultat(_variante(model, [
			"Rien d'urgent, %d place%s libre%s. Si tu dois renforcer, regarde au poste de %s : %s.",
			"On n'est pas à la rue : %d place%s libre%s. Je garderais un œil sur le poste de %s : %s.",
			"%d place%s libre%s et pas de feu à éteindre. S'il faut anticiper, c'est au poste de %s : %s.",
			"Pas besoin de courir, il reste %d place%s libre%s. Le premier poste à regarder : %s (%s).",
		]) % [places, "s" if places > 1 else "", "s" if places > 1 else "", str(first.get("pos", "?")).to_lower(), str((first.get("reasons", ["la relève"]) as Array)[0]) if first.get("reasons") is Array and not (first.reasons as Array).is_empty() else "la relève"], "consigne", NEUTRE)
	return _resultat(_variante(model, [
			"Choisis un dossier dans la liste et demande-moi. Je ne juge pas un joueur sur sa photo.",
			"Rien ne nous manque vraiment. Regarde les jeunes : ce sont eux qu'on signe quand rien ne presse.",
			"Personne à remplacer d'urgence. Ouvre une fiche, je te dirai si je le vois chez nous.",
			"Le marché est plein de bons joueurs qui ne nous servent pas. Montre-moi à qui tu penses.",
		]), "question", NEUTRE)

static func _club(model: Dictionary) -> Dictionary:
	var strategy: Dictionary = model.get("clubLife", {}).get("clubStrategy", {}) if model.get("clubLife", {}).get("clubStrategy") is Dictionary else {}
	var board: Dictionary = strategy.get("board", {}) if strategy.get("board") is Dictionary else {}
	var facility: Dictionary = strategy.get("finance", {}).get("facility", {}) if strategy.get("finance") is Dictionary else {}
	var risks: Array = board.get("risks", []) if board.get("risks") is Array else []
	if not risks.is_empty():
		return _resultat(_variante(model, [
			"Le conseil s'inquiète. Va les voir avant qu'ils viennent te chercher : un président rassuré, c'est une semaine de gagnée.",
			"Là-haut, on fronce les sourcils. Regarde ce qui les gêne, et prends les devants.",
			"Le conseil a des doutes. Ne les laisse pas en parler entre eux, viens avec des réponses.",
			"Les dirigeants sont inquiets. Un point clair sur nos objectifs, et ils dormiront mieux.",
		]), "mise_en_garde", NEGATIF)
	if facility.get("affordable", false) and not facility.get("atMaximum", true) and not facility.get("used", false):
		return _resultat(_variante(model, [
			"Les installations peuvent passer au niveau %d, et on en a les moyens. Un vestiaire où l'eau chaude tient, ça se voit sur le terrain en février.",
			"On peut payer le niveau %d des installations. Les joueurs passent, les murs restent.",
			"Niveau %d possible pour les installations. Les recrues regardent la salle avant de regarder le salaire.",
			"On a de quoi monter les installations au niveau %d. C'est moins glorieux qu'un transfert, et ça dure plus longtemps.",
			"Le niveau %d des installations est à notre portée. Les gars verront que le club avance.",
			"Installations : niveau %d possible, et la caisse suit. Pense-y avant que l'argent parte ailleurs.",
			"Un joueur soigné dans de bons locaux revient plus vite. Le niveau %d est payable.",
		]) % int(_nombre(facility.get("nextLevel"), 0)), "consigne", POSITIF)
	return _resultat(_variante(model, [
			"La maison tient debout. Pense aux bénévoles : ceux qui posent les protections des poteaux ne sont jamais sur la photo.",
			"Le club tourne. Passe dire bonjour à l'intendance, c'est elle qui sait tout.",
			"Rien d'urgent au club. Regarde les objectifs du conseil tant que l'ambiance est bonne.",
			"Tout est en ordre. Un club calme, ça se cultive : garde le contact avec les dirigeants.",
			"Le club va son chemin. C'est le bon moment pour penser à la saison prochaine.",
			"Pas de fuite au plafond. Va quand même voir le staff, certains contrats se terminent sans bruit.",
			"La maison est calme. Demande aux supporters ce qu'ils voient, ils voient tout.",
			"Rien ne grince. Un bon club, c'est celui où on n'a pas besoin de parler du club.",
		]), "souvenir", NEUTRE)

static func _finances(model: Dictionary) -> Dictionary:
	var cash := _nombre(model.get("finance", {}).get("cash"), _nombre(model.get("club", {}).get("cash")))
	var marge := _marge(model)
	if cash < 0:
		return _resultat(_variante(model, [
			"On est dans le rouge. Plus un euro sur un joueur tant que les comptes ne sont pas remis d'aplomb : redresse avant de repeindre.",
			"La caisse est dans le rouge. Regarde ce qu'on peut alléger dans les salaires.",
			"On est dans le rouge, coach. Une vente bien choisie vaut mieux que dix économies de bouts de chandelle.",
			"On doit de l'argent, le compte est au rouge. Tant que c'est comme ça, chaque signature est un pari.",
		]), "mauvaise_nouvelle", NEGATIF)
	if marge < 0:
		return _resultat(_variante(model, [
			"Chaque semaine coûte %s de plus qu'elle ne rapporte. Ça tient tant qu'il y a de la trésorerie, mais une saison, c'est long.",
			"On perd %s par semaine. Ce n'est pas dramatique aujourd'hui, ça le devient si on n'y touche pas.",
			"%s de moins chaque semaine dans la caisse. Regarde la masse salariale avant le reste.",
			"Il sort %s de plus qu'il n'en rentre chaque semaine. Garde ça en tête à la prochaine prolongation.",
			"La semaine nous coûte %s. Une affiche à guichets fermés aide, mais ça ne fait pas tout.",
			"%s de perte par semaine. Qui est payé et ne joue pas ? Commence par là.",
			"On vit sur nos réserves : %s de moins chaque semaine.",
		]) % G.euros(-marge), "mise_en_garde", NEUTRE)
	if marge > 0 and marge < 20000:
		return _resultat(_variante(model, [
			"La marge est mince : %s par semaine. Un gros salaire de plus et on passe dans le rouge, fais attention.",
			"Il nous reste %s par semaine une fois tout payé. De quoi vivre, pas de quoi rêver.",
			"%s de marge par semaine. Une prolongation, oui ; une vedette, non.",
			"On gagne %s par semaine. C'est peu : si quelqu'un arrive, quelqu'un part.",
		]) % G.euros(marge), "mise_en_garde", NEUTRE)
	return _resultat(_variante(model, [
			"Les comptes sont sains : %s de trésorerie. Garde une poire pour la soif, les blessures arrivent toujours en hiver.",
			"%s en caisse. C'est le moment de penser aux installations ou aux jeunes.",
			"On a %s de côté. L'argent qui dort ne plaque personne, mais il rassure le conseil.",
			"Trésorerie : %s. Rien ne presse, choisis bien où tu le mets.",
			"%s à la banque. Je préfère cette conversation-là à celle d'un club qui compte ses ballons.",
			"On respire : %s de trésorerie. Regarde les contrats qui finissent, c'est là que ça partira.",
			"%s dans la caisse. Demande-toi ce qui nous manquera en février, pas ce qui te plaît aujourd'hui.",
			"%s de trésorerie. De quoi voir venir, pas de quoi voir trop grand.",
		]) % G.euros(cash), "approbation", POSITIF)

static func _competitions(model: Dictionary) -> Dictionary:
	var club: Dictionary = model.club
	if not club.get("standingsOpen", true):
		return _resultat("Pas encore de classement : personne n'a joué. Le premier match dira qui a bien préparé l'été.", "consigne", NEUTRE)
	var rank := int(_nombre(club.get("rank"), 0))
	var teams: int = (model.get("league", []) as Array).size() if model.get("league") is Array else 0
	if rank <= 0 or teams <= 0: return _resultat("Regarde l'écart avec les quatre premiers plutôt que ta place : en début de saison, la place ment.", "consigne", NEUTRE)
	if rank <= 2:
		return _resultat(_variante(model, [
			"%de sur %d. C'est bien, mais ne lis pas le classement tous les matins : ça rend sourd aux vrais problèmes.",
			"%de sur %d. Il n'y a plus qu'une équipe devant : tu sais ce qu'il te reste à faire.",
			"%de sur %d. On nous regarde autrement, et on nous prépare mieux aussi.",
			"%de sur %d, on tient le bon wagon. Reste à ne pas descendre en marche.",
		]) % [rank, teams] if rank > 1 else _variante(model, [
			"Premiers. Savoure ce soir, et demain on regarde ce qui n'a pas marché : il y a toujours quelque chose.",
			"Premiers. Chaque adversaire joue son match de l'année contre nous, prépare les gars à ça.",
			"Tout en haut. La vue est belle, mais il y a du vent.",
			"Premiers. On ne regarde personne de haut : ils arrivent tous par derrière.",
		]), "bonne_nouvelle", POSITIF)
	if rank > teams - 2:
		return _resultat(_variante(model, [
			"%de sur %d, on est dans la zone dangereuse. Les matchs à domicile, il faut les prendre tous, même moches.",
			"%de sur %d. Chaque bonus compte maintenant, même dans une défaite.",
			"%de sur %d, ça brûle. Regarde le calendrier de ceux qui sont juste devant.",
			"%de sur %d. On ne se sauve pas en un match, on se sauve en ne lâchant rien.",
		]) % [rank, teams], "mise_en_garde", NEGATIF)
	return _resultat(_variante(model, [
			"%de sur %d. Deux victoires et on change de monde, deux défaites aussi.",
			"%de sur %d. Regarde les points, pas la place : c'est là qu'on voit qui est à portée.",
			"%de sur %d. Les bonus feront la différence à la fin, va les chercher.",
			"%de sur %d, au milieu du paquet. Les matchs contre nos voisins valent double.",
			"%de sur %d. Une saison se joue souvent sur deux ou trois soirs. Reste à savoir lesquels.",
		]) % [rank, teams], "consigne", NEUTRE)

static func _formation(model: Dictionary) -> Dictionary:
	var follow: Dictionary = model.get("clubLife", {}).get("academyFollowUp", {}) if model.get("clubLife", {}).get("academyFollowUp") is Dictionary else {}
	var summary: Dictionary = follow.get("summary", {}) if follow.get("summary") is Dictionary else {}
	var cracks := int(_nombre(summary.get("cracks"), 0))
	var ending := int(_nombre(summary.get("ending"), 0))
	var injured := int(_nombre(summary.get("injured"), 0))
	if cracks > 0:
		var pronom := "les" if cracks > 1 else "la"
		return _resultat("On a %d pépite%s. Sécurise-%s par un contrat, mais ne %s jette pas en pro trop tôt : j'en ai brûlé un comme ça, je m'en veux encore." % [cracks, "s" if cracks > 1 else "", pronom, pronom], "regret", NEUTRE)
	if ending > 0:
		return _resultat("%d jeune%s arrive%s en fin de parcours. Décide pour chacun, et dis-le-leur en face : ils s'en souviendront toute leur vie." % [ending, "s" if ending > 1 else "", "nt" if ending > 1 else ""], "mise_en_garde", NEUTRE)
	if injured > 0:
		return _resultat("%d blessé%s chez les jeunes. À cet âge, on ne revient jamais trop tard." % [injured, "s" if injured > 1 else ""], "mise_en_garde", NEUTRE)
	return _resultat(_variante(model, [
			"Le centre tourne. Les gamins progressent en jouant, pas en regardant : laisse-les à leur niveau, ils viendront.",
			"Rien à signaler au centre. Va les voir un soir de semaine, ils s'en souviendront longtemps.",
			"Les jeunes font leur chemin. Ne compare pas : à cet âge, chacun a son horloge.",
			"Le centre va bien. Demande au formateur qui l'a surpris ce mois-ci, pas qui est le meilleur.",
			"Tout suit son cours chez les jeunes. Un bon espoir, c'est d'abord un gars qui aime s'entraîner.",
			"Le centre est calme. Regarde les postes qui nous manquent chez les grands, et cherche ici d'abord.",
			"Les gamins vont bien. Le plus dur à leur apprendre, c'est d'attendre.",
			"Rien d'urgent chez les jeunes. Passe quand même : un mot de toi leur fait la semaine.",
		]), "consigne", NEUTRE)

# --- Composition ---------------------------------------------------------------------------------------

static func _note_poste(person: Dictionary, numero: int) -> float:
	var ratings: Variant = person.get("positionRatings")
	if ratings is Dictionary:
		var value: Variant = ratings.get(str(numero), ratings.get(numero))
		if value is int or value is float: return float(value)
	return _nombre(person.get("rating"), 0.0)

## Note au poste en LETTRE (« B », une seule lettre : échelle du Niveau, comme à l'écran ; décision de Léo du 24/11/2026, jamais
## de chiffre). `note` : valeur cachée déjà connue (proposition du moteur), sinon celle du joueur au poste.
static func _lettre_poste(model: Dictionary, person: Dictionary, numero: int, note: Variant = null) -> String:
	var v := float(note) if note is int or note is float else _note_poste(person, numero)
	return Notation.texte_note(Notation.lettre_note(model, person, v, true, Notation.cle_poste(numero), Familiarite.niveau(person, numero)))

## Numéro du poste d'une place de la feuille (positionNumber du moteur, sinon place + 1).
static func _numero_du_slot(model: Dictionary, slot: int) -> int:
	for assignment: Variant in model.get("selection", {}).get("slots", []) if model.get("selection") is Dictionary else []:
		if assignment is Dictionary and int(_nombre(assignment.get("slot"), -1)) == slot: return int(_nombre(assignment.get("positionNumber"), slot + 1))
	return slot + 1

## Valeur d'un joueur à un poste pour le prochain match : note au poste, forme récente (notes de match),
## fraîcheur. Uniquement des données du club (connues du manager).
static func valeur(model: Dictionary, person: Dictionary, numero: int) -> float:
	var value := _note_poste(person, numero)
	var f: Variant = forme(model, str(person.get("id", "")))
	if f != null: value += (float(f) - 6.5) * 2.5
	var c := condition(person)
	if c < 90: value -= (90.0 - c) * 0.45
	return value

## Conseil de composition : {texte, categorie, ton, action {type: "composition", changements: [{slot, playerId, sort}]}}.
static func composition(model: Dictionary) -> Dictionary:
	var selection: Dictionary = model.get("selection", {}) if model.get("selection") is Dictionary else {}
	var slots: Array = selection.get("slots", []) if selection.get("slots") is Array else []
	if slots.is_empty(): return _resultat("Pas de feuille de match à regarder pour l'instant. Reviens me voir quand le prochain match approche.", "consigne", NEUTRE)
	# Quota du championnat (JIFF, EQP) sous la trajectoire de la moyenne exigée : la règle passe avant les gains de note.
	var alerte_quota := quota(model)
	if not alerte_quota.is_empty(): return alerte_quota
	var starters := {}
	for assignment: Variant in slots:
		if assignment is Dictionary and int(_nombre(assignment.get("slot"), 99)) < 15 and assignment.get("playerId") is String:
			starters[str(assignment.playerId)] = true
	var proposals: Array = []
	var vacant := 0
	for assignment: Variant in slots:
		if not assignment is Dictionary: continue
		var index := int(_nombre(assignment.get("slot"), 99))
		if index >= 15: continue
		var numero := int(_nombre(assignment.get("positionNumber"), index + 1))
		var current := joueur(model, str(assignment.get("playerId", ""))) if assignment.get("playerId") is String else {}
		if current.is_empty(): vacant += 1
		var current_value := valeur(model, current, numero) if not current.is_empty() else -INF
		var best := {}
		var best_gain := 0.0
		# Jamais contre le staff ni le conseil de fatigue : le moteur dit qui passe devant le titulaire à ce maillot. Sa
		# liste ne vaut que pour la feuille qu'il a lue : un titulaire fatigué qu'il n'a pas signalé la rend caduque.
		var mieux: Variant = assignment.get("mieuxIds")
		if mieux is Array and not current.is_empty() and condition(current) < int(fatigue_resume(model).seuil) and not _signale_fatigue(model, str(current.get("id", ""))): mieux = null
		for candidate_id: Variant in assignment.get("eligibleIds", []) if assignment.get("eligibleIds") is Array else []:
			if starters.has(str(candidate_id)): continue
			if mieux is Array and not current.is_empty() and not str(candidate_id) in mieux: continue
			var candidate := joueur(model, str(candidate_id))
			if candidate.is_empty() or blesse(candidate) or condition(candidate) < 80: continue
			var gain := valeur(model, candidate, numero) - current_value
			var needed := SEUIL_JEUNE if int(_nombre(candidate.get("age"), 30)) <= AGE_JEUNE else SEUIL_CHANGEMENT
			if gain >= needed and gain > best_gain: best_gain = gain; best = candidate
		if not best.is_empty():
			proposals.append({"slot": index, "numero": numero, "label": str(assignment.get("label", "")), "entrant": best, "sortant": current, "gain": best_gain})
	proposals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.gain > b.gain if a.gain != b.gain else a.slot < b.slot)
	var chosen: Array = []
	var used := {}
	for proposal: Dictionary in proposals:
		if used.has(str(proposal.entrant.id)): continue
		used[str(proposal.entrant.id)] = true
		chosen.append(proposal)
		if chosen.size() == CHANGEMENTS_MAX: break
	if chosen.is_empty():
		var tirs := buteur_mediocre(model)
		if not tirs.is_empty(): return tirs
		return _composition_validee(model, vacant)
	var phrases := PackedStringArray()
	for proposal: Dictionary in chosen:
		phrases.append(_argument(model, proposal))
	var texte := " ".join(phrases)
	texte += " Je ferais %s." % ("ce changement" if chosen.size() == 1 else "ces deux changements")
	var changes: Array = []
	for proposal: Dictionary in chosen:
		changes.append({"slot": proposal.slot, "playerId": str(proposal.entrant.id), "sortant": str(proposal.sortant.get("id", ""))})
	return _resultat(texte, "mise_en_garde", NEUTRE, {"type": "composition", "changements": changes, "libelle": "Suivre le conseil"})

## Buteur désigné nettement moins adroit que le choix du staff (projection `tactics.roles.alerte`).
static func buteur_mediocre(model: Dictionary) -> Dictionary:
	var tactics: Dictionary = model.get("tactics", {}) if model.get("tactics") is Dictionary else {}
	var roles: Dictionary = tactics.get("roles", {}) if tactics.get("roles") is Dictionary else {}
	var alerte: Variant = roles.get("alerte")
	if not alerte is Dictionary: return {}
	var texte := "Tu as confié les tirs à %s (%d au but). %s tire à %d : je lui rendrais les tirs, chaque pénalité manquée coûte trois points." % [str(alerte.get("name", "")), int(_nombre(alerte.get("value"))), str(alerte.get("staffName", "")), int(_nombre(alerte.get("staffValue")))]
	return _resultat(texte, "mise_en_garde", NEUTRE)

## Alerte de quota (JIFF en élite et accession françaises, EQP en élite anglaise) : la feuille du prochain match de championnat aligne moins
## de qualifiés que la trajectoire de la moyenne exigée. Le moteur (selection.quota, position-aptitudes.cjs) propose pour chaque
## manque un échange concret (un non qualifié sort, un qualifié du même poste et de niveau proche entre) ; « Suivre le conseil »
## les fait avec les commandes set_lineup du conseil de composition. Vide : rien à signaler.
const QUOTA_CHANGEMENTS_MAX := 4

static func quota_donnees(model: Dictionary) -> Dictionary:
	var selection: Variant = model.get("selection")
	var data: Variant = selection.get("quota") if selection is Dictionary else null
	return data if data is Dictionary and not (data as Dictionary).is_empty() else {}

static func quota(model: Dictionary) -> Dictionary:
	var data := quota_donnees(model)
	if data.is_empty(): return {}
	var label := str(data.get("label", "JIFF"))
	var objectif := float(_nombre(data.get("target"), 16))
	var cible := String.num(objectif, 1).trim_suffix(".0").replace(".", ",")
	var need := int(_nombre(data.get("need"), ceilf(objectif)))
	var current := int(_nombre(data.get("current"), 0))
	var changes: Array = []
	for change: Variant in data.get("changes", []) if data.get("changes") is Array else []:
		if change is Dictionary and change.get("playerId") is String and change.get("sortant") is String and changes.size() < QUOTA_CHANGEMENTS_MAX:
			changes.append(change)
	var doublon := int(_nombre(data.get("doublon"), 0))
	var situation := "%s : %d sur la feuille" % [label, current - doublon]
	if doublon > 0: situation += " et %d convoqué%s en équipe de France" % [doublon, "s" if doublon > 1 else ""]
	var moyenne := ""
	if data.get("average") != null: moyenne = " (moyenne de la saison %s)" % _virgule(float(data.average))
	var perdu := bool(data.get("outOfReach", false))
	var court := "%s, il en faut %d à ce match pour tenir les %s de moyenne%s." % [situation, need, cible, moyenne]
	if perdu: court = "%s, mais même une feuille pleine ne tiendrait plus les %s de moyenne%s. Limite la casse." % [situation, cible, moyenne]
	if changes.is_empty():
		var sans := _resultat(court + " Je n'ai personne de qualifié et disponible au bon poste : il faudra aller chercher un joueur.", "mise_en_garde", NEGATIF)
		sans["plus"] = sans.texte
		return sans
	var phrases := PackedStringArray()
	for change: Dictionary in changes:
		var entrant := _nom(joueur(model, str(change.playerId)))
		var sortant := _nom(joueur(model, str(change.sortant)))
		var poste := _poste_du_slot(model, int(_nombre(change.get("slot"), -1)))
		var numero := _numero_du_slot(model, int(_nombre(change.get("slot"), -1)))
		var lettres := [_lettre_poste(model, joueur(model, str(change.playerId)), numero, change.get("rating")), _lettre_poste(model, joueur(model, str(change.sortant)), numero, change.get("sortantRating"))]
		phrases.append("%s à la place %s%s (%s contre %s au poste)" % [entrant, _de(sortant), " en " + poste if not poste.is_empty() else "", lettres[0], lettres[1]])
	var resultat := _resultat("%s Je propose %d changement%s de niveau proche." % [court, changes.size(), "s" if changes.size() > 1 else ""], "mise_en_garde", NEUTRE, {"type": "composition", "changements": changes.map(func(c: Dictionary) -> Dictionary: return {"slot": int(c.slot), "playerId": str(c.playerId), "sortant": str(c.sortant)}), "libelle": "Suivre le conseil"})
	resultat["plus"] = "%s Je mettrais : %s." % [court, "; ".join(phrases)]
	return resultat

## Version courte du conseil de composition (carnet de la semaine et bulle du Bureau le jour de match : une seule source).
static func composition_courte(model: Dictionary, action: Dictionary) -> String:
	var parts := PackedStringArray()
	for change: Variant in action.get("changements", []):
		if not change is Dictionary: continue
		var entrant := _nom(joueur(model, str(change.get("playerId", ""))))
		var sortant := _nom(joueur(model, str(change.get("sortant", ""))))
		var poste := ""
		for assignment: Variant in model.get("selection", {}).get("slots", []) if model.get("selection") is Dictionary else []:
			if assignment is Dictionary and int(_nombre(assignment.get("slot"), -1)) == int(_nombre(change.get("slot"), -2)): poste = str(assignment.get("label", "")).to_lower()
		var morceau := entrant + (" à la place " + _de(sortant) if not sortant.is_empty() else "")
		if not poste.is_empty(): morceau += " (" + poste + ")"
		parts.append(morceau)
	if parts.is_empty(): return "Je changerais la feuille avant le match."
	return _variante(model, [
		"Pour le match, je changerais %s : %s.",
		"Si c'était ma feuille, je bougerais %s : %s.",
		"J'ai relu ta feuille et je toucherais %s : %s.",
		"Avant de valider, regarde %s : %s.",
	]) % ["une chose" if parts.size() == 1 else "deux choses", " ; ".join(parts)]

## « de Smart », « d'Amos » (élision devant une voyelle).
static func _de(nom: String) -> String:
	return ("d'" if not nom.is_empty() and nom.left(1).to_upper() in ["A", "E", "I", "O", "U", "Y", "É", "È", "Ê", "Â", "Î", "Ô"] else "de ") + nom

## Le conseil précis du jour de match (changements de composition, avec « Suivre le conseil »), ou {} si la
## feuille est déjà bonne. Source unique : le carnet de la semaine (gabi_semaine.gd) et la bulle de Gabi au
## Bureau (« Ton avis, Gabi ? », fil du bandeau) disent exactement la même chose ce jour-là.
static func conseil_jour_de_match(model: Dictionary) -> Dictionary:
	if not _jour_de_match(model): return {}
	var bleus := repos_bleus(model)
	if not bleus.is_empty(): return bleus
	var repos := fatigue(model)
	var cash := _nombre(model.get("finance", {}).get("cash") if model.get("finance") is Dictionary else null, 0.0)
	if cash >= 0 and not repos.is_empty():
		return repos.merged({"texte": fatigue_courte(model, repos)}, true) if not repos.get("action", {}).is_empty() else repos
	var compo := composition(model)
	if compo.get("action", {}).is_empty(): return {}
	return compo.merged({"texte": composition_courte(model, compo.action)}, true)
## Version courte du conseil de fatigue pour le carnet (le détail reste dans la bulle de Gabi).
static func fatigue_courte(model: Dictionary, avis: Dictionary) -> String:
	var parts := PackedStringArray()
	for change: Variant in avis.get("action", {}).get("changements", []):
		if not change is Dictionary: continue
		var sortant := joueur(model, str(change.get("sortant", "")))
		var entrant := joueur(model, str(change.get("playerId", "")))
		parts.append("%s (%d %%) pour %s" % [_nom(entrant), int(condition(entrant)), _nom(sortant)])
	var total := int(fatigue_donnees(model).get("count", parts.size()))
	var qui := "%d des %d titulaires fatigués" % [parts.size(), total] if total > parts.size() else "%d titulaires fatigués" % parts.size()
	var liste := " ; ".join(parts)
	if parts.size() > 2: liste = "%s et %d autre%s" % [", ".join(parts.slice(0, 2)), parts.size() - 2, "s" if parts.size() > 3 else ""]
	if parts.size() <= 2: qui = "les fatigués"
	return _variante(model, [
		"Je ferais souffler %s : %s.",
		"Des jambes fraîches : je ferais souffler %s. %s.",
		"Il est temps de laisser souffler %s : %s.",
		"Ne tire pas sur la corde, fais souffler %s : %s.",
		"Avant de penser au plan, fais souffler %s : %s.",
		"Pour finir le match debout, fais souffler %s : %s.",
		"Je préfère des gars frais. Fais souffler %s : %s.",
	]) % [qui, liste]


## Protocole des Bleus : des joueurs de la liste de 33 sont sur la feuille alors qu'ils doivent souffler ce week-end
## (au moins 2 repos sur 8 matchs). Le moteur (clubLife.doublons) propose le remplaçant au poste ; « Suivre le
## conseil » applique les mêmes commandes set_lineup que le conseil de composition. Vide : rien à signaler.
static func repos_bleus(model: Dictionary) -> Dictionary:
	var data: Variant = model.get("clubLife", {}).get("doublons") if model.get("clubLife") is Dictionary else null
	if not data is Dictionary or not bool(data.get("applies", false)) or not data.get("reposer") is Array or (data.reposer as Array).is_empty(): return {}
	var noms: Array = []
	for item: Variant in data.reposer:
		if item is Dictionary: noms.append(_nom(joueur(model, str(item.get("playerId", "")))))
	if noms.is_empty(): return {}
	var changes: Array = []
	for change: Variant in data.get("changes", []) if data.get("changes") is Array else []:
		if change is Dictionary and change.get("playerId") is String and change.get("sortant") is String:
			changes.append({"slot": int(_nombre(change.get("slot"), 0)), "playerId": str(change.playerId), "sortant": str(change.sortant)})
	var verbe := "doit" if noms.size() == 1 else "doivent"
	var texte := "%s %s souffler ce week-end (protocole des Bleus)." % [_liste(noms), verbe]
	if changes.is_empty(): return _resultat(texte + " Je n'ai personne pour le remplacer au poste.", "mise_en_garde", NEUTRE)
	return _resultat(texte + " Je mets un remplaçant à sa place.", "mise_en_garde", NEUTRE, {"type": "composition", "changements": changes, "libelle": "Suivre le conseil"})

## Alerte de fatigue : des titulaires de la feuille du prochain match sont sous 70 % de condition.
## Le moteur (selection.fatigue, position-aptitudes.cjs) propose pour chacun le meilleur remplaçant frais au
## poste, règle JIFF et admissibilité comprises ; Gabi le dit et « Suivre le conseil » les fait souffler
## (mêmes commandes set_lineup que le conseil de composition). Vide : aucune alerte.
const FATIGUE_CHANGEMENTS_MAX := 6

static func fatigue_donnees(model: Dictionary) -> Dictionary:
	var selection: Variant = model.get("selection")
	var data: Variant = selection.get("fatigue") if selection is Dictionary else null
	if not data is Dictionary or not data.get("starters") is Array or (data.starters as Array).is_empty(): return {}
	return data

static func _poste_du_slot(model: Dictionary, slot: int) -> String:
	for assignment: Variant in model.get("selection", {}).get("slots", []) if model.get("selection") is Dictionary else []:
		if assignment is Dictionary and int(_nombre(assignment.get("slot"), -1)) == slot: return str(assignment.get("label", "")).to_lower()
	return ""

static func _liste(noms: Array) -> String:
	if noms.size() <= 1: return "".join(noms)
	return ", ".join(noms.slice(0, noms.size() - 1)) + " et " + str(noms[noms.size() - 1])

static func fatigue(model: Dictionary) -> Dictionary:
	var data := fatigue_donnees(model)
	if data.is_empty(): return {}
	var gardes := a_garder(model)
	if not gardes.is_empty(): return _garder(model, gardes)
	var seuil := int(_nombre(data.get("threshold"), 70))
	var changes: Array = []
	for change: Variant in data.get("changes", []) if data.get("changes") is Array else []:
		if change is Dictionary and change.get("playerId") is String and change.get("sortant") is String and changes.size() < FATIGUE_CHANGEMENTS_MAX:
			changes.append(change)
	var fatigues: Array = []
	for starter: Variant in data.starters:
		if starter is Dictionary: fatigues.append(starter)
	var noms: Array = []
	for starter: Dictionary in fatigues.slice(0, 3):
		noms.append("%s (%d %%)" % [_nom(joueur(model, str(starter.get("playerId", "")))), int(_nombre(starter.get("condition"), 0))])
	var reste := fatigues.size() - noms.size()
	var qui := _liste(noms) + (" et %d autre%s" % [reste, "s" if reste > 1 else ""] if reste > 0 else "")
	var n := fatigues.size()
	var titulaires := "%d titulaire%s sous %d %%" % [n, "s" if n > 1 else "", seuil]
	if changes.is_empty():
		var sans := _resultat("%s, et personne de frais au poste : prévois de %s sortir tôt." % [titulaires, "le" if n == 1 else "les"], "mise_en_garde", NEUTRE)
		sans["plus"] = "%s %s sous les %d %% de condition, et je n'ai personne de frais au poste : prévois de %s sortir tôt." % [qui, "est" if n == 1 else "sont", seuil, "le" if n == 1 else "les"]
		return sans
	var phrases := PackedStringArray()
	var entrants: Array = []
	for change: Dictionary in changes:
		var entrant := _nom(joueur(model, str(change.playerId)))
		var poste := _poste_du_slot(model, int(_nombre(change.get("slot"), -1)))
		phrases.append("%s%s" % [entrant, " en " + poste if not poste.is_empty() else ""])
		entrants.append(entrant)
	var texte := ""
	if fatigues.size() == 1 and changes.size() == 1:
		var change: Dictionary = changes[0]
		var lettre := _lettre_poste(model, joueur(model, str(change.playerId)), _numero_du_slot(model, int(_nombre(change.get("slot"), -1))), change.get("rating"))
		texte = "%s est à %d %% de condition : je le ferais souffler. %s est frais (%d %%) et vaut %s à ce poste." % [_nom(joueur(model, str(change.sortant))), int(_nombre(change.get("condition"), 0)), entrants[0], int(_nombre(change.get("entrantCondition"), 0)), lettre]
	else:
		texte = "%s %s sous les %d %% de condition. Je les ferais souffler et je mettrais à leur place : %s." % [qui, "est" if fatigues.size() == 1 else "sont", seuil, _liste(Array(phrases))]
	if changes.size() < fatigues.size():
		texte += " Pour les autres, je n'ai personne de frais au poste."
	# Version courte dans la bulle (le chiffre et la proposition) ; le détail (noms, remplaçants) se déplie.
	var court := "%s — je propose %d changement%s pour %s faire souffler." % [titulaires, changes.size(), "s" if changes.size() > 1 else "", "le" if n == 1 else "les"]
	if changes.size() < n: court = "%s — je propose %d changement%s ; pour les autres, personne de frais au poste." % [titulaires, changes.size(), "s" if changes.size() > 1 else ""]
	var resultat := _resultat(court, "mise_en_garde", NEUTRE, {"type": "composition", "changements": changes.map(func(c: Dictionary) -> Dictionary: return {"slot": int(c.slot), "playerId": str(c.playerId), "sortant": str(c.sortant)}), "libelle": "Suivre le conseil", "detail": "Faire souffler les titulaires fatigués"})
	resultat["plus"] = texte
	return resultat

## Prochain adversaire parmi les quatre premiers après quatre matchs au moins (avant, la place ment) : un match où l'on ne
## se prive pas de ses cadres.
static func gros_match(model: Dictionary) -> bool:
	var next: Variant = model.get("next")
	if not next is Dictionary: return false
	var own := str(model.get("club", {}).get("id", ""))
	for side in ["home", "away"]:
		var club: Variant = next.get(side)
		if club is Dictionary and str(club.get("id", "")) != own:
			var rang := int(_nombre(club.get("rank"), 0))
			return bool(club.get("standingsOpen", false)) and int(_nombre(club.get("played"), 0)) >= 4 and rang >= 1 and rang <= 4
	return false

## Titulaires signalés fatigués que Gabi garderait quand même : avant un gros match, deux au plus, à peine sous le seuil
## (62 % au moins) et de 32 ans au plus. Vide : il les fait souffler.
static func a_garder(model: Dictionary) -> Array:
	var starters: Array = fatigue_donnees(model).get("starters", [])
	if starters.is_empty() or starters.size() > 2 or not gros_match(model): return []
	for starter: Variant in starters:
		if not starter is Dictionary or _nombre(starter.get("condition"), 0) < 62: return []
		if not _aligne(model, joueur(model, str(starter.get("playerId", "")))): return []
		if int(_nombre(joueur(model, str(starter.get("playerId", ""))).get("age"), 26)) > 32: return []
	return starters

static func _en_selection(person: Dictionary) -> bool:
	return person.get("playerFacts") is Dictionary and bool(person.playerFacts.get("onInternationalDuty", false))

## Titulaire qui peut jouer : ni suspendu, ni hors du XV, ni en sélection (aujourd'hui, ou le jour du match : le moteur
## ne le propose alors plus à son maillot).
static func _aligne(model: Dictionary, person: Dictionary) -> bool:
	if str(person.get("status", "Titulaire")) != "Titulaire" or _nombre(person.get("suspension")) > 0 or _en_selection(person): return false
	for slot: Variant in model.get("selection", {}).get("slots", []) if model.get("selection") is Dictionary else []:
		if slot is Dictionary and str(slot.get("playerId", "")) == str(person.get("id", "")) and slot.get("eligibleIds") is Array:
			return (slot.eligibleIds as Array).has(person.get("id"))
	return true

static func _garder(model: Dictionary, starters: Array) -> Dictionary:
	var noms: Array = []
	for starter: Dictionary in starters: noms.append(_nom(joueur(model, str(starter.get("playerId", "")))))
	var le := "le" if noms.size() == 1 else "les"
	var texte := _variante(model, [
		"%s : un peu juste, mais contre %s je préfère %s garder et %s rappeler à l'heure de jeu." % [_liste(noms), adversaire(model), le, le],
		"Contre %s, je veux mes cadres. Je vais %s garder : %s, quitte à changer tôt." % [adversaire(model), le, _liste(noms)],
	])
	var resultat := _resultat(texte, "consigne", NEUTRE)
	resultat["garder"] = true
	return resultat

## Nombre de titulaires du prochain match sous le seuil de condition (même source que l'alerte de Gabi :
## selection.fatigue) et seuil en pour cent ; {count: 0} quand le moteur ne signale rien.
static func fatigue_resume(model: Dictionary) -> Dictionary:
	var data := fatigue_donnees(model)
	if data.is_empty(): return {"count": 0, "seuil": 70}
	return {"count": (data.starters as Array).size(), "seuil": int(_nombre(data.get("threshold"), 70))}

static func _signale_fatigue(model: Dictionary, id: String) -> bool:
	return fatigue_donnees(model).get("starters", []).any(func(s: Variant) -> bool: return s is Dictionary and str(s.get("playerId", "")) == id)

static func _argument(model: Dictionary, proposal: Dictionary) -> String:
	var entrant: Dictionary = proposal.entrant
	var sortant: Dictionary = proposal.sortant
	var poste := str(proposal.label).to_lower() if not str(proposal.label).is_empty() else "ce poste"
	var raisons := PackedStringArray()
	if not sortant.is_empty():
		var c := condition(sortant)
		var f: Variant = forme(model, str(sortant.get("id", "")))
		if c < 85: raisons.append("%s est à %d %% de condition" % [_nom(sortant), int(c)])
		if f != null and float(f) < 6.3: raisons.append("tourne à %s de moyenne" % _virgule(float(f)) if raisons.size() > 0 else "%s tourne à %s de moyenne" % [_nom(sortant), _virgule(float(f))])
		var note_sortant := _note_poste(sortant, int(proposal.numero))
		if note_sortant + 5 <= _note_poste(entrant, int(proposal.numero)):
			var lettre_s := _lettre_poste(model, sortant, int(proposal.numero))
			raisons.append("ne vaut que %s à ce poste" % lettre_s if raisons.size() > 0 else "%s ne vaut que %s à ce poste" % [_nom(sortant), lettre_s])
		if raisons.is_empty(): raisons.append("%s fait le travail" % _nom(sortant))
	var pour := PackedStringArray()
	var fe: Variant = forme(model, str(entrant.get("id", "")))
	if fe != null and float(fe) >= 6.8: pour.append("sort d'un %s" % _virgule(float(fe)))
	pour.append("est frais (%d %%)" % int(condition(entrant)) if condition(entrant) >= 95 else "est à %d %%" % int(condition(entrant)))
	pour.append("et vaut %s au poste" % _lettre_poste(model, entrant, int(proposal.numero)))
	var texte := ""
	if sortant.is_empty(): texte = "En %s, la place est vide : %s %s." % [poste, _nom(entrant), " ".join(pour) if pour.size() == 1 else ", ".join(pour.slice(0, pour.size() - 1)) + " " + pour[pour.size() - 1]]
	else: texte = "En %s, %s, mais %s %s." % [poste, " et ".join(raisons), _nom(entrant), ", ".join(pour.slice(0, pour.size() - 1)) + " " + pour[pour.size() - 1]]
	if int(proposal.numero) in [1, 2, 3, 4, 5]: texte = texte.trim_suffix(".") + " ; devant, je ne transige pas sur la conquête."
	elif int(_nombre(entrant.get("age"), 30)) <= AGE_JEUNE: texte = texte.trim_suffix(".") + " ; il est jeune, protège-le."
	return texte

## Titulaire qui rejoue le jour du match après son protocole commotion (retour depuis 10 jours au plus), ou {}.
static func retour_commotion(model: Dictionary) -> Dictionary:
	if not _jour_de_match(model): return {}
	var today := str(model.get("meta", {}).get("calendarToday", ""))
	if today.length() != 10: return {}
	var limite := Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(today) - 10 * 86400)
	for assignment: Variant in model.get("selection", {}).get("slots", []) if model.get("selection") is Dictionary else []:
		if not assignment is Dictionary or int(_nombre(assignment.get("slot"), 99)) >= 15: continue
		var person := joueur(model, str(assignment.get("playerId", "")))
		var c: Variant = person.get("commotion")
		if c is Dictionary and not c.get("enCours", false) and str(c.get("retour", "")) <= today and str(c.get("retour", "")) >= limite: return person
	return {}

static func _composition_validee(model: Dictionary, vacant: int) -> Dictionary:
	if vacant > 0:
		return _resultat("Il manque encore %d titulaire%s sur la feuille. Complète-la, ou laisse le staff proposer : je regarderai après." % [vacant, "s" if vacant > 1 else ""], "mise_en_garde", NEUTRE)
	var retour := retour_commotion(model)
	if not retour.is_empty():
		return _resultat("%s rejoue après sa commotion : le médecin l'a libéré, protocole complet. Je garderai un œil sur lui au premier impact." % _nom(retour), "approbation", NEUTRE)
	var low := {}
	for assignment: Variant in model.get("selection", {}).get("slots", []):
		if not assignment is Dictionary or int(_nombre(assignment.get("slot"), 99)) >= 15: continue
		var person := joueur(model, str(assignment.get("playerId", "")))
		if not person.is_empty() and (low.is_empty() or condition(person) < condition(low)): low = person
	if not low.is_empty() and condition(low) < 85:
		return _resultat("Je ne vois personne de mieux sur le banc. Mais %s n'est qu'à %d %% : prévois de le sortir à l'heure de jeu." % [_nom(low), int(condition(low))], "approbation", NEUTRE)
	return _resultat(_variante(model, [
		"C'est le XV que j'aurais aligné. Devant, ça pousse ; derrière, ça court. Valide et va dormir.",
		"Rien à redire, coach. Les gars sont frais et chacun est à sa place : on n'ajoute pas un clou à une charpente qui tient.",
		"Cette feuille me va. Il ne manque que la causerie.",
		"J'ai cherché la petite bête, je ne l'ai pas trouvée. Valide.",
		"Bonne équipe. Garde ton idée, ne la retouche pas trois fois.",
		"Je signe la même. Le banc aussi a de l'allure.",
	]), "approbation", POSITIF)

# --- Recrutement ------------------------------------------------------------------------------------

static func _moyenne_poste(model: Dictionary, pos: String) -> Variant:
	var total := 0.0
	var count := 0
	for person: Variant in squad(model):
		if person is Dictionary and str(person.get("pos", "")) == pos and (person.get("rating") is int or person.get("rating") is float):
			total += float(person.rating); count += 1
	return total / count if count > 0 else null

## Avis sur une cible du marché, à partir de ce que le club en sait (note connue, fourchette observée,
## ou rien). {texte, categorie, ton, action {type: "recrutement", verdict: fonce|a_suivre|passe, playerId}}.
## La piste compte pour le quota du club (JIFF, EQP) et ce quota est menacé (moteur : market[].quota).
static func _quota_utile(cible: Dictionary) -> bool:
	var badge: Variant = cible.get("quota")
	return badge is Dictionary and bool(badge.get("useful", false))

static func _quota_mot(cible: Dictionary) -> String:
	if not _quota_utile(cible): return ""
	return "Il compte pour notre quota %s, et il nous en manque. " % str(cible.quota.get("label", "JIFF"))

static func recrutement(model: Dictionary, cible: Dictionary) -> Dictionary:
	var id := str(cible.get("id", ""))
	var pos := str(cible.get("pos", ""))
	var nom := _nom(cible)
	var data: Dictionary = model.get("decisions", {}).get("recruitment", {}) if model.get("decisions", {}).get("recruitment") is Dictionary else {}
	var places := int(_nombre(data.get("places"), 1))
	var need := false
	for item: Variant in data.get("needs", []) if data.get("needs") is Array else []:
		if item is Dictionary and str(item.get("pos", "")) == pos and item.get("need", false): need = true
	var average: Variant = _moyenne_poste(model, pos)
	var bounds: Dictionary = Knowledge.bounds(cible, "rating")
	var level: Variant = null
	if not bounds.is_empty(): level = (float(bounds.min) + float(bounds.max)) / 2.0
	var potential: Dictionary = Knowledge.bounds(cible, "potential")
	var age := int(_nombre(cible.get("age"), 25))
	var salary := _nombre(cible.get("salary"), 0.0)
	var marge := _marge(model)
	var cash := _nombre(model.get("finance", {}).get("cash"), 0.0)
	var too_expensive := salary > 0 and ((marge > 0 and salary > marge * 0.6) or marge <= 0 or cash < 0)
	var action := {"type": "recrutement", "playerId": id}
	if not cible.get("available", true):
		action.verdict = "passe"
		return _resultat("%s n'est pas libre de discuter (%s). Passe ton chemin, il y en aura d'autres." % [nom, str(cible.get("reason", "indisponible")).to_lower().trim_suffix(".")] , "mise_en_garde", NEUTRE, action.merged({"libelle": "Passer mon chemin"}))
	var jamais_vu: bool = cible.get("knowledge") is Dictionary and cible.knowledge.get("stage", "") == "unobserved" and cible.knowledge.get("exact", false) != true
	if level == null or jamais_vu:
		action.verdict = "a_suivre"
		return _resultat("Je n'ai jamais vu jouer %s : aucun rapport sur lui. Mets-le dans ta liste et envoie un recruteur avant de sortir le chéquier." % nom, "question", NEUTRE, action.merged({"libelle": "Suivre le conseil"}))
	var ecart: float = float(level) - float(average) if average != null else 0.0
	# Niveau, potentiel et moyenne de notre effectif au poste en lettres (échelle du Niveau, comme à l'écran).
	var lu := Notation.resume(model, cible, false)
	var ref := Notation.reference_effectif(model)
	var range_text := Notation.texte_lettre(int(lu.niveau))
	var moyenne_lettre := Notation.texte_lettre(Notation.indice(average, ref)) if average != null else "?"
	var young_promise := age <= 21 and not potential.is_empty() and float(potential.max) >= float(level) + 8
	if places <= 0:
		action.verdict = "passe"
		return _resultat("%s est noté %s, mais l'effectif est plein. Libère une place d'abord, sinon passe ton chemin." % [nom, range_text], "mise_en_garde", NEUTRE, action.merged({"libelle": "Passer mon chemin"}))
	if too_expensive:
		action.verdict = "passe"
		return _resultat("%s demande %s par semaine : avec une marge de %s par semaine, c'est trop lourd. Passe ton chemin, on ne finance pas un joueur avec l'argent des ampoules." % [nom, G.euros(salary), G.euros(marge)], "mise_en_garde", NEGATIF, action.merged({"libelle": "Passer mon chemin"}))
	if average != null and ecart >= 3:
		action.verdict = "fonce"
		var years := clampi(int(_nombre(cible.get("maxYears"), 2)), 1, 3) if age <= 29 else clampi(int(_nombre(cible.get("minYears"), 1)), 1, 2)
		action.annees = years
		var texte := "%s est noté %s, au-dessus de notre moyenne au poste (%s). " % [nom, range_text, moyenne_lettre]
		texte += "Il comble le trou qu'on a là. " if need else ""
		texte += _quota_mot(cible)
		texte += "Propose-lui %d an%s à %s, sans surenchérir." % [years, "s" if years > 1 else "", G.salary(salary)]
		return _resultat(texte, "approbation", POSITIF, action.merged({"libelle": "Suivre le conseil"}))
	if young_promise:
		action.verdict = "a_suivre"
		return _resultat("%s a %d ans et du potentiel (jusqu'à %s). Pas pour jouer demain : suis-le, et ne le presse pas, un jeune qu'on brûle ne repousse pas." % [nom, age, Notation.texte_lettre(int(lu.potentiel))], "question", NEUTRE, action.merged({"libelle": "Suivre le conseil"}))
	if need and average != null and ecart >= -2:
		action.verdict = "a_suivre"
		return _resultat("%s (%s) ferait un renfort honnête là où on manque. Garde-le dans ta liste, et cherche mieux avant de signer." % [nom, range_text], "question", NEUTRE, action.merged({"libelle": "Suivre le conseil"}))
	if _quota_utile(cible) and average != null and ecart >= -2:
		action.verdict = "a_suivre"
		return _resultat("%s (%s) n'est pas un grand renfort, mais il compte pour notre quota %s et il nous en manque. Garde-le dans ta liste." % [nom, range_text, str(cible.quota.get("label", "JIFF"))], "question", NEUTRE, action.merged({"libelle": "Suivre le conseil"}))
	action.verdict = "passe"
	var comparaison := " ; notre moyenne au poste est %s" % moyenne_lettre if average != null else ""
	return _resultat("%s est noté %s%s. Il n'apporterait rien de plus : passe ton chemin." % [nom, range_text, comparaison], "mise_en_garde", NEUTRE, action.merged({"libelle": "Passer mon chemin"}))

# --- Humeur du médaillon et moments clés ---------------------------------------------------------------

## Humeur du médaillon : ton et catégorie du dernier résultat (joie après une victoire, mine sombre après
## une défaite), et clé unique par match pour ne réagir qu'une fois.
static func humeur(model: Dictionary) -> Dictionary:
	var dernier := dernier_resultat(model)
	if dernier.is_empty(): return {"cle": "", "ton": NEUTRE, "categorie": ""}
	var cle := "resultat:%d:%d:%s" % [dernier.saison, dernier.semaine, dernier.adversaire]
	match str(dernier.issue):
		"victoire": return {"cle": cle, "ton": POSITIF, "categorie": "bonne_nouvelle"}
		"defaite": return {"cle": cle, "ton": NEGATIF, "categorie": "mauvaise_nouvelle"}
	return {"cle": cle, "ton": NEUTRE, "categorie": "souvenir"}

## Le mot de Gabi après un match : huit phrases par issue, à tour de rôle au fil des matchs de la saison.
const APRES_MATCH := {
	"victoire": [
		"On a gagné %d-%d contre %s. Savoure ce soir ; demain, on regarde ce qui a coincé, il y a toujours quelque chose.",
		"%d-%d contre %s. J'ai rangé le carnet, ce soir il n'y a rien à noter.",
		"Victoire %d-%d contre %s. Va serrer les mains une par une, ils l'ont méritée.",
		"%d-%d ! %s s'en souviendra. Nous, on s'y remet demain.",
		"Gagné, %d-%d, contre %s. Tu as vu le banc se lever ? Ça, c'est un groupe.",
		"Voilà, %d-%d contre %s. Je dormirai bien, et toi aussi j'espère.",
		"%d-%d, et c'est pour nous. Contre %s, ça n'a rien d'anodin.",
		"%d-%d contre %s, c'est dans la poche. Regarde quand même qui a fini sur une jambe.",
	],
	"defaite": [
		"On a perdu %d-%d contre %s. Pas de coupable ce soir : on en reparle demain, à froid, le carnet ouvert.",
		"%d-%d contre %s. Ça fait mal, je ne vais pas te raconter le contraire.",
		"Battus %d-%d par %s. J'ai trois pages de notes, mais ça attendra que tu aies dormi.",
		"%d-%d. %s a pris le match, à nous de prendre la leçon.",
		"Perdu, %d-%d, contre %s. Passe au vestiaire avant de partir, ils n'oseront pas venir à toi.",
		"%d-%d contre %s : on range ça, et on ressort les bases dès la reprise.",
		"Défaite %d-%d contre %s. Ne refais pas la feuille ce soir, tu te tromperais de colère.",
		"%d-%d contre %s. J'en ai connu d'autres, on s'en remet en travaillant.",
	],
	"nul": [
		"Match nul, %d-%d contre %s. Ni fête ni drame : ça se garde au chaud.",
		"%d-%d contre %s. Je ne sais pas si je dois sourire ou râler, alors je fais les deux.",
		"Un partage, %d-%d, contre %s. Demande aux gars ce qu'ils en pensent : leur réponse m'intéresse.",
		"%d-%d avec %s. On n'a pas perdu. On n'a pas gagné. On a du travail.",
	],
}

static func mot_apres_match(model: Dictionary, dernier: Dictionary) -> String:
	var phrases: Array = APRES_MATCH.get(str(dernier.get("issue", "")), [])
	if phrases.is_empty(): return ""
	var joues := (model.get("history", []) as Array).size() if model.get("history") is Array else 0
	return str(phrases[posmod(joues, phrases.size())]) % [dernier.pour, dernier.contre, dernier.adversaire]

## Point de crise de la série en cours (model.clubLife.clubMail.pointCrise : {mail, defaites, gabi}), {} sinon.
static func point_crise(model: Dictionary) -> Dictionary:
	var vie: Variant = model.get("clubLife")
	var courrier: Variant = vie.get("clubMail") if vie is Dictionary else null
	var p: Variant = courrier.get("pointCrise") if courrier is Dictionary else null
	return p if p is Dictionary and not str(p.get("gabi", "")).is_empty() else {}

## Grosse crise : quatre défaites de suite, ou confiance des dirigeants sous 30.
static func crise(model: Dictionary) -> bool:
	var s := serie(model)
	return (s.get("issue") == "defaite" and int(s.nombre) >= 4) or _nombre(model.get("meta", {}).get("trust"), 100.0) < 30

## Veille ou jour de finale : le prochain match porte le mot « finale » (pas les demi-finales).
static func finale(model: Dictionary) -> bool:
	var next: Variant = model.get("next")
	if not next is Dictionary: return false
	var label := (str(next.get("label", "")) + " " + str(next.get("round", "")) + " " + str(next.get("stage", ""))).to_lower()
	return label.contains("finale") and not label.contains("demi") and not label.contains("quart")
