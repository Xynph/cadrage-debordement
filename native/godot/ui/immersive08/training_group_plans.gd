extends RefCounted
## Entraînement › Groupes, maquette B (choix de Léo) : les trois plans du staff et la vigilance en haut, puis trois listes
## Repos / Normal / Intensif. Un joueur change de liste par ses flèches ou en le glissant (commande `set_player_load`),
## un plan s'applique d'un clic (commande `training_plan`). Un blessé reste en Repos, sans flèche ni glisser.
## Coordonnées en unités du gabarit (toile 2248 × 1230). `canvas` : la toile de l'entraînement (training_canvas.gd).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Fatigue = preload("res://ui/immersive08/fatigue_overview.gd")
const IntensiteAuto = preload("res://ui/immersive08/intensite_auto.gd")
const Ferme = preload("res://ui/ferme.gd")
const ICONES := {"proteger": "shield", "relever": "star", "equilibrer": "train"}
const TEINTES := {"proteger": Charte.REPOS, "relever": Charte.INTENSIF, "equilibrer": Charte.NORMAL}
const MODES := [["repos"], ["normal", "collective"], ["intense"]]
## Colonne : [clé, titre, icône, couleur].
const LISTES := [["repos", "REPOS", "renew", Charte.REPOS], ["normal", "NORMAL · MODE COLLECTIF", "train", Charte.NORMAL], ["intense", "INTENSIF", "bolt", Charte.INTENSIF]]
const TRIS := [["forme", "Trier : forme"], ["charge", "Trier : charge"], ["nom", "Trier : nom"], ["poste", "Trier : poste"]]
const POSTES := [["Tous les postes", []], ["Piliers", [0]], ["Talonneurs", [1]], ["2e ligne", [2]], ["3e ligne", [3]], ["Charnière", [4, 5]], ["Centres", [7]], ["Ailiers, arrières", [6, 8]]]
const HAUT := 248.0
const Y_LISTES := 374.0
const H_LISTES := 842.0
## Petite fenêtre : les pieds restent au-dessus des boutons flottants du bas de l'écran.
const H_LISTES_DENSE := 780.0

static func parts(plan: Dictionary) -> Array:
	var n: Dictionary = plan.get("counts", {})
	var liste := [
		{"n": int(n.get("repos", 0)), "couleur": Charte.REPOS, "mot": "récupération"},
		{"n": int(n.get("normal", 0)) + int(n.get("collective", 0)), "couleur": Charte.NORMAL, "mot": "normal ou collectif"},
		{"n": int(n.get("intense", 0)), "couleur": Charte.INTENSIF, "mot": "intensif"},
	]
	for part: Dictionary in liste: part["infobulle"] = "%d · %s : voir les joueurs" % [part.n, part.mot]
	return liste

## Joueurs (fiches de l'effectif) de la part `indice` du plan.
static func joueurs(canvas: Control, plan: Dictionary, indice: int) -> Array:
	var resultat: Array = []
	for ligne: Dictionary in plan.get("players", []):
		if str(ligne.get("plan", "")) in MODES[indice]:
			var fiche: Dictionary = canvas.P.player(canvas.app.model, str(ligne.get("id", "")))
			if not fiche.is_empty(): resultat.append(fiche)
	return resultat

static func ouvrir_part(canvas: Control, plan: Dictionary, donnees: Array, indice: int) -> void:
	if int(donnees[indice].n) <= 0: return
	var titre := "%s · %s" % [str(plan.get("label", "")), str(donnees[indice].mot)]
	canvas.Groupe.ouvrir(canvas, titre, donnees[indice].couleur, joueurs(canvas, plan, indice))

static func blesse(p: Dictionary) -> bool:
	return float(p.get("injury", 0)) > 0

## Liste d'un joueur : ce qui lui arrivera à la prochaine séance (blessé, choix individuel ou Auto, règle lue du moteur).
static func liste_de(app: Control, p: Dictionary) -> int:
	return IntensiteAuto.MODES.find(IntensiteAuto.intensite(app, p))

