extends RefCounted
## Vestiaire › Engagements et historique tant que rien n'est écrit (accord de Léo du 01/01/2027) : à gauche, les joueurs à qui
## promettre du temps de jeu (ceux qui demandent à te voir, puis les moins contents) ; à droite, la décision de la semaine s'il y en a
## une, puis les voix du groupe (leadership, déjà montré dans « Entretiens et duos »). Un clic ouvre le joueur dans cet onglet, où se
## fait la promesse. Affichage seul : tout vient de `clubLife.relationships`.
const C = preload("res://ui/immersive08/components.gd")
const Esp = preload("res://ui/espacements.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const B = preload("res://ui/immersive08/recrutement_briques.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const Liens = preload("res://ui/immersive08/locker_liens.gd")
const Visages = preload("res://ui/immersive08/tactics_visages.gd")
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const Vides = preload("res://ui/immersive08/recrutement_etats_vides.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Teintes = preload("res://ui/relationships_visuals.gd")
const Caractere = preload("res://ui/caractere.gd")
const TETE := 72.0

static func _bloc(carte: Control, zone: Rect2, suite: bool) -> Control:
	var bloc := Control.new()
	bloc.name = "LockerCarnetSuiteDebut" if suite else "LockerCarnetVide"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	carte.add_child(bloc)
	D.place(bloc, zone)
	return bloc

static func _ouvrir(app: Control, id: String) -> void:
	if not app.management_ui.get("relationships") is Dictionary: app.management_ui["relationships"] = {}
	app.management_ui.relationships["playerId"] = id
	app.management_ui.relationships.erase("duo")
	U.select(app, "immersive08_locker_tab", "people", "")
	# Un nom de nœud ne garde pas les « : » des identifiants.
	var noeud := id.validate_node_name()
	U.focus(app, "RelationshipPortrait_" + noeud, "LockerAVoir_" + noeud)

## À qui promettre : [[joueur suivi, raison]]. Ceux qui demandent à te voir, puis la satisfaction la plus basse ; à égalité, le mieux noté.
static func candidats(app: Control, data: Dictionary, n: int) -> Array:
	var liste: Array = []
	var vus: Array = []
	for v: Dictionary in Liens.liste_a_voir(app, data):
		var p := Liens._suivi(data, str(v.id))
		if not bool(p.get("promiseAvailable", false)): continue
		liste.append([p, str(v.raison)])
		vus.append(str(v.id))
	var reste: Array = data.get("players", []).filter(func(p: Variant) -> bool: return p is Dictionary and bool(p.get("promiseAvailable", false)) and not str(p.get("id", "")) in vus)
	var notes := {}
	for p: Dictionary in reste: notes[str(p.id)] = int(Notation.lettre_niveau(app.model, Liens._identite(app, str(p.id)), true).bas)
	reste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := float(a.score) if a.get("score") != null else 101.0
		var sb := float(b.score) if b.get("score") != null else 101.0
		if sa != sb: return sa < sb
		if notes[str(a.id)] != notes[str(b.id)]: return notes[str(a.id)] > notes[str(b.id)]
		return str(a.id) < str(b.id))
	for p: Dictionary in reste: liste.append([p, ""])
	return liste.slice(0, n)

## `suite` : sous une liste courte (d'autres joueurs à qui promettre) ; sinon la liste est vide.
static func engagements(app: Control, carte: Control, data: Dictionary, zone: Rect2, suite: bool = false) -> void:
	var bloc := _bloc(carte, zone, suite)
	var large := zone.size.x
	var n := int((zone.size.y - TETE + Esp.CARTE) / (138.0 + Esp.CARTE))
	var liste := candidats(app, data, n)
	if suite and liste.is_empty(): return
	B.texte(bloc, 8, 46, "Aucune promesse possible aujourd’hui" if liste.is_empty() else "Promettre aussi à" if suite else "Personne n’a encore ta parole", 34, Charte.IVOIRE, 800, large - 16)
	if liste.is_empty(): return
	var h := minf(170.0, (zone.size.y - TETE - Esp.CARTE * (n - 1)) / n)
	for i in liste.size():
		var p: Dictionary = liste[i][0]
		var id := str(p.get("id", ""))
		var identite := Liens._identite(app, id)
		var m := h / 2.0
		var ligne := B.zone_ligne(bloc, Rect2(0, TETE + i * (h + Esp.CARTE), large, h), "LockerDebutJoueur_%d" % i, Liens._nom(app, id), func(): _ouvrir(app, id), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		ligne.set_meta("player_id", id)
		var cote := minf(h - 24.0, 124.0)
		Visuel.portrait(ligne, Rect2(16, m - cote / 2.0, cote, cote), identite, Charte.DORE if i == 0 else Charte.VERT_CLAIR, true)
		var x := cote + 40.0
		Visages.serrer(B.texte(ligne, x, m - 2, Kit.casse(Liens._nom(app, id)), 33, Charte.IVOIRE, 800, 420))
		Visages.serrer(B.texte(ligne, x, m + 32, "%s · %s ans" % [str(identite.get("pos", p.get("pos", ""))), str(int(identite.get("age", 0)))], 25, Charte.IVOIRE_2, 600, 420))
		Notation.pastille_centree(ligne, 640, m, Notation.lettre_niveau(app.model, identite, true), 64, "LockerDebutNiveau_%d" % i)
		var score: Variant = p.get("score")
		if not str(liste[i][1]).is_empty():
			var raison: Array = Liens.RAISONS.get(str(liste[i][1]), ["Veut te voir", B.ORANGE, ""])
			Visages.etiquette(ligne, 720, m - 21, str(raison[0]), raison[1])
		elif score != null:
			B.texte(ligne, 720, m - 8, "Satisfaction", 24, Charte.IVOIRE_2, 600, 170)
			B.texte(ligne, 960, m - 8, str(roundi(float(score))), 30, Teintes.teinte(score), 800, 80, HORIZONTAL_ALIGNMENT_RIGHT)
			D.bar(ligne, Rect2(720, m + 12, 240, 10), float(score), Teintes.teinte(score))
		else: Visages.etiquette(ligne, 720, m - 21, "Pas encore joué", Charte.IVOIRE)
		Vides.bouton(ligne, Rect2(large - 276, m - 34, 256, 68), "Promettre", "LockerDebutPromettre_%d" % i, i == 0, func(): _ouvrir(app, id))

static func journal(app: Control, carte: Control, data: Dictionary, zone: Rect2, suite: bool = false) -> void:
	var bloc := _bloc(carte, zone, suite)
	var large := zone.size.x
	var y := 0.0
	var event: Variant = data.get("event")
	if event is Dictionary and not Liens._suivi(data, str(event.get("playerId", ""))).is_empty():
		var id := str(event.playerId)
		B.texte(bloc, 8, 46, "Décision à prendre" if suite else "Première décision à prendre", 34, Charte.IVOIRE, 800, large - 16)
		var ligne := B.zone_ligne(bloc, Rect2(0, TETE, large, 150), "LockerDebutDecision", Liens._nom(app, id), func(): _ouvrir(app, id), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		Visuel.portrait(ligne, Rect2(16, 15, 120, 120), Liens._identite(app, id), Charte.DORE, true)
		var titre := B.texte(ligne, 160, 56, str(event.get("title", "Entretien")), 29, Charte.IVOIRE, 800, large - 400)
		Visages.serrer(titre)
		Vides.bouton(ligne, Rect2(large - 216, 42, 196, 66), "Décider", "LockerDebutDecider", false, func(): _ouvrir(app, id))
		Visages.serrer(B.texte(ligne, 160, 92, Kit.casse(Liens._nom(app, id)), 26, Charte.IVOIRE_2, 600, large - 400))
		y = TETE + 150.0 + Esp.BORD
	var voix: Array = data.get("players", []).filter(func(p: Variant) -> bool: return p is Dictionary and p.get("personality") is Dictionary and (p.personality.get("leadership") is int or p.personality.get("leadership") is float))
	voix.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if float(a.personality.leadership) != float(b.personality.leadership): return float(a.personality.leadership) > float(b.personality.leadership)
		return str(a.id) < str(b.id))
	if voix.is_empty():
		if y == 0.0 and not suite: B.texte(bloc, 8, 46, "Aucune décision pour l’instant", 34, Charte.IVOIRE, 800, large - 16)
		return
	var base := y + 46.0
	y += TETE
	var n := mini(voix.size(), int((zone.size.y - y + Esp.CARTE) / (122.0 + Esp.CARTE)))
	if n < 1: return
	B.texte(bloc, 8, base, "Les voix du groupe", 34, Charte.IVOIRE, 800, large - 16)
	var h := minf(170.0, (zone.size.y - y - Esp.CARTE * (n - 1)) / n)
	for i in n:
		var p: Dictionary = voix[i]
		var id := str(p.id)
		var identite := Liens._identite(app, id)
		var m := h / 2.0
		var ligne := B.zone_ligne(bloc, Rect2(0, y + i * (h + Esp.CARTE), large, h), "LockerDebutVoix_%d" % i, Liens._nom(app, id), func(): _ouvrir(app, id), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		ligne.set_meta("player_id", id)
		var cote := minf(h - 24.0, 120.0)
		Visuel.portrait(ligne, Rect2(16, m - cote / 2.0, cote, cote), identite, Charte.DORE if id == str(data.get("leaderId", "")) else Charte.VERT_CLAIR, true)
		var x := cote + 38.0
		Visages.serrer(B.texte(ligne, x, m - 2, Kit.casse(Liens._nom(app, id)), 31, Charte.IVOIRE, 800, large - x - 250))
		var mots: Array = []
		if id == str(data.get("leaderId", "")): mots.append("Relais pressenti")
		if not str(p.personality.get("trait", "")).is_empty(): mots.append(Caractere.texte(str(p.personality.trait)))
		Visages.serrer(B.texte(ligne, x, m + 32, " · ".join(mots), 25, Charte.IVOIRE_2, 600, large - x - 250))
		B.texte(ligne, large - 24, m - 6, "Leadership", 24, Charte.IVOIRE_2, 600, 150, HORIZONTAL_ALIGNMENT_RIGHT)
		B.texte(ligne, large - 24, m + 36, "★ %d" % int(p.personality.leadership), 36, Charte.DORE, 800, 150, HORIZONTAL_ALIGNMENT_RIGHT)
