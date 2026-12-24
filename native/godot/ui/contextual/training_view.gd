extends Control
## « Voir l'entraînement » (maquette B, choix de Léo) : le terrain en 2D, sans 3D, avec les zones Récupération / Collectif /
## Intensif / Infirmerie et les visages des joueurs. Un visage se glisse d'une zone à l'autre (même commande que
## l'onglet Groupes, training_group_plans.gd) ; un clic ouvre sa fiche ; l'infirmerie n'est ni source ni cible.
## Les réglages de séance sont à droite (sous le terrain en petite fenêtre). Coordonnées en gabarit 2560 × 1440.
const S = preload("res://ui/contextual/skin.gd")
const TV = preload("res://ui/contextual/training_visuels.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Charte = preload("res://ui/charte.gd")
const SeanceEte = preload("res://ui/seance_ete.gd")
const Plans = preload("res://ui/immersive08/training_group_plans.gd")
const IntensiteAuto = preload("res://ui/immersive08/intensite_auto.gd")
const Ferme = preload("res://ui/ferme.gd")
## Zone : [clé, titre, icône, couleur] ; les trois premières suivent les listes de l'onglet Groupes.
const ZONES := [["repos", "RÉCUPÉRATION", "renew", Charte.REPOS], ["normal", "COLLECTIF", "train", Charte.NORMAL],
	["intense", "INTENSIF", "bolt", Charte.INTENSIF], ["infirmerie", "INFIRMERIE", "warning", Charte.PERTE]]
const PASTILLES := [[["Condition ▲", Charte.REPOS], ["Progrès =", Charte.IVOIRE_2]], [["Progrès ▲", Charte.NORMAL], ["Fatigue ▲", Charte.ATTRIBUT_55]],
	[["Progrès ▲▲", Charte.INTENSIF], ["Risque ▲", Charte.PERTE]]]
var director: Node
var app: Control
var model: Dictionary = {}
var ui: Control
var _fingerprint := ""
var _taille := Vector2.ZERO
var maintained := false
## Charge choisie dans la salle (vide : celle de la semaine, meta.training).
var mode_choisi := ""
## Lus par la commande de changement de charge de l'onglet Groupes (Plans.deplacer).
var locked := false
var trained := false

func _ready() -> void:
	name = "ContextualTraining"
	app = director.app
	var fond := ColorRect.new()
	fond.color = Charte.PANNEAU.lerp(Charte.NORMAL, 0.07)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.full(fond)
	add_child(fond)
	resized.connect(func():
		if not model.is_empty() and not size.is_equal_approx(_taille): _dessiner.call_deferred())

func update_frame(value: Dictionary, _data: Dictionary = {}) -> void:
	model = value
	var fingerprint := JSON.stringify([value.get("meta", {}).get("trained"), value.get("meta", {}).get("training"), value.get("squad", []), value.get("decisions", {}).get("training", {}), value.get("clubLife", {}).get("clubSupport", {})])
	if fingerprint == _fingerprint: return
	_fingerprint = fingerprint
	_dessiner()

func _dessiner() -> void:
	if is_instance_valid(ui):
		remove_child(ui)
		ui.queue_free()
	ui = Control.new()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.full(ui)
	add_child(ui)
	_taille = size if size.x > 0 else app.size
	C.configure(minf(_taille.y, 1440.0), minf(_taille.x, 2560.0))
	trained = model.get("meta", {}).get("trained", false)
	locked = not director._live().is_empty() or model.get("meta", {}).get("phase") == "ended"
	var w := _taille.x / C.density
	var h := _taille.y / C.density
	_entete(w)
	if C.dense():
		var bas := 500.0
		_terrain(Rect2(24, 136, w - 48, h - 136 - bas - 24))
		_reglages(Rect2(24, h - bas - 16, w - 48, bas), true)
	else:
		_terrain(Rect2(24, 128, w - 48 - 560, h - 152))
		_reglages(Rect2(w - 24 - 544, 128, 544, h - 152), false)
	director._refresh_controls()

func _entete(w: float) -> void:
	var rangee := HBoxContainer.new()
	rangee.name = "ObserveHeader"
	rangee.add_theme_constant_override("separation", maxi(8, C.px(36)))
	ui.add_child(rangee)
	D.place(rangee, Rect2(24, 12, w - 48, 104))
	var titre := HBoxContainer.new()
	titre.add_theme_constant_override("separation", maxi(6, C.px(18)))
	rangee.add_child(titre)
	var ecusson: Control = S.G.crest(model.get("club", {}), maxi(28, C.px(72)))
	ecusson.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	titre.add_child(ecusson)
	var nom := C.label("BILAN DE LA SÉANCE" if trained else "OBSERVER LA PRÉPARATION", 46, Charte.IVOIRE, true, 800)
	nom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	titre.add_child(nom)
	if not trained:
		var avis := TV.pastille_avis(model.get("decisions", {}).get("training", {}), func():
			director.close_training()
			app._navigate("Effectif"))
		avis.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rangee.add_child(avis)
	var tuiles := TV.tuiles_groupe(self, model.get("squad", []))
	tuiles.custom_minimum_size.x = maxf(270.0, C.px(520))
	tuiles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(tuiles)
	var air := Control.new()
	air.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(air)
	var fermer := S.button("FERMER L’OBSERVATION", director.close_training)
	fermer.name = "ObserveClose"
	fermer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(fermer)

# --- Terrain et zones -------------------------------------------------------------------------------------------------

## Zone d'un joueur : infirmerie s'il est blessé, sinon sa liste de l'onglet Groupes.
func zone_de(p: Dictionary) -> int:
	return 3 if Plans.blesse(p) else Plans.liste_de(app, p)

func _terrain(r: Rect2) -> void:
	var pelouse := Pelouse.new()
	pelouse.name = "ObservePitch"
	ui.add_child(pelouse)
	D.place(pelouse, r)
	var m := 16.0
	var l := r.size.x - 2.0 * m
	var hz := r.size.y - 2.0 * m
	var o := r.position + Vector2(m, m)
	var rects: Array = []
	if C.dense():
		# Petite fenêtre : les trois zones de travail se partagent la largeur selon leur monde, pour éviter de défiler.
		var poids: Array = []
		for i in 3: poids.append(maxf(9.0, model.get("squad", []).filter(func(p: Dictionary): return zone_de(p) == i).size()))
		var somme: float = poids[0] + poids[1] + poids[2]
		var x := o.x
		for part: float in [0.87 * poids[0] / somme, 0.87 * poids[1] / somme, 0.87 * poids[2] / somme, 0.13]:
			var large := (l - 36.0) * part
			rects.append(Rect2(x, o.y, large, hz))
			x += large + 12.0
	else:
		var a := (l - 32.0) * 0.30
		var b := (l - 32.0) * 0.45
		var c := l - 32.0 - a - b
		var haut := (hz - 16.0) * 0.60
		rects = [Rect2(o.x, o.y, a, hz), Rect2(o.x + a + 16, o.y, b, hz), Rect2(o.x + a + b + 32, o.y, c, haut),
			Rect2(o.x + a + b + 32, o.y + haut + 16, c, hz - haut - 16)]
	for i in 4: _zone(i, rects[i])

func _zone(indice: int, r: Rect2) -> void:
	var info: Array = ZONES[indice]
	var cle: String = info[0]
	var teinte: Color = info[3]
	var zone: Panel
	if indice < 3:
		var colonne := Plans.Colonne.new()
		colonne.indice = indice
		colonne.teinte = teinte
		zone = colonne
	else: zone = Panel.new()
	zone.name = "ObserveZone_" + cle
	var style := Charte.style_panneau(Color(Charte.PANNEAU.lerp(teinte, 0.10), 0.88), maxi(3, C.px(22)), 0).duplicate() as StyleBoxFlat
	style.border_color = teinte
	style.set_border_width_all(maxi(1, C.px(3)))
	zone.add_theme_stylebox_override("panel", style)
	ui.add_child(zone)
	D.place(zone, r)
	var membres: Array = model.get("squad", []).filter(func(p: Dictionary): return zone_de(p) == indice)
	membres.sort_custom(func(a: Dictionary, b: Dictionary): return TV.condition(a) < TV.condition(b))
	var w := r.size.x
	var icone := TV.icone(str(info[2]), 0, teinte)
	zone.add_child(icone)
	D.place(icone, Rect2(16, 18, 30, 30))
	var total := D.text(zone, w - 16, 48, str(membres.size()), 40, teinte, 800, 70, HORIZONTAL_ALIGNMENT_RIGHT)
	total.name = "ObserveCount_" + cle
	var titre := D.text(zone, 54, 44, str(info[1]), 30, teinte, 800, w - 54 - 78)
	D.fit_title(titre, w - 54 - 78, 40, 1, 20)
	var pied := 0.0
	if indice < 3:
		pied = 62.0
		var large := minf(180.0, (w - 42.0) / 2.0)
		for i in 2: D.chip(zone, Rect2(14 + i * (large + 12), r.size.y - 50, large, 36), str(PASTILLES[indice][i][0]), PASTILLES[indice][i][1])
	else:
		pied = 62.0
		var lien := D.button(zone, C.reach_rect(Rect2(12, r.size.y - 52, w - 24, 40)), "Suivi médical ›", func():
			director.close_training()
			app._navigate("Travail du club"), false, "", true, Color.WHITE, "ObserveMedical")
		C.style_bouton_lien(lien, 22)
		lien.add_theme_color_override("font_color", Charte.DORE)
	var corps := Rect2(8, 66, w - 16, r.size.y - 66 - pied)
	if membres.is_empty():
		var vide := TV.icone(str(info[2]), 0, Color(teinte, 0.45))
		zone.add_child(vide)
		var cote := minf(96.0, corps.size.x - 20)
		D.place(vide, Rect2(corps.get_center() - Vector2(cote, cote) / 2.0, Vector2(cote, cote)))
	else: _visages(zone, corps, membres, cle)
	if indice < 3: Plans._depots(self, zone, indice, zone)

## Visages d'une zone : la plus grande taille qui montre tout le monde, défilement seulement en dernier recours.
func _visages(zone: Control, corps: Rect2, membres: Array, cle: String) -> void:
	var dispo := corps.size * C.density
	var police := clampi(C.px(20), 12, 18)
	var diametre := maxi(36, C.px(116))
	var cellule := Vector2.ZERO
	while true:
		cellule = Vector2(maxf(diametre + 10.0, police * 5.4), diametre + 2.0 * police + 8.0)
		var colonnes := maxi(1, int((dispo.x - 10.0) / (cellule.x + 4.0)))
		if ceili(membres.size() / float(colonnes)) * (cellule.y + 4.0) <= dispo.y or diametre <= 36: break
		diametre -= 2
	var defile := ScrollContainer.new()
	defile.name = "ObserveScroll_" + cle
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	zone.add_child(defile)
	D.place(defile, corps)
	var flux := HFlowContainer.new()
	flux.add_theme_constant_override("h_separation", 4)
	flux.add_theme_constant_override("v_separation", 4)
	flux.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flux.mouse_filter = Control.MOUSE_FILTER_PASS
	defile.add_child(flux)
	for p: Dictionary in membres: flux.add_child(_jeton(p, diametre, police, cellule))

func _jeton(p: Dictionary, diametre: int, police: int, cellule: Vector2) -> Button:
	var id := str(p.get("id", ""))
	var blesse := Plans.blesse(p)
	var jeton := Button.new()
	jeton.name = "ObserveToken_" + id.replace(":", "_")
	if not blesse: jeton.set_meta("player_id", id)
	jeton.custom_minimum_size = cellule
	jeton.focus_mode = Control.FOCUS_ALL
	jeton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	jeton.tooltip_text = "%s · %s" % [str(p.get("name", "")), str(p.get("pos", ""))]
	jeton.accessibility_name = jeton.tooltip_text
	for etat in ["normal", "disabled"]: jeton.add_theme_stylebox_override(etat, C.box(Color.TRANSPARENT, Color.TRANSPARENT, 8, 0))
	for etat in ["hover", "pressed", "hover_pressed"]: jeton.add_theme_stylebox_override(etat, C.box(Color(Charte.IVOIRE, 0.10), Color.TRANSPARENT, 8, 0))
	jeton.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, 8, 0))
	jeton.pressed.connect(func(): _fiche(id))
	var visage := TV.portrait_anneau(p, diametre, maxf(3.0, diametre * 0.065))
	jeton.add_child(visage)
	visage.position = Vector2((cellule.x - diametre) / 2.0, 2)
	visage.size = Vector2(diametre, diametre)
	var famille := str(TV.prenom_nom(p)[1]).to_upper()
	var taille := police
	while taille > 10 and C.font(800).get_string_size(famille, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > cellule.x - 2.0: taille -= 1
	var cond := TV.condition(p)
	var lignes := [[famille, taille, Charte.IVOIRE], ["✚ %d sem." % int(p.get("injury", 0)) if blesse else "%d %%" % roundi(cond), police, Charte.PERTE if blesse else TV.couleur_condition(cond)]]
	for i in 2:
		var texte := TV.texte(lignes[i][0], lignes[i][1], lignes[i][2], C.font(800))
		texte.clip_text = true
		texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		jeton.add_child(texte)
		texte.position = Vector2(0, diametre + 3 + i * (police + 3))
		texte.size = Vector2(cellule.x, police + 5)
	var filtre := str(get_meta("filtre_groupe", ""))
	if (filtre == "aptes" and blesse) or (filtre == "blesses" and not blesse) or (filtre == "charges" and TV.charge(p) < 45.0):
		jeton.modulate.a = 0.22
	return jeton

func _fiche(id: String) -> void:
	if app.waiting: return
	director.close_training()
	if is_instance_valid(app.navigation_controller): app.navigation_controller.open_entity({"kind": "player", "id": id})

# --- Réglages de séance -----------------------------------------------------------------------------------------------

## Colonne de droite, ou bandeau de quatre colonnes sous le terrain en petite fenêtre.
func _reglages(r: Rect2, bandeau: bool) -> void:
	var panneau := Panel.new()
	panneau.name = "ObserveSettings"
	panneau.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.PANNEAU, maxi(3, C.px(22)), 0))
	ui.add_child(panneau)
	D.place(panneau, r)
	var training: Dictionary = model.get("decisions", {}).get("training", {})
	var support: Dictionary = model.get("clubLife", {}).get("clubSupport", {})
	var plan_data: Dictionary = support.get("training", {})
	var disponible: bool = plan_data.get("available", false)
	# Les commandes gardent leur taille de base et grandissent d'un bloc au-delà de 1080p.
	var echelle := 1.0 if bandeau else maxf(1.0, _taille.y / 1080.0)
	var boite: BoxContainer = HBoxContainer.new() if bandeau else VBoxContainer.new()
	boite.add_theme_constant_override("separation", 12 if bandeau else 10)
	panneau.add_child(boite)
	boite.position = Vector2(10, 8 if bandeau else 12)
	boite.scale = Vector2(echelle, echelle)
	boite.size = (panneau.size - boite.position * 2.0) / echelle
	if trained:
		var fait := TV.pastille("check", "Séance effectuée", Charte.CONDITION, 18)
		fait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		fait.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var motif: Variant = plan_data.get("session", {}).get("reason")
		if motif != null:
			fait.mouse_filter = Control.MOUSE_FILTER_STOP
			fait.tooltip_text = str(motif)
		boite.add_child(fait)
		return
	# Été vécu jour après jour : aucune séance avant l'ouverture du calendrier, donc ni charge, ni plan, ni bouton à régler.
	var ete := SeanceEte.mot(model)
	if not ete.is_empty():
		var attente := TV.pastille("lock", ete, Charte.IVOIRE_2, 18)
		attente.name = "TrainingSummerWait"
		attente.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		attente.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		boite.add_child(attente)
		return
	var colonne := func() -> BoxContainer:
		if not bandeau: return boite
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 6)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boite.add_child(c)
		return c
	var charge: BoxContainer = colonne.call()
	charge.add_child(S.label("Préparer la séance", 17, S.GOLD))
	# Charge de la séance : la même base que les zones, envoyée avec « Effectuer la séance ».
	var mode := _mode_seance()
	var choix := TV.choix_charge(mode, _choisir_charge, disponible)
	charge.add_child(choix)
	if maintained: charge.add_child(TV.pastille("check", "Réglages gardés", Charte.CONDITION, 15))
	else: charge.add_child(TV.bouton_secondaire("Maintenir les réglages", "lock", func(): maintained = true; _dessiner(), "TrainingMaintain"))
	var plans: BoxContainer = colonne.call()
	if not bandeau: plans.add_child(S.label("Plans du staff", 15, S.GOLD))
	for plan: Dictionary in plan_data.get("plans", []):
		var appliquer := func(): director.command("training_plan", {"context":support.get("context"), "plan":plan.get("key")})
		plans.add_child(TV.tuile_plan(plan, appliquer, disponible))
	var priorite: BoxContainer = colonne.call()
	var collective: Dictionary = training.get("collective", {})
	priorite.add_child(S.label("Priorité de la semaine", 15, S.GOLD))
	priorite.add_child(TV.tuiles_priorites(collective.get("options", []), collective.get("selected"), func(id: String): director.command("set_collective_focus", {"focus":id}), collective.get("available", false)))
	var seance := TV.bouton_seance(_perform_training, disponible)
	# Panneau fermé : la raison est écrite une fois, sur « Effectuer la séance » ; les tuiles restent seulement grisées.
	Ferme.si(seance, not disponible, Ferme.periode(app) if locked else "indisponible")
	if bandeau: charge.add_child(seance)
	else: boite.add_child(seance)

