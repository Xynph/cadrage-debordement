extends RefCounted
## Logique commune du comparateur de deux joueurs (mon effectif et marché) : réserve, valeurs, meilleur des deux,
## second choix par défaut. Consultation seulement, toutes les valeurs proviennent de la projection courante (aucun
## appel au moteur). L'écran est la page plein écran « Comparateur » (comparateur_canvas.gd, radar dans
## comparateur_radar.gd), ouverte depuis l'Effectif, la fiche joueur et la pastille « Comparer » du Recrutement ;
## l'ancienne fenêtre « Comparer deux joueurs » est supprimée (R12, 30/11/2026).
const U = preload("res://ui/management_state.gd")
const A = preload("res://ui/player_attributes.gd")
const NotesMatch = preload("res://ui/notes_match.gd")

## Repères où l’écart désigne le meilleur des deux (qualité sportive). Âge, salaire, prime et échéance ne
## sont jamais présentés comme un avantage à eux seuls.
const HIGHER_BETTER := ["rating", "potential", "condition", "seasonNote"]

## Postes proches (même famille) : repli du second choix quand mon effectif n'a personne au poste de A.
const FAMILIES := [["Pilier gauche", "Pilier droit", "Talonneur"], ["Deuxième ligne", "Troisième ligne", "Numéro 8"], ["Demi de mêlée", "Demi d’ouverture"], ["Centre", "Ailier", "Arrière"]]

static func close_position(first: String, second: String) -> bool:
	for family: Array in FAMILIES:
		if first in family and second in family: return true
	return false

static func numeric(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func delta(left: Variant, right: Variant, unit: String = "") -> String:
	if not numeric(left) or not numeric(right): return "Non comparable"
	var difference := float(right) - float(left)
	return ("+" if difference > 0 else "") + A.caption(snappedf(difference, 0.1)) + unit

static func own(player: Dictionary) -> bool:
	return bool(player.get("__own", false))

static func value(player: Dictionary, key: String, _reports: Dictionary = {}) -> Variant:
	if key in ["rating","potential"]: return load("res://ui/notation_staff.gd").tri_champ(player,key,own(player))
	if key.begins_with("attribute:"): return A.detail(player,own(player)).get(key.trim_prefix("attribute:"))
	return player.get(key)

## 0 si A est meilleur, 1 si B l’est, -1 sinon (égalité, valeur inconnue, fourchettes qui se chevauchent).
static func leader(key: String, pair: Array) -> int:
	if not (key in HIGHER_BETTER or key.begins_with("attribute:")): return -1
	if key in ["rating","potential"]:
		# Lettres montrées : meilleur seulement si sa lettre (basse) dépasse la lettre (haute) de l'autre.
		var N: Script = load("res://ui/notation_staff.gd")
		var first: Dictionary = N.lettre_champ(pair[0],key,own(pair[0]))
		var second: Dictionary = N.lettre_champ(pair[1],key,own(pair[1]))
		if int(first.bas) < 0 or int(second.bas) < 0: return -1
		if int(first.bas) > int(second.haut): return 0
		if int(second.bas) > int(first.haut): return 1
		return -1
	var left: Variant = value(pair[0],key)
	var right: Variant = value(pair[1],key)
	if not numeric(left) or not numeric(right) or float(left) == float(right): return -1
	return 0 if float(left) > float(right) else 1

## Joueur prêt à afficher : copie légère portant l’appartenance à l’effectif et la moyenne de la saison.
static func prepared(app: Control, player: Dictionary, mine: bool) -> Dictionary:
	var result := player.duplicate()
	result["__own"] = mine
	if mine:
		var average: Variant = NotesMatch.joueur(app.model, str(player.get("id", ""))).get("moyenne")
		if numeric(average): result["seasonNote"] = float(average)
	return result

## Second choix par défaut : {"id", "tier"}. tier 0 = même poste dans mon effectif, 1 = poste proche dans mon effectif,
## 2 = même poste ailleurs, 3 = poste proche ailleurs, 4 = meilleur disponible.
static func second_choice(players: Array, left: String, own_ids: Array = []) -> Dictionary:
	var position := ""
	for player: Dictionary in players:
		if str(player.id) == left: position = str(player.get("pos", ""))
	for tier in 5:
		var Staff: Script = load("res://ui/notation_staff.gd")
		var best := -INF
		var found := ""
		var found_player: Dictionary = {}
		for player: Dictionary in players:
			var id := str(player.id)
			if id == left: continue
			var mine := id in own_ids
			var pos := str(player.get("pos", ""))
			var fits := (mine if tier < 2 else true) and (pos == position if tier in [0, 2] else close_position(position, pos) if tier in [1, 3] else true)
			# Meilleure lettre de Niveau MONTRÉE (jamais la valeur cachée) ; à lettre égale, le nom.
			var rang: float = Staff.rang_tri(player, "rating", mine)
			if fits and (found.is_empty() or Staff.avant_lettre(rang, best, player, found_player)):
				best = rang
				found = id
				found_player = player
		if not found.is_empty(): return {"id": found, "tier": tier}
	return {"id": "", "tier": 4}

static func initial_ids(players: Array, chosen: String, saved: Array, own_ids: Array = []) -> Array[String]:
	var ids: Array[String] = []
	for player: Dictionary in players: ids.append(str(player.id))
	var left := chosen if chosen in ids else str(saved[0]) if saved.size() > 0 and str(saved[0]) in ids else ids[0] if not ids.is_empty() else ""
	var right := str(saved[1]) if saved.size() > 1 and str(saved[0]) == left and str(saved[1]) in ids and str(saved[1]) != left else ""
	if right.is_empty(): right = str(second_choice(players, left, own_ids).id)
	return [left, right]

## Mention affichée quand B n'est pas au même poste que A (choix par défaut seulement), sinon vide.
static func default_note(players: Array, left: String, right: String, own_ids: Array = []) -> String:
	var choice := second_choice(players, left, own_ids)
	if str(choice.id) != right: return ""
	match int(choice.tier):
		1: return "Aucun autre joueur de ton effectif à ce poste : B est un poste proche."
		2: return "Aucun autre joueur de ton effectif à ce poste : B vient du marché."
		3: return "Aucun joueur à ce poste : B est un poste proche."
		4: return "Aucun joueur à ce poste ni à un poste proche : B est le meilleur disponible."
	return ""

static func candidates(players: Array, query: String, position: String, chosen: Array) -> Array:
	var term := U.fold(query).strip_edges()
	return players.filter(func(player: Dictionary):
		if str(player.id) in chosen: return true
		return (position.is_empty() or player.get("pos") == position) and (term.is_empty() or U.fold(str(player.get("name", "")) + " " + str(player.get("pos", ""))).contains(term)))

## Réserve : joueurs de mon effectif d’abord, puis marché (sans doublon).
static func pool(model: Dictionary) -> Array:
	var result: Array = []
	var seen: Dictionary = {}
	for source in ["squad", "market"]:
		for player: Dictionary in model.get(source, []):
			var id := str(player.get("id", ""))
			if id.is_empty() or seen.has(id): continue
			seen[id] = true
			result.append(player)
	return result
