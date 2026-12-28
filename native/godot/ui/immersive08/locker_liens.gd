extends RefCounted
## Vestiaire › Entretiens et duos, « La carte des liens » (choix C de Léo, 07/12/2026, maquette
## captures/audit-esthetique-20261207/maquettes/vestiaire-entretiens/C.png).
## À gauche « À voir » (décision de la semaine dépliée, joueurs qui demandent à te voir, tensions) et les engagements ;
## au centre le groupe en réseau (liens suivis et rivalités du moteur : vert complices, pointillé neutre, rouge tension ;
## halo doré = à voir, étoile = relais) ; à droite le joueur choisi (satisfaction, condition, minutes, promesse, Discuter)
## et le duo choisi (lien, trois actions). Un clic sur un visage choisit le joueur, un clic sur un lien choisit le duo.
## Affichage seul : toutes les décisions passent par les commandes existantes du moteur (aucune donnée inventée ;
## pas de lien « neutre » entre deux joueurs que le moteur ne suit pas).
const SemaineDate = preload("res://ui/semaine_date.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const V = preload("res://ui/relationships_visuals.gd")
const Link = preload("res://ui/entity_link.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Copy = preload("res://ui/management_copy.gd")
const Fenetre = preload("res://ui/strategy_visuals.gd")
const Ferme = preload("res://ui/ferme.gd")

const ZONE := Rect2(0, 439, 2248, 805)
const CHOIX := {"ecouter": "L'écouter", "cadrer": "Rappeler les exigences", "responsabiliser": "Lui donner un rôle"}
## Raisons « à voir » → [mot, couleur, icône].
const RAISONS := {
	"tension": ["Moral", Pastilles.ROUGE, "heart"], "fatigue": ["Fatigue", Pastilles.ORANGE, "heart"], "revelation": ["Temps de jeu", Pastilles.BLEU, "clock"],
	"contrat": ["Contrat", Charte.OR, "calendar"], "leadership": ["Rôle", Pastilles.VIOLET, "star"], "ambition": ["Projet", Pastilles.TURQUOISE, "flag"],
	"temps_jeu": ["Temps de jeu", Pastilles.BLEU, "clock"], "mecontent": ["Moral", Pastilles.ROUGE, "heart"], "cadre": ["Cadres", Pastilles.VIOLET, "star"],
	"promesse": ["Parole", Pastilles.ORANGE, "warning"], "rivalite": ["Rivalité", Pastilles.ROUGE, "warning"]}
const FILTRES := [["tous", "Tous"], ["avants", "Avants"], ["arrieres", "Arrières"], ["avoir", "À voir"]]
## Places possibles des visages dans le réseau (centre du portrait, repère de la zone du réseau 1104 × 665) : trois
## rangées en quinconce, 17 places pour 14 visages au plus ; la disposition (disposition()) choisit les places pour
## qu'aucun lien ne passe sous un visage qui n'en fait pas partie.
const PLACES := [Vector2(100, 90), Vector2(280, 90), Vector2(460, 90), Vector2(640, 90), Vector2(820, 90), Vector2(1000, 90),
	Vector2(190, 322), Vector2(370, 322), Vector2(550, 322), Vector2(730, 322), Vector2(910, 322),
	Vector2(100, 555), Vector2(280, 555), Vector2(460, 555), Vector2(640, 555), Vector2(820, 555), Vector2(1000, 555)]
## Ordre de remplissage initial : du centre vers les bords.
const PREFERENCE := [8, 7, 9, 2, 3, 13, 14, 6, 10, 1, 4, 12, 15, 0, 5, 11, 16]
const MAX_VISAGES := 14
const VISAGE := 96.0
const RAYON_OBSTACLE := 54.0
const MARGE_TRAIT := 8.0
const MARGE_PASTILLE := 14.0
const CHOIX_ENTRETIEN := {"ecouter": "Écouter", "rassurer": "Rassurer", "clarifier": "Clarifier"}
const CHOIX_GROUPE := {"ecouter": "Écouter", "cadrer": "Rappeler les exigences", "responsabiliser": "Confier un rôle"}
static var _geometrie_cache: Dictionary = {}
const SEUIL_COMPLICES := 10
const SEUIL_TENSION := -12

static func build(app: Control, canvas: Control) -> Control:
	var racine := Control.new()
	racine.name = "VestiaireLiens"
	racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(racine)
	D.place(racine, Rect2(0, 0, 2248, 1244))
	var data: Dictionary = app.model.get("clubLife", {}).get("relationships", {})
	if not app.management_ui.get("relationships") is Dictionary: app.management_ui["relationships"] = {}
	var etat: Dictionary = app.management_ui.relationships
	var joueurs: Array = data.get("players", [])
	var a_voir := liste_a_voir(app, data)
	var choisi := _choisi(app, data, a_voir)
	_a_voir(app, racine, data, a_voir, choisi)
	_reseau(app, racine, data, a_voir, choisi, etat)
	_joueur(app, racine, data, choisi)
	_duo(app, racine, data, choisi, etat)
	if joueurs.is_empty(): D.text(racine, ZONE.position.x + 560, ZONE.position.y + 400, "Aucun joueur suivi", 30, C.MUTED, 600, 1060, HORIZONTAL_ALIGNMENT_CENTER)
	for label: Label in racine.find_children("*", "Label", true, false): _tenir(label)
	return racine

## Nom long : la police se réduit (jusqu'au plancher commun) plutôt que de couper le texte.
static func _tenir(label: Label) -> void:
	if label.get_parent() is Container or label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.size.x <= 0 or label.text.is_empty(): return
	var police := label.get_theme_font("font")
	var taille := label.get_theme_font_size("font_size")
	var depart := taille
	while taille > C.plancher and police.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > label.size.x: taille -= 1
	if taille == depart: return
	var bas := label.position.y + police.get_ascent(depart)
	label.add_theme_font_size_override("font_size", taille)
	label.position.y = bas - police.get_ascent(taille)

# ---- Données ------------------------------------------------------------------------------------------------------

## Joueurs à voir, dans l'ordre : la décision de la semaine, ceux qui demandent à te voir, puis les tensions du moteur.
## Chaque entrée : {id, raison, cle, evenement}.
static func liste_a_voir(app: Control, data: Dictionary) -> Array:
	var liste: Array = []
	var vus := {}
	var ajouter := func(id: String, raison: String, evenement: bool):
		if id.is_empty() or vus.has(id) or _suivi(data, id).is_empty(): return
		vus[id] = true
		liste.append({"id": id, "raison": raison, "evenement": evenement})
	var event: Variant = data.get("event")
	if event is Dictionary: ajouter.call(str(event.get("playerId", "")), str(event.get("kind", "tension")), true)
	var Panneau = load("res://ui/conversation_panneau.gd")
	var vie: Variant = app.model.get("clubLife")
	var conv: Variant = vie.get("conversations") if vie is Dictionary else null
	if conv is Dictionary:
		for s: Variant in conv.get("sujets", []):
			if s is Dictionary and str(s.get("sujet", "")) in Panneau.SUJETS_DEMANDES: ajouter.call(str(s.get("playerId", "")), str(s.sujet), false)
	var tensions: Variant = data.get("tensions")
	if tensions is Dictionary:
		for t: Variant in tensions.get("players", []):
			if t is Dictionary:
				var raisons: Array = t.get("raisons", [])
				ajouter.call(str(t.get("id", "")), str(raisons[0]) if not raisons.is_empty() else "mecontent", false)
	return liste

static func _suivi(data: Dictionary, id: String) -> Dictionary:
	for p: Dictionary in data.get("players", []):
		if str(p.get("id", "")) == id: return p
	return {}

static func _identite(app: Control, id: String) -> Dictionary:
	for s: Dictionary in app.model.get("squad", []):
		if str(s.get("id", "")) == id: return s
	return {"id": id}

static func _nom(app: Control, id: String) -> String:
	return str(_identite(app, id).get("name", "Joueur parti du club"))

## « Liam Tarrant » → « L. Tarrant ».
static func _court(nom: String) -> String:
	var mots := nom.split(" ", false)
	if mots.size() < 2: return nom
	return "%s. %s" % [mots[0].substr(0, 1), " ".join(mots.slice(1))]

static func _famille(nom: String) -> String:
	return nom.get_slice(" ", nom.get_slice_count(" ") - 1) if " " in nom else nom

static func avant(poste: String) -> bool:
	for mot in ["Pilier", "Talonneur", "ligne", "Numéro 8", "Deuxième", "Troisième"]:
		if mot in poste: return true
	return false

static func _choisi(app: Control, data: Dictionary, a_voir: Array) -> String:
	var etat: Dictionary = app.management_ui.relationships
	var id := str(etat.get("playerId", ""))
	if not _suivi(data, id).is_empty(): return id
	if not a_voir.is_empty(): return str(a_voir[0].id)
	var relais := str(data.get("leaderId", ""))
	if not _suivi(data, relais).is_empty(): return relais
	var joueurs: Array = data.get("players", [])
	return str(joueurs[0].get("id", "")) if not joueurs.is_empty() else ""

## Liens du moteur : duos suivis (score) puis rivalités détectées (tensions.duos), sans doublon.
static func liens(data: Dictionary) -> Array:
	var vus := {}
	var resultat: Array = []
	var sources: Array = data.get("pairs", []).duplicate()
	var tensions: Variant = data.get("tensions")
	if tensions is Dictionary: sources.append_array(tensions.get("duos", []))
	for l: Variant in sources:
		if not l is Dictionary: continue
		var a := str(l.get("a", ""))
		var b := str(l.get("b", ""))
		var cle := "|".join([a, b] if a < b else [b, a])
		if a.is_empty() or b.is_empty() or vus.has(cle) or _suivi(data, a).is_empty() or _suivi(data, b).is_empty(): continue
		vus[cle] = true
		resultat.append({"a": a, "b": b, "score": float(l.get("score", 0))})
	return resultat

static func nature(score: float) -> String:
	return "complices" if score >= SEUIL_COMPLICES else ("tension" if score <= SEUIL_TENSION else "neutre")

static func _couleur_lien(score: float) -> Color:
	match nature(score):
		"complices": return Pastilles.VERT
		"tension": return Pastilles.ROUGE
	return Charte.IVOIRE_2

## Visages montrés selon le filtre : relais, à voir, joueurs liés, puis les moins satisfaits. Le joueur choisi n'entre
## pas dans l'ordre (un clic sur un visage ne rebat pas la carte) ; choisi ailleurs (« Le groupe ») et absent, il prend
## la dernière place.
static func visages(app: Control, data: Dictionary, a_voir: Array, choisi: String, filtre: String) -> Array:
	var ordre: Array = []
	var ajouter := func(id: String):
		if not id.is_empty() and not (id in ordre) and not _suivi(data, id).is_empty(): ordre.append(id)
	if filtre != "avoir": ajouter.call(str(data.get("leaderId", "")))
	for v: Dictionary in a_voir: ajouter.call(str(v.id))
	if filtre != "avoir":
		for l: Dictionary in liens(data):
			ajouter.call(str(l.a)); ajouter.call(str(l.b))
		var reste: Array = data.get("players", []).duplicate()
		var note := func(p: Dictionary) -> float: return float(p.get("score")) if p.get("score") != null else 100.0
		reste.sort_custom(func(x, y): return note.call(x) < note.call(y) or (note.call(x) == note.call(y) and str(x.get("id", "")) < str(y.get("id", ""))))
		for p: Dictionary in reste: ajouter.call(str(p.get("id", "")))
	var garde := func(id: String) -> bool: return filtre not in ["avants", "arrieres"] or avant(str(_suivi(data, id).get("pos", ""))) == (filtre == "avants")
	ordre = ordre.filter(func(id): return garde.call(id)).slice(0, MAX_VISAGES)
	if filtre != "avoir" and not choisi.is_empty() and not (choisi in ordre) and not _suivi(data, choisi).is_empty() and garde.call(choisi):
		if ordre.size() >= MAX_VISAGES: ordre[MAX_VISAGES - 1] = choisi
		else: ordre.append(choisi)
	return ordre

# ---- Disposition du réseau ----------------------------------------------------------------------------------------

## Distance d'un point à l'obstacle d'un visage placé en `c` (disque du portrait, puis nom et barre dessous).
static func _distance_point(p: Vector2, c: Vector2) -> float:
	return minf(p.distance_to(c) - RAYON_OBSTACLE, _point_rect(p, _rect_nom(c)))

static func _rect_nom(c: Vector2) -> Rect2:
	return Rect2(c.x - 60, c.y + 50, 120, 44)

static func _point_rect(p: Vector2, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dy := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dy).length()

## Distance d'un segment à l'obstacle d'un visage placé en `c`.
static func _distance_segment(a: Vector2, b: Vector2, c: Vector2) -> float:
	var cercle := Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) - RAYON_OBSTACLE
	var r := _rect_nom(c)
	var coins := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	if r.has_point(a) or r.has_point(b): return minf(cercle, 0.0)
	for k in 4:
		if Geometry2D.segment_intersects_segment(a, b, coins[k], coins[(k + 1) % 4]) != null: return minf(cercle, 0.0)
	var d := minf(_point_rect(a, r), _point_rect(b, r))
	for coin: Vector2 in coins: d = minf(d, Geometry2D.get_closest_point_to_segment(coin, a, b).distance_to(coin))
	return minf(cercle, d)

## Distance d'un tracé (suite de points) à l'obstacle d'un visage placé en `c`.
static func distance_chemin(points: Array, c: Vector2) -> float:
	var d := INF
	for i in points.size() - 1: d = minf(d, _distance_segment(points[i], points[i + 1], c))
	return d

## Pour chaque couple de places : places que le trait droit recouvre, places que sa pastille du milieu touche.
static func _geometrie() -> Dictionary:
	if not _geometrie_cache.is_empty(): return _geometrie_cache
	var n := PLACES.size()
	var traits: Array = []
	var pastilles: Array = []
	for i in n:
		var ligne_t: Array = []
		var ligne_p: Array = []
		for j in n:
			var bloque: Array = []
			var bloque_p: Array = []
			if i != j:
				var milieu: Vector2 = (PLACES[i] + PLACES[j]) / 2.0
				for k in n:
					if k != i and k != j and _distance_segment(PLACES[i], PLACES[j], PLACES[k]) < MARGE_TRAIT: bloque.append(k)
					if _distance_point(milieu, PLACES[k]) < MARGE_PASTILLE: bloque_p.append(k)
			ligne_t.append(bloque)
			ligne_p.append(bloque_p)
		traits.append(ligne_t)
		pastilles.append(ligne_p)
	_geometrie_cache = {"traits": traits, "pastilles": pastilles}
	return _geometrie_cache

static func _cout(place: Array, occupe: Array, paires: Array, geo: Dictionary) -> float:
	var total := 0.0
	var milieux: Array = []
	for p: Array in paires:
		var si: int = place[p[0]]
		var sj: int = place[p[1]]
		for k: int in geo.traits[si][sj]:
			if occupe[k] >= 0: total += 1000.0
		for k: int in geo.pastilles[si][sj]:
			if occupe[k] >= 0: total += 400.0
		total += PLACES[si].distance_to(PLACES[sj]) / 100.0
		var milieu: Vector2 = (PLACES[si] + PLACES[sj]) / 2.0
		for autre: Vector2 in milieux:
			if autre.distance_to(milieu) < 44.0: total += 400.0
		milieux.append(milieu)
	return total

## Place de chaque visage (id → indice dans PLACES) : ne dépend que des visages montrés et des liens entre eux, donc
## stable d'un clic à l'autre. Remplissage du centre vers les bords, puis échanges tant qu'ils réduisent les traits
## passant sous un visage tiers, les pastilles masquées et la longueur des liens.
static func disposition(ids: Array, liens_montres: Array) -> Dictionary:
	var geo := _geometrie()
	var index := {}
	for i in ids.size(): index[ids[i]] = i
	var paires: Array = []
	for l: Dictionary in liens_montres:
		if index.has(l.a) and index.has(l.b): paires.append([index[l.a], index[l.b]])
	# Plusieurs départs fixes (17 places : chaque pas 2r+1 parcourt toutes les places), le meilleur gagne ; on s'arrête
	# dès qu'aucun lien ne passe sous un visage tiers.
	var meilleure: Array = []
	var meilleur_cout := INF
	for depart in 8:
		var essai := _ameliorer(ids.size(), paires, geo, depart)
		if essai[1] < meilleur_cout - 0.001:
			meilleur_cout = essai[1]
			meilleure = essai[0]
		if meilleur_cout < 400.0: break
	var resultat := {}
	for i in ids.size(): resultat[ids[i]] = PLACES[meilleure[i]]
	return resultat

static func _ameliorer(nombre: int, paires: Array, geo: Dictionary, depart_essai: int) -> Array:
	var place: Array = []
	var occupe: Array = []
	occupe.resize(PLACES.size())
	occupe.fill(-1)
	for i in nombre:
		var s: int = PREFERENCE[(i * (2 * depart_essai + 1) + depart_essai * 3) % PLACES.size()]
		place.append(s)
		occupe[s] = i
	var cout := _cout(place, occupe, paires, geo)
	for _passe in 40:
		var mieux := false
		for f in nombre:
			var meilleur_cout := cout
			var meilleure := -1
			var depart: int = place[f]
			for s in PLACES.size():
				if s == depart: continue
				var g: int = occupe[s]
				place[f] = s; occupe[s] = f; occupe[depart] = g
				if g >= 0: place[g] = depart
				var essai := _cout(place, occupe, paires, geo)
				place[f] = depart; occupe[depart] = f; occupe[s] = g
				if g >= 0: place[g] = s
				if essai < meilleur_cout - 0.001:
					meilleur_cout = essai
					meilleure = s
			if meilleure >= 0:
				var g: int = occupe[meilleure]
				place[f] = meilleure; occupe[meilleure] = f; occupe[depart] = g
				if g >= 0: place[g] = depart
				cout = meilleur_cout
				mieux = true
		if not mieux: break
	return [place, cout]

## Tracé d'un lien : droit s'il ne passe sous aucun autre visage, sinon courbé d'un côté ou de l'autre. Rend
## {points, pastille} ; la pastille (milieu du tracé) reste hors des visages.
static func chemin(debut: Vector2, fin: Vector2, obstacles: Array) -> Dictionary:
	var normale := (fin - debut).orthogonal().normalized()
	var meilleur := {}
	var meilleure_note := -INF
	var essais: Array = [[0.0, .5]]
	for decalage: float in [70.0, -70.0, 140.0, -140.0, 210.0, -210.0, 280.0, -280.0]:
		for f: float in [.5, .3, .7]: essais.append([decalage, f])
	for essai_courbe: Array in essais:
		var decalage: float = essai_courbe[0]
		var controle: Vector2 = debut.lerp(fin, essai_courbe[1]) + normale * decalage
		var points: Array = [debut]
		if decalage != 0.0:
			for k in range(1, 16):
				var t := k / 16.0
				points.append(debut.lerp(controle, t).lerp(controle.lerp(fin, t), t))
		points.append(fin)
		var pastille: Vector2 = (debut + fin) / 2.0 if decalage == 0.0 else (debut + controle * 2.0 + fin) / 4.0
		var note := INF
		for c: Vector2 in obstacles:
			note = minf(note, distance_chemin(points, c) - MARGE_TRAIT)
			note = minf(note, _distance_point(pastille, c) - MARGE_PASTILLE)
		for c: Vector2 in [debut, fin]: note = minf(note, _distance_point(pastille, c) - MARGE_PASTILLE)
		for p: Vector2 in points:
			if not Rect2(10, 4, 1084, 656).has_point(p): note = minf(note, -1.0)
		if note >= 0.0: return {"points": points, "pastille": pastille}
		if note > meilleure_note:
			meilleure_note = note
			meilleur = {"points": points, "pastille": pastille}
	return meilleur

# ---- À voir (colonne de gauche) -----------------------------------------------------------------------------------

static func _a_voir(app: Control, racine: Control, data: Dictionary, a_voir: Array, choisi: String) -> void:
	var carte := D.panel(racine, Rect2(ZONE.position, Vector2(520, ZONE.size.y)), "À voir", "star", "", "VestiaireAVoir")
	if not a_voir.is_empty(): D.chip(carte, Rect2(456, 18, 44, 30), str(a_voir.size()), C.AMBER)
	var y := 72.0
	var event_semaine: Variant = data.get("event")
	var besoin_de := func(v: Dictionary) -> float: return 68.0 + (3 * 66.0 + 8.0 if v.evenement and event_semaine is Dictionary else 0.0) + 6.0
	# Combien de lignes tiennent ; s'il en reste, la dernière place va au « +N » (tous les joueurs à voir).
	var tiennent := func(bas: float) -> int:
		var h := 72.0
		var n := 0
		for v: Dictionary in a_voir:
			if h + besoin_de.call(v) - 6.0 > bas: break
			h += besoin_de.call(v)
			n += 1
		return n
	var bas := 618.0
	var montres: int = tiennent.call(bas)
	if montres < a_voir.size():
		bas = 618.0 - 54.0
		montres = tiennent.call(bas)
	if a_voir.is_empty(): D.text(carte, 22, 112, "Personne à voir", 26, C.MUTED, 600, 476)
	for rang in montres:
		var v: Dictionary = a_voir[rang]
		var hauteur := 68.0
		var event: Variant = event_semaine
		var deplie: bool = v.evenement and event is Dictionary
		_ligne_a_voir(app, carte, Rect2(16, y, 488, hauteur), v, str(v.id) == choisi)
		y += hauteur + 6
		if deplie:
			var context: Dictionary = data.get("context", {})
			var choices: Array = event.get("choices", [])
			for i in mini(3, choices.size()):
				var choice: Dictionary = choices[i]
				var cle := str(choice.get("id", ""))
				var action := func(): app._command("locker_room_decision", {"context": context, "eventKey": event.key, "choice": cle})
				var ligne := _reponse(cle, str(CHOIX.get(cle, choice.get("label", ""))), str(choice.get("detail", "")), action, bool(event.get("available", false)) and not app.waiting, "LockerDecision_" + cle, "" if app.waiting or bool(event.get("available", false)) else _motif_decision(app, data))
				carte.add_child(ligne)
				D.place(ligne, Rect2(24, y, 484, 58))
				y += 66
			y += 8
	if montres < a_voir.size():
		var tous: Array = []
		var identites := {}
		for v: Dictionary in a_voir:
			var p := _suivi(data, str(v.id))
			tous.append(p)
			identites[str(v.id)] = _identite(app, str(v.id))
		var ouvrir := func(): V.fenetre_portraits(app, tous, identites, choisi, str(data.get("leaderId", "")), func(id: String): choisir(app, id), "À voir")
		var plus := D.button(carte, Rect2(16, y, 488, 46), "+%d" % (a_voir.size() - montres), ouvrir, false, "people", true, U.GREEN, "LockerAVoirPlus")
		C.style_bouton_contour(plus, 20)
	_engagements(app, carte, data)

static func _ligne_a_voir(app: Control, carte: Control, zone: Rect2, v: Dictionary, choisi: bool) -> void:
	var id := str(v.id)
	var fond := D.rect(carte, zone, Charte.PANNEAU_2 if choisi else Color(Charte.PANNEAU_2, .45), 14, Charte.OR if choisi else Color.TRANSPARENT)
	fond.name = "LockerAVoirFond_" + id
	var p := _suivi(app.model.get("clubLife", {}).get("relationships", {}), id)
	_visage(carte, app, id, Vector2(zone.position.x + 36, zone.position.y + zone.size.y / 2), 54, Charte.OR)
	D.text(carte, zone.position.x + 76, zone.position.y + 30, _court(_nom(app, id)), 24, C.IVORY, 700, 210)
	D.bar(carte, Rect2(zone.position.x + 76, zone.position.y + 44, 120, 6), float(p.get("score", 0)) if p.get("score") != null else 0.0, V.teinte(p.get("score")))
	var raison: Array = RAISONS.get(str(v.raison), ["À voir", Pastilles.ORANGE, "warning"])
	var pastille := Pastilles.pastille(str(raison[0]).to_upper(), raison[1], str(raison[2]), str(raison[0]), 15)
	carte.add_child(pastille)
	var largeur := pastille.get_combined_minimum_size().x / C.density
	D.place(pastille, Rect2(zone.end.x - largeur - 14, zone.position.y + 18, largeur, 32))
	_zone(carte, zone, "LockerAVoir_" + id, _nom(app, id), func(): choisir(app, id))

static func _engagements(app: Control, carte: Control, data: Dictionary) -> void:
	D.text(carte, 22, 650, "ENGAGEMENTS", 19, C.MUTED, 700, 300)
	var ouverts: Array = data.get("commitments", []).filter(func(c): return str(c.get("status", "")) == "open")
	ouverts.reverse()
	if ouverts.size() > 3:
		var tous := D.button(carte, Rect2(404, 620, 100, 40), "+%d" % (ouverts.size() - 3), func(): U.select(app, "immersive08_locker_tab", "history", "LockerTab_history"), false, "arrow", true, U.GREEN, "LockerEngagementsPlus")
		C.style_bouton_contour(tous, 18)
	for i in 3:
		var zone := Rect2(16 + i * 164, 666, 152, 120)
		if i >= ouverts.size():
			D.rect(carte, zone, Color.TRANSPARENT, 12, Charte.FILET)
			continue
		var c: Dictionary = ouverts[i]
		var id := str(c.get("playerId", ""))
		D.rect(carte, zone, Charte.PANNEAU_2, 12)
		_visage(carte, app, id, Vector2(zone.position.x + 40, zone.position.y + 36), 48, Pastilles.ORANGE)
		D.text(carte, zone.position.x + 76, zone.position.y + 30, G.n(c.get("target", "—")), 26, C.IVORY, 700, 70)
		D.text(carte, zone.position.x + 76, zone.position.y + 52, "min", 17, C.MUTED, 600, 70)
		D.text(carte, zone.position.x + 14, zone.position.y + 100, SemaineDate.echeance(app.model, int(c.get("dueWeek", 0)) + 1), 20, Pastilles.ORANGE, 700, 124)
		_lien_fiche(app, carte, zone, id, "RelationshipCommitmentPlayerLink")

# ---- Réseau (centre) ----------------------------------------------------------------------------------------------

static func _reseau(app: Control, racine: Control, data: Dictionary, a_voir: Array, choisi: String, etat: Dictionary) -> void:
	var carte := D.panel(racine, Rect2(536, ZONE.position.y, 1104, ZONE.size.y), "", "", "", "VestiaireReseau")
	carte.clip_contents = true
	var filtre := str(etat.get("filtre", "tous"))
	var joueurs: Array = data.get("players", [])
	var x := 20.0
	for f: Array in FILTRES:
		var cle: String = f[0]
		var libelle: String = f[1] + (" · %d" % joueurs.size() if cle == "tous" else "")
		var largeur := 150.0 if cle == "tous" else 128.0
		var filtrer := func():
			etat["filtre"] = cle
			U.select(app, "immersive08_locker_tab", "people", "VestiaireFiltre_" + cle)
		U.tab(carte, Rect2(x, 18, largeur, 46), libelle, filtre == cle, filtrer, "VestiaireFiltre_" + cle)
		x += largeur + 10
	if not joueurs.is_empty():
		var identites := {}
		for p: Dictionary in joueurs: identites[str(p.id)] = _identite(app, str(p.id))
		var prendre := func(id: String): choisir(app, id)
		var groupe := func(): V.fenetre_portraits(app, joueurs, identites, choisi, str(data.get("leaderId", "")), prendre)
		var tous := D.button(carte, Rect2(924, 18, 160, 46), "Le groupe", groupe, false, "people", true, U.GREEN, "RelationshipAllPortraits")
		C.style_bouton_contour(tous, 20)
	var zone := Control.new()
	zone.name = "VestiaireReseauZone"
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(zone)
	D.place(zone, Rect2(0, 80, 1104, 665))
	var montres := visages(app, data, a_voir, choisi, filtre)
	var liens_montres := liens(data).filter(func(l): return l.a in montres and l.b in montres)
	var places := disposition(montres, liens_montres)
	var a_voir_ids := {}
	for v: Dictionary in a_voir: a_voir_ids[str(v.id)] = str(v.raison)
	var duo: Array = _duo_choisi(data, choisi, etat)
	var traits: Array = []
	var memo: Array = []
	for l: Dictionary in liens_montres:
		var obstacles: Array = []
		for id: String in montres:
			if id != l.a and id != l.b: obstacles.append(places[id])
		var trace := chemin(places[l.a], places[l.b], obstacles)
		traits.append([trace.points, l.score, _meme_duo(duo, l.a, l.b), l, trace.pastille])
		memo.append({"a": l.a, "b": l.b, "points": trace.points, "pastille": trace.pastille})
	zone.set_meta("traces", memo)
	zone.set_meta("places", places)
	var dessiner := func():
		for t: Array in traits:
			var points := PackedVector2Array()
			for p: Vector2 in t[0]: points.append(p * C.density)
			var couleur := _couleur_lien(t[1])
			var epaisseur := maxf(2.0, C.px(4))
			if t[2]: zone.draw_polyline(points, Color(Charte.OR, .55), maxf(6.0, C.px(14)), true)
			if nature(t[1]) == "neutre":
				for k in points.size() - 1: zone.draw_dashed_line(points[k], points[k + 1], Color(couleur, .7), epaisseur, C.px(14), true, true)
			else: zone.draw_polyline(points, couleur, epaisseur, true)
	zone.draw.connect(dessiner)
	zone.queue_redraw()
	var relais := str(data.get("leaderId", ""))
	for id: String in montres:
		var p := _suivi(data, id)
		var centre: Vector2 = places[id]
		var anneau := Charte.OR if a_voir_ids.has(id) else (Pastilles.BLEU if id == choisi else Charte.FILET)
		if id == choisi: D.rect(zone, Rect2(centre - Vector2(VISAGE / 2 + 7, VISAGE / 2 + 7), Vector2(VISAGE + 14, VISAGE + 14)), Color(Pastilles.BLEU, .22), Charte.RAYON_PILULE)
		_visage(zone, app, id, centre, VISAGE, anneau)
		if id == relais: _badge(zone, centre + Vector2(32, -36), "star", Charte.OR)
		if a_voir_ids.has(id):
			var raison: Array = RAISONS.get(a_voir_ids[id], ["", Pastilles.ORANGE, "warning"])
			_badge(zone, centre + Vector2(32, 32), str(raison[2]), raison[1])
		var nom := D.text(zone, centre.x, centre.y + VISAGE / 2 + 26, _famille(_nom(app, id)), 21, Charte.OR if a_voir_ids.has(id) else C.IVORY, 700, 168, HORIZONTAL_ALIGNMENT_CENTER)
		nom.name = "VestiaireNom_" + id
		D.bar(zone, Rect2(centre.x - 32, centre.y + VISAGE / 2 + 36, 64, 6), float(p.get("score", 0)) if p.get("score") != null else 0.0, V.teinte(p.get("score")))
		var bouton := _zone(zone, Rect2(centre - Vector2(VISAGE / 2, VISAGE / 2), Vector2(VISAGE, VISAGE + 44)), "RelationshipPortrait_" + id, "%s · satisfaction %s" % [_nom(app, id), G.n(p.get("score")) if p.get("score") != null else "—"], func(): choisir(app, id))
		CarteSurvol.lier(app, bouton, id, "squad")
	# Une pastille ronde sur chaque lien, posée après les visages (toujours cliquable) : un clic choisit le duo.
	for t: Array in traits:
		var milieu: Vector2 = t[4]
		var lien: Dictionary = t[3]
		D.rect(zone, Rect2(milieu - Vector2(9, 9), Vector2(18, 18)), _couleur_lien(t[1]), 9, Charte.PANNEAU)
		var prendre := func():
			etat["duo"] = _avec_relais(data, [str(lien.a), str(lien.b)])
			app._render()
		_zone(zone, Rect2(milieu - Vector2(20, 20), Vector2(40, 40)), "LienDuo_%s_%s" % [lien.a, lien.b], "%s · %s" % [_nom(app, lien.a), _nom(app, lien.b)], prendre)
	# Légende.
	var lx := 24.0
	for entree: Array in [["COMPLICES", Pastilles.VERT, false], ["NEUTRE", Charte.IVOIRE_2, true], ["TENSION", Pastilles.ROUGE, false]]:
		if entree[2]:
			for k in 3: D.rect(carte, Rect2(lx + k * 12, 773, 8, 4), entree[1], 2)
		else: D.rect(carte, Rect2(lx, 773, 32, 4), entree[1], 2)
		D.text(carte, lx + 42, 782, entree[0], 18, C.MUTED, 700, 130)
		lx += 172
	D.rect(carte, Rect2(lx, 765, 20, 20), Color.TRANSPARENT, Charte.RAYON_PILULE, Charte.OR)
	D.text(carte, lx + 28, 782, "À VOIR", 18, Charte.OR, 700, 130)
	D.text(carte, lx + 150, 782, "★ RELAIS", 18, C.MUTED, 700, 140)

static func _meme_duo(duo: Array, a: String, b: String) -> bool:
	return duo.size() == 2 and ((duo[0] == a and duo[1] == b) or (duo[0] == b and duo[1] == a))

## Visage rond cerclé d'une couleur.
static func _visage(parent: Control, app: Control, id: String, centre: Vector2, taille: float, anneau: Color) -> void:
	var cadre := Rect2(centre - Vector2(taille / 2, taille / 2), Vector2(taille, taille))
	D.rect(parent, cadre.grow(maxf(3.0, taille * .05)), anneau, Charte.RAYON_PILULE)
	var disque := Panel.new()
	var forme := StyleBoxFlat.new()
	forme.bg_color = Charte.PANNEAU_2
	forme.set_corner_radius_all(int(ceilf(C.px(taille) / 2.0)))
	forme.anti_aliasing = true
	disque.add_theme_stylebox_override("panel", forme)
	disque.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	disque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(disque)
	D.place(disque, cadre)
	var identite := _identite(app, id)
	var agrandi := taille * 1.16
	var portrait := G.portrait(int(identite.get("portraitIndex", posmod(id.hash(), 32))), C.px(agrandi), identite)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.tooltip_text = ""
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.custom_minimum_size = Vector2.ZERO
	disque.add_child(portrait)
	D.place(portrait, Rect2((taille - agrandi) / 2.0, (taille - agrandi) / 2.0 + taille * .08, agrandi, agrandi))
static func _badge(parent: Control, centre: Vector2, icone: String, couleur: Color) -> void:
	D.rect(parent, Rect2(centre - Vector2(16, 16), Vector2(32, 32)), Charte.PANNEAU, Charte.RAYON_PILULE, couleur)
	var symbole := C.icon(icone, 18, couleur)
	symbole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(symbole)
	D.place(symbole, Rect2(centre - Vector2(9, 9), Vector2(18, 18)))

# ---- Joueur choisi (droite, haut) ---------------------------------------------------------------------------------

static func _joueur(app: Control, racine: Control, data: Dictionary, id: String) -> void:
	var carte := D.panel(racine, Rect2(1656, ZONE.position.y, 592, 456), "", "", "", "VestiaireJoueur")
	var p := _suivi(data, id)
	if p.is_empty(): return
	var identite := _identite(app, id)
	_visage(carte, app, id, Vector2(70, 70), 96, Pastilles.BLEU)
	_lien_fiche(app, carte, Rect2(22, 22, 96, 96), id, "RelationshipPortraitLink")
	# Nos derniers échanges (entretiens et décisions qui le concernaient) : petite fenêtre de souvenirs.
	var entretiens: Array = data.get("conversationHistory", []).filter(func(h): return h is Dictionary and str(h.get("playerId", "")) == id).slice(0, 4)
	var evenements: Array = data.get("history", []).filter(func(h): return h is Dictionary and str(h.get("playerId", "")) == id).slice(0, 4)
	var largeur_nom := 436.0
	if not (entretiens.is_empty() and evenements.is_empty()):
		largeur_nom = 324.0
		var ouvrir := func(): _fenetre_echanges(app, id, entretiens, evenements)
		var echanges := D.button(carte, Rect2(470, 22, 100, 46), str(entretiens.size() + evenements.size()), ouvrir, false, "mail", true, U.GREEN, "RelationshipExchanges")
		C.style_bouton_contour(echanges, 20)
		echanges.tooltip_text = "Nos derniers échanges"
	D.text(carte, 136, 62, _nom(app, id), 34, C.IVORY, 700, largeur_nom)
	_lien_fiche(app, carte, Rect2(132, 26, largeur_nom, 44), id, "RelationshipPlayerLink")
	var perso: Variant = p.get("personality")
	var morceaux: Array = []
	if not str(p.get("pos", identite.get("pos", ""))).is_empty(): morceaux.append(str(p.get("pos", identite.get("pos", ""))))
	if perso is Dictionary and not str(perso.get("trait", "")).is_empty(): morceaux.append(preload("res://ui/caractere.gd").texte(str(perso.trait)))
	if perso is Dictionary and (perso.get("leadership") is int or perso.get("leadership") is float): morceaux.append("★ %d" % int(perso.leadership))
	D.text(carte, 136, 98, " · ".join(morceaux), 21, C.MUTED, 600, 436)
	var score: Variant = p.get("score")
	var condition := int(p.get("condition", 0))
	var tuiles := [["SATISF.", G.n(score) if score != null else "—", "", V.teinte(score), float(score) if score != null else 0.0],
		["CONDITION", str(condition), " %", Pastilles.VERT if condition >= 80 else (Pastilles.ORANGE if condition >= 50 else Pastilles.ROUGE), float(condition)],
		["MINUTES", G.n(p.get("minutes")) if p.get("minutes") != null else "—", " min", Pastilles.BLEU, minf(100.0, float(p.get("minutes", 0)) / 8.0 if p.get("minutes") != null else 0.0)]]
	for i in tuiles.size():
		var t: Array = tuiles[i]
		var zone := Rect2(22 + i * 186, 138, 174, 96)
		D.rect(carte, zone, Charte.PANNEAU_2, 12)
		D.text(carte, zone.position.x + 14, zone.position.y + 26, t[0], 17, C.MUTED, 700, 150)
		D.text(carte, zone.position.x + 14, zone.position.y + 64, str(t[1]) + str(t[2]) if str(t[1]) != "—" else "—", 32, t[3], 700, 150)
		D.bar(carte, Rect2(zone.position.x + 14, zone.position.y + 78, 146, 6), t[4], t[3])
	if int(p.get("injury", 0)) > 0:
		var blesse := Pastilles.pastille("%d sem." % int(p.injury), Pastilles.ROUGE, "warning", "Blessure", 15, "RelationshipInjuryWeeks")
		carte.add_child(blesse)
		D.place(blesse, Rect2(430, 82, 140, 30))
	# Promesse de temps de jeu.
	var derniere := int(data.get("promiseLastJourney", 0))
	var icone := C.icon("clock", 20, C.MUTED)
	carte.add_child(icone)
	D.place(icone, Rect2(24, 256, 20, 20))
	# En Monde, la limite du moteur est une semaine (round) : écrite en date.
	D.text(carte, 50, 274, "LUI PROMETTRE · %s" % ("JUSQU’AU %s" % SemaineDate.echeance(app.model, derniere).to_upper() if derniere > 0 else "—"), 19, C.MUTED, 700, 330)
	var context: Dictionary = data.get("context", {})
	var promise: Variant = p.get("promise")
	if promise is Dictionary:
		D.chip(carte, Rect2(430, 252, 140, 30), "EN COURS", Pastilles.ORANGE)
		var suivi := [["%s" % str(promise.get("target", "")), "objectif"], ["%d" % int(promise.get("minutes", 0)), "min jouées"], ["%d / 3" % int(promise.get("completed", 0)), "rencontres"]]
		for i in suivi.size():
			var zone := Rect2(22 + i * 186, 290, 174, 80)
			D.rect(carte, zone, Charte.PANNEAU_2, 12)
			D.text(carte, zone.position.x + 87, zone.position.y + 40, suivi[i][0], 28, C.IVORY, 700, 160, HORIZONTAL_ALIGNMENT_CENTER)
			D.text(carte, zone.position.x + 87, zone.position.y + 66, suivi[i][1], 16, C.MUTED, 600, 160, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var options: Array = data.get("promiseOptions", [])
		if not options.is_empty() and not bool(p.get("promiseAvailable", false)) and not app.waiting:
			Ferme.etiquette(carte, Rect2(390, 250, 180, 30), _motif_promesse(app, p), "PromesseFermee")
		for i in mini(3, options.size()):
			var option: Dictionary = options[i]
			var tuile := _promesse(int(option.get("minutes", 0)), func(): app._command("relationship_promise", {"context": context, "playerId": id, "target": option.id}), "Promise_" + str(option.id), bool(p.get("promiseAvailable", false)) and not app.waiting)
			carte.add_child(tuile)
			D.place(tuile, Rect2(22 + i * 186, 290, 174, 80))
	# Discuter (ou « Le recevoir » quand il a demandé à te voir) : le panneau de conversation à droite.
	var entretien: Control = load("res://ui/conversation_panneau.gd").carte(app, p)
	if entretien == null: entretien = load("res://ui/discussion_joueur.gd").bouton(app, p)
	carte.add_child(entretien)
	D.place(entretien, Rect2(24, 384, 544, 58))

static func _fenetre_echanges(app: Control, id: String, entretiens: Array, evenements: Array) -> void:
	var blocs: Array = []
	for h: Dictionary in entretiens:
		var choix := str(h.get("choice", ""))
		var souvenir := V.souvenir(choix, str(CHOIX_ENTRETIEN.get(choix, "Entretien")), "", "%s · %s" % [G.season_label(h.get("season")), SemaineDate.debut(app.model, int(h.get("round", 0)))], h.get("before"), h.get("after"))
		souvenir.name = "RelationshipConversationMemory"
		blocs.append(souvenir)
	for h: Dictionary in evenements:
		var choix := str(h.get("choice", ""))
		var souvenir := V.souvenir(choix, str(CHOIX_GROUPE.get(choix, "Décision prise")), str(h.get("title", "")), "%s · %s" % [G.season_label(h.get("season")), SemaineDate.debut(app.model, int(h.get("week", 0)))], null, null)
		souvenir.name = "RelationshipEventMemory"
		blocs.append(souvenir)
	Fenetre.petite_fenetre(app, "RelationshipExchangesWindow", "Nos derniers échanges · " + _court(_nom(app, id)), blocs)

# ---- Duo choisi (droite, bas) -------------------------------------------------------------------------------------

## Duo affiché : celui choisi (clic sur un lien ou sur un visage du duo), sinon le premier lien du joueur choisi,
## sinon le joueur choisi avec le relais (ou un autre joueur).
static func _duo_choisi(data: Dictionary, choisi: String, etat: Dictionary) -> Array:
	var duo: Variant = etat.get("duo")
	if duo is Array and duo.size() == 2 and not _suivi(data, str(duo[0])).is_empty() and not _suivi(data, str(duo[1])).is_empty() and str(duo[0]) != str(duo[1]): return [str(duo[0]), str(duo[1])]
	for l: Dictionary in liens(data):
		if l.a == choisi or l.b == choisi: return _avec_relais(data, [str(l.a), str(l.b)])
	var relais := str(data.get("leaderId", ""))
	if not _suivi(data, relais).is_empty() and relais != choisi and not choisi.is_empty(): return [relais, choisi]
	for p: Dictionary in data.get("players", []):
		if str(p.get("id", "")) != choisi and not choisi.is_empty(): return [choisi, str(p.id)]
	return []

## Le relais d'abord : le mentorat du moteur l'exige en joueur A.
static func _avec_relais(data: Dictionary, paire: Array) -> Array:
	return [paire[1], paire[0]] if paire.size() == 2 and str(paire[1]) == str(data.get("leaderId", "")) else paire

## Action de duo possible (mêmes conditions que le moteur, relations-duos-v70.js preview) : deux joueurs valides
## (pas blessés, condition 45 au moins), le relais dans le duo pour le mentorat, un lien suivi sous 8 pour la médiation.
static func action_possible(data: Dictionary, mode: String, duo: Array, lien: Dictionary) -> bool:
	for id: Variant in duo:
		var p := _suivi(data, str(id))
		if p.is_empty() or int(p.get("injury", 0)) > 0 or int(p.get("condition", 0)) < 45: return false
	if mode == "mentorat": return str(data.get("leaderId", "")) in duo
	if mode == "mediation": return lien.is_empty() or float(lien.score) < 8.0
	return true

static func _duo(app: Control, racine: Control, data: Dictionary, choisi: String, etat: Dictionary) -> void:
	var carte := D.panel(racine, Rect2(1656, ZONE.position.y + 472, 592, ZONE.size.y - 472), "", "", "", "VestiaireDuo")
	var duo := _duo_choisi(data, choisi, etat)
	var icone := C.icon("people", 24, Charte.OR)
	carte.add_child(icone)
	D.place(icone, Rect2(24, 24, 24, 24))
	D.text(carte, 56, 46, "DUO", 26, C.IVORY, 700, 80)
	# Règles des duos (celles de l'ancien écran), en infobulle du « i ».
	var note := Copy.notice("relationships", data.get("notice", ""))
	var regle := Pastilles.info("Deux partenaires disponibles. Le mentorat exige le relais pressenti ; la médiation cible un lien inférieur à 8." + ("\n" + note if not note.is_empty() else ""), "i", "DuoInfo")
	carte.add_child(regle)
	D.place(regle, Rect2(540, 22, 30, 30))
	if duo.is_empty(): return
	var joueurs: Array = data.get("players", [])
	var identites := {}
	for p: Dictionary in joueurs: identites[str(p.id)] = _identite(app, str(p.id))
	for i in 2:
		var id := str(duo[i])
		var centre := Vector2(150 + i * 50, 36)
		_visage(carte, app, id, centre, 46, Charte.OR if i == 0 else Pastilles.BLEU)
		var autre := str(duo[1 - i])
		var place := i
		var remplacer := func(nouveau: String):
			var paire := [str(duo[0]), str(duo[1])]
			paire[place] = nouveau
			etat["duo"] = paire
			app._render()
		var autres := joueurs.filter(func(p): return str(p.id) != autre)
		var ouvrir := func(): V.fenetre_portraits(app, autres, identites, id, str(data.get("leaderId", "")), remplacer)
		_zone(carte, Rect2(centre - Vector2(25, 25), Vector2(50, 50)), "DuoPlayer" + ("A" if i == 0 else "B"), _nom(app, id), ouvrir)
	D.text(carte, 236, 34, _nom(app, duo[0]), 20, C.IVORY, 700, 290)
	D.text(carte, 236, 60, _nom(app, duo[1]), 20, C.IVORY, 700, 290)
	var lien: Dictionary = {}
	for l: Dictionary in liens(data):
		if _meme_duo(duo, l.a, l.b): lien = l
	D.text(carte, 24, 94, "LIEN", 17, C.MUTED, 700, 60)
	if lien.is_empty():
		D.bar(carte, Rect2(78, 86, 330, 8), 0.0, Charte.IVOIRE_2)
		D.chip(carte, Rect2(424, 74, 146, 30), "NON SUIVI", Charte.IVOIRE_2)
	else:
		var couleur := _couleur_lien(lien.score)
		D.bar(carte, Rect2(78, 86, 330, 8), clampf((float(lien.score) + 30.0) / 90.0 * 100.0, 0.0, 100.0), couleur)
		D.chip(carte, Rect2(424, 74, 146, 30), {"complices": "COMPLICES", "tension": "TENSION", "neutre": "NEUTRE"}[nature(lien.score)], couleur)
	var context: Dictionary = data.get("context", {})
	var actions: Array = data.get("duoActions", [])
	for i in mini(3, actions.size()):
		var action: Dictionary = actions[i]
		var mode := str(action.get("id", ""))
		var paire := _avec_relais(data, duo) if mode == "mentorat" else duo
		var actif: bool = bool(data.get("duoAvailable", false)) and not app.waiting and action_possible(data, mode, duo, lien)
		var ligne := _reponse(mode, str(action.get("label", "")), str(action.get("detail", "")), func(): app._command("relationship_duo", {"context": context, "mode": mode, "a": paire[0], "b": paire[1]}), actif, "DuoAction_" + mode, "" if app.waiting or actif else _motif_duo(app, data, duo))
		carte.add_child(ligne)
		D.place(ligne, Rect2(24, 116 + i * 68, 544, 58))

# ---- Motifs de fermeture (mot de ui/ferme.gd) ----------------------------------------------------------------------

## Décision de la semaine fermée : séance faite, match, saison finie, déjà tranchée, sinon négociation ouverte.
static func _motif_decision(app: Control, data: Dictionary) -> String:
	var cle: String = Ferme.apres_seance(app)
	if cle != "ferme": return cle
	var context: Dictionary = data.get("context", {})
	for h: Variant in data.get("history", []):
		if h is Dictionary and int(h.get("season", -1)) == int(context.get("season", -2)) and int(h.get("week", -1)) == int(context.get("week", -2)): return "deja_fait"
	return "nego_ouverte"

## Action de duo fermée : blessé ou condition trop basse, sinon la période, sinon déjà une cette semaine.
static func _motif_duo(app: Control, data: Dictionary, duo: Array) -> String:
	if bool(data.get("duoAvailable", false)):
		for id: Variant in duo:
			if int(_suivi(data, str(id)).get("injury", 0)) > 0: return "blesse"
		return "indisponible"
	var cle: String = Ferme.apres_seance(app)
	if cle != "ferme": return cle
	return "phase_finale" if str(app.model.get("meta", {}).get("phase", "league")) != "league" else "une_par_semaine"

static func _motif_promesse(app: Control, p: Dictionary) -> String:
	if int(p.get("injury", 0)) > 0: return "blesse"
	var cle: String = Ferme.periode(app)
	if cle != "ferme": return cle
	return "phase_finale" if str(app.model.get("meta", {}).get("phase", "league")) != "league" else "trop_tard"

## Réponse à la décision de la semaine, sur une ligne : liseré, icône, mot, puis ses tendances en flèches seules
## (le texte du moteur, sans chiffre, reste en infobulle).
static func _reponse(cle: String, libelle: String, detail: String, action: Callable, actif: bool, id: String, motif: String = "") -> PanelContainer:
	var style: Array = V.REPONSES.get(cle, ["check", Pastilles.BLEU])
	var ligne := C.h(10)
	var lisere := ColorRect.new()
	lisere.color = style[1]
	lisere.custom_minimum_size = Vector2(C.px(5), C.px(30))
	ligne.add_child(lisere)
	var icone := C.icon(style[0], 24, style[1])
	icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(icone)
	var mot := C.label(libelle, 23, Charte.IVOIRE, true, 700)
	mot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mot.clip_text = true
	mot.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ligne.add_child(mot)
	# Fermée : le cadenas et le mot prennent la place des tendances et du chevron.
	if not motif.is_empty(): Ferme.etiquette(ligne, Rect2(), motif, "Ferme_" + id)
	var expression := RegEx.create_from_string("([+\\-−])\\s*\\d+")
	for trouve in expression.search_all(detail) if motif.is_empty() else []:
		var monte := trouve.get_string(1) == "+"
		var fleche := C.label("▲" if monte else "▼", 20, Pastilles.VERT if monte else Pastilles.ROUGE, true, 800)
		fleche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(fleche)
	var suite := C.label("›", 24, Charte.IVOIRE_2, true, 700)
	suite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	suite.visible = motif.is_empty()
	ligne.add_child(suite)
	var carte := V.carte(ligne, action, id, "%s · %s" % [libelle, V.sans_chiffres(detail)], style[1], actif)
	(carte.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_top = C.px(6)
	(carte.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_bottom = C.px(6)
	return carte

## Tuile de promesse : chrono et minutes, puis ▲ tenue / ▼ rompue (jamais l'effet chiffré).
static func _promesse(minutes: int, action: Callable, id: String, actif: bool) -> PanelContainer:
	var colonne := C.v(2)
	var tete := C.h(6)
	tete.alignment = BoxContainer.ALIGNMENT_CENTER
	tete.add_child(C.icon("clock", 22, Pastilles.TURQUOISE))
	tete.add_child(C.label("%d min" % minutes, 28, Charte.IVOIRE, true, 800))
	colonne.add_child(tete)
	var fleches := C.h(10)
	fleches.alignment = BoxContainer.ALIGNMENT_CENTER
	fleches.add_child(C.label("▲", 18, Pastilles.VERT, true, 800))
	fleches.add_child(C.label("▼", 18, Pastilles.ROUGE, true, 800))
	colonne.add_child(fleches)
	var tuile := V.carte(colonne, action, id, "Promettre %d minutes sur trois rencontres : tenue ▲, rompue ▼" % minutes, Pastilles.TURQUOISE, actif)
	(tuile.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_top = C.px(6)
	(tuile.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_bottom = C.px(6)
	return tuile

# ---- Outils -------------------------------------------------------------------------------------------------------

static func choisir(app: Control, id: String) -> void:
	if not app.management_ui.get("relationships") is Dictionary: app.management_ui["relationships"] = {}
	app.management_ui.relationships["playerId"] = id
	app.management_ui.relationships.erase("duo")
	app._render()
	U.focus(app, "RelationshipPortrait_" + id, "LockerAVoir_" + id)

## Zone cliquable transparente (survol et focus de la charte).
static func _zone(parent: Control, rectangle: Rect2, id: String, bulle: String, action: Callable) -> Button:
	var bouton := Button.new()
	bouton.name = id
	bouton.flat = true
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.tooltip_text = bulle
	bouton.accessibility_name = bulle
	var vide := StyleBoxFlat.new()
	vide.bg_color = Color.TRANSPARENT
	vide.set_corner_radius_all(C.px(14))
	var survol := vide.duplicate() as StyleBoxFlat
	survol.bg_color = Color(Charte.IVOIRE, .07)
	var focus := vide.duplicate() as StyleBoxFlat
	focus.set_border_width_all(2)
	focus.border_color = Charte.IVOIRE
	for e in ["normal", "disabled"]: bouton.add_theme_stylebox_override(e, vide)
	for e in ["hover", "pressed"]: bouton.add_theme_stylebox_override(e, survol)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.pressed.connect(action)
	parent.add_child(bouton)
	D.place(bouton, rectangle)
	return bouton

## Zone qui ouvre la fiche du joueur (clic) et montre sa carte (survol).
static func _lien_fiche(app: Control, parent: Control, zone: Rect2, id: String, nom: String) -> void:
	if id.is_empty() or not Link.available(app, "player", id): return
	var bouton := Link.styled_button(parent, zone, "", 18, C.IVORY, nom)
	Link.bind(bouton, app, {"kind": "player", "id": id}, _nom(app, id))
	CarteSurvol.lier_info(app, bouton, id, "squad", Callable(), true)
