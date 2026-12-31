extends RefCounted
## « Ta semaine, vue par Gabi » : la synthèse que Gabi commente au Bureau, debout dans sa zone (option C,
## choisie par Léo le 13/11/2026). Quatre lignes, dans sa voix : prochain match, forme du groupe, l'alerte
## la plus importante, et un conseil avec une action (« Suivre le conseil »).
## Tout vient du modèle projeté par le moteur (ce que le manager voit) : jamais d'information cachée.
## Déterministe : mêmes données, même synthèse.

const Avis = preload("res://guide/gabi_avis.gd")
const P = preload("res://ui/immersive08/projection.gd")
const G = preload("res://ui/game_skin.gd")

const OR := "or"
const MENTHE := "menthe"
const AMBRE := "ambre"
const ROUGE := "rouge"
const JOURS := ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]

## {lignes: [{cle, libelle, icone, couleur, texte}], conseil: {texte, categorie, ton, action}}.
static func synthese(model: Dictionary) -> Dictionary:
	if not model.get("club") is Dictionary: return {}
	var fixture := prochain_match(model)
	var jours := jours_avant(model, fixture)
	var lignes: Array = [_ligne_match(model, fixture, jours), _ligne_groupe(model, fixture), _ligne_alerte(model, fixture, jours)]
	return {"lignes": lignes, "conseil": conseil(model, fixture, jours)}

static func _nombre(value: Variant, defaut: float = 0.0) -> float:
	return float(value) if (value is int or value is float) and is_finite(float(value)) else defaut

## Prochaine rencontre du club : la feuille du jour, sinon la première rencontre non jouée du calendrier.
static func prochain_match(model: Dictionary) -> Dictionary:
	if model.get("next") is Dictionary and not (model.next as Dictionary).is_empty(): return model.next
	var own: Variant = model.get("club", {}).get("id")
	var week := int(_nombre(model.get("meta", {}).get("week"), 0))
	var best := {}
	for fixture: Variant in model.get("calendar", []) if model.get("calendar") is Array else []:
		if not fixture is Dictionary or fixture.get("played", false): continue
		if fixture.get("home", {}).get("id") != own and fixture.get("away", {}).get("id") != own: continue
		if int(_nombre(fixture.get("week"), 0)) < week: continue
		if best.is_empty() or int(_nombre(fixture.get("week"), 0)) < int(_nombre(best.get("week"), 0)): best = fixture
	return best

static func _unix(date: String) -> float:
	if date.length() < 10: return -1.0
	var day := date.substr(0, 10)
	var parts := day.split("-")
	if parts.size() != 3 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int(): return -1.0
	return float(Time.get_unix_time_from_datetime_string(day + "T12:00:00"))

## Jours entre aujourd'hui (calendrier du jeu) et la rencontre ; -1 si inconnu.
static func jours_avant(model: Dictionary, fixture: Dictionary) -> int:
	var meta: Dictionary = model.get("meta", {}) if model.get("meta") is Dictionary else {}
	var today := str(meta.get("calendarToday", model.get("calendarPlanning", {}).get("today", "") if model.get("calendarPlanning") is Dictionary else ""))
	var a := _unix(today)
	var b := _unix(str(fixture.get("date", "")))
	if a < 0 or b < 0: return -1
	return maxi(0, roundi((b - a) / 86400.0))

static func _adversaire(model: Dictionary, fixture: Dictionary) -> String:
	var own: Variant = model.get("club", {}).get("id")
	var home: Dictionary = fixture.get("home", {}) if fixture.get("home") is Dictionary else {}
	var away: Dictionary = fixture.get("away", {}) if fixture.get("away") is Dictionary else {}
	if home.get("id") == own: return G.club_name(away)
	if away.get("id") == own: return G.club_name(home)
	return ""

static func _jour(fixture: Dictionary) -> String:
	var unix := _unix(str(fixture.get("date", "")))
	if unix < 0: return ""
	var dict := Time.get_datetime_dict_from_unix_time(int(unix))
	return "%s %02d/%02d" % [JOURS[int(dict.weekday)], int(dict.day), int(dict.month)]

