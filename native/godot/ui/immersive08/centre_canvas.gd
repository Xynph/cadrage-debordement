extends Control
## Coque illustrée du Centre, autour des mêmes parcours et contrôles métier.
const Copy = preload("res://ui/management_copy.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Reperes = preload("res://ui/immersive08/reperes.gd")
const BanqueImages = preload("res://ui/banque_images.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Academy = preload("res://ui/academy_pathways_view.gd")
const Juniors = preload("res://ui/immersive08/centre_juniors.gd")
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const GREEN = Color("64e896")
const GOLD = Color("f8cd73")
const ACCENT = Color("09673e")
const Charte = preload("res://ui/charte.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Notation = preload("res://ui/notation_staff.gd")
const K = preload("res://ui/player_knowledge_text.gd")
const Y_CORPS := 178.0
const LIGNE_PARCOURS := 58.0
var app: Control
var data: Dictionary
var state: Dictionary

static func build(application: Control, canvas: Control) -> void:
	var page := new()
	page.app = application
	page.name = "ImmersiveCentre"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	D.place(page, Rect2(0, 0, 2248, 1230))
	page._build()

func _build() -> void:
	data = app.model.get("clubLife", {}).get("academyPathways", {})
	if not app.management_ui.get("immersive_centre") is Dictionary:
		app.management_ui.immersive_centre = {"tab":"","scroll":{}}
	state = app.management_ui.immersive_centre
	var club: Variant = app.model.get("club", {}).get("id")
	if state.get("club") != club:
		state.clear()
		state.merge({"club":club,"tab":"","scroll":{}})
	# Parcours actifs : page façon Effectif, pleine largeur (choix de Léo du 22/11/2026). Sinon : héros et aperçu.
	if data.get("active", false):
		Visuel.construire(app, self)
		return
	# Parcours à activer : listes à lignes façon Effectif (29/11/2026, « pas de tuiles empilées ») : bandeau voilé,
	# trois parcours en lignes, activation, Espoirs à surveiller ; à droite quelques tuiles chiffres.
	_hero()
	var surface := D.panel(self, Rect2(0, Y_CORPS, 1513, 1223 - Y_CORPS), "", "", "", "CentreWorkbench")
	surface.clip_contents = true
	_preview(surface)
	_summary()

func _reconstruire() -> void:
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	_build()

func _hero() -> void:
	var hero := D.panel(self, Rect2(0, 0, 2248, 160), "", "", "", "CentreHero")
	hero.clip_contents = true
	# Une seule bannière, voilée et fondue (plus de grandes photos qui mangent l'écran).
	var banniere := D.photo(hero, "academy-training", Rect2(940, 0, 1308, 160), .35)
	D.fade_photo_edges(banniere)
	banniere.modulate = Color(1, 1, 1, .42)
	banniere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.heading = D.text(hero, 28, 86, "CENTRE DE FORMATION", 62, C.IVORY, 800, 1000)
	app.heading.add_theme_font_override("font", C.Charte.TITRE_FICHE)
	var ouvert: bool = data.get("available", false)
	var etat := Reperes.pastille(hero, 28, 134, _pathway_status(), Reperes.ORANGE if ouvert else Reperes.BLEU, "lock" if ouvert else "calendar", "CentreEtat")
	D.text(hero, 28 + etat.size.x / C.density + 18, 134, G.club_name(app.model.club), 22, C.MUTED, 500, 700, HORIZONTAL_ALIGNMENT_LEFT, true)
	var retour := D.button(hero, Rect2(1830, 52, 398, 56), "Revenir à la formation", func(): app._navigate("Formation"), false, "arrow", false, ACCENT, "CentreBackFormation")
	retour.add_theme_font_override("font", C.BOLD)
	retour.add_theme_font_size_override("font_size", C.font_px(26))

func _pathway_status() -> String:
	if not data.get("available", false): return "Relève suivie en formation"
	return "Parcours actifs" if data.get("active", false) else "Parcours à activer"

func _preview(surface: Panel) -> void:
	var open: bool = data.get("available", false)
	var joueurs: Array = data.get("players", [])
	D.text(surface, 30, 50, "LES PARCOURS DU CENTRE", 26, C.IVORY, 700, 900)
	# Une ligne par parcours : pastille de couleur, nom, état, repère chiffré, « i » ; clic = le parcours.
	var offers := [
		["Detection", "Détection", "search", Reperes.BLEU, "Mener la campagne de détection du centre pour préparer la prochaine génération.", "Espoirs"],
		["Mentoring", "Mentorat", "people", Reperes.VIOLET, "Associer un Espoir à un joueur senior du même poste et suivre son accompagnement.", "postes"],
		["Junior", "Compétition junior", "trophy", Reperes.TURQUOISE, "Préparer les rencontres juniors et suivre leur calendrier, distinct du championnat professionnel.", "matchs"],
	]
	for colonne: Array in [[89.0, "PARCOURS"], [620.0, "ÉTAT"], [1060.0, "REPÈRE"]]:
		D.text(surface, colonne[0], 92, colonne[1], 17, Charte.IVOIRE_3, 700, 300)
	for i in offers.size():
		var offer: Array = offers[i]
		var couleur: Color = offer[3]
		var ligne := D.rect(surface, Rect2(25, 104 + i * (LIGNE_PARCOURS + 6), 1463, LIGNE_PARCOURS), Color(couleur, .07), 12)
		ligne.name = "CentreOffer" + str(offer[0])
		D.rect(ligne, Rect2(0, 10, 5, LIGNE_PARCOURS - 20), couleur, 3)
		var disque := D.rect(ligne, Rect2(20, 9, 40, 40), Color(couleur, .2), 999)
		var icon := C.icon(offer[2], 24, couleur)
		disque.add_child(icon)
		D.place(icon, Rect2(8, 8, 24, 24))
		D.text(ligne, 74, 39, offer[1], 26, C.IVORY, 700, 500)
		if open: Reperes.pastille(ligne, 595, 39, "À activer", Reperes.ORANGE, "lock", "CentreOffer%sEtat" % offer[0], 18)
		else: Reperes.pastille(ligne, 595, 39, "AU CALENDRIER DES ESPOIRS", Reperes.BLEU, "calendar", "", 18)
		D.text(ligne, 1110, 41, G.n(_repere(str(offer[0]), joueurs)), 30, couleur, 800, 90, HORIZONTAL_ALIGNMENT_RIGHT)
		D.text(ligne, 1122, 39, offer[5], 19, C.MUTED, 600, 200, HORIZONTAL_ALIGNMENT_LEFT, true)
		# Chaque ligne mène quelque part (décision de Léo du 21/11/2026) ; le « i » reste au-dessus du bouton.
		Pieces.rendre_cliquable(ligne, Vector2(1463, LIGNE_PARCOURS), _destination(str(offer[0])), "CentreOffer%sLien" % offer[0], str(offer[1]), "", 12)
		Pieces.info(ligne, 1418, 16, str(offer[4]), "CentreAide" + str(offer[0]))
	var y_action := 104 + 3 * (LIGNE_PARCOURS + 6) + 8.0
	var bandeau := D.rect(surface, Rect2(25, y_action, 1463, 76), Charte.PANNEAU_2, 12)
	bandeau.name = "CentreActivation" if open else "CentreFollow"
	var compte := Reperes.pastille(bandeau, 22, 48, "%s Espoirs" % G.n(joueurs.size()), Reperes.VERT, "people", "CentreEspoirsCompte")
	if not open:
		var go := D.button(bandeau, Rect2(1060, 10, 390, 56), "Consulter les Espoirs", func(): app._navigate("Formation"), false, "arrow", false, ACCENT, "CentreUnavailableFormation")
		go.add_theme_font_override("font", C.BOLD)
		go.add_theme_font_size_override("font_size", C.font_px(26))
	else:
		if data.get("locked", false): Reperes.pastille(bandeau, 22 + compte.size.x / C.density + 12, 48, "Indisponible", Reperes.ROUGE, "lock", "CentreVerrou")
		# Action claire mais sans aplat doré (réservé à « Continuer ») : bouton à contour.
		var action := Academy._action(bandeau, app, data, "ACTIVER LES PARCOURS", "academy_activate", {}, 0)
		action.set_meta("carnet_selected", true)
		C.style_bouton_contour(action, 26)
		action.add_theme_font_override("font", C.BOLD)
		action.add_theme_font_size_override("font_size", C.font_px(26))
		D.place(action, Rect2(1060, 10, 390, 56))
	_espoirs(surface, y_action + 76 + 18, joueurs)

## Repère chiffré d'un parcours, lu du moteur (jamais l'effet attendu) : Espoirs à renouveler, postes couverts par
## les Espoirs (le mentorat associe un senior du même poste), matchs juniors joués.
func _repere(offre: String, joueurs: Array) -> int:
	match offre:
		"Detection": return joueurs.size()
		"Mentoring":
			var postes := {}
			for p: Dictionary in joueurs: postes[str(p.get("pos", ""))] = true
			return postes.size()
	var resultats: Dictionary = app.model.get("clubLife", {}).get("youthMatches", {}).get("results", {})
	return (resultats.get("crabos", []) as Array).size() + (resultats.get("espoirs", []) as Array).size()

## Espoirs à surveiller : liste triable du gabarit de l'Effectif (mêmes colonnes que l'onglet Parcours actif).
func _espoirs(surface: Panel, y: float, joueurs: Array) -> void:
	var ctx := {"app": app, "page": self, "data": data, "state": state, "onglet": "Attente", "racine": surface}
	ctx.reconstruire = func(): _reconstruire()
	var colonnes := [
		{"k": "nom", "t": "JOUEUR", "x": 16.0, "w": 400.0, "tri": true, "desc": false},
		{"k": "poste", "t": "POSTE", "x": 440.0, "w": 250.0, "tri": true, "desc": false},
		{"k": "age", "t": "ÂGE", "x": 700.0, "w": 60.0, "a": HORIZONTAL_ALIGNMENT_RIGHT, "tri": true},
		{"k": "niv", "t": "NIV.", "x": 790.0, "w": 80.0, "a": HORIZONTAL_ALIGNMENT_RIGHT, "tri": true},
		{"k": "pot", "t": "POT.", "x": 900.0, "w": 100.0, "a": HORIZONTAL_ALIGNMENT_RIGHT, "tri": true},
		{"k": "etape", "t": "CATÉGORIE", "x": 1050.0, "w": 230.0, "tri": true, "desc": false},
		{"k": "cond", "t": "COND.", "x": 1330.0, "w": 90.0, "a": HORIZONTAL_ALIGNMENT_RIGHT, "tri": true},
	]
	var cellule := func(ligne: Control, col: Dictionary, p: Dictionary, h: float, base: float):
		var x: float = col.ax
		var w: float = col.w
		var a: HorizontalAlignment = col.get("a", HORIZONTAL_ALIGNMENT_LEFT)
		match str(col.k):
			"nom": _nom_lie(ligne, x, h, base, p, w)
			"poste": Visuel.texte(ligne, x, base, str(p.get("pos", "")), 19, Charte.IVOIRE, w, a, 500)
			"age": Visuel.texte(ligne, x, base, G.n(p.get("age", 0)), 19, Charte.IVOIRE_2, w, a, 500)
			"niv", "pot": _lettre(ligne, float(col.x) + w / 2.0, h / 2.0, p, "rating" if col.k == "niv" else "potential", 32)
			"etape":
				for e: Array in Visuel.ETAPES:
					if e[0] == Visuel.etape(p): Reperes.pastille(ligne, x, base, str(e[1]), e[2], "", "", 17)
			"cond":
				var cd := float(p.get("condition", 0))
				Visuel.texte(ligne, x, base, "%d %%" % int(cd), 19, Charte.CONDITION if cd >= 85 else (Charte.INTENSIF if cd >= 60 else Charte.PERTE), w, a, 600)
	var cle := func(p: Dictionary, k: String) -> Variant:
		match k:
			"nom": return str(p.get("name", ""))
			"poste": return str(p.get("pos", ""))
			"age": return int(p.get("age", 0))
			"niv": return Visuel.valeur(p, "rating")
			"pot": return Visuel.valeur(p, "potential")
			"etape": return Visuel.etape(p)
			"cond": return float(p.get("condition", 0))
		return null
	var zone := Rect2(25, y, 1463, 1223 - Y_CORPS - y - 18)
	Visuel.liste(ctx, zone, 52, colonnes, joueurs, cellule, cle, func(p: Dictionary, _l: Control): _fiche(str(p.get("id", ""))), func(_p: Dictionary, rang: int): return "CentreEspoir%d" % rang, "CentreEspoirsListe", [], ["pot", true])
	D.text(surface, 30, y + 36, "ESPOIRS À SURVEILLER", 22, C.IVORY, 700, 600)

## Fiche complète d'un Espoir (clic sur la ligne ou le nom) : fiche commune de l'académie (Formation › fiche joueur).
func _fiche(id: String) -> void:
	if id.is_empty(): return
	app.navigation_controller.open_entity({"kind": "academy", "id": id})

## Visage + nom ; « i » juste après le nom (mini-fiche après 0,5 s, mécanisme commun) ; le clic garde la fiche complète.
func _nom_lie(ligne: Control, x: float, h: float, base: float, p: Dictionary, largeur: float) -> void:
	Visuel.portrait(ligne, Rect2(x, (h - 30) / 2.0, 31, 30), p)
	var nom := str(p.get("name", ""))
	var l := minf(largeur - 70, Visuel.largeur(nom, 20))
	var t := Visuel.texte(ligne, x + 42, base, nom, 20, Charte.IVOIRE, l + 2)
	t.name = "CentreNom"
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	CarteSurvol.lier_info(app, t, str(p.get("id", "")), "academy")

## Pastille ronde à lettre du staff (Niveau : simple ou double ; Potentiel : simple), centrée sur `cx`, comme l'Effectif.
func _lettre(parent: Control, cx: float, cy: float, p: Dictionary, champ: String, taille: float) -> void:
	var l: Dictionary = Notation.lettre_champ(p, champ, K.owned(p, true))
	if champ == "rating":
		Notation.pastille_note(parent, cx - Notation.largeur_note(l, taille) / 2.0, cy, l, taille, "CentreNiveau")
	else:
		Notation.pastille(parent, cx - taille / 2.0, cy, int(l.bas), taille, "CentrePotentiel")

## Destination de chaque carte : Détection → Recrutement › Relève (jeunes des centres et petits clubs),
## Mentorat → Staff › Mentorat (un membre du staff accompagne un jeune), Compétition junior → petite fenêtre des
## matchs Crabos et Espoirs.
func _destination(offre: String) -> Callable:
	match offre:
		"Detection": return func(): load("res://ui/immersive08/recruitment_pages.gd").ouvrir(app, "releve")
		"Mentoring": return func(): load("res://ui/immersive08/club_pages.gd").ouvrir(app, "mentorat")
	return func(): Juniors.ouvrir(app, self)

## Pastille dont la largeur suit son texte à la densité réelle (plancher de police 12 px en 1280 × 720) :
## jamais de points de suspension, au plus `limit` unités du gabarit.
func _chip_fitted(parent: Control, at: Vector2, caption: String, color: Color, limit: float) -> Panel:
	var pixels := C.font_px(19)
	var measured := C.font(600).get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var width := clampf(ceilf(measured / maxf(C.density, .01)) + 30.0, 238.0, limit)
	return D.chip(parent, Rect2(at.x, at.y, width, 30), caption, color)

func _note(parent: Control, rectangle: Rect2, text: String, pixels: int) -> void:
	var label := C.wrap("", pixels, C.MUTED)
	parent.add_child(label)
	D.place(label, rectangle)
	label.text = text

func _summary() -> void:
	var joueurs: Array = data.get("players", [])
	# Lignes « icône, libellé, chiffre coloré » (bloc Groupe de l'Effectif), plus de pile de tuiles : Espoirs suivis
	# puis les trois tranches d'âge (mêmes couleurs que la pastille de catégorie de la liste).
	var panel := D.panel(self, Rect2(1531, Y_CORPS, 717, 455), "Le tableau du centre", "school", "", "CentreStatus")
	var rangs := [["people", "Espoirs suivis", joueurs.size(), Reperes.VERT, "CentreTuileEspoirs"]]
	for e: Array in Visuel.ETAPES:
		rangs.append(["calendar", str(e[1]), joueurs.filter(func(p: Dictionary): return Visuel.etape(p) == e[0]).size(), e[2], "CentreAge_%sLien" % e[0]])
	for i in rangs.size():
		var r: Array = rangs[i]
		_rangee(panel, 66 + i * 46.0, r[0], r[1], G.n(r[2]), r[3], func(): app._navigate("Formation"), r[4])
	D.line(panel, Vector2(17, 262), Vector2(699, 262))
	D.text(panel, 22, 300, "SAISON JUNIOR", 22, C.IVORY, 700, 660)
	# Bilan des Crabos et des Espoirs (victoires lues du moteur), clic = petite fenêtre Compétition junior.
	var resultats: Dictionary = app.model.get("clubLife", {}).get("youthMatches", {}).get("results", {})
	var x := 22.0
	for cat: Array in [["Crabos", "crabos", Reperes.TURQUOISE], ["Espoirs", "espoirs", Reperes.BLEU]]:
		var liste: Array = resultats.get(cat[1], [])
		var gagnes := liste.filter(func(r: Dictionary) -> bool: return int(r.get("for", 0)) > int(r.get("against", 0))).size()
		var p := Reperes.pastille(panel, x, 344,"%s ▲ %d / %d" % [cat[0], gagnes, liste.size()], cat[2], "trophy", "CentreSaison" + str(cat[0]))
		var zone := Control.new()
		zone.name = "CentreSaison%sZone" % cat[0]
		zone.mouse_filter = Control.MOUSE_FILTER_PASS
		panel.add_child(zone)
		# Zone de clic plus haute que la pastille (30 unités) : au moins 24 px affichés en 1280 × 720 (50 unités).
		var zone_taille := Vector2(p.size.x / C.density, 50.0)
		D.place(zone, Rect2(p.position / C.density - Vector2(0, 10), zone_taille))
		Pieces.rendre_cliquable(zone, zone_taille, func(): Juniors.ouvrir(app, self), "CentreSaison%sLien" % cat[0], "Saison junior, %s" % cat[0], "", 8)
		x += p.size.x / C.density + 12
	D.button(panel, Rect2(21, 378, 676, 55), "Consulter les Espoirs", func(): app._navigate("Formation"), false, "arrow", false, ACCENT, "CentreOpenAcademy")
	# De l'académie à l'équipe première : mêmes lignes (places pro libres, effectif pro, retours de prêt), sans photo.
	var y_bas := Y_CORPS + 455 + 18
	var lower := D.panel(self, Rect2(1531, y_bas, 717, 1223 - y_bas), "De l’académie à l’équipe première", "trophy", "", "CentreDevelopment")
	var places := G.n(data.get("places", "—"))
	var zone_places := _rangee(lower, 66, "trophy", "Places pro libres", places, Reperes.VERT, func(): app._navigate("Effectif"), "CentrePlacesLien")
	zone_places.name = "CentrePlaces"
	Pieces.info(zone_places, 540, 8, "La capacité tient compte des places réservées aux retours de prêt", "CentreAidePlaces")
	_rangee(lower, 112, "people", "Effectif pro", "%s / %s" % [G.n(data.get("occupied", "—")), G.n(data.get("capacity", "—"))], Reperes.BLEU, func(): app._navigate("Effectif"), "CentreEffectifProLien")
	_rangee(lower, 158, "calendar", "Retours de prêt", G.n(data.get("reserved", 0)), Reperes.VIOLET, func(): app._navigate("Effectif"), "CentrePretsLien")
	# Les plus proches du passage pro : Espoirs de 20 ans et plus, meilleur potentiel montré d'abord (lettre du staff).
	var proches := joueurs.filter(func(p: Dictionary): return Visuel.etape(p) == "u20")
	proches.sort_custom(func(a: Dictionary, b: Dictionary): return Visuel.valeur(a, "potential") > Visuel.valeur(b, "potential"))
	D.text(lower, 22, 238, "PROCHES DU PASSAGE PRO", 17, Charte.IVOIRE_3, 700, 420)
	D.text(lower, 697, 238, "POT.", 17, Charte.IVOIRE_3, 700, 100, HORIZONTAL_ALIGNMENT_RIGHT)
	var survol := load("res://ui/survol_ligne.gd")
	for i in mini(proches.size(), floori((1223 - y_bas - 266.0) / 46.0)):
		var p: Dictionary = proches[i]
		var ligne := Button.new()
		ligne.name = "CentreProche%d" % i
		ligne.focus_mode = Control.FOCUS_ALL
		ligne.accessibility_name = str(p.get("name", ""))
		survol.appliquer(ligne, false, Color.TRANSPARENT, app.accent)
		lower.add_child(ligne)
		# Ligne cliquable plus haute que la ligne dessinée (42 unités, pas de 46) : au moins 24 px affichés en 1280 × 720 (50 unités) ;
		# la ligne suivante, ajoutée après, reprend la main sur son propre haut.
		D.place(ligne, Rect2(14, 252 + i * 46.0, 689, 50))
		var id := str(p.get("id", ""))
		ligne.pressed.connect(func(): _fiche(id))
		_nom_lie(ligne, 8, 42, 28, p, 330)
		Visuel.texte(ligne, 360, 28, str(p.get("pos", "")), 17, Charte.IVOIRE_2, 250, HORIZONTAL_ALIGNMENT_LEFT, 500)
		_lettre(ligne, 655, 21, p, "potential", 28)

## Ligne « icône, libellé, chiffre coloré » (bloc Groupe de l'Effectif), cliquable. Renvoie le fond de la ligne.
func _rangee(parent: Control, y: float, icone_id: String, libelle: String, valeur: String, couleur: Color, action: Callable, id: String) -> Panel:
	var fond := D.rect(parent, Rect2(14, y, 689, 42), Color(couleur, .06), 8)
	D.rect(fond, Rect2(0, 9, 4, 24), couleur, 2)
	var ic := C.icon(icone_id, 22, couleur)
	fond.add_child(ic)
	D.place(ic, Rect2(16, 10, 22, 22))
	D.text(fond, 50, 29, libelle, 20, C.IVORY, 600, 420)
	D.text(fond, 675, 31, valeur, 26, couleur, 800, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	# Zone de clic plus haute que la ligne (42 unités) : au moins 24 px affichés en 1280 × 720 (50 unités), centrée sur la ligne.
	var zone := Pieces.rendre_cliquable(fond, Vector2(689, 50), action, id, "%s %s" % [libelle, valeur], "", 8)
	D.place(zone, Rect2(0, -4, 689, 50))
	return fond
