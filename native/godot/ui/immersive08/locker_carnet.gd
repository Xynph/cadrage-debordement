extends RefCounted
## Vestiaire › Engagements et historique, « Carnet du coach » (choix B de Léo, 07/12/2026, maquette
## captures/audit-esthetique-20261207/maquettes/vestiaire-historique/B.png et B-vide.png).
## Trois compteurs (tenus, en cours, rompus) et « Parole tenue » en anneau ; puis deux listes façon Effectif :
## les engagements (rôles confiés au vestiaire et promesses de temps de jeu) avec leur barre d'échéance, et le journal des
## décisions avec leur suite en ▲ / ▼ (après coup seulement). Vide : compteurs à 0, icône et lignes fantômes.
## Affichage seul : tout vient de la projection du moteur (`clubLife.relationships`).
const SemaineDate = preload("res://ui/semaine_date.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const Link = preload("res://ui/entity_link.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")

const TRI := "locker_carnet_tri"
const LIGNES := 8
## État → [mot, couleur, icône, rang de tri].
const ETATS := {"open": ["En cours", Pastilles.ORANGE, "clock", 0], "honored": ["Tenu", Pastilles.VERT, "check", 1], "broken": ["Rompu", Pastilles.ROUGE, "warning", 2],
	"expired": ["Clos", Charte.IVOIRE_2, "check", 3]}
## Suite d'une décision de vestiaire (après coup) : [mot, monte ?] ; mêmes sens que living-locker-room (CHOICES).
const SUITES := {"ecouter": [["satisf.", true], ["moral", true]], "cadrer": [["satisf.", false], ["conf.", true], ["moral", false]],
	"responsabiliser": [["satisf.", true], ["moral", true], ["engagement", true]]}
const CHOIX := {"ecouter": "L'écouter", "cadrer": "Rappeler les exigences", "responsabiliser": "Lui donner un rôle"}
const SUJETS := {"tension": ["heart", Pastilles.ROUGE], "fatigue": ["heart", Pastilles.ORANGE], "revelation": ["star", Pastilles.TURQUOISE],
	"contrat": ["calendar", Charte.OR], "leadership": ["star", Pastilles.VIOLET], "ambition": ["flag", Pastilles.BLEU]}

static func build(app: Control, canvas: Control, data: Dictionary) -> void:
	var racine := Control.new()
	racine.name = "VestiaireCarnet"
	racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(racine)
	D.place(racine, Rect2(0, 0, 2248, 1244))
	var lignes := engagements(data, app.model)
	_compteurs(racine, lignes)
	_engagements(app, racine, data, lignes)
	_journal(app, racine, data)
	for label: Label in racine.find_children("*", "Label", true, false): _tenir(label)

# ---- Données ------------------------------------------------------------------------------------------------------

## Tous les engagements : rôles confiés (commitments) et promesses de temps de jeu (en cours et passées).
## Chaque ligne : {id, sorte ("role" | "temps"), etat, minutes, le, echeance, avance (0..100), ordre}.
static func engagements(data: Dictionary, model: Dictionary = {}) -> Array:
	var lignes: Array = []
	var joueurs := {}
	for p: Dictionary in data.get("players", []): joueurs[str(p.get("id", ""))] = p
	var options := {}
	for o: Dictionary in data.get("promiseOptions", []): options[str(o.get("id", ""))] = int(o.get("minutes", 0))
	var commitments: Array = data.get("commitments", [])
	for i in commitments.size():
		var c: Dictionary = commitments[i]
		var id := str(c.get("playerId", ""))
		var etat := str(c.get("status", "open"))
		var avance := 100.0
		if etat == "open":
			var p: Dictionary = joueurs.get(id, {})
			var joue := float(p.get("minutes", 0)) - float(c.get("baseline", 0)) if p.get("minutes") != null else 0.0
			avance = clampf(joue / maxf(1.0, float(c.get("target", 60))) * 100.0, 0.0, 100.0)
		lignes.append({"id": id, "sorte": "role", "etat": etat, "minutes": int(c.get("target", 0)), "le": SemaineDate.debut(model, int(c.get("originWeek", c.get("dueWeek", 0) - 2))),
			"echeance": SemaineDate.echeance(model, int(c.get("dueWeek", 0)) + 1), "cle_echeance": float(c.get("dueWeek", 0)) * 100.0, "avance": avance, "ordre": 1000 + i})
	var n := 0
	for id: String in joueurs:
		var p: Dictionary = joueurs[id]
		var debut := ""
		for h: Variant in p.get("promiseHistory", []):
			if not h is Dictionary: continue
			n += 1
			var statut := str(h.get("status", ""))
			if statut == "promise":
				debut = SemaineDate.debut(model, int(h.get("round", 0)))
				continue
			if statut not in ["kept", "broken"]: continue
			lignes.append({"id": id, "sorte": "temps", "etat": "honored" if statut == "kept" else "broken", "minutes": int(options.get(str(h.get("target", "")), 0)),
				"le": debut if not debut.is_empty() else SemaineDate.debut(model, int(h.get("round", 0))), "echeance": SemaineDate.debut(model, int(h.get("round", 0))),
				"cle_echeance": float(h.get("season", 0)) * 10000.0 + float(h.get("round", 0)), "avance": 100.0, "ordre": n})
			debut = ""
		var promise: Variant = p.get("promise")
		if promise is Dictionary:
			lignes.append({"id": id, "sorte": "temps", "etat": "open", "minutes": int(options.get(str(promise.get("target", "")), 0)), "le": debut if not debut.is_empty() else "—",
				"echeance": "%d / 3" % int(promise.get("completed", 0)), "cle_echeance": 99999999.0, "avance": clampf(float(promise.get("completed", 0)) / 3.0 * 100.0, 0.0, 100.0), "ordre": 100000 + n})
	return lignes

static func compte(lignes: Array, etat: String) -> int:
	return lignes.filter(func(l): return l.etat == etat).size()

static func _identite(app: Control, id: String) -> Dictionary:
	for s: Dictionary in app.model.get("squad", []):
		if str(s.get("id", "")) == id: return s
	return {"id": id}

static func _nom(app: Control, id: String) -> String:
	return str(_identite(app, id).get("name", "Joueur parti du club"))

# ---- Compteurs ----------------------------------------------------------------------------------------------------

static func _compteurs(racine: Control, lignes: Array) -> void:
	var tenus := compte(lignes, "honored")
	var rompus := compte(lignes, "broken")
	var cartes := [["Tenus", tenus, Pastilles.VERT, "check"], ["En cours", compte(lignes, "open"), Pastilles.ORANGE, "clock"], ["Rompus", rompus, Pastilles.ROUGE, "warning"]]
	for i in cartes.size():
		var c: Array = cartes[i]
		var vide: bool = int(c[1]) == 0
		var couleur: Color = Charte.IVOIRE_2 if vide else c[2]
		var zone := Rect2(i * 566, 441, 550, 104)
		var fond := D.rect(racine, zone, Color(couleur, .06 if vide else .13), 18, Color(couleur, .18 if vide else .4))
		fond.name = "LockerCarnetCompteur_" + ["tenus", "encours", "rompus"][i]
		D.rect(racine, Rect2(zone.position + Vector2(24, 23), Vector2(58, 58)), Color(couleur, .25 if vide else 1.0), Charte.RAYON_PILULE)
		var icone := C.icon(c[3], 28, Charte.PANNEAU if not vide else Charte.IVOIRE_2)
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		racine.add_child(icone)
		D.place(icone, Rect2(zone.position + Vector2(39, 38), Vector2(28, 28)))
		D.text(racine, zone.position.x + 104, zone.position.y + 74, str(c[1]), 58, couleur, 800, 80)
		D.text(racine, zone.position.x + 104 + (36 if int(c[1]) < 10 else 64), zone.position.y + 64, str(c[0]).to_upper(), 23, couleur, 700, 260)
	# Parole tenue : tenus / (tenus + rompus), en anneau.
	var zone := Rect2(3 * 566, 441, 550, 104)
	var juges := tenus + rompus
	var part := float(tenus) / float(juges) if juges > 0 else 0.0
	var couleur := Pastilles.BLEU if juges > 0 else Charte.IVOIRE_2
	var fond := D.rect(racine, zone, Color(couleur, .13 if juges > 0 else .06), 18, Color(couleur, .4 if juges > 0 else .18))
	fond.name = "LockerCarnetParole"
	var anneau := Control.new()
	anneau.name = "LockerCarnetAnneau"
	anneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	racine.add_child(anneau)
	D.place(anneau, Rect2(zone.position + Vector2(20, 18), Vector2(68, 68)))
	var dessiner := func():
		var centre := anneau.size / 2.0
		var rayon := minf(centre.x, centre.y) - maxf(2.0, C.px(4))
		anneau.draw_arc(centre, rayon, 0, TAU, 48, Color(couleur, .25), maxf(2.0, C.px(7)), true)
		if part > 0: anneau.draw_arc(centre, rayon, -PI / 2, -PI / 2 + TAU * part, 48, couleur, maxf(2.0, C.px(7)), true)
	anneau.draw.connect(dessiner)
	D.text(racine, zone.position.x + 54, zone.position.y + 61, "%d/%d" % [tenus, juges] if juges > 0 else "—", 24, couleur, 800, 64, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(racine, zone.position.x + 110, zone.position.y + 44, "PAROLE TENUE", 21, couleur, 700, 420)
	var mot := "—"
	if juges > 0: mot = "Fiable" if part >= .75 else ("Correcte" if part >= .5 else "Fragile")
	D.text(racine, zone.position.x + 110, zone.position.y + 84, mot, 36, couleur, 700, 420)

# ---- Engagements --------------------------------------------------------------------------------------------------

static func _engagements(app: Control, racine: Control, data: Dictionary, lignes: Array) -> void:
	var carte := D.panel(racine, Rect2(0, 561, 1328, 683), "Engagements", "calendar", str(lignes.size()), "LockerCommitmentHistory")
	var tri := str(app.management_ui.get(TRI, ""))
	var ranges := lignes.duplicate()
	var comparer := func(a, b) -> bool:
		match tri:
			"joueur": return _nom(app, a.id) < _nom(app, b.id)
			"echeance": return float(a.cle_echeance) < float(b.cle_echeance)
			"etat": return int(ETATS.get(a.etat, ETATS.expired)[3]) < int(ETATS.get(b.etat, ETATS.expired)[3])
		var oa := 0 if a.etat == "open" else 1
		var ob := 0 if b.etat == "open" else 1
		return oa < ob if oa != ob else int(a.ordre) > int(b.ordre)
	ranges.sort_custom(comparer)
	var colonnes := [["Joueur", 22, "joueur"], ["Promesse", 430, ""], ["Le", 712, ""], ["Échéance", 800, "echeance"], ["État", 1140, "etat"]]
	for col: Array in colonnes:
		var titre: String = str(col[0]).to_upper() + (" ⇅" if not str(col[2]).is_empty() else "")
		var etiquette := D.text(carte, col[1], 94, titre, 17, Charte.OR if tri == col[2] and not tri.is_empty() else C.MUTED, 700, 180)
		if not str(col[2]).is_empty():
			var cle: String = col[2]
			var trier := func():
				app.management_ui[TRI] = "" if app.management_ui.get(TRI, "") == cle else cle
				app._render()
				U.focus(app, "LockerCarnetTri_" + cle)
			_zone(carte, Rect2(col[1] - 8, 68, 160, 36), "LockerCarnetTri_" + cle, "Trier : " + str(col[0]), trier)
		etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.line(carte, Vector2(16, 108), Vector2(1312, 108), Color(C.LINE, .8))
	if ranges.is_empty():
		_vide(carte, Rect2(16, 108, 1296, 560), "calendar", 5)
		return
	var page := _page(app, carte, "engagements", ranges.size(), LIGNES, Rect2(1180, 112 + (LIGNES - 1) * 70 + 12, 130, 44))
	for i in page.size():
		_ligne_engagement(app, carte, ranges[page[i]], 112 + i * 70, i)

## Lignes de la page en cours ; s'il y en a trop, la dernière place devient « +N » (page suivante), puis « ‹ » au bout
## pour revenir à la première. Rend les indices à montrer.
static func _page(app: Control, carte: Control, cle: String, total: int, places: int, bouton: Rect2) -> Array:
	var indices: Array = []
	if total <= places:
		for i in total: indices.append(i)
		return indices
	var par_page := places - 1
	var pages := ceili(float(total) / par_page)
	var etat_cle := "locker_carnet_page_" + cle
	var page := clampi(int(app.management_ui.get(etat_cle, 0)), 0, pages - 1)
	for i in range(page * par_page, mini(total, (page + 1) * par_page)): indices.append(i)
	var reste := total - (page + 1) * par_page
	var suivante := func():
		app.management_ui[etat_cle] = page + 1 if reste > 0 else 0
		app._render()
		U.focus(app, "LockerCarnetPlus_" + cle)
	var plus := D.button(carte, bouton, "+%d" % reste if reste > 0 else "‹", suivante, false, "arrow", true, U.GREEN, "LockerCarnetPlus_" + cle)
	C.style_bouton_contour(plus, 18)
	return indices

static func _ligne_engagement(app: Control, carte: Control, l: Dictionary, y: float, i: int) -> void:
	var id := str(l.id)
	var etat: Array = ETATS.get(str(l.etat), ETATS.expired)
	_visage(carte, app, id, Vector2(50, y + 34), 50, etat[1])
	var identite := _identite(app, id)
	D.text(carte, 88, y + 32, _nom(app, id), 24, C.IVORY, 700, 320)
	D.text(carte, 88, y + 56, str(identite.get("pos", "")), 17, C.MUTED, 600, 320)
	_lien_fiche(app, carte, Rect2(18, y + 6, 400, 58), id, "LockerCarnetJoueur_%d" % i)
	var role: bool = l.sorte == "role"
	var couleur := Pastilles.VIOLET if role else Pastilles.BLEU
	var promesse := ("Rôle · %d min" if role else "%d min · 3 matchs") % int(l.minutes) if int(l.minutes) > 0 else ("Rôle" if role else "Temps de jeu")
	var pastille := D.rect(carte, Rect2(430, y + 18, 262, 34), Color(couleur, .16), 10)
	pastille.name = "LockerCarnetPromesse_%d" % i
	var icone := C.icon("star" if role else "clock", 18, couleur)
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pastille.add_child(icone)
	D.place(icone, Rect2(12, 8, 18, 18))
	D.text(pastille, 38, 24, promesse.to_upper(), 18, couleur, 700, 216)
	D.text(carte, 712, y + 42, str(l.le), 21, C.MUTED, 700, 84)
	var barre: Color = Pastilles.ORANGE if l.etat == "open" else etat[1]
	D.bar(carte, Rect2(800, y + 32, 240, 8), float(l.avance), barre)
	D.text(carte, 1052, y + 42, str(l.echeance), 21, barre, 700, 84)
	var puce := D.rect(carte, Rect2(1140, y + 18, 168, 34), Color(etat[1], .16), 17)
	puce.name = "LockerCarnetEtat_%d" % i
	var symbole := C.icon(etat[2], 16, etat[1])
	symbole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	puce.add_child(symbole)
	D.place(symbole, Rect2(24, 9, 16, 16))
	D.text(puce, 46, 24, str(etat[0]).to_upper(), 18, etat[1], 700, 116)
	D.line(carte, Vector2(16, y + 68), Vector2(1312, y + 68), Color(C.LINE, .55))

# ---- Journal ------------------------------------------------------------------------------------------------------

static func _journal(app: Control, racine: Control, data: Dictionary) -> void:
	var events: Array = data.get("history", [])
	var carte := D.panel(racine, Rect2(1344, 561, 904, 683), "Journal du vestiaire", "clock", str(events.size()), "LockerDecisionHistory")
	D.text(carte, 24, 94, "SEM.", 17, C.MUTED, 700, 80)
	D.text(carte, 126, 94, "DÉCISION · CHOIX · SUITE", 17, C.MUTED, 700, 500)
	D.text(carte, 882, 94, "JOUEUR", 17, C.MUTED, 700, 120, HORIZONTAL_ALIGNMENT_RIGHT)
	D.line(carte, Vector2(16, 108), Vector2(888, 108), Color(C.LINE, .8))
	if events.is_empty():
		_vide(carte, Rect2(16, 108, 872, 560), "clock", 5)
		return
	# Hauteur de ligne selon la vraie hauteur des pastilles (à 1280 × 720 le plancher de police les grandit) : les filets
	# et le titre suivant ne les touchent jamais ; moins de lignes par page si besoin.
	var serre := C.density < .6
	var essai := _suite(str(events[0].get("choice", "")), serre)
	carte.add_child(essai)
	var hauteur_pastilles := essai.get_combined_minimum_size().y / C.density
	carte.remove_child(essai)
	essai.free()
	var h := maxf(70.0, ceilf(38.0 + hauteur_pastilles + 8.0))
	var places := maxi(2, int(floor((683.0 - 112.0 - 4.0) / h)))
	var page := _page(app, carte, "journal", events.size(), places, Rect2(756, 112 + (places - 1) * h + (h - 44) / 2.0, 130, 44))
	for i in page.size():
		var e: Dictionary = events[page[i]]
		var y := 112.0 + i * h
		var sujet: Array = SUJETS.get(str(e.get("kind", "")), ["info", Pastilles.BLEU])
		var semaine := D.text(carte, 20, y + h / 2.0 + 8, SemaineDate.debut(app.model, int(e.get("week", 0))), 20, sujet[1], 800, 84)
		semaine.name = "LockerCarnetSemaine_%d" % i
		semaine.tooltip_text = "Saison %s" % G.season_label(e.get("season", "—"))
		semaine.mouse_filter = Control.MOUSE_FILTER_PASS
		D.rect(carte, Rect2(110, y + (h - 46) / 2.0, 46, 46), sujet[1], Charte.RAYON_PILULE)
		var icone := C.icon(sujet[0], 22, Charte.PANNEAU)
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(icone)
		D.place(icone, Rect2(122, y + (h - 22) / 2.0, 22, 22))
		# À 1280 × 720 (pastilles en flèches seules) le titre prend toute la ligne et le nom descend à côté des flèches.
		D.text(carte, 172, y + 30, str(e.get("title", "Entretien")), 22, C.IVORY, 700, 646 if serre else 418)
		var rangee := _suite(str(e.get("choice", "")), serre)
		rangee.name = "LockerCarnetSuite_%d" % i
		carte.add_child(rangee)
		D.place(rangee, Rect2(172, y + 38, 440 if serre else 650, hauteur_pastilles))
		# Le joueur : nom court et visage ; un clic ouvre sa fiche, le (i) (à gauche du nom) sa carte.
		var id := str(e.get("playerId", ""))
		var ligne_nom := y + 38.0 + hauteur_pastilles * .72 if serre else y + 30.0
		var nom := D.text(carte, 818, ligne_nom, _court(_nom(app, id)), 20, C.IVORY, 700, 180, HORIZONTAL_ALIGNMENT_RIGHT)
		nom.name = "LockerCarnetJournalNom_%d" % i
		_visage(carte, app, id, Vector2(858, y + h / 2.0), 44, Charte.FILET)
		_lien_fiche(app, carte, Rect2(596, y + 4, 290, h - 8), id, "LockerCarnetJournalJoueur_%d" % i, true)
		D.line(carte, Vector2(16, y + h - 2), Vector2(888, y + h - 2), Color(C.LINE, .55))

## Choix fait, puis sa suite en ▲ / ▼ ; à 1280 × 720 la flèche seule, le mot en infobulle.
static func _suite(choix: String, serre: bool) -> HBoxContainer:
	var rangee := C.h(6)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(Pastilles.pastille(str(CHOIX.get(choix, "Décision consignée")).to_upper(), Charte.IVOIRE, "", str(CHOIX.get(choix, "")), 13))
	for s: Array in SUITES.get(choix, []):
		var mot := "%s %s" % ["▲" if s[1] else "▼", s[0]]
		rangee.add_child(Pastilles.pastille(mot.left(1) if serre else mot, Pastilles.VERT if s[1] else Pastilles.ROUGE, "", mot, 13))
	return rangee

## « Liam Tarrant » → « L. Tarrant ».
static func _court(nom: String) -> String:
	var mots := nom.split(" ", false)
	if mots.size() < 2: return nom
	return "%s. %s" % [mots[0].substr(0, 1), " ".join(mots.slice(1))]

# ---- Outils -------------------------------------------------------------------------------------------------------

## État vide : grande icône et lignes fantômes.
static func _vide(carte: Control, zone: Rect2, icone_id: String, lignes: int) -> void:
	var icone := C.icon(icone_id, 76, Color(Charte.IVOIRE_2, .55))
	icone.name = "LockerCarnetVide"
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(icone)
	D.place(icone, Rect2(zone.position.x + zone.size.x / 2 - 38, zone.position.y + 44, 76, 76))
	D.line(carte, Vector2(zone.position.x, zone.position.y + 172), Vector2(zone.end.x, zone.position.y + 172), Color(C.LINE, .8))
	for i in lignes - 1:
		var y := zone.position.y + 180 + i * 70
		D.rect(carte, Rect2(zone.position.x + 12, y + 12, 44, 44), Color.TRANSPARENT, Charte.RAYON_PILULE, Color(Charte.IVOIRE_2, .25))
		D.rect(carte, Rect2(zone.position.x + 72, y + 30, 150 + (i % 3) * 30, 10), Color(Charte.IVOIRE_2, .12), 5)
		D.rect(carte, Rect2(zone.end.x - 290, y + 30, 160, 10), Color(Charte.IVOIRE_2, .12), 5)
		D.rect(carte, Rect2(zone.end.x - 110, y + 30, 90, 10), Color(Charte.IVOIRE_2, .12), 5)
		D.line(carte, Vector2(zone.position.x, y + 68), Vector2(zone.end.x, y + 68), Color(C.LINE, .45))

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
	vide.set_corner_radius_all(C.px(10))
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

## Zone qui ouvre la fiche du joueur (clic) ; son (i) montre sa carte. `info_a_gauche` : le (i) au bord gauche, loin du
## visage posé à droite (un clic sur le visage ouvre toujours la fiche).
static func _lien_fiche(app: Control, parent: Control, zone: Rect2, id: String, nom: String, info_a_gauche: bool = false) -> void:
	if id.is_empty() or not Link.available(app, "player", id): return
	var bouton := Link.styled_button(parent, zone, "", 18, C.IVORY, nom)
	Link.bind(bouton, app, {"kind": "player", "id": id}, _nom(app, id))
	if info_a_gauche: bouton.set_meta("info_a", Vector2(2, (C.px(zone.size.y) - maxf(14.0, C.px(18))) / 2.0))
	CarteSurvol.lier_info(app, bouton, id, "squad", Callable(), true)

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