static func _ligne_match(model: Dictionary, fixture: Dictionary, jours: int) -> Dictionary:
	var ligne := {"cle": "match", "libelle": "PROCHAIN MATCH", "icone": "calendar", "couleur": OR}
	var adversaire := _adversaire(model, fixture)
	if fixture.is_empty() or adversaire.is_empty():
		ligne.texte = "Rien au calendrier pour l'instant. Profites-en pour régler les dossiers qui traînent."
		return ligne
	var lieu: String = {"home": "à la maison", "away": "chez eux", "neutral": "sur terrain neutre"}.get(P.fixture_location_kind(fixture, model.club.get("id")), "")
	var quand := _jour(fixture)
	var qui := adversaire + (" " + lieu if not lieu.is_empty() else "")
	if jours == 0: ligne.texte = "C'est aujourd'hui : %s. Vérifie la feuille, et laisse-les respirer." % qui
	elif jours == 1: ligne.texte = "Demain, %s. Séance légère, et tout le monde au lit tôt." % qui
	elif jours > 1 and jours <= 7: ligne.texte = "%s, %s : dans %d jours. Cette semaine compte." % [quand.capitalize(), qui, jours]
	elif jours > 7: ligne.texte = "%s, %s : dans %d jours. On a le temps de bien construire." % [quand.capitalize(), qui, jours]
	else: ligne.texte = "Prochain rendez-vous : %s." % qui
	return ligne

## Titulaires de la feuille sous le seuil de condition : la même source que l'alerte (Avis.fatigue_donnees),
## pour que la ligne « groupe » ne dise jamais « rien d'inquiétant » à côté d'une alerte fatigue.
static func _titulaires_fatigues(model: Dictionary, fixture: Dictionary) -> int:
	if fixture.is_empty(): return 0
	var donnees := Avis.fatigue_donnees(model)
	if donnees.is_empty(): return 0
	return int(_nombre(donnees.get("count"), (donnees.get("starters", []) as Array).size()))

static func _ligne_groupe(model: Dictionary, fixture: Dictionary = {}) -> Dictionary:
	var ligne := {"cle": "groupe", "libelle": "LE GROUPE", "icone": "people", "couleur": MENTHE}
	var groupe := P.group(model)
	var dispo := int(_nombre(groupe.get("available"), 0))
	var blesses := int(_nombre(groupe.get("injured"), 0))
	var condition := int(_nombre(groupe.get("condition"), 0))
	var moral := int(_nombre(model.get("meta", {}).get("morale"), -1))
	var faits := "%d disponibles, %d blessé%s, %d %% de condition" % [dispo, blesses, "s" if blesses > 1 else "", condition]
	if moral >= 0: faits += ", moral à %d" % moral
	var avis := "Rien d'inquiétant."
	var fatigues := _titulaires_fatigues(model, fixture)
	var seuil := int(_nombre(Avis.fatigue_donnees(model).get("threshold"), 70)) if fatigues > 0 else 70
	if condition < 80: avis = "Ça tire dans les jambes : allège."; ligne.couleur = AMBRE
	elif fatigues > 0: avis = "Mais %d titulaire%s de la feuille sous %d %% : %s." % [fatigues, "s" if fatigues > 1 else "", seuil, "à ménager" if Avis.a_garder(model).is_empty() else "à surveiller"]; ligne.couleur = AMBRE
	elif moral >= 0 and moral < 50: avis = "Le moral est bas : un mot à chacun."; ligne.couleur = AMBRE
	elif blesses >= 3: avis = "L'infirmerie se remplit."; ligne.couleur = AMBRE
	elif condition >= 90 and (moral < 0 or moral >= 70): avis = "Le groupe est frais."
	ligne.texte = faits + ". " + avis
	return ligne

static func _expirants(model: Dictionary) -> int:
	var season := int(_nombre(model.get("meta", {}).get("season"), 1))
	var count := 0
	for person: Variant in Avis.squad(model):
		if person is Dictionary and person.get("contractEnd") != null and int(_nombre(person.contractEnd, 99)) <= season: count += 1
	return count

