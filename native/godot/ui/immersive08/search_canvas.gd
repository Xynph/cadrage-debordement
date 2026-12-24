extends RefCounted
## Écran « Recherche » de la coque (choix de Léo du 07/12/2026, variante A « quatre familles côte à côte ») : Entrée dans
## le champ « Rechercher » de la barre haute (Ctrl K) ouvre cet écran, dans l'historique Précédent / Suivant. Joueurs,
## Clubs, Staff et Écrans (écrans du menu, compétitions, sélections) ont chacun leur colonne ; une pastille ou « +N »
## ouvre toute la famille, page par page, sans défilement. Les résultats viennent du contrôleur de navigation
## (search_results) ; un clic ouvre le joueur, la fiche du club ou l'écran. Petite fenêtre (RECO de la maquette) : trois
## colonnes, les écrans en pastilles au-dessus, sept lignes.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const U = preload("res://ui/management_state.gd")
const Notes = preload("res://ui/notation_staff.gd")
const Conversation = preload("res://ui/conversation_fiche.gd")
const Identity = preload("res://ui/player_identity.gd")
const Ligues = preload("res://ui/creation_options/leagues.gd")
const Presentation = preload("res://ui/immersive08/projection.gd")
const EtoileSuivi = preload("res://ui/immersive08/etoile_suivi.gd")

const TOUS := 1000000
const LARGEUR := 2248.0
const HAUTEUR := 1240.0
const ECART := 21.0
const TETE := 78.0
const PIED := 68.0
const BLEU := Color("64aefc")
const TURQUOISE := Color("3fcdbd")
const VIOLET := Color("b08cf0")
const ORANGE := Color("f4a24c")
const VERT := Color("5fd690")
const CITRON := Color("d9e05a")
const ROUGE := Color("f0705f")
## [nom, genres de candidats, icône, couleur, poids de la colonne]
const FAMILLES := [
	["Joueurs", ["squad", "market"], "people", BLEU, 1.4],
	["Clubs", ["club"], "shield", TURQUOISE, 1.05],
	["Staff", ["staff"], "person", VIOLET, 1.05],
	["Écrans", ["menu", "training", "competition", "nation"], "home", ORANGE, 0.95],
	["Actions", ["action"], "target", CITRON, 0.9],
]
const ICONES_ECRANS := {"Bureau":"home", "Réception":"mail", "Effectif":"people", "Composition":"tactic", "Préparation":"tactic",
	"Plan de jeu":"tactic", "Vestiaire":"people", "Match":"ball", "Recrutement":"search", "Formation":"school", "Centre":"school",
	"Suivi des jeunes":"school", "Club":"shield", "Staff":"person", "Travail du club":"heart", "Stratégie":"target",
	"Finances":"money", "Calendrier":"calendar", "Classements":"trophy", "Rivalités":"flag", "Carrière":"renew",
	"Sélections":"flag", "Presse":"news", "Réglages":"settings", "Accueil":"home"}

static func build(app: Control, canvas: Control) -> void:
	var page := Control.new()
	page.name = "SearchPage"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	D.place(page, Rect2(0, 0, LARGEUR, HAUTEUR))
	var query := str(app.management_ui.get("search_query", "")).strip_edges()
	var etat: Variant = app.management_ui.get("search_state")
	if not etat is Dictionary or str(etat.get("query", "")) != query:
		app.management_ui.search_state = {"query":query, "famille":"", "page":0, "croissant":false}
	_dessiner(app, page)

static func _etat(app: Control) -> Dictionary:
	return app.management_ui.search_state

## Redessine la page sur place (filtre, tri, page suivante) : pas de nouvelle étape d'historique.
static func _changer(app: Control, page: Control, valeurs: Dictionary, focus: String = "") -> void:
	_etat(app).merge(valeurs, true)
	_redessiner.call_deferred(app, page, focus)

static func _redessiner(app: Control, page: Control, focus: String) -> void:
	if not is_instance_valid(page): return
	for child: Node in page.get_children():
		page.remove_child(child)
		child.queue_free()
	_dessiner(app, page)
	if focus.is_empty(): return
	var cible := page.find_child(focus, true, false) as Control
	if cible != null and cible.is_visible_in_tree(): cible.call_deferred("grab_focus")