func _mode_seance() -> String:
	return mode_choisi if not mode_choisi.is_empty() else IntensiteAuto.base_seance(app)

## Le choix est partagé avec l'onglet Groupes : les zones et la séance lancée disent la même chose.
func _choisir_charge(cle: String) -> void:
	mode_choisi = cle
	if not app.management_ui.get("immersive_training") is Dictionary: app.management_ui.immersive_training = {}
	app.management_ui.immersive_training.mode = cle
	_dessiner()

func _perform_training() -> void:
	if model.get("meta", {}).get("trained", false) or SeanceEte.actif(model): return
	# Maintaining the plan must preserve the actual collective mode, including
	# recovery/intensive. A training_plan response may explicitly change it.
	director.command("train", {"mode":_mode_seance()})

## Pelouse : bandes et lignes d'un terrain vu de dessus (décor).
class Pelouse extends Control:
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("1d4a32"))
		var bande := size.x / 16.0
		for i in 8: draw_rect(Rect2(i * 2.0 * bande, 0, bande, size.y), Color(1, 1, 1, 0.035))
		var trait_ := Color(Charte.CREME, 0.45)
		var m := 10.0
		draw_rect(Rect2(m, m, size.x - 2 * m, size.y - 2 * m), trait_, false, 2.0)
		for x: float in [0.07, 0.22, 0.5, 0.78, 0.93]: draw_line(Vector2(size.x * x, m), Vector2(size.x * x, size.y - m), trait_, 2.0)
		for x: float in [0.43, 0.57]: draw_dashed_line(Vector2(size.x * x, m), Vector2(size.x * x, size.y - m), trait_, 2.0, 14.0)