static func _fatigues(model: Dictionary) -> int:
	var count := 0
	for person: Variant in Avis.squad(model):
		if person is Dictionary and not Avis.blesse(person) and Avis.condition(person) < 75: count += 1
	return count

static func _feuille_a_faire(model: Dictionary, jours: int) -> bool:
	var selection: Variant = model.get("selection")
	return selection is Dictionary and not selection.get("valid", false) and jours >= 0 and jours <= 2

## L'alerte la plus importante, dans l'ordre : argent, résultats, confiance, infirmerie, feuille, contrats, fatigue.
static func _ligne_alerte(model: Dictionary, fixture: Dictionary, jours: int) -> Dictionary:
	var ligne := {"cle": "alerte", "libelle": "L'ALERTE", "icone": "warning", "couleur": ROUGE}
	var cash := _nombre(model.get("finance", {}).get("cash") if model.get("finance") is Dictionary else null, _nombre(model.get("club", {}).get("cash"), 0.0))
	var serie := Avis.serie(model)
	var trust := _nombre(model.get("meta", {}).get("trust"), 100.0)
	var blesses := int(_nombre(P.group(model).get("injured"), 0))
	if cash < 0:
		ligne.texte = "On est dans le rouge : %s de trésorerie. Plus un euro sans regarder les comptes." % G.euros(cash)
	elif not Avis.point_crise(model).is_empty():
		ligne.texte = str(Avis.point_crise(model).gabi)
	elif serie.get("issue") == "defaite" and int(serie.nombre) >= 3:
		ligne.texte = "%d défaites d'affilée. Il faut couper la série, même avec un match moche." % int(serie.nombre)
	elif trust < 45:
		ligne.texte = "La confiance du conseil est à %d sur 100. Ne promets rien, montre-leur un groupe qui se bat." % int(trust)
	elif blesses >= 3:
		ligne.texte = "%d blessés. Ne tire pas sur ceux qui restent." % blesses
		ligne.couleur = AMBRE
	elif _feuille_a_faire(model, jours) and not fixture.is_empty():
		ligne.texte = "La feuille de match n'est pas complète."
		ligne.couleur = AMBRE
	elif not fixture.is_empty() and not Avis.fatigue_donnees(model).is_empty():
		var titulaires := int(_nombre(Avis.fatigue_donnees(model).get("count"), 0))
		var suite: String = "Il faut %s faire souffler." % ("le" if titulaires == 1 else "les")
		if not Avis.a_garder(model).is_empty(): suite = "Gros match : on en parle."
		ligne.texte = "%d titulaire%s de la feuille sous 70 %% de condition. %s" % [titulaires, "s" if titulaires > 1 else "", suite]
		ligne.couleur = AMBRE
	elif _expirants(model) >= 5:
		ligne.texte = "%d contrats s'arrêtent en fin de saison. Il faudra trancher avant l'hiver." % _expirants(model)
		ligne.couleur = AMBRE
	elif _fatigues(model) >= 3:
		ligne.texte = "%d joueurs sous 75 %% de condition." % _fatigues(model)
		ligne.couleur = AMBRE
	else:
		ligne.texte = "Rien qui brûle cette semaine. C'est rare, savoure."
		ligne.couleur = MENTHE
	return ligne

static func _ecran(route: String, texte: String, categorie: String, ton: String, detail: String) -> Dictionary:
	return {"texte": texte, "categorie": categorie, "ton": ton, "action": {"type": "ecran", "route": route, "libelle": "Suivre le conseil", "detail": detail}}