## Plan « en place » : chaque joueur valide a déjà le réglage que le plan lui donnerait.
static func en_place(squad: Array, plan: Dictionary) -> bool:
	var prevu := {}
	for ligne: Dictionary in plan.get("players", []): prevu[str(ligne.get("id", ""))] = str(ligne.get("plan", ""))
	if prevu.is_empty(): return false
	for p: Dictionary in squad:
		var id := str(p.get("id", ""))
		if not blesse(p) and prevu.has(id) and str(p.get("loadPlan", "collective")) != prevu[id]: return false
	return true

## Change un joueur de liste. Vers Normal : Auto si sa forme donne déjà une séance normale, sinon « normal » imposé.
static func deplacer(canvas: Control, p: Dictionary, vers: int) -> void:
	if p.is_empty() or blesse(p) or canvas.locked or canvas.trained or liste_de(canvas.app, p) == vers: return
	var mode: String = LISTES[vers][0]
	if vers == 1 and IntensiteAuto.intensite(canvas.app, p.merged({"loadPlan": "collective", "loadMode": ""}, true)) == "normal": mode = "collective"
	canvas.app._command("set_player_load", {"playerId": p.id, "mode": mode})

## Pourquoi plans et flèches sont fermés (mêmes conditions que le moteur).
static func _motif(canvas: Control) -> String:
	if canvas.trained: return "seance_faite"
	return Ferme.entrainement(canvas.app) if canvas.locked else "hors_saison"

static func build(canvas: Control, plans: Array, disponible: bool, raison: String) -> void:
	var largeur := (2244.0 - 406.0 - 3.0 * 14.0) / 3.0
	for i in mini(3, plans.size()):
		_plan(canvas, Rect2(4.0 + i * (largeur + 14.0), HAUT, largeur, 112), plans[i], disponible, raison)
	_vigilance(canvas, Rect2(2248.0 - 406.0, HAUT, 406, 112))
	# Petite fenêtre : trois listes d'une colonne ; sinon Normal en deux colonnes.
	var larges := [715.0, 788.0, 715.0] if C.dense() else [569.0, 1080.0, 569.0]
	var x := 4.0
	for i in 3:
		_liste(canvas, i, Rect2(x, Y_LISTES, larges[i], H_LISTES_DENSE if C.dense() else H_LISTES))
		x += larges[i] + 13.0

static func _icone(parent: Node, id: String, rectangle: Rect2, couleur: Color) -> void:
	var image := C.icon(id, int(rectangle.size.x), couleur)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, rectangle)

static func _lien(parent: Node, rectangle: Rect2, texte: String, id: String, action: Callable) -> Button:
	var lien := D.button(parent, C.reach_rect(rectangle), texte, action, false, "", false, Color.WHITE, id)
	C.style_bouton_lien(lien, 21)
	lien.add_theme_color_override("font_color", Charte.DORE)
	lien.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return lien

