extends RefCounted

const FeuilleMatch = preload("res://ui/feuille_match.gd")
const Amicaux = preload("res://ui/amicaux.gd")

static func kickoff_allowed(meta: Dictionary) -> bool:
	var cadence: Dictionary = meta.get("calendarCadence", {})
	return cadence.is_empty() or (bool(cadence.get("matchReady", false)) and not bool(cadence.get("resultConfirmed", false)))

## Libellé du bouton principal (décisions de Léo via le directeur, 30/11/2026) : pour une avance ordinaire, « CONTINUER » seul,
## sans flèche ni destination. Quand le prochain clic mène à un écran OBLIGATOIRE (jour de match, direct, après-match, courrier
## de match de sélection, fin de saison, décision attendue, calendrier d'une avance refusée), le libellé nomme cet écran avec
## son nom dans le jeu, en capitales et avec la flèche : « AVANT-MATCH  → ». Voir `main_navigation.continue_name`.
const LABEL := "CONTINUER"
const ARROW := "  →"

## Libellé d'un bouton : le nom de l'écran obligatoire, ou « CONTINUER » quand il n'y en a pas.
static func label_for(nom: String) -> String:
	return LABEL if nom.is_empty() else nom + ARROW

## Nom d'écran en minuscules sauf l'initiale, pour l'info-bulle (« Avant-match »).
static func tooltip_for(nom: String) -> String:
	return "" if nom.is_empty() else nom.substr(0, 1) + nom.substr(1).to_lower()

static func daily(meta: Dictionary, fixture: Variant, route: String) -> Dictionary:
	var cadence: Dictionary = meta.get("calendarCadence", {})
	var jour_match := fixture is Dictionary and kickoff_allowed(meta)
	# Match de la sélection (double poste) : sa feuille dans Sélections, puis directement l'avant-match.
	if jour_match and Amicaux.selection(fixture):
		if FeuilleMatch.incomplete(meta):
			return {"entity": {"kind": "menu", "route": "Sélections", "section": "sheet"}, "nom": "COMPOSITION", "label": label_for("COMPOSITION"), "short": "Continuer", "tooltip": FeuilleMatch.infobulle(meta)}
		return {"route": "Match", "nom": "AVANT-MATCH", "label": label_for("AVANT-MATCH"), "short": "Continuer"}
	if jour_match and FeuilleMatch.incomplete(meta):
		return {"route": "Composition", "nom": "COMPOSITION", "label": label_for("COMPOSITION"), "short": "Continuer", "tooltip": FeuilleMatch.infobulle(meta)}
	if cadence.is_empty(): return {}
	if jour_match:
		# Jour de match : la préparation, puis l'avant-match (route « Match »), où l'on lance la rencontre.
		if route == "Préparation":
			return {"route": "Match", "nom": "AVANT-MATCH", "label": label_for("AVANT-MATCH"), "short": "Continuer"}
		return {"route": "Préparation", "nom": "PRÉPARATION", "label": label_for("PRÉPARATION"), "short": "Continuer"}
	# « Doit répondre » (façon FM) : une décision de la préparation attend ; Continuer ouvre « La reprise » au lieu
	# d'avancer (reprise.cjs, meta.decisionsDue).
	var due: Array = meta.get("decisionsDue", []) if meta.get("decisionsDue") is Array else []
	if not due.is_empty():
		return {"open": "reprise", "nom": "LA REPRISE", "label": label_for("LA REPRISE"), "short": "Continuer"}
	var today := str(meta.get("calendarToday", ""))
	if today.is_empty() or not bool(cadence.get("canAdvance", false)):
		# Avance refusée par le calendrier : Continuer ouvre le calendrier du jour ; déjà dessus, il ne mène nulle part
		# et seule la pastille d'état le dit.
		var nom := "" if route == "Calendrier" else "CALENDRIER"
		return {"disabled": true, "nom": nom, "label": label_for(nom), "short": "Continuer", "state": "" if not nom.is_empty() else "Avance indisponible", "tooltip": str(cadence.get("reason", ""))}
	# « Continuer » (façon Football Manager) : le moteur avance jour après jour jusqu'au prochain événement
	# (match, rendez-vous, presse, courrier, blessure…), avant-saison comprise ; voir native/engine/continuer.cjs.
	return {"command": CONTINUE_COMMAND, "payload": {"fromDate": today}, "label": LABEL, "short": "Continuer"}

const CONTINUE_COMMAND := "advance_until_event"

## « Jour suivant » reste accessible (petit bouton du bandeau, Ctrl+J) : un seul jour, jamais un match officiel sauté.
## Jour d'amical : permis, le moteur le confie alors au staff.
static func next_day(meta: Dictionary, fixture: Variant) -> Dictionary:
	var amical := Amicaux.est(fixture) and bool(meta.get("calendarCadence", {}).get("canAdvance", false))
	# Jour de l'amical, feuille à faire par le manager (non confiée au staff) : pas joué à sa place ; Ctrl+J mène,
	# comme Continuer, à la Composition.
	if amical and fixture is Dictionary and kickoff_allowed(meta) and FeuilleMatch.incomplete(meta): return {}
	if not amical and not daily(meta, fixture, "").has("command"): return {}
	return {"command": "advance_day", "payload": {"fromDate": str(meta.get("calendarToday", ""))}, "label": "JOUR SUIVANT", "short": "Jour suivant"}

## Réglages d'arrêt de « Continuer » transmis au moteur (préférences du joueur).
static func continue_stops(preferences: Dictionary) -> Dictionary:
	var blessures := str(preferences.get("continue_injuries", "titulaires"))
	# « messages » n'est plus réglable : tout courrier qui arrive arrête l'avance (ui/regle_courrier.gd).
	var stops := {"messages": "importants", "blessures": blessures if blessures in ["titulaires", "effectif"] else "titulaires"}
	# Rythme d'avancée : « équilibré » (défaut) n'ajoute rien, le dictionnaire reste celui d'avant.
	var rythme := str(preferences.get("continue_rythme", "equilibre"))
	if rythme in ["express", "complet"]: stops["rythme"] = rythme
	return stops

## Sauvegarde complète due entre `last` et `now` (AAAA-MM-JJ) pour la fréquence des Réglages : même règle que
## `due` dans native/engine/action-journal.cjs (jour : date changée ; semaine : autre lundi ; mois : autre mois).
static func autosave_due(policy: String, last: String, now: String) -> bool:
	if last.length() != 10 or now.length() != 10: return false
	match policy:
		"jour": return now != last
		"mois": return now.substr(0, 7) != last.substr(0, 7)
	return shift_day(now, -weekday_from_monday(now)) != shift_day(last, -weekday_from_monday(last))

## Date ISO décalée de `days` jours (UTC, midi : aucun effet d'heure d'été).
static func shift_day(iso: String, days: int) -> String:
	var unix := Time.get_unix_time_from_datetime_string(iso + "T12:00:00") + days * 86400
	return Time.get_date_string_from_unix_time(unix)

## Rang du jour dans la semaine, lundi = 0.
static func weekday_from_monday(iso: String) -> int:
	var unix := Time.get_unix_time_from_datetime_string(iso + "T12:00:00")
	return (int(Time.get_datetime_dict_from_unix_time(unix).weekday) + 6) % 7