## Loin du match (plus de trois jours), Gabi ne rabâche pas la même chose : les sujets du moment tournent d'un jour à
## l'autre, et la phrase d'un sujet change quand il revient.
static func _sujets(model: Dictionary, fixture: Dictionary) -> Array:
	var sujets: Array = []
	var urgent := _besoin_urgent(model)
	if not urgent.is_empty(): sujets.append([urgent, []])
	if _expirants(model) >= 5: sujets.append([_ecran("Effectif", "", "consigne", Avis.NEUTRE, "Ouvrir l'effectif"), PROLONGER])
	var meilleur := {}
	var note := 7.0
	for person: Variant in Avis.squad(model):
		if not person is Dictionary or Avis.blesse(person): continue
		var f: Variant = Avis.forme(model, str(person.get("id", "")))
		if f != null and float(f) >= note: note = float(f); meilleur = person
	if not meilleur.is_empty():
		var nom := Avis._nom(meilleur)
		sujets.append([_ecran("Effectif", "", "bonne_nouvelle", Avis.POSITIF, "Ouvrir l'effectif"), [
			"%s est en pleine bourre. Un mot de ta part, et il tiendra peut-être la cadence." % nom,
			"Laisse %s tranquille à l'entraînement : quand un gars joue comme ça, on ne lui explique rien." % nom,
			"%s porte l'équipe en ce moment. Prévois qui prend le relais quand il soufflera." % nom,
			"Mets un jeune à côté de %s cette semaine. En forme comme il est, il donnera envie." % nom,
		]])
	var adversaire := _adversaire(model, fixture)
	if not adversaire.is_empty():
		sujets.append([_ecran("Préparation", "", "consigne", Avis.POSITIF, "Ouvrir la préparation"), [
			"Contre %s, procède dans l'ordre : l'effectif, la composition, puis le plan de jeu." % adversaire,
			"Regarde jouer %s avant de décider quoi que ce soit : on travaillera ce qui les gêne." % adversaire,
			"Choisis un seul axe contre %s cette semaine, et qu'ils le répètent jusqu'à l'ennui." % adversaire,
			"Face à %s, commence par ta charnière : le reste du plan en dépend." % adversaire,
			"Prévois deux débuts de match contre %s : un s'ils nous attendent, un s'ils nous sautent dessus." % adversaire,
			"Contre %s, trouve ce qu'ils détestent défendre. Une fois qu'on le sait, la semaine est simple." % adversaire,
			"Contre %s, pense à la dernière demi-heure en faisant ton banc." % adversaire,
		]])
	var dernier := Avis.dernier_resultat(model)
	if not dernier.is_empty():
		var score := [int(dernier.pour), int(dernier.contre), str(dernier.adversaire)]
		sujets.append([_ecran("Entraînement", "", "consigne", Avis.NEUTRE, "Ouvrir l'entraînement"), [
			_defense(score[1], score[2]),
			_attaque(score[0], score[2]),
			"Reprends une seule action du match contre %s, et fais-la rejouer jusqu'à ce qu'elle soit belle." % score[2],
			"Le %d-%d contre %s est encore dans les têtes. Sers-t'en à l'entraînement, puis on tourne la page." % score,
		]])
	sujets.append([_ecran("Formation", "", "consigne", Avis.NEUTRE, "Ouvrir la formation"), [
		"Va voir les jeunes cette semaine : il y en a peut-être un qui mérite qu'on le regarde.",
		"Passe au centre un soir. Les gamins jouent autrement quand le patron est au bord.",
		"Fais monter un jeune à l'entraînement des grands. Juste pour voir ses yeux.",
		"Demande au centre qui travaille le plus, pas qui court le plus vite.",
		"Un poste où on est courts ? Regarde au centre avant de regarder le marché.",
		"Invite un espoir à la séance vidéo. Il ne dira rien, et il retiendra tout.",
		"Les jeunes jouent aussi cette semaine. Demande le résultat, ils sauront que tu l'as demandé.",
	]])
	return sujets

static func _defense(encaisses: int, adversaire: String) -> String:
	if encaisses >= 25: return "On a pris %d points contre %s. Une séance de défense, sans discours." % [encaisses, adversaire]
	if encaisses <= 12: return "%s n'a presque rien marqué contre nous (%d). Garde cette séance de défense dans la semaine." % [adversaire, encaisses]
	return "Revois la défense du match contre %s : ce qui a tenu, ce qui a cédé, et on travaille le reste." % adversaire

static func _attaque(marques: int, adversaire: String) -> String:
	if marques <= 15: return "On a trop peu marqué contre %s (%d). Travaille la dernière passe." % [adversaire, marques]
	return "%d points marqués contre %s : refais-leur jouer ces lancements, ils y croient." % [marques, adversaire]