static func _plan(canvas: Control, r: Rect2, plan: Dictionary, disponible: bool, raison: String) -> void:
	var cle := str(plan.get("key", ""))
	var teinte: Color = TEINTES.get(cle, Charte.NORMAL)
	var pose := en_place(canvas.squad, plan)
	var tuile := D.panel(canvas, r, "", "", "", "TrainingPlanTile_" + cle)
	if pose:
		var style := Charte.style_panneau(Charte.PANNEAU.lerp(Charte.NORMAL, 0.10), maxi(3, C.px(24)), 0).duplicate() as StyleBoxFlat
		style.border_color = Charte.NORMAL
		style.set_border_width_all(maxi(2, C.px(3)))
		tuile.add_theme_stylebox_override("panel", style)
	tuile.tooltip_text = str(plan.get("detail", ""))
	D.rect(tuile, Rect2(16, 30, 52, 52), Color(teinte, .18), 10)
	_icone(tuile, str(ICONES.get(cle, "train")), Rect2(29, 41, 30, 30), teinte)
	var w := r.size.x
	var titre := D.text(tuile, 86, 46, str(plan.get("label", "")).to_upper(), 26, Charte.IVOIRE, 800, w - 86 - 176)
	titre.name = "TrainingPlanName_" + cle
	D.fit_title(titre, w - 86 - 176, 34, 1, 18)
	if pose:
		var marque := D.chip(tuile, Rect2(w - 168, 18, 150, 38), "✓ En place", Charte.NORMAL)
		marque.name = "TrainingPlanOn_" + cle
	else:
		var appliquer: Button = D.button(tuile, C.reach_rect(Rect2(w - 168, 16, 150, 42)), "Appliquer", func(): canvas.app._command("training_plan", {"context": canvas.support.context, "plan": plan.key}), true, "", true, Color.WHITE, "SupportTraining_" + cle)
		appliquer.alignment = HORIZONTAL_ALIGNMENT_CENTER
		Ferme.si(appliquer, not disponible, _motif(canvas), raison, Ferme.ECRAN if canvas.locked or canvas.trained else Ferme.MOT)
		if not canvas.ete.is_empty(): appliquer.modulate.a = 0.4
	var donnees := parts(plan)
	var somme := 0
	for part: Dictionary in donnees: somme += int(part.n)
	var barre := w - 86 - 176
	var depart := 86.0
	D.rect(tuile, Rect2(86, 74, barre, 14), Charte.PANNEAU_3, 6)
	for k in 3:
		var part: Dictionary = donnees[k]
		var chiffre := w - 168 + k * 50.0
		D.text(tuile, chiffre + 25, 90, str(part.n), 24, part.couleur if int(part.n) > 0 else Charte.IVOIRE_3, 800, 48, HORIZONTAL_ALIGNMENT_CENTER)
		if int(part.n) <= 0: continue
		var l := barre * float(part.n) / float(maxi(1, somme))
		D.rect(tuile, Rect2(depart, 74, maxf(4.0, l - 3.0), 14), part.couleur, 6)
		depart += l
		var indice := k
		canvas._zone(tuile, C.reach_rect(Rect2(chiffre, 66, 50, 34)), "TrainingPlanPart_%s_%d" % [cle, k], str(part.infobulle), func(): ouvrir_part(canvas, plan, donnees, indice))

static func _vigilance(canvas: Control, r: Rect2) -> void:
	var tuile := D.panel(canvas, r, "", "", "", "TrainingGroupWatch")
	D.rect(tuile, Rect2(16, 30, 52, 52), Color(Charte.PERTE, .18), 10)
	_icone(tuile, "warning", Rect2(27, 41, 30, 30), Charte.PERTE)
	D.text(tuile, 82, 44, "VIGILANCE", 26, Charte.IVOIRE, 800, 200)
	D.chip(tuile, Rect2(r.size.x - 82, 16, 66, 34), str(canvas.watched.size()), Charte.PERTE if not canvas.watched.is_empty() else Charte.IVOIRE_3)
	for i in mini(5, canvas.watched.size()):
		var p: Dictionary = canvas.watched[i]
		var zone := Rect2(82 + i * 36, 60, 34, 40)
		canvas._portrait(tuile, p, zone)
		canvas._person_link(tuile, C.reach_rect(zone), "player", p, "TrainingGroupWatch_%d" % i)
	_lien(tuile, Rect2(r.size.x - 136, 66, 122, 34), "Fatigue ›", "TrainingGroupFatigue", func(): canvas._open_tab(4))