static func _dessiner(app: Control, page: Control) -> void:
	var query := str(_etat(app).query)
	var found: Dictionary = app.navigation_controller.search_results(query, TOUS, true) if is_instance_valid(app.navigation_controller) else {"matches":[], "total":0}
	var total := int(found.total)
	var groupes := {}
	for famille: Array in FAMILLES:
		groupes[famille[0]] = (found.matches as Array).filter(func(candidate: Dictionary): return str(candidate.get("kind", "")) in famille[1])
	var presentes: Array = FAMILLES.filter(func(famille: Array): return not (groupes[famille[0]] as Array).is_empty())
	_entete(app, page, query, total, groupes, presentes)
	if total == 0:
		var retour := _pilule(page, Rect2(0, 96, 330, 56), "Revenir au Bureau", Charte.IVOIRE, false, "SearchBackToOffice", func(): app._navigate("Bureau"))
		retour.call_deferred("grab_focus")
		return
	var contexte := _contexte(app, query)
	var choisie := str(_etat(app).famille)
	var seule: Array = FAMILLES.filter(func(famille: Array): return famille[0] == choisie and not (groupes[choisie] as Array).is_empty())
	if seule.is_empty() and presentes.size() == 1: seule = presentes
	if not seule.is_empty(): _famille_entiere(app, page, contexte, seule[0], groupes[seule[0][0]])
	else: _colonnes(app, page, contexte, groupes, presentes)
	# Fiche UX (coque-commune §7.2) : à l'ouverture, le premier résultat a le focus.
	var premier := page.find_child("SearchResult0", true, false) as Button
	if premier != null: premier.call_deferred("grab_focus")