const PROLONGER := [
	"Commence par prolonger ceux qui portent le maillot, pas ceux qui portent les beaux discours.",
	"Appelle un joueur en fin de contrat cette semaine. Un seul, mais le bon.",
	"Les contrats qui finissent, règle-les avant que d'autres clubs ne s'en mêlent.",
	"Demande-toi qui tu regretterais le plus, et commence ta tournée des contrats par lui.",
	"Une prolongation signée tôt coûte moins cher qu'une prolongation signée tard.",
	"Regarde les fins de contrat poste par poste : il y en a un où tu ne peux pas te le permettre.",
	"Un joueur rassuré sur son avenir joue mieux. Pense à ceux qui finissent leur contrat.",
	"Fais le tri dans les fins de contrat : qui reste, qui part, et dis-le-leur.",
]

## Sujet du jour, puis sa phrase : la phrase avance quand le sujet revient (rang divisé par le nombre de sujets).
static func _sujet_du_jour(model: Dictionary, fixture: Dictionary) -> Dictionary:
	var sujets := _sujets(model, fixture)
	var rang := Avis._rang(model)
	var choix: Array = sujets[posmod(rang, sujets.size())]
	var conseil_: Dictionary = (choix[0] as Dictionary).duplicate(true)
	var phrases: Array = choix[1]
	if not phrases.is_empty(): conseil_.texte = str(phrases[posmod(int(floorf(float(rang) / sujets.size())), phrases.size())])
	return conseil_

static func _besoin_urgent(model: Dictionary) -> Dictionary:
	var data: Dictionary = model.get("decisions", {}).get("recruitment", {}) if model.get("decisions") is Dictionary and model.decisions.get("recruitment") is Dictionary else {}
	var urgent: Array = (data.get("needs", []) if data.get("needs") is Array else []).filter(func(need: Variant) -> bool: return need is Dictionary and need.get("need", false))
	if urgent.is_empty() or int(_nombre(data.get("places"), 0)) <= 0: return {}
	return _ecran("Recrutement", Avis._variante(model, [
		"Le vrai trou, c'est au poste de %s. Ouvre le recrutement, et dis-moi qui tu regardes.",
		"Au poste de %s, on tient avec des bouts de ficelle. Cherche quelqu'un.",
		"Il nous faut un joueur au poste de %s. Regarde les noms, je te dirai lesquels je connais.",
		"S'il faut choisir, je commencerais par le poste de %s. Une blessure là, et on bricole.",
	]) % str(urgent[0].get("pos", "?")).to_lower(), "mise_en_garde", Avis.NEUTRE, "Ouvrir le recrutement")