static func _liste(canvas: Control, indice: int, r: Rect2) -> void:
	var info: Array = LISTES[indice]
	var cle: String = info[0]
	var teinte: Color = info[3]
	var colonne := Colonne.new()
	colonne.name = "TrainingList_" + cle
	colonne.indice = indice
	colonne.teinte = teinte
	colonne.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.PANNEAU, maxi(3, C.px(24)), 0))
	canvas.add_child(colonne)
	D.place(colonne, r)
	var membres: Array = canvas.squad.filter(func(p: Dictionary): return liste_de(canvas.app, p) == indice)
	var w := r.size.x
	_icone(colonne, str(info[2]), Rect2(18, 19, 30, 30), teinte)
	var titre := D.text(colonne, 60, 44, str(info[1]), 30, teinte, 800)
	if indice == 1:
		var base := IntensiteAuto.base_seance(canvas.app)
		var x := 60.0 + titre.size.x / C.density + 22.0
		var texte := "Séance : " + str({"repos": "récupération", "normal": "normale", "intense": "intensive"}[base])
		var l := minf(250.0, w - x - 96.0)
		var ete: bool = not canvas.ete.is_empty()
		var marque := D.chip(colonne, Rect2(x, 16, l, 36), texte, Charte.IVOIRE_3 if ete else IntensiteAuto.couleur_mode(base))
		marque.name = "TrainingGroupSession"
		var lien: Button = canvas._zone(colonne, C.reach_rect(Rect2(x, 16, l, 36)), "TrainingGroupSessionLink", "Séance collective", func(): canvas._mode_dialog(false))
		Ferme.si(lien, ete, _motif(canvas), "", Ferme.ECRAN)
	var total := D.text(colonne, w - 24, 47, str(membres.size()), 40, teinte, 800, 90, HORIZONTAL_ALIGNMENT_RIGHT)
	total.name = "TrainingListCount_" + cle
	# Séance faite, match en cours, saison finie : flèches et plans fermés, la raison est dite une fois ici.
	if indice == 0 and (canvas.locked or canvas.trained): Ferme.entete(colonne, Rect2(w - 360, 13, 240, 40), _motif(canvas), "TrainingGroupsFerme")
	D.rect(colonne, Rect2(0, 66, w, 4), teinte)
	_pied(canvas, colonne, indice, w, r.size.y)
	var zone := Rect2(8, 74, w - 16, r.size.y - 74 - 70)
	var filtre: Array = POSTES[clampi(int(canvas.state.get("groupes_poste", 0)), 0, POSTES.size() - 1)][1]
	if not filtre.is_empty(): membres = membres.filter(func(p: Dictionary): return int(p.get("fam", -1)) in filtre)
	_trier(membres, str(canvas.state.get("groupes_tri", "forme")))
	if membres.is_empty():
		var vide := Vide.new()
		vide.name = "TrainingListEmpty_" + cle
		vide.teinte = teinte
		vide.mouse_filter = Control.MOUSE_FILTER_PASS
		colonne.add_child(vide)
		D.place(vide, Rect2(zone.position + Vector2(8, 8), zone.size - Vector2(16, 12)))
		_icone(vide, str(info[2]), Rect2((zone.size.x - 16) / 2.0 - 40, zone.size.y / 2.0 - 60, 80, 80), Color(teinte, .55))
	else:
		_defiler(canvas, colonne, indice, zone, membres)
	_depots(canvas, colonne, indice, colonne)

static func _defiler(canvas: Control, colonne: Control, indice: int, zone: Rect2, membres: Array) -> void:
	var cle: String = LISTES[indice][0]
	var defile := ScrollContainer.new()
	defile.name = "TrainingListScroll_" + cle
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonne.add_child(defile)
	# Des lignes entières seulement : la dernière, coupée à mi-hauteur, posait ses flèches sur le filet du pied (d30).
	var pas := float(C.px(66.0 if C.dense() else 56.0))
	zone.size.y = floorf((zone.size.y - 6.0) * C.density / pas) * pas / C.density
	D.place(defile, zone)
	var deux := indice == 1 and not C.dense()
	var grille := GridContainer.new()
	grille.columns = 2 if deux else 1
	grille.add_theme_constant_override("h_separation", C.px(12))
	grille.add_theme_constant_override("v_separation", 0)
	grille.mouse_filter = Control.MOUSE_FILTER_PASS
	C.fill(grille)
	defile.add_child(grille)
	var w := (zone.size.x - 16.0 - 14.0) / 2.0 if deux else zone.size.x - 16.0
	var h := 66.0 if C.dense() else 56.0
	# Deux colonnes : lecture de haut en bas, puis la colonne de droite.
	var ordre := membres
	if deux:
		ordre = []
		var moitie := ceili(membres.size() / 2.0)
		for i in moitie:
			ordre.append(membres[i])
			if i + moitie < membres.size(): ordre.append(membres[i + moitie])
	for k in ordre.size():
		var ligne_joueur := _ligne(canvas, ordre[k], indice, w, h)
		grille.add_child(ligne_joueur)
		load("res://ui/survol_ligne.gd").rayer_ligne(ligne_joueur, k / grille.columns)
	var defilements: Dictionary = canvas.state.get_or_add("groupes_defile", {})
	var barre := defile.get_v_scroll_bar()
	var retour := int(defilements.get(cle, 0))
	var restaurer := func():
		defile.scroll_vertical = retour
		barre.value_changed.connect(func(v: float): defilements[cle] = int(v))
	restaurer.call_deferred()

