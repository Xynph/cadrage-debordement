extends RefCounted
## Vestiaire › Entretiens et duos, « La carte des liens » (choix C de Léo, 07/12/2026, maquette
## captures/audit-esthetique-20261207/maquettes/vestiaire-entretiens/C.png).
## À gauche « À voir » (décision de la semaine dépliée, joueurs qui demandent à te voir, tensions) et les engagements ;
## au centre le groupe en réseau (liens suivis et rivalités du moteur : vert complices, pointillé neutre, rouge tension ;
## halo doré = à voir, étoile = relais) ; à droite le joueur choisi (satisfaction, condition, minutes, promesse, Discuter)
## et le duo choisi (lien, trois actions). Un clic sur un visage choisit le joueur, un clic sur un lien choisit le duo.
## Affichage seul : toutes les décisions passent par les commandes existantes du moteur (aucune donnée inventée ;
## pas de lien « neutre » entre deux joueurs que le moteur ne suit pas).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const V = preload("res://ui/relationships_visuals.gd")
const Link = preload("res://ui/entity_link.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")

const ZONE := Rect2(0, 439, 2248, 805)
const CHOIX := {"ecouter": "L'écouter", "cadrer": "Rappeler les exigences", "responsabiliser": "Lui donner un rôle"}
## Raisons « à voir » → [mot, couleur, icône].
const RAISONS := {
	"tension": ["Moral", Pastilles.ROUGE, "heart"], "fatigue": ["Fatigue", Pastilles.ORANGE, "heart"], "revelation": ["Temps de jeu", Pastilles.BLEU, "clock"],
	"contrat": ["Contrat", Charte.OR, "calendar"], "leadership": ["Rôle", Pastilles.VIOLET, "star"], "ambition": ["Projet", Pastilles.TURQUOISE, "flag"],
	"temps_jeu": ["Temps de jeu", Pastilles.BLEU, "clock"], "mecontent": ["Moral", Pastilles.ROUGE, "heart"], "cadre": ["Cadres", Pastilles.VIOLET, "star"],
	"promesse": ["Parole", Pastilles.ORANGE, "warning"], "rivalite": ["Rivalité", Pastilles.ROUGE, "warning"]}
const FILTRES := [["tous", "Tous"], ["avants", "Avants"], ["arrieres", "Arrières"], ["avoir", "À voir"]]
## Places des visages dans le réseau (centre du portrait, repère de la zone du réseau 1104 × 665).
const PLACES := [Vector2(150, 95), Vector2(380, 70), Vector2(610, 105), Vector2(840, 75), Vector2(1010, 150),
	Vector2(110, 330), Vector2(320, 300), Vector2(545, 335), Vector2(770, 310), Vector2(990, 375),
	Vector2(190, 560), Vector2(420, 565), Vector2(650, 545), Vector2(880, 570)]
const VISAGE := 96.0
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

## Visages montrés selon le filtre : joueur choisi, relais, à voir, joueurs liés, puis les moins satisfaits.
static func visages(app: Control, data: Dictionary, a_voir: Array, choisi: String, filtre: String) -> Array:
	var ordre: Array = []
	var ajouter := func(id: String):
		if not id.is_empty() and not (id in ordre) and not _suivi(data, id).is_empty(): ordre.append(id)
	if filtre != "avoir":
		ajouter.call(choisi)
		ajouter.call(str(data.get("leaderId", "")))
	for v: Dictionary in a_voir: ajouter.call(str(v.id))
	if filtre != "avoir":
		for l: Dictionary in liens(data):
			ajouter.call(str(l.a)); ajouter.call(str(l.b))
		var reste: Array = data.get("players", []).duplicate()
		reste.sort_custom(func(x, y): return float(x.get("score") if x.get("score") != null else 100) < float(y.get("score") if y.get("score") != null else 100))
		for p: Dictionary in reste: ajouter.call(str(p.get("id", "")))
	if filtre in ["avants", "arrieres"]:
		ordre = ordre.filter(func(id): return avant(str(_suivi(data, id).get("pos", ""))) == (filtre == "avants"))
	return ordre.slice(0, PLACES.size())

# ---- À voir (colonne de gauche) -----------------------------------------------------------------------------------

