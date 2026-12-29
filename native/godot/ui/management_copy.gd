extends RefCounted
const Accord = preload("res://ui/accord.gd")
# Only known, authored projection clauses are adapted here. Callers identify the
# domain and field explicitly; player names, quotations, errors and drafts never
# pass through a general text filter. Career data and provenance stay untouched.
const CLAUSES = {
	"support": {
		"Arbitrages fictifs du jeu. ": "",
		"Le suivi médical générique ne représente ni une commotion, ni un protocole HIA, ni un avis de santé.": "Les commotions et les protocoles HIA ne sont pas couverts par ce suivi.",
		"Commotions : protocole HIA de la fédération internationale, repos de 12 jours au moins décidé par le médecin, sans arbitrage du staff.": "Commotions : protocole HIA de la fédération internationale, 12 jours de repos au moins, décision du médecin.",
		" Les budgets sont fictifs.": ""
	},
	"academy": {
		"Recrutement au centre à partir de16 ans dans cette simulation.": "Recrutement au centre à partir de 16 ans.",
		"44 centres fictifs simulés ; compétitions juniors indépendantes, sans homologation officielle.": "44 centres de formation et leurs compétitions juniors. Les autorisations nécessaires restent à vérifier."
	},
	"relationships": {
		"Relations, traits et réactions simulés. ": "",
		" (+1,8 point au maximum)": ""
	},
	"strategy": {
		" Montants de jeu fictifs.": "",
		"Le score d’organisation suit les projets et missions. Seul le bilan moteur modifie la confiance du président ; ces projets ne donnent pas de bonus de match.": "L’organisation du club évolue avec les projets et les missions. La confiance du président dépend du bilan ; ces projets n’améliorent pas directement les performances en match.",
		"Prévisions fictives : aucune recette de billetterie supplémentaire encaissée. Les matchs conservent leur recette moteur unique.": "Prévisions de fréquentation : aucune recette de billetterie supplémentaire n’est comptabilisée. La recette de chaque match reste enregistrée une seule fois."
	},
	"playbook": {
		"Ces compromis de simulation ne garantissent aucun résultat.": "Ces choix ne garantissent aucun résultat."
	},
	"scouting": {
		"Agents libres majeurs issus des centres ou du bassin abstrait des petits clubs.": "Agents libres majeurs issus des centres de formation ou des petits clubs.",
		"Mission existante : 5 000 € fictifs, deux journées de travail, tous agents libres répondant aux critères.": "Mission : 5 000 €, deux journées de travail, tous les agents libres répondant aux critères.",
		"Bassin des petits clubs (simulation abstraite)": "Petits clubs"
	},
	"performance": {
		"essais et tirs de pénalité attribués par les scènes du moteur.": "essais et tirs de pénalité issus des actions enregistrées.",
		"Statistiques collectives du moteur ; les données absentes restent inconnues.": "",
		"Les écarts ne prouvent pas une cause. ": "",
		"Aucun historique individuel par match n’est déduit.": ""
	},
	"youth": {
		"Repère de simulation à 18 ans, pas une homologation de compétition.": "Repère de parcours : 18 ans."
	},
	"competition": {
		"Calendrier fictif personnalisé.": "Calendrier personnalisé.",
		"14 clubs aller-retour : carrière fictive jouable avec les phases finales historiques.": "14 clubs aller-retour : une carrière peut être lancée avec les phases finales prévues."
	},
	"interclub": {
		"Garde de jeu fictive : 28 professionnels après départ": "Effectif minimum après un départ : 28 professionnels",
		"Accord de libération anticipée fictif.": "Accord de libération anticipée.",
		"Offres fictives recalculées à la clôture : salaire, indemnité, besoin public et identifiant départagent les clubs.": "Les offres sont réexaminées à la clôture selon le salaire, l’indemnité et les besoins des clubs."
	}
}

static func notice(domain: String, source: Variant) -> String:
	var text := "" if source == null else str(source)
	for clause: String in CLAUSES.get(domain, {}): text = text.replace(clause, CLAUSES[domain][clause])
	return text.strip_edges()

# Les nouvelles sont enregistrées sous leur forme d'origine. Reconnaître
# uniquement les formulations du moteur pour préserver les noms et citations.
static var _legacy_competition: RegEx
static var _legacy_direct: RegEx
static var _legacy_jeunes: RegEx
static var _legacy_academy: RegEx
static var _legacy_injury: RegEx

const REUNION_GROUPE := {
	"rassembler": "Vestiaire : rassembler · Moral ▲ · Cohésion ▲▲",
	"exiger": "Vestiaire : exiger · Moral ▼ · Cohésion ▲▲",
	"apaiser": "Vestiaire : apaiser · Moral ▲▲ · Cohésion ▲",
}

static func news_at(model: Dictionary, index: int, contracts_link: String, straight_apostrophe: bool = true, label_agreement: bool = false) -> String:
	var messages: Array = model.get("messages", [])
	var source := str(messages[index])
	var parts: Array = model.get("messageParts", {}).get(str(index), [])
	var template := source
	# Les noms du pack sont intercalés entre les morceaux du gabarit après l'accord.
	var separator := "\u001f"
	if not parts.is_empty():
		var clauses := PackedStringArray()
		for i in range(0, parts.size(), 2):
			clauses.append(str(parts[i]))
		template = separator.join(clauses)
	var text := news(template).replace("l’onglet Contrats", contracts_link)
	if straight_apostrophe: text = text.replace("l'onglet Contrats", contracts_link)
	if label_agreement: text = Accord.texte(text)
	if parts.is_empty(): return text
	var adjusted := text.split(separator)
	if adjusted.size() * 2 - 1 != parts.size(): return source
	var result: String = adjusted[0]
	for i in range(1, adjusted.size()):
		result += str(parts[i * 2 - 1]) + adjusted[i]
	return result