static func _ligne(canvas: Control, p: Dictionary, indice: int, w: float, h: float) -> Control:
	var cle := str(p.get("id", "")).replace(":", "_")
	var ligne := Control.new()
	ligne.name = "TrainingRow_" + cle
	ligne.set_meta("player_id", str(p.get("id", "")))
	ligne.custom_minimum_size = Vector2(C.px(w), C.px(h))
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	D.line(ligne, Vector2(4, h - 1), Vector2(w - 4, h - 1), Charte.FILET)
	var fixe: bool = blesse(p) or canvas.locked or canvas.trained
	ligne.mouse_default_cursor_shape = Control.CURSOR_ARROW if fixe else Control.CURSOR_DRAG
	var fleche := C.reach(34)
	var x_fleches := w - 2.0 * fleche - 14.0
	var x_barre := x_fleches - 62.0
	var x_forme := x_barre - (86.0 if C.dense() else 76.0)
	var l_nom := x_forme - 98.0
	var lien := Fatigue.profile_link(canvas.app, ligne, Rect2(4, 2, 52 + l_nom, h - 5), p, "TrainingName_" + cle)
	canvas._portrait(lien, p, Rect2(4, (h - 5 - 40) / 2.0, 36, 40))
	var complet := str(p.get("name", "")).strip_edges()
	var coupure := complet.find(" ")
	var court := complet.left(1) + ". " + complet.substr(coupure + 1) if coupure > 0 else complet
	D.text(lien, 48, h / 2.0 - 5, court.to_upper(), 22, Charte.IVOIRE, 800, l_nom)
	var poste := D.text(lien, 48, h - 11, str(p.get("pos", "")), 16, Charte.IVOIRE_2, 500)
	if IntensiteAuto.auto(p):
		D.text(lien, 48 + poste.size.x / C.density + 10, h - 11, "AUTO", 14, Charte.DORE, 800).name = "TrainingAuto_" + cle
	var condition := clampf(float(p.get("condition", 0)), 0.0, 100.0)
	D.text(ligne, x_barre - 12, h / 2.0 + 7, "%d %%" % roundi(condition), 22, Charte.couleur_attribut(condition), 800, x_barre - 12 - x_forme, HORIZONTAL_ALIGNMENT_RIGHT)
	# Blessé : sa pastille prend aussi la place de la jauge de charge.
	if blesse(p):
		var croix := D.chip(ligne, Rect2(x_barre, h / 2.0 - 16, w - 6.0 - x_barre, 32), "✚ %d sem." % int(p.get("injury", 0)), Charte.PERTE)
		croix.name = "TrainingInjured_" + cle
		croix.mouse_filter = Control.MOUSE_FILTER_PASS
		croix.tooltip_text = "Blessé"
		return ligne
	var charge := clampf(float(p.get("physicalLoad", 0)), 0.0, 100.0)
	D.rect(ligne, Rect2(x_barre, h / 2.0 - 5, 48, 9), Charte.PANNEAU_3, 4)
	if charge > 0: D.rect(ligne, Rect2(x_barre, h / 2.0 - 5, maxf(5.0, 48.0 * charge / 100.0), 9), Charte.INTENSIF if charge >= 55.0 else Charte.NORMAL, 4)
	var jauge := Control.new()
	jauge.mouse_filter = Control.MOUSE_FILTER_PASS
	jauge.tooltip_text = "Charge %d / 100" % roundi(charge)
	ligne.add_child(jauge)
	D.place(jauge, Rect2(x_barre, h / 2.0 - 14, 48, 28))
	# Flèche gauche vers la liste précédente, droite vers la suivante, à la couleur de la destination.
	for sens: int in [-1, 1]:
		var vers := indice + sens
		if vers < 0 or vers > 2: continue
		var bouton := Button.new()
		bouton.name = ("TrainingLeft_" if sens < 0 else "TrainingRight_") + cle
		bouton.text = "‹" if sens < 0 else "›"
		bouton.focus_mode = Control.FOCUS_ALL
		bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		bouton.tooltip_text = str(LISTES[vers][1]).get_slice(" ·", 0).capitalize()
		bouton.accessibility_name = "%s → %s" % [complet, bouton.tooltip_text]
		bouton.add_theme_font_override("font", C.font(800))
		bouton.add_theme_font_size_override("font_size", C.font_px(40))
		var couleur: Color = LISTES[vers][3]
		for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: bouton.add_theme_color_override(etat, couleur)
		bouton.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
		for etat in ["normal", "disabled"]: bouton.add_theme_stylebox_override(etat, C.box(Color.TRANSPARENT, Charte.FILET, 6, 0))
		for etat in ["hover", "pressed", "hover_pressed"]: bouton.add_theme_stylebox_override(etat, C.box(Color(couleur, .18), couleur, 6, 0))
		bouton.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, 6, 0))
		Ferme.si(bouton, fixe, _motif(canvas), "", Ferme.ICONE)
		if not canvas.ete.is_empty(): bouton.modulate.a = 0.4
		bouton.pressed.connect(func(): deplacer(canvas, p, vers))
		ligne.add_child(bouton)
		D.place(bouton, C.reach_rect(Rect2(x_fleches + (0.0 if sens < 0 else fleche + 8.0), h / 2.0 - 17, fleche, 34)))
	return ligne