## Le conseil de la semaine, toujours avec une action : un changement de composition le jour du match,
## sinon l'écran où agir (finances, composition, recrutement, effectif, entraînement, préparation).
static func conseil(model: Dictionary, fixture: Dictionary, jours: int) -> Dictionary:
	# Titulaires de la feuille sous 70 % de condition : le conseil le plus actionnable, avec « Suivre le conseil ».
	# L'argent passe d'abord (comme l'alerte de la semaine) : trésorerie négative, on regarde les comptes.
	var fatigue := Avis.fatigue(model)
	var cash_fatigue := _nombre(model.get("finance", {}).get("cash") if model.get("finance") is Dictionary else null, 0.0)
	# Loin du match, les sujets tournent, sauf si des titulaires épuisés ont un remplaçant frais : cette alerte ne vit qu'un jour
	# ou deux après un match, la faire tourner avec le reste revenait à ne pas la dire (Gabi parlait contrats, onze joueurs à plat).
	if cash_fatigue >= 0 and not fixture.is_empty() and jours > 3 and fatigue.get("action", {}).is_empty():
		return _sujet_du_jour(model, fixture)
	if cash_fatigue >= 0 and not fixture.is_empty() and fatigue.get("garder", false):
		return _ecran("Composition", str(fatigue.texte), "consigne", Avis.NEUTRE, "Ouvrir la composition")
	if cash_fatigue >= 0 and not fixture.is_empty() and not fatigue.is_empty():
		return fatigue.merged({"texte": Avis.fatigue_courte(model, fatigue)}, true) if not fatigue.get("action", {}).is_empty() else fatigue
	var du_jour := Avis.conseil_jour_de_match(model)
	if not du_jour.is_empty(): return du_jour
	var cash := _nombre(model.get("finance", {}).get("cash") if model.get("finance") is Dictionary else null, 0.0)
	if cash < 0:
		return _ecran("Finances", Avis._variante(model, [
			"Va voir les comptes avant de signer qui que ce soit : on redresse, puis on repeint.",
			"La trésorerie est dans le rouge. Regarde les comptes avant tout le reste.",
			"On doit de l'argent : ouvre les finances et cherche ce qui peut attendre.",
			"Tant que la caisse est vide, le meilleur recrutement est celui qu'on ne fait pas. Regarde les comptes.",
		]), "mise_en_garde", Avis.NEGATIF, "Ouvrir les finances")
	if _feuille_a_faire(model, jours) and not fixture.is_empty():
		return _ecran("Composition", Avis._variante(model, [
			"Fais ta feuille de match, je regarderai derrière toi : quatre yeux valent mieux que deux.",
			"La feuille n'est pas prête, et le match approche. On s'y met ?",
			"Il manque des noms sur la feuille. Commence par la première ligne, c'est là qu'on est le plus vite coincé.",
			"Remplis ta feuille aujourd'hui, les gars aiment savoir.",
		]), "consigne", Avis.NEUTRE, "Ouvrir la composition")
	var urgent := _besoin_urgent(model)
	if not urgent.is_empty(): return urgent
	var lourds := 0
	for person: Variant in Avis.squad(model):
		if person is Dictionary and not Avis.blesse(person) and _nombre(person.get("physicalLoad")) >= 70: lourds += 1
	if lourds >= 3 or _fatigues(model) >= 3:
		return _ecran("Entraînement", Avis._variante(model, [
			"Allège l'entraînement cette semaine : un pilier cuit ne pousse plus.",
			"Les jambes sont lourdes : moins de contacts, plus de sommeil.",
			"Coupe une séance. On ne gagne rien à les user avant le match.",
			"Mets les plus fatigués au vélo et travaille avec les autres.",
			"Ils tirent la langue. Une séance courte, et du sommeil.",
		]), "mise_en_garde", Avis.NEUTRE, "Ouvrir l'entraînement")
	if _expirants(model) >= 5 and (fixture.is_empty() or posmod(Avis._rang(model), 4) == 0):
		return _ecran("Effectif", str(PROLONGER[posmod(int(floorf(Avis._rang(model) / 4.0)), PROLONGER.size())]), "consigne", Avis.NEUTRE, "Ouvrir l'effectif")
	if fixture.is_empty():
		return _ecran("Club", Avis._variante(model, [
			"Pas de match en vue : passe voir le club, les installations et le staff.",
			"Rien au calendrier. Un tour du club, et tu verras ce qui a besoin de toi.",
			"Semaine sans match : c'est le moment de parler de l'avenir avec le staff.",
			"Pas de match à préparer. Regarde où le club peut grandir.",
		]), "consigne", Avis.NEUTRE, "Ouvrir le club")
	return _ecran("Préparation", Avis._variante(model, [
		"Prépare le prochain match dans l'ordre : l'effectif, la composition, puis le plan de jeu.",
		"Le match approche. Vérifie ton plan de jeu, et tiens-t'y.",
		"Dernière ligne droite : ne rajoute rien, enlève ce qui n'est pas clair.",
		"Regarde une dernière fois ce que font les autres sur leurs touches.",
		"On y est presque. Choisis tes premiers lancements, ceux des dix premières minutes.",
		"Demande-toi ce que tu diras à la mi-temps si on est menés. Après, tu dormiras mieux.",
		"Le plan est là, les gars le connaissent. Reste à choisir qui finira le match.",
		"Un œil sur la météo, un œil sur le banc, et on est prêts.",
	]), "consigne", Avis.POSITIF, "Ouvrir la préparation")