static func _a_voir(app: Control, racine: Control, data: Dictionary, a_voir: Array, choisi: String) -> void:
	var carte := D.panel(racine, Rect2(ZONE.position, Vector2(520, ZONE.size.y)), "À voir", "star", "", "VestiaireAVoir")
	if not a_voir.is_empty(): D.chip(carte, Rect2(456, 18, 44, 30), str(a_voir.size()), C.AMBER)
	var y := 72.0
	var bas := 618.0
	if a_voir.is_empty(): D.text(carte, 22, 112, "Personne à voir", 26, C.MUTED, 600, 476)
	for v: Dictionary in a_voir:
		var hauteur := 68.0
		var event: Variant = data.get("event")
		var deplie: bool = v.evenement and event is Dictionary
		var besoin := hauteur + (3 * 66.0 + 8.0 if deplie else 0.0)
		if y + besoin > bas: break
		_ligne_a_voir(app, carte, Rect2(16, y, 488, hauteur), v, str(v.id) == choisi)
		y += hauteur + 6
		if deplie:
			var context: Dictionary = data.get("context", {})
			var choices: Array = event.get("choices", [])
			for i in mini(3, choices.size()):
				var choice: Dictionary = choices[i]
				var cle := str(choice.get("id", ""))
				var action := func(): app._command("locker_room_decision", {"context": context, "eventKey": event.key, "choice": cle})
				var ligne := _reponse(cle, str(CHOIX.get(cle, choice.get("label", ""))), str(choice.get("detail", "")), action, bool(event.get("available", false)) and not app.waiting, "LockerDecision_" + cle)
				carte.add_child(ligne)
				D.place(ligne, Rect2(28, y, 476, 58))
				y += 66
			y += 8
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
		D.text(carte, zone.position.x + 14, zone.position.y + 100, "S%d" % (int(c.get("dueWeek", 0)) + 1), 20, Pastilles.ORANGE, 700, 124)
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
	var places := {}
	for i in montres.size(): places[montres[i]] = PLACES[i]
	var a_voir_ids := {}
	for v: Dictionary in a_voir: a_voir_ids[str(v.id)] = str(v.raison)
	var duo: Array = _duo_choisi(data, choisi, etat)
	var traits: Array = []
	for l: Dictionary in liens(data):
		if places.has(l.a) and places.has(l.b): traits.append([places[l.a], places[l.b], l.score, _meme_duo(duo, l.a, l.b), l])
	var dessiner := func():
		for t: Array in traits:
			var debut: Vector2 = t[0] * C.density
			var fin: Vector2 = t[1] * C.density
			var couleur := _couleur_lien(t[2])
			var epaisseur := maxf(2.0, C.px(4))
			if t[3]: zone.draw_line(debut, fin, Color(Charte.OR, .55), maxf(6.0, C.px(14)), true)
			if nature(t[2]) == "neutre": zone.draw_dashed_line(debut, fin, Color(couleur, .7), epaisseur, C.px(14), true, true)
			else: zone.draw_line(debut, fin, couleur, epaisseur, true)
	zone.draw.connect(dessiner)
	zone.queue_redraw()
	# Une pastille ronde au milieu de chaque lien : un clic choisit le duo.
	for t: Array in traits:
		var milieu: Vector2 = (t[0] + t[1]) / 2.0
		var lien: Dictionary = t[4]
		D.rect(zone, Rect2(milieu - Vector2(9, 9), Vector2(18, 18)), _couleur_lien(t[2]), 9, Charte.PANNEAU)
		var prendre := func():
			etat["duo"] = [str(lien.a), str(lien.b)]
			app._render()
		_zone(zone, Rect2(milieu - Vector2(20, 20), Vector2(40, 40)), "LienDuo_%s_%s" % [lien.a, lien.b], "%s · %s" % [_nom(app, lien.a), _nom(app, lien.b)], prendre)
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
		var nom := D.text(zone, centre.x, centre.y + VISAGE / 2 + 26, _famille(_nom(app, id)), 21, Charte.OR if a_voir_ids.has(id) else C.IVORY, 700, 214, HORIZONTAL_ALIGNMENT_CENTER)
		nom.name = "VestiaireNom_" + id
		D.bar(zone, Rect2(centre.x - 32, centre.y + VISAGE / 2 + 36, 64, 6), float(p.get("score", 0)) if p.get("score") != null else 0.0, V.teinte(p.get("score")))
		var bouton := _zone(zone, Rect2(centre - Vector2(VISAGE / 2, VISAGE / 2), Vector2(VISAGE, VISAGE + 44)), "RelationshipPortrait_" + id, "%s · satisfaction %s" % [_nom(app, id), G.n(p.get("score")) if p.get("score") != null else "—"], func(): choisir(app, id))
		CarteSurvol.lier(app, bouton, id, "squad")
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
	D.text(carte, 136, 62, _nom(app, id), 34, C.IVORY, 700, 436)
	_lien_fiche(app, carte, Rect2(132, 26, 436, 44), id, "RelationshipPlayerLink")
	var perso: Variant = p.get("personality")
	var morceaux: Array = []
	if not str(p.get("pos", identite.get("pos", ""))).is_empty(): morceaux.append(str(p.get("pos", identite.get("pos", ""))))
	if perso is Dictionary and not str(perso.get("trait", "")).is_empty(): morceaux.append(str(perso.trait))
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
	D.place(icone, Rect2(22, 256, 20, 20))
	D.text(carte, 50, 274, "LUI PROMETTRE · %s" % ("J%d" % derniere if derniere > 0 else "—"), 19, C.MUTED, 700, 360)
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
		for i in mini(3, options.size()):
			var option: Dictionary = options[i]
			var tuile := _promesse(int(option.get("minutes", 0)), func(): app._command("relationship_promise", {"context": context, "playerId": id, "target": option.id}), "Promise_" + str(option.id), bool(p.get("promiseAvailable", false)) and not app.waiting)
			carte.add_child(tuile)
			D.place(tuile, Rect2(22 + i * 186, 290, 174, 80))
	# Discuter (ou « Le recevoir » quand il a demandé à te voir) : le panneau de conversation à droite.
	var entretien: Control = load("res://ui/conversation_panneau.gd").carte(app, p)
	if entretien == null: entretien = load("res://ui/discussion_joueur.gd").bouton(app, p)
	carte.add_child(entretien)
	D.place(entretien, Rect2(22, 384, 548, 58))