static func _pied(canvas: Control, colonne: Control, indice: int, w: float, h: float) -> void:
	var y := h - 52.0
	D.line(colonne, Vector2(0, h - 66), Vector2(w, h - 66), Charte.FILET)
	var pastilles: Array = [[["Condition ▲", Charte.REPOS], ["Progrès =", Charte.IVOIRE_2]], [["Progrès ▲", Charte.NORMAL], ["Fatigue ▲", Charte.ATTRIBUT_55]], [["Progrès ▲▲", Charte.INTENSIF], ["Risque ▲", Charte.PERTE]]][indice]
	var large := (162.0 if indice != 1 else 132.0) if C.dense() else 140.0
	for i in 2: D.chip(colonne, Rect2(14 + i * (large + 10), y, large, 36), str(pastilles[i][0]), pastilles[i][1])
	if indice == 0:
		_lien(colonne, Rect2(w - 190, y, 174, 38), "Infirmerie ›", "TrainingGroupMedical", func(): canvas.app._navigate("Travail du club"))
	elif indice == 2:
		_lien(colonne, Rect2(w - 190, y, 174, 38), "Individuel ›", "TrainingGroupIndividual", func(): canvas._open_tab(2))
	else:
		var place := w - 14.0 - 2.0 * (large + 10.0) - 24.0
		var l := minf(250.0, (place - 10.0) / 2.0)
		var tris: Array = []
		for tri: Array in TRIS: tris.append(tri[1])
		var choisi := 0
		for i in TRIS.size():
			if TRIS[i][0] == canvas.state.get("groupes_tri", "forme"): choisi = i
		_choix(canvas, colonne, Rect2(w - 2.0 * l - 24, y, l, 38), "TrainingGroupSort", tris, choisi, func(i: int): canvas.state.groupes_tri = TRIS[i][0])
		var postes: Array = []
		for poste: Array in POSTES: postes.append(poste[0])
		_choix(canvas, colonne, Rect2(w - l - 14, y, l, 38), "TrainingGroupRole", postes, int(canvas.state.get("groupes_poste", 0)), func(i: int): canvas.state.groupes_poste = i)

static func _choix(canvas: Control, parent: Control, r: Rect2, id: String, textes: Array, choisi: int, retenir: Callable) -> void:
	var liste := OptionButton.new()
	liste.name = id
	for texte: String in textes: liste.add_item(texte)
	liste.select(clampi(choisi, 0, textes.size() - 1))
	C.style_bouton_contour(liste, 19)
	liste.clip_text = true
	liste.fit_to_longest_item = false
	# En bas de page : le menu s'ouvre au relâchement et au-dessus du bouton, sinon il passe sous la souris et choisit seul.
	liste.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	var menu := liste.get_popup()
	var monter := func():
		if menu.visible: menu.position = Vector2i(liste.get_screen_position()) - Vector2i(0, menu.size.y + 4)
	menu.about_to_popup.connect(func(): monter.call_deferred())
	liste.item_selected.connect(func(i: int):
		retenir.call(i)
		canvas.state.erase("groupes_defile")
		var application: Control = canvas.app
		application._render.call_deferred())
	parent.add_child(liste)
	D.place(liste, C.reach_rect(r))