static func news(source: String) -> String:
	# Réunion du groupe (dist/v39.js) : le manager lit des tendances, pas les chiffres du moteur. Affichage seul, la
	# sauvegarde garde son texte.
	if source.begins_with("Vestiaire : "):
		for choix: String in REUNION_GROUPE:
			if source.begins_with("Vestiaire : " + choix + " · moral "): return REUNION_GROUPE[choix]
	# Le texte brut de cette annonce sert à calculer son identifiant de courrier.
	# Ancien courrier de rachat : « d’un association » devient « d’une association » (le nom de la division promise n’est pas comparé).
	var rachat_association := " à un mécène."
	if source.contains(" change de mains : un investisseur reprend le club et promet de l’amener en ") and source.ends_with("d’un association" + rachat_association):
		return source.trim_suffix("d’un association" + rachat_association) + "d’une association" + rachat_association
	if _legacy_competition == null:
		var space := "[ \\x{00A0}\\x{202F}]"
		var amount := "[0-9]+(?:" + space + "[0-9]{3})*" + space + "€"
		_legacy_competition = RegEx.new()
		_legacy_competition.compile("^.+ rejoint .+ après concurrence entre ([0-9]+ club\\(s\\)), pour " + amount + "(?: \\(accord fictif\\))?\\.$")
		_legacy_direct = RegEx.new()
		_legacy_direct.compile("^.+ rejoint .+ depuis .+ : accord fictif de " + amount + ", fin de contrat (?:S[1-9][0-9]*|[0-9]{4}-[0-9]{4})\\.$")
		_legacy_jeunes = RegEx.new()
		_legacy_jeunes.compile("^(Génération (?:S?[0-9]+|[0-9]{4}-[0-9]{4}) : )([0-9]+) jeune\\(s\\) rejoignent les ([^ ,.]+)(?:, ([0-9]+) quittent le centre)?\\.$")
		_legacy_academy = RegEx.new()
		var academy_prefix := "^(?:Le centre accueille |Le responsable de la formation a retenu )"
		var academy_count := "(([0-9]+) (nouveau\\(x\\) )?jeune\\(s\\))"
		var academy_suffix := "(?:\\. Le centre compte désormais [0-9]+ jeunes : [0-9]+ (?:[^ .]+ et [0-9]+ [^ .]+)| de la nouvelle génération)\\.$"
		_legacy_academy.compile(academy_prefix + academy_count + academy_suffix)
		var injury_prefix := "(?: s’est blessé à l’entraînement : indisponible | (?:est blessé après la rencontre|se blesse en début de saison, encore court physiquement) : )"
		_legacy_injury = RegEx.new()
		_legacy_injury.compile("^.+" + injury_prefix + "([0-9]+ semaine\\(s\\))(?: d’indisponibilité)?\\.$")
	# Courrier historique de fin de saison : « N contrat(s) expire(nt) » devient un accord correct.
	var legacy_expiry := " contrat(s) expire(nt) "
	var at_expiry := source.find(legacy_expiry)
	if at_expiry > 0 and source.substr(0, at_expiry).is_valid_int():
		var count := source.substr(0, at_expiry).to_int()
		return source.substr(0, at_expiry) + (" contrat expire " if count == 1 else " contrats expirent ") + source.substr(at_expiry + legacy_expiry.length())
	var competition := _legacy_competition.search(source)
	if competition != null:
		var text := _agree_count(source, competition)
		return text.trim_suffix(" (accord fictif).") + "." if text.ends_with(" (accord fictif).") else text
	if _legacy_direct.search(source) != null:
		var marker := " : accord fictif de "
		var at := source.rfind(marker)
		return source.left(at) + " : accord de " + source.substr(at + marker.length())
	var jeunes := _legacy_jeunes.search(source)
	if jeunes != null:
		var kept := jeunes.get_string(2)
		var released := jeunes.get_string(4)
		var groupe := jeunes.get_string(3)
		var text := jeunes.get_string(1) + kept + (" jeune rejoint les " if kept.to_int() < 2 else " jeunes rejoignent les ") + groupe
		if not released.is_empty():
			text += ", " + released + (" quitte le centre" if released.to_int() < 2 else " quittent le centre")
		return text + "."
	var academy := _legacy_academy.search(source)
	if academy != null:
		var text := _agree_count(source, academy)
		if not academy.get_string(3).is_empty():
			text = text.replace("nouveau(x)", "nouveaux" if academy.get_string(2).to_int() > 1 else "nouveau")
		# Après l'annonce des nouveaux Espoirs, « accueille 45 jeunes » ne se lit plus comme un second total.
		if text.begins_with("Le centre accueille ") and text.contains(". Le centre compte désormais "):
			text = text.replace(". Le centre compte désormais ", " de plus. Il compte désormais ")
		return text
	var injury := _legacy_injury.search(source)
	if injury != null:
		return _agree_count(source, injury)
	return source

static func _agree_count(source: String, clause: RegExMatch) -> String:
	return source.left(clause.get_start(1)) + Accord.texte(clause.get_string(1)) + source.substr(clause.get_end(1))