# ---- Duo choisi (droite, bas) -------------------------------------------------------------------------------------

## Duo affiché : celui choisi (clic sur un lien ou sur un visage du duo), sinon le premier lien du joueur choisi,
## sinon le joueur choisi avec le relais (ou un autre joueur).
static func _duo_choisi(data: Dictionary, choisi: String, etat: Dictionary) -> Array:
	var duo: Variant = etat.get("duo")
	if duo is Array and duo.size() == 2 and not _suivi(data, str(duo[0])).is_empty() and not _suivi(data, str(duo[1])).is_empty() and str(duo[0]) != str(duo[1]): return [str(duo[0]), str(duo[1])]
	for l: Dictionary in liens(data):
		if l.a == choisi or l.b == choisi: return [str(l.a), str(l.b)]
	var relais := str(data.get("leaderId", ""))
	if not _suivi(data, relais).is_empty() and relais != choisi and not choisi.is_empty(): return [relais, choisi]
	for p: Dictionary in data.get("players", []):
		if str(p.get("id", "")) != choisi and not choisi.is_empty(): return [choisi, str(p.id)]
	return []

static func _duo(app: Control, racine: Control, data: Dictionary, choisi: String, etat: Dictionary) -> void:
	var carte := D.panel(racine, Rect2(1656, ZONE.position.y + 472, 592, ZONE.size.y - 472), "", "", "", "VestiaireDuo")
	var duo := _duo_choisi(data, choisi, etat)
	var icone := C.icon("people", 24, Charte.OR)
	carte.add_child(icone)
	D.place(icone, Rect2(22, 24, 24, 24))
	D.text(carte, 56, 46, "DUO", 26, C.IVORY, 700, 80)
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
	D.text(carte, 236, 34, _nom(app, duo[0]), 20, C.IVORY, 700, 334)
	D.text(carte, 236, 60, _nom(app, duo[1]), 20, C.IVORY, 700, 334)
	var lien: Dictionary = {}
	for l: Dictionary in liens(data):
		if _meme_duo(duo, l.a, l.b): lien = l
	D.text(carte, 22, 94, "LIEN", 17, C.MUTED, 700, 60)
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
		var ligne := _reponse(mode, str(action.get("label", "")), str(action.get("detail", "")), func(): app._command("relationship_duo", {"context": context, "mode": mode, "a": duo[0], "b": duo[1]}), bool(data.get("duoAvailable", false)) and not app.waiting, "DuoAction_" + mode)
		carte.add_child(ligne)
		D.place(ligne, Rect2(22, 116 + i * 68, 548, 58))

## Réponse à la décision de la semaine, sur une ligne : liseré, icône, mot, puis ses tendances en flèches seules
## (le texte du moteur, sans chiffre, reste en infobulle).
static func _reponse(cle: String, libelle: String, detail: String, action: Callable, actif: bool, id: String) -> PanelContainer:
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
	var expression := RegEx.create_from_string("([+\\-−])\\s*\\d+")
	for trouve in expression.search_all(detail):
		var monte := trouve.get_string(1) == "+"
		var fleche := C.label("▲" if monte else "▼", 20, Pastilles.VERT if monte else Pastilles.ROUGE, true, 800)
		fleche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(fleche)
	var suite := C.label("›", 24, Charte.IVOIRE_2, true, 700)
	suite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