static func _trier(membres: Array, tri: String) -> void:
	membres.sort_custom(func(a: Dictionary, b: Dictionary):
		var cle: String = {"forme": "condition", "charge": "physicalLoad", "poste": "fam"}.get(tri, "")
		if not cle.is_empty() and float(a.get(cle, 0)) != float(b.get(cle, 0)):
			return float(a.get(cle, 0)) > float(b.get(cle, 0)) if tri == "charge" else float(a.get(cle, 0)) < float(b.get(cle, 0))
		return str(a.get("name", "")) < str(b.get("name", "")))

# --- Cliqué-déposé ----------------------------------------------------------------------------------------------------

## Toute la colonne (et ce qu'elle contient) accepte le dépôt ; ce qui est dans une ligne mobile la fait glisser.
static func _depots(canvas: Control, noeud: Control, indice: int, colonne: Control, id: String = "") -> void:
	if noeud.has_meta("player_id"): id = str(noeud.get_meta("player_id"))
	var prendre := Callable()
	if not id.is_empty():
		var joueur_id := id
		prendre = func(_position: Vector2) -> Variant:
			var p: Dictionary = canvas.P.player(canvas.app.model, joueur_id)
			if p.is_empty() or blesse(p) or canvas.locked or canvas.trained: return null
			var apercu := PanelContainer.new()
			apercu.add_theme_stylebox_override("panel", C.box(C.SELECTED, LISTES[liste_de(canvas.app, p)][3], Charte.RAYON_PETIT, 12))
			apercu.add_child(C.label(str(p.get("name", "")), 22, Charte.IVOIRE, true, 700))
			apercu.mouse_filter = Control.MOUSE_FILTER_IGNORE
			noeud.set_drag_preview(apercu)
			return {"kind": "training_load", "player_id": joueur_id, "from": liste_de(canvas.app, p)}
	var accepte := func(_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("kind") == "training_load" and int(data.get("from", indice)) != indice
	var pose := func(_position: Vector2, data: Variant) -> void:
		# Différé : la commande redessine l'écran, jamais pendant que le moteur distribue le dépôt.
		var envoyer := func(): deplacer(canvas, canvas.P.player(canvas.app.model, str(data.get("player_id", ""))), indice)
		envoyer.call_deferred()
	noeud.set_drag_forwarding(prendre, accepte, pose)
	for enfant: Node in noeud.get_children():
		if enfant is Control: _depots(canvas, enfant, indice, colonne, id)

## Liste : s'entoure de sa couleur tant qu'un joueur d'une autre liste est traîné.
class Colonne extends Panel:
	var indice := 0
	var teinte := Color.WHITE
	var cible := false

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_BEGIN:
			var data: Variant = get_viewport().gui_get_drag_data()
			cible = data is Dictionary and data.get("kind") == "training_load" and int(data.get("from", indice)) != indice
			queue_redraw()
		elif what == NOTIFICATION_DRAG_END and cible:
			cible = false
			queue_redraw()

	func _draw() -> void:
		if not cible: return
		var cadre := StyleBoxFlat.new()
		cadre.bg_color = Color(teinte, 0.08)
		cadre.border_color = teinte
		cadre.set_border_width_all(maxi(2, C.px(4)))
		cadre.set_corner_radius_all(maxi(3, C.px(24)))
		draw_style_box(cadre, Rect2(Vector2.ZERO, size))

## Liste vide : cadre en tirets à sa couleur.
class Vide extends Control:
	var teinte := Color.WHITE

	func _draw() -> void:
		var c := Color(teinte, .35)
		var coins := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
		for i in 4: draw_dashed_line(coins[i], coins[(i + 1) % 4], c, 2.0, 10.0)