static func _entete(app: Control, page: Control, query: String, total: int, groupes: Dictionary, presentes: Array) -> void:
	var titre := D.text(page, 0, 56, "RECHERCHE", 62, Charte.IVOIRE, 800)
	var x := titre.size.x / C.density + 20.0
	if not query.is_empty():
		var cite := query if query.length() <= 24 else query.left(23) + "…"
		var mot := D.text(page, x, 56, "« %s »" % cite, 52, Charte.OR, 800)
		mot.name = "SearchQuery"
		x += mot.size.x / C.density + 20.0
	var compte := "Aucun résultat" if total == 0 else "%s résultat%s" % [_nombre(total), "s" if total > 1 else ""]
	var large := _mesure(compte, 24, 700) + 36.0
	D.rect(page, Rect2(x, 18, large, 44), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	var resume := D.text(page, x + large / 2.0, 48, compte, 24, Charte.IVOIRE, 700, large, HORIZONTAL_ALIGNMENT_CENTER)
	resume.name = "SearchSummary"
	if total == 0: return
	var pastilles: Array = [["", "Tout", "", Charte.IVOIRE, total]]
	for famille: Array in presentes: pastilles.append([famille[0], famille[0], famille[2], famille[3], (groupes[famille[0]] as Array).size()])
	var droite := LARGEUR
	var choisie := str(_etat(app).famille)
	for i in range(pastilles.size() - 1, -1, -1):
		var p: Array = pastilles[i]
		var active := choisie == str(p[0])
		var libelle := str(p[1]) if str(p[0]).is_empty() else "%s %s" % [p[1], _nombre(int(p[4]))]
		var largeur := _mesure(libelle, 26, 700) + (48.0 if str(p[2]).is_empty() else 86.0)
		droite -= largeur
		var id := "SearchFilter_" + str(p[1])
		var bouton := _pilule(page, Rect2(droite, 12, largeur, 52), libelle, p[3], active, id, func(): _changer(app, page, {"famille":str(p[0]), "page":0}, id), str(p[2]))
		bouton.set_meta("active", active)
		droite -= 12.0

static func _colonnes(app: Control, page: Control, contexte: Dictionary, groupes: Dictionary, presentes: Array) -> void:
	var dense := C.dense()
	var haut := 92.0
	var colonnes: Array = presentes
	var indice := 0
	var ecrans_en_haut: bool = dense and presentes.any(func(famille: Array): return famille[0] in ["Écrans", "Actions"])
	if ecrans_en_haut:
		colonnes = presentes.filter(func(famille: Array): return not famille[0] in ["Écrans", "Actions"])
		haut += 76.0
	var poids := 0.0
	for famille: Array in colonnes: poids += float(famille[4])
	var libre := LARGEUR - ECART * (colonnes.size() - 1)
	var x := 0.0
	var lignes := 7 if dense else 10
	for famille: Array in colonnes:
		var largeur := floorf(libre * float(famille[4]) / poids)
		var rangees: Array = _ordonner(app, contexte, famille[0], groupes[famille[0]])
		var panneau := _panneau(page, Rect2(x, haut, largeur, HAUTEUR - haut), famille, rangees.size())
		var y := TETE
		if famille[0] == "Joueurs": y += _titres_joueurs(panneau, 0.0, y, largeur, _avec_club(contexte, rangees.slice(0, lignes)))
		var h := floorf((panneau.size.y / C.density - y - PIED) / lignes)
		for i in mini(lignes, rangees.size()):
			_ligne(app, panneau, Rect2(0, y + i * h, largeur, h), contexte, famille, rangees[i], indice)
			indice += 1
		_pied(app, page, panneau, famille, largeur, rangees.size() - mini(lignes, rangees.size()))
		x += largeur + ECART
	if not ecrans_en_haut: return
	# Petite fenêtre : les écrans en pastilles au-dessus des colonnes, le reste derrière « +N ».
	var famille: Array = FAMILLES[3]
	var rangees: Array = (groupes["Actions"] as Array) + (groupes["Écrans"] as Array)
	var gauche := 0.0
	var poses := 0
	for candidate: Dictionary in rangees:
		var nom: String = _ecran(candidate)[0]
		var largeur := _mesure(nom, 28, 700) + 84.0
		if gauche + largeur > LARGEUR - 150.0: break
		var entry: Dictionary = candidate.duplicate(true)
		var bouton := _pilule(page, Rect2(gauche, 90, largeur, 58), nom, FAMILLES[4][3] if str(entry.kind) == "action" else famille[3], false, "SearchResult%d" % indice, func(): app.navigation_controller.open_search_result(entry), _icone_ecran(entry))
		bouton.accessibility_name = str(entry.label)
		bouton.set_meta("search_candidate", entry)
		gauche += largeur + 12.0
		indice += 1
		poses += 1
	if rangees.size() > poses:
		var reste: String = "Actions" if str(rangees[poses].kind) == "action" else "Écrans"
		_pilule(page, Rect2(gauche, 90, 140, 58), "+%s" % _nombre(rangees.size() - poses), famille[3], false, "SearchMore_" + reste, func(): _changer(app, page, {"famille":reste, "page":0}, "SearchFilter_" + reste), "arrow")

static func _famille_entiere(app: Control, page: Control, contexte: Dictionary, famille: Array, candidats: Array) -> void:
	var nom: String = famille[0]
	var rangees: Array = _ordonner(app, contexte, nom, candidats)
	var colonnes := 3 if nom == "Joueurs" else 4
	var lignes := 7 if C.dense() else 10
	var par_page := colonnes * lignes
	var pages := maxi(1, ceili(float(rangees.size()) / par_page))
	var numero := clampi(int(_etat(app).page), 0, pages - 1)
	_etat(app).page = numero
	var panneau := _panneau(page, Rect2(0, 92, LARGEUR, HAUTEUR - 92), famille, rangees.size())
	var largeur := floorf(LARGEUR / colonnes)
	var y := TETE
	if nom == "Joueurs":
		for colonne in colonnes: _titres_joueurs(panneau, colonne * largeur, y, largeur, _avec_club(contexte, rangees.slice((numero * colonnes + colonne) * lignes, (numero * colonnes + colonne + 1) * lignes)))
		y += 34.0
	var h := floorf((panneau.size.y / C.density - y - PIED) / lignes)
	var debut := numero * par_page
	for i in mini(par_page, rangees.size() - debut):
		_ligne(app, panneau, Rect2(floori(i / float(lignes)) * largeur, y + (i % lignes) * h, largeur, h), contexte, famille, rangees[debut + i], i)
	_pied(app, page, panneau, famille, LARGEUR, 0)
	if pages == 1: return
	var bas := panneau.size.y / C.density - PIED + 8.0
	var milieu := LARGEUR / 2.0
	var avant := _pilule(panneau, Rect2(milieu - 160, bas, 76, 52), "‹", famille[3], false, "SearchPrev", func(): _changer(app, page, {"page":numero - 1}, "SearchPrev"))
	avant.disabled = numero == 0
	avant.accessibility_name = "Page précédente"
	var repere := D.text(panneau, milieu, bas + 35, "%d / %d" % [numero + 1, pages], 26, Charte.IVOIRE, 700, 150, HORIZONTAL_ALIGNMENT_CENTER)
	repere.name = "SearchPageNumber"
	var apres := _pilule(panneau, Rect2(milieu + 84, bas, 76, 52), "›", famille[3], false, "SearchNext", func(): _changer(app, page, {"page":numero + 1}, "SearchNext"))
	apres.disabled = numero == pages - 1
	apres.accessibility_name = "Page suivante"

static func _panneau(page: Control, zone: Rect2, famille: Array, nombre: int) -> Panel:
	var panneau := D.panel(page, zone, "", "", "", "SearchColumn_" + str(famille[0]))
	var couleur: Color = famille[3]
	D.rect(panneau, Rect2(22, 16, 48, 48), Color(couleur, .17), 13)
	_icone(panneau, Rect2(32, 26, 28, 28), str(famille[2]), couleur)
	var titre := D.text(panneau, 84, 52, str(famille[0]).to_upper(), 32, couleur, 800)
	titre.name = "SearchFamily_" + str(famille[0])
	var compte := _nombre(nombre)
	var large := _mesure(compte, 24, 700) + 32.0
	D.rect(panneau, Rect2(zone.size.x - 24 - large, 20, large, 40), Color(couleur, .17), Charte.RAYON_PILULE)
	D.text(panneau, zone.size.x - 24 - large / 2.0, 49, compte, 24, couleur, 700, large, HORIZONTAL_ALIGNMENT_CENTER)
	return panneau

## La colonne « Club » n'a un titre que si une de ses lignes montre un écusson (les pistes sans club n'en ont pas).
static func _avec_club(contexte: Dictionary, rangees: Array) -> bool:
	return rangees.any(func(candidate: Dictionary): return str(candidate.kind) == "squad" or not _club_du_joueur(contexte, contexte.joueurs.get(str(candidate.id), {})).is_empty())

static func _titres_joueurs(panneau: Control, x: float, y: float, largeur: float, avec_club: bool) -> float:
	var droite := x + largeur - 22.0
	D.text(panneau, droite - 24, y + 22, "POT.", 20, Charte.IVOIRE_3, 700, 60, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(panneau, droite - 84, y + 22, "NIV.", 20, Charte.IVOIRE_3, 700, 60, HORIZONTAL_ALIGNMENT_CENTER)
	if avec_club: D.text(panneau, droite - 144, y + 22, "CLUB", 20, Charte.IVOIRE_3, 700, 60, HORIZONTAL_ALIGNMENT_CENTER)
	return 34.0

static func _pied(app: Control, page: Control, panneau: Control, famille: Array, largeur: float, reste: int) -> void:
	var haut := panneau.size.y / C.density - PIED
	D.line(panneau, Vector2(0, haut), Vector2(largeur, haut), Color(C.LINE, .7))
	var nom: String = famille[0]
	if nom == "Joueurs":
		var croissant := bool(_etat(app).croissant)
		var tri := _pilule(panneau, Rect2(18, haut + 8, 180, 52), "Niveau %s" % ("▲" if croissant else "▼"), Charte.IVOIRE_2, false, "SearchSort", func(): _changer(app, page, {"croissant":not croissant, "page":0}, "SearchSort"))
		tri.accessibility_name = "Trier par niveau, %s d’abord" % ("les plus forts" if croissant else "les plus faibles")
		tri.tooltip_text = tri.accessibility_name
	if reste <= 0: return
	var suite := "+%s" % _nombre(reste)
	var large := _mesure(suite, 28, 700) + 90.0
	var bouton := _pilule(panneau, Rect2(largeur - 18 - large, haut + 8, large, 52), suite, famille[3], false, "SearchMore_" + nom, func(): _changer(app, page, {"famille":nom, "page":0}, "SearchFilter_" + nom), "arrow")
	bouton.accessibility_name = "Tous les résultats · " + nom

static func _ligne(app: Control, panneau: Control, zone: Rect2, contexte: Dictionary, famille: Array, candidate: Dictionary, indice: int) -> void:
	var entry := candidate.duplicate(true)
	var bouton := Button.new()
	bouton.name = "SearchResult%d" % indice
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Ni info-bulle ni fiche au survol d'un nom (Léo, 25/11) : la ligne se démarque seulement.
	bouton.accessibility_name = _sans_identifiant(str(entry.label))
	bouton.set_meta("search_candidate", entry)
	bouton.set_meta("immersive_style_applied", true)
	for etat: Array in [["normal", Color.TRANSPARENT], ["hover", Charte.PANNEAU_2], ["pressed", Charte.PANNEAU_3]]:
		var style := StyleBoxFlat.new()
		style.bg_color = etat[1]
		style.border_color = Color(C.LINE, .7)
		style.border_width_top = 1
		bouton.add_theme_stylebox_override(etat[0], style)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(Charte.OR, .10)
	focus.border_color = Charte.OR
	focus.border_width_left = maxi(2, C.px(5))
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.pressed.connect(func(): app.navigation_controller.open_search_result(entry))
	panneau.add_child(bouton)
	D.place(bouton, zone)
	load("res://ui/survol_ligne.gd").rayer_ligne(bouton, indice)
	match str(famille[0]):
		"Joueurs": _joueur(app, bouton, zone.size, contexte, entry)
		"Clubs": _club(app, bouton, zone.size, contexte, entry)
		"Staff": _staff(bouton, zone.size, contexte, entry)
		_: _destination(bouton, zone.size, contexte, entry)

static func _joueur(app: Control, ligne: Control, taille: Vector2, contexte: Dictionary, entry: Dictionary) -> void:
	var p: Dictionary = contexte.joueurs.get(str(entry.id), {})
	var notre := str(entry.kind) == "squad"
	var cote := minf(70.0, taille.y - 20.0)
	var milieu := taille.y / 2.0
	# Étoile de suivi en tête de ligne, dans la marge gauche (aucune colonne décalée) ; Button enfant : la ligne ne s'ouvre pas.
	if not p.is_empty() and not str(entry.id).is_empty():
		EtoileSuivi.poser(app, ligne, str(entry.id), str(p.get("name", "")), "cibles", Rect2(0, 0, 22, taille.y))
	_visage(ligne, Rect2(22, milieu - cote / 2.0, cote, cote), p)
	var x := 22.0 + cote + 16.0
	var droite := taille.x - 22.0
	var place := droite - 180.0 - x
	_nom(ligne, x, milieu - 4, str(p.get("name", "Sans nom")), place, str(contexte.needle))
	var numero := _numero(p)
	D.rect(ligne, Rect2(x, milieu + 15, 12, 12), VERT if numero <= 8 else ORANGE if numero <= 10 else BLEU, 6)
	var detail := str(p.get("pos", "Poste non renseigné"))
	var age: Variant = p.get("age")
	if age is int or age is float: detail += " · %d ans" % int(age)
	_detail(ligne, x + 20, milieu + 29, detail, place - 20)
	var club: Dictionary = contexte.club if notre else _club_du_joueur(contexte, p)
	if not club.is_empty(): _ecusson(ligne, Rect2(droite - 166, milieu - 22, 44, 44), club)
	Notes.pastille_note(ligne, droite - 108, milieu, Notes.lettre_champ(p, "rating", notre, app.model), 48, "SearchLevel")
	Notes.pastille_note(ligne, droite - 48, milieu, Notes.lettre_champ(p, "potential", notre, app.model), 48, "SearchPotential")

static func _club(app: Control, ligne: Control, taille: Vector2, contexte: Dictionary, entry: Dictionary) -> void:
	var fiche: Dictionary = contexte.clubs.get(str(entry.id), {})
	var club: Dictionary = fiche.get("club", {})
	var milieu := taille.y / 2.0
	var cote := minf(62.0, taille.y - 24.0)
	_ecusson(ligne, Rect2(22, milieu - cote / 2.0, cote, cote), club)
	var x := 22.0 + cote + 18.0
	var rang := int(fiche.get("rang", 0))
	var place := taille.x - x - (110.0 if rang > 0 else 22.0)
	var detail := str(fiche.get("ligue", ""))
	if str(entry.id) == str(contexte.own_id): detail = "Ton club" if detail.is_empty() else "Ton club · " + detail
	elif str(entry.label).contains("★"): detail = "★ " + (detail if not detail.is_empty() else "Suivi")
	var detail_x := x
	var drapeau := Identity.flag_texture(str(fiche.get("drapeau", "")))
	# Championnat trop long pour une ligne (petite fenêtre) : deux lignes, le nom remonte.
	var libre := C.px(place - (0.0 if drapeau == null else 44.0))
	var lignes := PackedStringArray([detail])
	if C.font(600).get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, C.plancher).x > libre: lignes = _couper(detail, C.font(600), C.plancher, libre)
	var monte := 13.0 if lignes.size() > 1 else 0.0
	_nom(ligne, x, milieu - 4 - monte, G.club_name(club), place, str(contexte.needle))
	if drapeau != null:
		var image := TextureRect.new()
		image.texture = drapeau
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(image)
		D.place(image, Rect2(x, milieu + 10 - monte, 34, 23))
		detail_x += 44.0
	for i in lignes.size(): _detail(ligne, detail_x, milieu + 29 - monte + i * 25.0, lignes[i], place - (detail_x - x))
	if rang <= 0: return
	var part := float(rang) / maxf(1.0, float(fiche.get("nombre", rang)))
	var couleur := VERT if part <= .3 else CITRON if part <= .6 else ORANGE if part <= .85 else ROUGE
	var repere := D.text(ligne, taille.x - 22, milieu + 12, "1er" if rang == 1 else "%de" % rang, 34, couleur, 800, 90, HORIZONTAL_ALIGNMENT_RIGHT)
	repere.name = "SearchRank"

static func _staff(ligne: Control, taille: Vector2, contexte: Dictionary, entry: Dictionary) -> void:
	var p: Dictionary = contexte.staff.get(str(entry.id), {})
	var identite := p.duplicate(true)
	identite["portraitRole"] = "staff"
	var cote := minf(70.0, taille.y - 20.0)
	var milieu := taille.y / 2.0
	var x := 22.0 + cote + 16.0
	var role := str(p.get("roleLabel", p.get("role", ""))).strip_edges()
	var logement := _loger(role.to_upper(), taille.x - x - 90.0, taille.x - x - 22.0, taille.x - 44.0, taille.y)
	# Intitulé hors normes : la pastille prend toute la rangée, sans portrait.
	if logement.sans_visage: x = 22.0
	else: _visage(ligne, Rect2(22, milieu - cote / 2.0, cote, cote), identite)
	var place := taille.x - x - 90.0
	var lignes: PackedStringArray = logement.lignes
	var double := lignes.size() > 1
	# Fonction sur plusieurs lignes : le nom remonte. Très longue : la lettre monte à côté du nom, la pastille prend la largeur.
	var tete := 38.0 if logement.large else 36.0
	var haut := maxf(0.0, (taille.y - tete - float(logement.hauteur)) / 2.0)
	_nom(ligne, x, haut + tete - 10.0 if double else milieu - 4, str(p.get("name", "")), place, str(contexte.needle))
	if not role.is_empty():
		var couleur := _couleur_role(role)
		var large := 0.0
		var corps: int = logement.corps
		var marge: float = logement.marge
		for texte in lignes: large = maxf(large, C.font(700).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x / C.density + marge)
		large = minf(taille.x - x - 22.0 if logement.large else place, large)
		var pastille := haut + tete if double else milieu + 9
		D.rect(ligne, Rect2(x, pastille, large, float(logement.hauteur) if double else 30.0), Color(couleur, .17), 15)
		for i in lignes.size():
			var base: float = pastille + 2.0 + float(logement.pas) * (i + .8) if double else milieu + 32
			var texte := D.text(ligne, x + marge / 2.0, base, lignes[i], _police(22), couleur, 700, large - marge)
			texte.name = "SearchRole"
			texte.add_theme_font_size_override("font_size", corps)
			# D.text a posé le libellé pour le corps demandé : le recaler sur le corps retenu.
			texte.position.y = C.px(base) - C.font(700).get_ascent(corps)
			texte.size.y = C.font(700).get_height(corps)
	var niveau: Variant = p.get("level", p.get("rating", p.get("quality")))
	Notes.pastille_note(ligne, taille.x - 70, haut + 18.0 if logement.large else milieu, Conversation.lettre_staff(niveau), 36 if logement.large else 48, "SearchStaffLevel")

## Place une fonction de staff sans jamais la couper : une ligne si elle reste lisible, sinon autant de lignes que
## nécessaire au plus grand corps qui tient dans la rangée ; puis la pastille passe sous la lettre, puis sous le portrait.
static func _loger(mot: String, etroit: float, plein: float, entier: float, rangee: float) -> Dictionary:
	var police := C.font(700)
	var maximum := maxi(C.plancher, C.font_px(_police(22)))
	var plus_petit := maxi(C.plancher, roundi(maximum * .85))
	for corps in range(maximum, plus_petit - 1, -1):
		if police.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x <= C.px(etroit - 26.0):
			return {"lignes":PackedStringArray([mot]), "corps":corps, "pas":0.0, "hauteur":30.0, "large":false, "sans_visage":false, "marge":26.0}
	var resultat := {}
	for essai: Array in [[etroit, false, false, 26.0], [plein, true, false, 26.0], [entier, true, true, 26.0], [entier, true, true, 8.0]]:
		var large: bool = essai[1]
		for corps in range(maximum, C.plancher - 1, -1):
			var lignes := _couper(mot, police, corps, C.px(float(essai[0]) - float(essai[3])))
			var pas := (float(corps) if large else ceilf(corps * 1.05)) / C.density
			var hauteur := pas * lignes.size() + 5.0
			resultat = {"lignes":lignes, "corps":corps, "pas":pas, "hauteur":hauteur, "large":large, "sans_visage":essai[2], "marge":essai[3]}
			if (38.0 if large else 36.0) + hauteur <= rangee: return resultat
	return resultat

## Retour à la ligne aux espaces (un mot plus large que la place est coupé entre deux lettres).
static func _couper(texte: String, police: Font, corps: int, dispo: float) -> PackedStringArray:
	var lignes := PackedStringArray()
	var courante := ""
	for mot in texte.split(" ", false):
		var essai := mot if courante.is_empty() else courante + " " + mot
		if police.get_string_size(essai, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x <= dispo:
			courante = essai
			continue
		if not courante.is_empty(): lignes.append(courante)
		courante = mot
		while courante.length() > 1 and police.get_string_size(courante, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > dispo:
			var n := courante.length() - 1
			while n > 1 and police.get_string_size(courante.left(n), HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > dispo: n -= 1
			lignes.append(courante.left(n))
			courante = courante.substr(n)
	if not courante.is_empty(): lignes.append(courante)
	return lignes

static func _destination(ligne: Control, taille: Vector2, contexte: Dictionary, entry: Dictionary) -> void:
	var textes := _ecran(entry)
	var milieu := taille.y / 2.0
	var cote := minf(58.0, taille.y - 24.0)
	var teinte := CITRON if str(entry.kind) == "action" else ORANGE
	D.rect(ligne, Rect2(22, milieu - cote / 2.0, cote, cote), Color(teinte, .15), 13)
	_icone(ligne, Rect2(22 + (cote - 30) / 2.0, milieu - 15, 30, 30), _icone_ecran(entry), teinte)
	var x := 22.0 + cote + 18.0
	var place := taille.x - x - 56.0
	_nom(ligne, x, milieu - 4, str(textes[0]), place, str(contexte.needle))
	_detail(ligne, x, milieu + 29, str(textes[1]).to_upper(), place)
	D.text(ligne, taille.x - 22, milieu + 12, "›", 40, Charte.IVOIRE_2, 600, 30, HORIZONTAL_ALIGNMENT_RIGHT)

## « Menu · Réception · Bureau » → [« Réception », « Bureau »].
static func _ecran(entry: Dictionary) -> Array:
	var parts := str(entry.label).split(" · ")
	if parts.size() < 2: return [str(entry.label), ""]
	match str(entry.kind):
		"competition": return [parts[1], "Compétition"]
		"nation": return [parts[1], "Sélection"]
	if parts[0] != "Menu": return [parts[1], parts[0]]
	return [parts[1], parts[2] if parts.size() > 2 else "Menu"]

static func _icone_ecran(entry: Dictionary) -> String:
	match str(entry.kind):
		"action": return {"composer":"tactic", "match":"ball", "fiche":"people", "offre":"money", "prolonger":"renew"}.get(str(entry.id).split(":")[0], "target")
		"competition": return "trophy"
		"nation": return "flag"
		"training": return "train"
	return str(ICONES_ECRANS.get(str(entry.route), "home"))

static func _couleur_role(role: String) -> Color:
	var mot := U.fold(role)
	if mot.contains("recrut"): return TURQUOISE
	if mot.contains("medec") or mot.contains("kine"): return ROUGE
	if mot.contains("physique"): return ORANGE
	if mot.contains("analyste") or mot.contains("video"): return BLEU
	if mot.contains("principal") or mot.contains("manager"): return Charte.OR
	return VIOLET

## Données des lignes, rangées une fois par dessin : joueurs, clubs (championnat, drapeau, rang) et staff.
static func _contexte(app: Control, query: String) -> Dictionary:
	var joueurs := {}
	for source in ["market", "squad"]:
		for p: Variant in app.model.get(source, []):
			if p is Dictionary: joueurs[str(p.get("id", ""))] = p
	var staff := {}
	for team: Dictionary in app.model.get("staff", {}).get("teams", []):
		for person: Dictionary in team.get("members", []): staff[str(person.get("id", ""))] = person
	var clubs := {}
	var par_nom := {}
	for division: Dictionary in app.model.get("leagues", []):
		var rows: Array = division.get("rows", [])
		for club: Dictionary in rows:
			var id := str(int(club.get("id", -1)))
			if clubs.has(id): continue
			# Avant la première journée, le « rang » n'est qu'un ordre d'identifiant : pas de classement.
			var rang: Variant = club.get("rank")
			clubs[id] = {"club":club, "ligue":str(division.get("name", "")), "drapeau":_drapeau(str(division.get("id", "")), club),
				"rang":int(rang) if Presentation.standings_open(club) and (rang is int or rang is float) else 0, "nombre":rows.size()}
	for club: Dictionary in app.catalogue:
		var id := str(int(club.get("id", -1)))
		if not clubs.has(id): clubs[id] = {"club":club, "ligue":"", "drapeau":_drapeau(str(club.get("leagueId", "")), club), "rang":0, "nombre":0}
	for id: String in clubs: par_nom[G.club_name(clubs[id].club)] = clubs[id].club
	var own: Variant = app.model.get("club")
	return {"needle":U.fold(query).strip_edges(), "joueurs":joueurs, "staff":staff, "clubs":clubs, "par_nom":par_nom,
		"club":own if own is Dictionary else {}, "own_id":str(int(own.get("id", -1))) if own is Dictionary else ""}

## Drapeau du club : celui du pays de son championnat ; championnat à plusieurs pays : le pays du club.
static func _drapeau(ligue: String, club: Dictionary) -> String:
	for groupe: Array in Ligues.GROUPS:
		if ligue in groupe[3] and (groupe[2] as Array).size() == 1: return str(groupe[2][0])
	var fiche: Variant = club.get("presentation", club)
	return str(fiche.get("country", "")).to_lower() if fiche is Dictionary else ""

static func _club_du_joueur(contexte: Dictionary, p: Dictionary) -> Dictionary:
	for cle in ["clubId", "currentClubId"]:
		var id: Variant = p.get(cle)
		if (id is int or id is float) and contexte.clubs.has(str(int(id))): return contexte.clubs[str(int(id))].club
	for cle in ["clubName", "club", "currentClub"]:
		var nom: Variant = p.get(cle)
		if nom is String and contexte.par_nom.has(nom): return contexte.par_nom[nom]
	return {}

## Joueurs : par la lettre de Niveau montrée (jamais le chiffre caché) ; les autres familles gardent l'ordre de la recherche.
static func _ordonner(app: Control, contexte: Dictionary, famille: String, candidats: Array) -> Array:
	if famille != "Joueurs": return candidats
	var croissant := bool(_etat(app).croissant)
	var rangs := {}
	for candidate: Dictionary in candidats:
		var p: Dictionary = contexte.joueurs.get(str(candidate.id), {})
		rangs[str(candidate.id)] = Notes.rang_tri(p, "rating", str(candidate.kind) == "squad", app.model)
	var rangees := candidats.duplicate()
	rangees.sort_custom(func(a: Dictionary, b: Dictionary):
		var ra: float = rangs[str(a.id)]
		var rb: float = rangs[str(b.id)]
		# Niveau inconnu : toujours à la fin, dans les deux sens.
		if ra != rb and ra >= 0.0 and rb >= 0.0: return ra < rb if croissant else ra > rb
		if ra != rb: return ra >= 0.0
		return Notes.nom_avant(contexte.joueurs.get(str(a.id), {}), contexte.joueurs.get(str(b.id), {})))
	return rangees

static func _numero(p: Dictionary) -> int:
	var postes: Variant = p.get("primaryPositions", [p.get("primaryPosition")])
	if postes is Array and not (postes as Array).is_empty() and (postes[0] is int or postes[0] is float): return int(postes[0])
	return 15

static func _visage(parent: Control, zone: Rect2, p: Dictionary) -> void:
	var portrait: Control = G.portrait_lazy(int(p.get("portraitIndex", 0)), C.px(zone.size.x), p)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(portrait)
	D.place(portrait, zone)

static func _ecusson(parent: Control, zone: Rect2, club: Dictionary) -> void:
	var blason: Control = G.crest(club, C.px(zone.size.x))
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(blason)
	D.place(blason, zone)

static func _icone(parent: Control, zone: Rect2, id: String, couleur: Color) -> void:
	var image := C.icon(id, int(zone.size.x), couleur)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)

## Corps relevé en petite fenêtre (le plancher de 12 px s'applique déjà ; la place y est).
static func _police(taille: int) -> int:
	return roundi(taille * 1.12) if C.dense() else taille

static func _mesure(texte: String, taille: int, poids: int) -> float:
	return C.font(poids).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / C.density

## Nom trop long : le corps descend jusqu'à tenir (jamais sous le plancher).
static func _ajuster(label: Label, largeur: float) -> Label:
	var police: Font = label.get_theme_font("font")
	var corps := label.get_theme_font_size("font_size")
	while corps > C.plancher and police.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > C.px(largeur): corps -= 1
	label.add_theme_font_size_override("font_size", corps)
	return label

## Nom d'une ligne, les lettres cherchées en doré et soulignées.
static func _nom(parent: Control, x: float, base: float, texte: String, largeur: float, needle: String) -> void:
	var label := _ajuster(D.text(parent, x, base, texte, _police(30), Charte.IVOIRE, 700, largeur), largeur)
	label.name = "SearchName"
	var plie := U.fold(label.text)
	var debut := plie.find(needle) if not needle.is_empty() else -1
	if debut < 0 or plie.length() != label.text.length(): return
	var police: Font = label.get_theme_font("font")
	var corps := label.get_theme_font_size("font_size")
	var avant := police.get_string_size(label.text.substr(0, debut), HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	var trouve := label.text.substr(debut, needle.length())
	var long := police.get_string_size(trouve, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	if avant + long > label.size.x: return
	var doree := Label.new()
	doree.text = trouve
	doree.mouse_filter = Control.MOUSE_FILTER_IGNORE
	doree.add_theme_font_override("font", police)
	doree.add_theme_font_size_override("font_size", corps)
	doree.add_theme_color_override("font_color", Charte.OR)
	doree.set_meta("immersive_style_applied", true)
	parent.add_child(doree)
	doree.position = label.position + Vector2(avant, 0)
	var trait_ := ColorRect.new()
	trait_.color = Charte.OR
	trait_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(trait_)
	trait_.position = Vector2(label.position.x + avant, C.px(base) + maxi(2, C.px(4)))
	trait_.size = Vector2(long, maxi(1, C.px(2)))

static func _detail(parent: Control, x: float, base: float, texte: String, largeur: float) -> void:
	_ajuster(D.text(parent, x, base, texte, _police(23), Charte.IVOIRE_2, 600, largeur), largeur)

static func _pilule(parent: Control, zone: Rect2, texte: String, couleur: Color, active: bool, id: String, action: Callable, icone: String = "") -> Button:
	var bouton := Button.new()
	bouton.name = id
	bouton.text = texte
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.set_meta("immersive_style_applied", true)
	bouton.add_theme_font_override("font", C.font(700))
	bouton.add_theme_font_size_override("font_size", C.font_px(26))
	var encre := Charte.PANNEAU if active else couleur
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: bouton.add_theme_color_override(etat, encre)
	bouton.add_theme_color_override("font_disabled_color", Color(couleur, .35))
	if not icone.is_empty():
		bouton.icon = C.icon_texture(icone, encre)
		bouton.expand_icon = true
		bouton.add_theme_constant_override("icon_max_width", C.px(24))
		bouton.add_theme_constant_override("h_separation", C.px(10))
		if icone == "arrow": bouton.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var fonds := {"normal":Charte.IVOIRE if active else Color(Charte.PANNEAU, .9), "hover":Charte.IVOIRE if active else Charte.PANNEAU_3,
		"pressed":Charte.IVOIRE if active else Charte.PANNEAU_3, "disabled":Color(Charte.PANNEAU, .5)}
	for etat: String in fonds:
		var style := C.box(fonds[etat], Color.TRANSPARENT if active else C.LINE, Charte.RAYON_PILULE, 0)
		style.content_margin_left = C.px(12)
		style.content_margin_right = C.px(12)
		bouton.add_theme_stylebox_override(etat, style)
	var focus := C.box(Color.TRANSPARENT, Charte.OR, Charte.RAYON_PILULE, 0)
	focus.draw_center = false
	focus.set_border_width_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.pressed.connect(action)
	parent.add_child(bouton)
	D.place(bouton, C.reach_rect(zone))
	return bouton

## « 3394 » → « 3 394 ».
static func _nombre(valeur: int) -> String:
	var chiffres := str(valeur)
	for i in range(chiffres.length() - 3, 0, -3): chiffres = chiffres.insert(i, " ")
	return chiffres

## « Effectif · Kyle Fairclough · Pilier gauche · dossier [id] » → sans l'identifiant technique.
static func _sans_identifiant(label: String) -> String:
	var bracket := label.rfind(" [")
	return label.substr(0, bracket) if bracket > 0 and label.ends_with("]") else label
