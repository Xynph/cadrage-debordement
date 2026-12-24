extends RefCounted
## Onglets Consignes, Phases arrêtées et Entraînement de la Tactique (Léo, 22/11/2026 : « tout l'écran Tactique trop
## moche, pas assez coloré, pas dans notre DA ») : même page que la Composition, même en-tête (titre Anton, pastilles,
## bandeau du match aux couleurs des clubs, onglets), contenu en cartes flottantes, terrains verts et pastilles franches.
## Mise en page « Terrain » (choix de Léo, 22/11/2026) : celle de la Composition, grand terrain vertical à gauche et
## cartes à droite.
## Aucune phrase d'aide : les descriptions du moteur passent en infobulle. Commandes du moteur seulement
## (`set_tactics`, `playbook_set`) ; les écrans complets (Préparation, Plan de jeu, Entraînement) restent ouverts par
## le bouton de l'en-tête et par chaque tuile qui y mène.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const SeanceEte = preload("res://ui/seance_ete.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const Entete = preload("res://ui/immersive08/tactics_entete.gd")
const Vertical = preload("res://ui/immersive08/tactics_vertical.gd")
const Ferme = preload("res://ui/ferme.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Consignes = preload("res://ui/immersive08/preparation_consignes.gd")
const Combinaisons = preload("res://ui/immersive08/tactics_combinaisons_vues.gd")
const Combi = preload("res://ui/immersive08/tactics_combinaisons.gd")
const Watch = preload("res://ui/management_state.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Finisseurs = preload("res://ui/immersive08/tactics_finisseurs.gd")

const NOMS := {1: "Consignes", 2: "Phases arrêtées", 4: "Entraînement", 5: "Finisseurs"}
const ATTAQUE := Pieces.BLEU
const DEFENSE := Pieces.VIOLET
const HAUT := 196.0
const BAS := 1298.0
## Zones de chute des renvois (mètres depuis la médiane).

static func actuel(app: Control) -> int:
	var onglet := int(app.management_ui.get("tactique_onglet", 0))
	# Finisseurs : seulement quand le jeu les prépare (carrière, hors match).
	if onglet == 5 and not Finisseurs.disponible(app): return 0
	return onglet if NOMS.has(onglet) else 0

static func choisir_onglet(app: Control, index: int) -> void:
	app.management_ui.tactique_onglet = index if NOMS.has(index) else 0
	app._render()

static func build(app: Control, page: Control, onglet: int) -> void:
	_entete(app, page, onglet)
	match onglet:
		1: _consignes(app, page)
		2: _phases(app, page)
		4: _entrainement(app, page)
		5: Finisseurs.build(app, page)

# --- En-tête ---------------------------------------------------------------------------------------------------------

static func _entete(app: Control, page: Control, onglet: int) -> void:
	var nom: String = NOMS[onglet]
	var titre := Kit.titre_page(page, 0, 40, nom, 38, 700)
	titre.name = "TacticsTabTitle"
	var x := Charte.TITRE_FICHE.get_string_size(nom.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(38))).x / C.density + 24
	titre.size.x = (x - 20) * C.density
	var y := Entete.LIGNE_1 + 4
	match onglet:
		1:
			var t: Dictionary = app.model.get("tactics", {})
			x += _pastille(page, x, y, "Attaque · " + _libelle(t.get("attacks", []), t.get("attack")), "ball", "TacticsTabAttack", ATTAQUE) + 10
			x += _pastille(page, x, y, "Défense · " + _libelle(t.get("defenses", []), t.get("defense")), "shield", "TacticsTabDefense", DEFENSE) + 10
			var locales := 0
			for zone: Dictionary in _carnet(app).get("zones", []):
				if str(zone.get("attack", "inherit")) != "inherit" or str(zone.get("defence", "inherit")) != "inherit": locales += 1
			x += _pastille(page, x, y, "Zones · %d/4" % locales, "flag-solid" if locales > 0 else "flag", "TacticsTabZones", Pastilles.TURQUOISE if locales > 0 else Charte.IVOIRE_2, func(): _ouvrir_carnet(app, 0)) + 10
			Entete.bouton(page, 2248, "Préparation du match", "tactic", func(): app.Immersive.open_preparation(app, 0), "TacticsTabOpenFull")
		2:
			# Combinaison d'attaque active de chaque phase ; un clic ouvre la phase.
			var toutes: Variant = _carnet(app).get("combinaisons", {})
			for p: Array in Combi.PHASES:
				var d: Dictionary = toutes.get("%s_attaque" % p[0], {}) if toutes is Dictionary else {}
				var l: Array = d.get("liste", [])
				if l.is_empty(): continue
				var actif := str(l[clampi(int(d.get("active", 0)), 0, l.size() - 1)].get("nom", ""))
				var phase := str(p[0])
				x += _pastille(page, x, y, "%s · %s" % [str(p[1]), actif], str(p[2]), "TacticsTabPhase_" + phase, p[3], func():
					Combi.etat(app).phase = phase
					Combi.etat(app).scenario = "attaque"
					app._render()) + 10
			Entete.bouton(page, 2248, "Carnet de jeu", "tactic", func(): _ouvrir_carnet(app, 1), "TacticsTabOpenFull")
		4:
			var meta: Dictionary = app.model.get("meta", {})
			var fait := bool(meta.get("trained", false))
			# Été vécu : aucune séance n'est à faire, la pastille dit quand elles reprennent.
			var ete := SeanceEte.mot(app.model)
			var seance := ete if not ete.is_empty() else "Séance faite" if fait else "Séance à faire"
			x += _pastille(page, x, y, seance, "check" if fait and ete.is_empty() else "train", "TacticsTabSeance", Charte.IVOIRE_2 if not ete.is_empty() else Pieces.VERT if fait else Pieces.ORANGE, func(): _ouvrir_entrainement(app, 0)) + 10
			x += _pastille(page, x, y, "Semaine %d" % (int(meta.get("week", 0)) + 1), "calendar", "TacticsTabSemaine", Pieces.BLEU, func(): app._navigate("Calendrier")) + 10
			Entete.bouton(page, 2248, "Plan d'entraînement", "train", func(): _ouvrir_entrainement(app, 0), "TacticsTabOpenFull")
		5:
			Finisseurs.entete(app, page)
	Entete._bandeau(app, page)
	D.line(page, Vector2(0, 122), Vector2(2248, 122), Charte.FILET)

static func _pastille(page: Control, x: float, y: float, texte: String, icone: String, id: String, couleur: Color, action: Callable = Callable(), bulle: String = "") -> float:
	return Pieces.pastille(page, x, y, texte, icone, id, bulle, couleur, Charte.PANNEAU_3, action)

static func _libelle(options: Variant, id: Variant) -> String:
	if options is Array:
		for option: Variant in options:
			if option is Dictionary and str(option.get("id")) == str(id): return str(option.get("label", id))
	return "—"

static func _carnet(app: Control) -> Dictionary:
	return app.model.get("clubLife", {}).get("playbook", {})

static func _ouvrir_carnet(app: Control, onglet: int) -> void:
	app.management_ui.playbook_tab = onglet
	app._navigate("Plan de jeu")

## Condition, charge, joueurs à surveiller : Effectif › Condition.
static func _vers_forme(app: Control) -> void:
	if not app.management_ui.get("roster") is Dictionary: app.management_ui.roster = load("res://ui/management_state.gd").defaults()
	app.management_ui.roster.immersive_tab = 1
	app._navigate("Effectif")

static func _ouvrir_entrainement(app: Control, onglet: int) -> void:
	if not app.management_ui.get("immersive_training") is Dictionary: app.management_ui.immersive_training = {}
	app.management_ui.immersive_training.tab = onglet
	app.Immersive.open_training(app)

# --- Pièces communes -------------------------------------------------------------------------------------------------

## Titre de bloc en Anton avec un epais de couleur à gauche.
static func _titre_bloc(page: Control, x: float, y: float, texte: String, couleur: Color, largeur: float = 600) -> float:
	Kit.marqueur(page, Rect2(x, y + 4, 5, 30), couleur)
	var t := Kit.titre(page, x + 16, y + 30, texte, 28, largeur)
	t.add_theme_font_override("font", Charte.TITRE_FICHE)
	t.name = "TacticsBloc_" + texte.validate_node_name()
	return x + 16 + Charte.TITRE_FICHE.get_string_size(texte.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(28))).x / C.density + 18

## Fond d'une carte : panneau presque opaque, comme les plaques posées sur la pelouse.
static func _fond() -> Color:
	return Color(Charte.PANNEAU, .9)

## Carte de choix (bouton) : contour franc de la couleur quand elle est retenue ; posée avant son contenu.
static func _carte(page: Control, zone: Rect2, id: String, choisi: bool, couleur: Color, actif: bool, action: Callable, bulle: String) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.tooltip_text = bulle
	b.accessibility_name = bulle
	var fond := _fond()
	var normal := C.box(fond.lerp(couleur, .10) if choisi else fond, couleur if choisi else Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
	normal.set_border_width_all(3 if choisi else 0)
	var survol := normal.duplicate() as StyleBoxFlat
	survol.bg_color = normal.bg_color.lightened(.07)
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE, 0)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	Charte.sans_ombre(focus)
	for etat in ["normal", "pressed", "disabled"]: b.add_theme_stylebox_override(etat, normal)
	b.add_theme_stylebox_override("hover", survol if actif and not choisi else normal)
	b.add_theme_stylebox_override("hover_pressed", survol)
	b.add_theme_stylebox_override("focus", focus)
	Ferme.si(b, not actif and not choisi, "ferme", "", Ferme.ECRAN)
	Ferme.occupe(b, choisi)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not b.disabled else Control.CURSOR_ARROW
	b.pressed.connect(action)
	page.add_child(b)
	D.place(b, zone)
	return b

## Pastilles d'effet (▲ / ▼ / =) en ligne, retour à la ligne si la place manque. Rend le bas.
static func _effets(parent: Control, x: float, y: float, largeur: float, effets: Array, prefixe: String) -> float:
	var cx := x
	var cy := y
	for effet: Array in effets:
		var texte := str(effet[0])
		var w := Pieces.largeur_pastille(texte)
		if cx > x and cx + w > x + largeur:
			cx = x
			cy += 42
		Pieces.pastille(parent, cx, cy, texte, "", prefixe + texte.validate_node_name(), "", effet[1], Charte.PANNEAU_3)
		cx += w + 8
	return cy + 34

static func _effets_intention(cote: String, id: String) -> Array:
	var rendu: Array = []
	for e: Array in Consignes.EFFETS.get(cote, {}).get(id, []):
		var signe := "▲ " if e[1] == "haut" else "▼ " if e[1] == "bas" else "= "
		rendu.append([signe + str(e[0]), e[2]])
	return rendu

static func _transparent(noeud: Node) -> void:
	for enfant in noeud.get_children():
		if enfant is Control and not enfant is Button: (enfant as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_transparent(enfant)

## Pelouse verticale de la Composition, à la même place que le terrain du XV.
static func _pelouse(page: Control) -> Control:
	var pelouse = Vertical.Pelouse.new()
	pelouse.name = "TacticsTabPitch"
	pelouse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(pelouse)
	D.place(pelouse, Vertical.TERRAIN)
	pelouse.cadre = Rect2(Vector2.ZERO, Vertical.TERRAIN.size * C.density)
	return pelouse

## Point de la pelouse verticale en unités de la page (x en mètres depuis la touche gauche, y depuis l'en-but adverse).
static func _point(x_m: float, y_m: float) -> Vector2:
	return Vertical.TERRAIN.position + Vector2(x_m / Vertical.LARGEUR * Vertical.TERRAIN.size.x, y_m / Vertical.LONGUEUR * Vertical.TERRAIN.size.y)

static func _intentions_editables(app: Control) -> bool:
	var live: Variant = app.model.get("live")
	return not bool(app.get("waiting")) and not (live is Dictionary and not live.is_empty()) and str(app.model.get("meta", {}).get("phase", "")) != "ended"

# --- Consignes -------------------------------------------------------------------------------------------------------

## Hauteur d'une ligne de consigne ou de zone, et de la ligne d'en-têtes de colonnes (style Effectif).
const LIGNE := 76.0
const ENTETE_COLONNES := 40.0

## Consignes en listes à lignes (Léo, 29/11/2026 : « pas de tuiles », référence Effectif) : à gauche les quatre zones,
## à droite « Avec le ballon » puis « Sans le ballon », une ligne par consigne ; un clic sur la ligne choisit.
static func _consignes(app: Control, page: Control) -> void:
	var t: Dictionary = app.model.get("tactics", {})
	var cotes := [["attack", "attacks", "Avec le ballon", "Attack", ATTAQUE, "ball"], ["defense", "defenses", "Sans le ballon", "Defense", DEFENSE, "shield"]]
	_zones_liste(app, page)
	var gauche := Vertical.DROITE
	var largeur := 2248.0 - gauche
	if not _intentions_editables(app) and not bool(app.get("waiting")): Ferme.entete(page, Rect2(gauche + 420, HAUT - 2, 220, 38), Ferme.periode(app), "TacticsIntentionsFerme")
	var bas := _liste_intentions(app, page, gauche, HAUT - 4, largeur, cotes[0], t)
	_liste_intentions(app, page, gauche, bas + 26, largeur, cotes[1], t)

## Panneau de liste (rayon 18, sans bordure) avec sa ligne d'en-têtes de colonnes [[x, MOT], …].
static func _panneau_liste(page: Control, rect: Rect2, id: String, colonnes: Array) -> Panel:
	var panneau := D.rect(page, rect, _fond(), Charte.RAYON_CARTE)
	panneau.name = id
	panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for colonne: Array in colonnes:
		D.text(panneau, float(colonne[0]), 30, str(colonne[1]), 15, Charte.IVOIRE_3, 700, 260).mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.line(panneau, Vector2(12, ENTETE_COLONNES + 4), Vector2(rect.size.x - 12, ENTETE_COLONNES + 4), Charte.FILET)
	return panneau

## Bouton de ligne : survol qui se démarque, ligne choisie en voile de la couleur + liseré franc à gauche et contour.
static func _ligne(parent: Control, rect: Rect2, id: String, choisi: bool, couleur: Color, actif: bool, action: Callable, bulle: String, pair: bool) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.tooltip_text = bulle
	b.accessibility_name = bulle
	var fond := Color(couleur, .16) if choisi else (Color(Charte.IVOIRE, .035) if pair else Color.TRANSPARENT)
	var normal := C.box(fond, couleur if choisi else Color.TRANSPARENT, 10, 0)
	normal.set_border_width_all(2 if choisi else 0)
	normal.border_width_left = 6 if choisi else 0
	var survol := normal.duplicate() as StyleBoxFlat
	survol.bg_color = Color(Charte.IVOIRE, .09) if not choisi else fond
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, 10, 0)
	focus.set_border_width_all(2)
	Charte.sans_ombre(focus)
	for etat in ["normal", "pressed", "disabled"]: b.add_theme_stylebox_override(etat, normal)
	b.add_theme_stylebox_override("hover", survol if actif and not choisi else normal)
	b.add_theme_stylebox_override("hover_pressed", survol)
	b.add_theme_stylebox_override("focus", focus)
	Ferme.si(b, not actif and not choisi, "ferme", "", Ferme.ECRAN)
	Ferme.occupe(b, choisi)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not b.disabled else Control.CURSOR_ARROW
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, rect)
	return b

## Rond de couleur avec l'icône du côté (ballon bleu = attaque, bouclier violet = défense).
static func _rond_cote(parent: Control, x: float, y: float, icone: String, couleur: Color, plein: bool) -> void:
	var rond := D.rect(parent, Rect2(x, y, 40, 40), couleur if plein else Color(couleur, .2), Charte.RAYON_PILULE)
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image := C.icon(icone, 22, Charte.PANNEAU if plein else couleur)
	rond.add_child(image)
	D.place(image, Rect2(9, 9, 22, 22))

## Liste d'un côté : titre de bloc, en-têtes, une ligne par consigne (rond du côté, miniature du schéma — un clic l'agrandit
## en petite fenêtre —, nom, pastilles d'effet ▲/▼/=, pastille « Choisie »). Rend le bas du panneau.
static func _liste_intentions(app: Control, page: Control, x: float, y: float, largeur: float, cote: Array, t: Dictionary) -> float:
	var options: Array = t.get(cote[1], [])
	_titre_bloc(page, x, y, str(cote[2]), cote[4])
	if options.is_empty(): return y + 40
	var choisie := str(t.get(cote[0], ""))
	var hauteur := ENTETE_COLONNES + 14 + options.size() * LIGNE + 8
	var panneau := _panneau_liste(page, Rect2(x, y + 46, largeur, hauteur), "TacticsListe" + str(cote[3]), [[96, "SCHÉMA"], [244, "CONSIGNE"], [532, "EFFETS"]])
	var actif := _intentions_editables(app)
	var cle: String = cote[0]
	for n in options.size():
		var option: Dictionary = options[n]
		var id := str(option.get("id", ""))
		var choisi := id == choisie
		var rect := Rect2(12, ENTETE_COLONNES + 12 + n * LIGNE, largeur - 24, LIGNE - 4)
		var ligne := _ligne(panneau, rect, "TacticsTab%s_%s" % [cote[3], id], choisi, cote[4], actif, func(): _choisir_intention(app, cle, id), "%s\n%s" % [str(option.get("label", "")), str(option.get("description", ""))], n % 2 == 1)
		var h := rect.size.y
		_rond_cote(ligne, 18, (h - 40) / 2.0, str(cote[5]), cote[4], choisi)
		# Miniature du schéma : bouton à part (au-dessus de la ligne), qui ouvre le grand schéma sans choisir.
		var mini := Button.new()
		mini.name = "TacticsSchemaLien_%s_%s" % [cote[3], id]
		mini.flat = true
		mini.focus_mode = Control.FOCUS_ALL
		mini.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mini.tooltip_text = "Schéma · " + str(option.get("label", ""))
		mini.accessibility_name = mini.tooltip_text
		var label_option := str(option.get("label", ""))
		mini.pressed.connect(func(): _fenetre_schema(page, cle, id, label_option, cote[4]))
		ligne.add_child(mini)
		D.place(mini, Rect2(72, (h - 60) / 2.0, 112, 60))
		var schema = Consignes.Schema.new()
		schema.name = "Schema_" + id
		schema.cote = cle
		schema.id = id
		schema.accent = cote[4]
		mini.add_child(schema)
		D.place(schema, Rect2(0, 0, 112, 60))
		var loupe := C.icon("search", 16, Charte.IVOIRE)
		mini.add_child(loupe)
		D.place(loupe, Rect2(92, 40, 16, 16))
		var titre := Kit.titre(ligne, 232, h / 2.0 + 11, label_option, 28, 280)
		titre.add_theme_font_override("font", Charte.TITRE_FICHE)
		titre.add_theme_color_override("font_color", cote[4] if choisi else Charte.IVOIRE)
		_effets(ligne, 520, (h - 34) / 2.0, rect.size.x - 520 - 200, _effets_intention(cle, id), "Effet_%s_" % id)
		if choisi: Consignes.coche(ligne, rect.size.x - 18, (h - 34) / 2.0)
		_transparent(ligne)
	return y + 46 + hauteur

## Petite fenêtre visuelle : le schéma en grand et ses pastilles d'effet (aucune phrase).
static func _fenetre_schema(page: Control, cle: String, id: String, label: String, couleur: Color) -> void:
	var fond := Fenetre.ouvrir(page, "TacticsSchemaFenetre", label, "ball" if cle == "attack" else "shield", 860, 600)
	var schema = Consignes.Schema.new()
	schema.name = "SchemaGrand_" + id
	schema.cote = cle
	schema.id = id
	schema.accent = couleur
	schema.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(schema)
	D.place(schema, Rect2(28, 84, 804, 440))
	_effets(fond, 28, 542, 804, _effets_intention(cle, id), "EffetGrand_%s_" % id)

static func _choisir_intention(app: Control, cle: String, id: String) -> void:
	var t: Dictionary = app.model.get("tactics", {})
	var payload := {"attack": t.get("attack", "equilibre"), "defense": t.get("defense", "equilibre")}
	payload[cle] = id
	app._command("set_tactics", payload)

## Données d'une zone du carnet : [n°, libellé, attaque effective, défense effective, locale ?, actuelle ?].
static func _zone(app: Control, i: int) -> Array:
	var carnet := _carnet(app)
	var zone: Dictionary = carnet.get("zones", [])[i]
	var locale := str(zone.get("attack", "inherit")) != "inherit" or str(zone.get("defence", "inherit")) != "inherit"
	return [i + 1, str(zone.get("label", "")), _libelle(carnet.get("attackOptions", []), zone.get("effectiveAttack")), _libelle(carnet.get("defenceOptions", []), zone.get("effectiveDefence")), locale, carnet.get("currentZone") == zone.get("id"), str(zone.get("id", i))]

## Ligne d'une zone : n°, nom, pastilles Attaque (bleu) / Défense (violet), état (drapeau = consigne locale, flèches =
## plan principal) ; la zone où se joue le match est cerclée de vert. Clic → Plan de jeu.
static func _ligne_zone(app: Control, parent: Control, rect: Rect2, z: Array, pair: bool) -> void:
	var fond := Color(Charte.VERT_CLAIR, .12) if z[5] else Color.TRANSPARENT
	var plaque := D.rect(parent, rect, fond, 10, Charte.VERT_CLAIR if z[5] else Color.TRANSPARENT)
	plaque.name = "TacticsZone_%s" % z[6]
	load("res://ui/survol_ligne.gd").rayer_ligne(plaque, 1 if pair else 0)
	# Deux lignes, rien ne se chevauche même à 1280 : n° à gauche ; en haut le nom et l'état (aligné à droite, place
	# réservée) ; en bas les pastilles Attaque / Défense.
	var h := rect.size.y
	var numero := D.text(plaque, 16, h / 2.0 + 13, "%02d" % int(z[0]), 36, Charte.VERT_CLAIR if z[5] else Charte.IVOIRE, 500, 56)
	numero.add_theme_font_override("font", Charte.TITRE_FICHE)
	var etat := "Consigne locale" if z[4] else "Plan principal"
	# Même pastille d'état que le Plan de jeu : turquoise + drapeau « Consigne locale », gris + flèches « Plan principal ».
	var pastille_etat := Pastilles.pastille(etat, Pastilles.TURQUOISE if z[4] else Charte.IVOIRE_2, "flag-solid" if z[4] else "renew", "", 18, "TacticsZoneEtat_%s" % z[6])
	var large_etat := Pastilles.poser_a_droite(plaque, pastille_etat, rect.size.x - 12, 8)
	var nom := Kit.titre(plaque, 70, 32, str(z[1]), 22, rect.size.x - 70 - 12 - large_etat - 12)
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	var x := 70.0
	x += Pieces.pastille(plaque, x, h - 40, str(z[2]), "ball", "TacticsZoneAttaque_%s" % z[6], "", ATTAQUE) + 8
	Pieces.pastille(plaque, x, h - 40, str(z[3]), "shield", "TacticsZoneDefense_%s" % z[6], "", DEFENSE)
	_transparent(plaque)
	Pieces.rendre_cliquable(plaque, rect.size, func(): _ouvrir_carnet(app, 0), "TacticsZoneLien_%s" % z[6], "Zone %d · %s" % [int(z[0]), str(z[1])], "Zone %d · %s · %s" % [int(z[0]), str(z[1]), etat], 10)

## Les quatre zones en liste à lignes (même présentation que le Plan de jeu), de nos 22 mètres aux leurs.
static func _zones_liste(app: Control, page: Control) -> void:
	_titre_bloc(page, 0, HAUT - 4, "Par zone", Charte.VERT_CLAIR, 300)
	var titre := page.find_child("TacticsBloc_Par zone".validate_node_name(), false, false)
	if titre != null: titre.name = "TacticsTabPitchTitle"
	var zones: Array = _carnet(app).get("zones", [])
	var n := mini(4, zones.size())
	var largeur := Vertical.TERRAIN.size.x
	var pas := 96.0
	var panneau := _panneau_liste(page, Rect2(0, HAUT + 42, largeur, ENTETE_COLONNES + 14 + n * pas + 8), "TacticsZones", [[16, "N°"], [70, "ZONE · ATTAQUE · DÉFENSE"]])
	for i in n:
		_ligne_zone(app, panneau, Rect2(12, ENTETE_COLONNES + 12 + i * pas, largeur - 24, pas - 4), _zone(app, i), i % 2 == 1)

# --- Phases arrêtées -------------------------------------------------------------------------------------------------

## Combinaisons de touche, mêlée, pénalité et renvoi (tactics_combinaisons_vues.gd), branchées au match.
static func _phases(app: Control, page: Control) -> void:
	Combinaisons.build(app, page)

# --- Entraînement ----------------------------------------------------------------------------------------------------

static func _entrainement(app: Control, page: Control) -> void:
	var squad: Array = app.model.get("squad", [])
	var meta: Dictionary = app.model.get("meta", {})
	var charge := 0.0
	for p: Dictionary in squad: charge += float(p.get("physicalLoad", 0))
	var surveilles := squad.filter(func(p: Dictionary) -> bool: return not Watch.watch_reason(p).is_empty())
	surveilles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("condition", 100)) < float(b.get("condition", 100)))
	var tuiles := [
		["%d %%" % roundi(float(P.group(app.model).get("condition", 0))), "Condition", Charte.CONDITION, "heart", func(): _vers_forme(app)],
		[str(roundi(float(meta.get("morale", 0)))) if meta.get("morale") is float or meta.get("morale") is int else "—", "Moral", Charte.MORAL, "people", func(): app._navigate("Vestiaire")],
		["%d" % roundi(charge / maxi(1, squad.size())), "Charge /100", Charte.INTENSIF, "train", func(): _vers_forme(app)],
		[str(surveilles.size()), "À surveiller", Charte.PERTE if not surveilles.is_empty() else Charte.IVOIRE_2, "warning", func(): _vers_forme(app)],
	]
	_carte_forme(app, page)
	load("res://ui/immersive08/tactics_entrainement_lignes.gd").construire(app, page, tuiles, surveilles)

## La pelouse verticale porte le XV de la feuille, anneau et chiffre de condition (carte de forme).
static func _carte_forme(app: Control, page: Control) -> void:
	var t := Kit.titre(page, 0, Vertical.BANDEAU.position.y + 32, "FORME DU XV", 28, 360)
	t.add_theme_font_override("font", Charte.TITRE_FICHE)
	t.name = "TacticsTabPitchTitle"
	_pelouse(page)
	for numero: int in range(1, 16):
		var person := Selection.occupant(app.model, numero - 1)
		if person.is_empty(): continue
		var f: Vector2 = Vertical.PLACES[numero]
		var centre := _point(f.x * Vertical.LARGEUR, f.y * Vertical.LONGUEUR)
		var cote := 70.0
		var portrait := Vertical._portrait(person, cote)
		portrait.name = "TacticsTabForme%02d" % numero
		page.add_child(portrait)
		portrait.position = (centre - Vector2(cote / 2.0, cote / 2.0 + 18)) * C.density
		portrait.size = Vector2(cote, cote) * C.density
		var cond := float(person.get("condition", 100))
		var couleur: Color = Charte.CONDITION if cond >= 80 else Pieces.ORANGE if cond >= 70 else Charte.PERTE
		var texte := "%d %%" % roundi(cond)
		var lw := Kit.largeur(texte, 17) + 22
		var pilule := D.rect(page, Rect2(centre.x - lw / 2.0, centre.y + 22, lw, 26), Color(Charte.PANNEAU, .9), Charte.RAYON_PILULE)
		pilule.name = "TacticsTabFormeCond%02d" % numero
		pilule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(pilule, lw / 2.0, 19, texte, 17, couleur, 700, lw, HORIZONTAL_ALIGNMENT_CENTER, true)
		var court := Kit.casse(str(person.get("name", "")), true)
		# 1280 × 720 : trop long pour la plaque (corps de 12 px minimum), le nom de famille seul, sans élargir la plaque (l'icône ⓘ du voisin la couvrirait).
		if C.dense() and Kit.largeur(court, 15) + 6 > 150.0 and court.contains(" "): court = court.substr(court.find(" ") + 1)
		var nw := minf(150, Kit.largeur(court, 15) + 6)
		# Plaque sombre sous le nom : il ne se perd plus dans les lignes blanches du terrain.
		var pw := nw + 16.0
		var plaque := D.rect(page, Rect2(centre.x - pw / 2.0, centre.y + 49, pw, 24), Color(Charte.PANNEAU, .9), Charte.RAYON_PILULE)
		plaque.name = "TacticsTabFormePlaque%02d" % numero
		plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bouton_nom := Kit.nom(app, page, Rect2(centre.x - nw / 2.0, centre.y + 49, nw, 24), court, str(person.get("id", "")), "TacticsTabFormeNom%02d" % numero, Charte.IVOIRE, 15)
		# Joueurs voisins quasi collés : l'icône ⓘ monte au-dessus du bout droit du nom (hors de la pilule de condition), pas sur la plaque d'à côté.
		load("res://ui/carte_joueur_survol.gd").deplacer_info(bouton_nom, Vector2(maxf(nw * C.density - 14.0, (nw + lw) / 2.0 * C.density + 2.0), -14.0))

# --- Alertes des sélections (ligne des onglets) ---------------------------------------------------------------

## Pastilles des sélections à droite des onglets : Bleus (liste des 33) et qualifications de la division fédérale. Rend x.
static func alertes(app: Control, page: Control, x: float, y: float) -> float:
	var bleus: Dictionary = app.SquadViews.bleus_resume(app)
	if not bleus.is_empty():
		var nb: int = (bleus.get("noms", []) as Array).size()
		x += Pieces.pastille(page, x, y, "33 · %d au repos" % nb, "flag-solid", "LineupBleusNotice", "", Charte.MORAL, Charte.PANNEAU_3, func(): _fenetre_bleus(app, page)) + 10
	var nationale: Dictionary = app.model.get("selection", {}).get("nationaleQualification", {})
	var notice: Dictionary = nationale.get("notice", {})
	if not notice.is_empty():
		var alerte: bool = notice.get("tone") == "alert"
		var v: Dictionary = nationale.get("verified", {})
		var l: Dictionary = nationale.get("limits", {})
		var texte := "FNR · B/C %d/%d · C %d/%d" % [int(v.get("B", 0)) + int(v.get("C", 0)), int(l.get("bc", 0)), int(v.get("C", 0)), int(l.get("c", 0))]
		x += Pieces.pastille(page, x, y, texte, "warning" if alerte else "shield", "NationaleLicenceNotice", "", Pieces.ROUGE if alerte else Pieces.TURQUOISE, Charte.PANNEAU_3, func(): _fenetre_nationale(app, page)) + 10
	return x

## Petite fenêtre des Bleus : qui souffle (portrait + 33), qui le remplace (portrait + condition), « Faire souffler ».
static func _fenetre_bleus(app: Control, page: Control) -> void:
	var bleus: Dictionary = app.SquadViews.bleus_resume(app)
	if bleus.is_empty(): return
	var echanges: Array = bleus.get("echanges", [])
	var ids: Array = []
	for item: Variant in app.model.get("clubLife", {}).get("doublons", {}).get("reposer", []):
		if item is Dictionary: ids.append(str(item.get("playerId", "")))
	var lignes := maxi(echanges.size(), 1) if not echanges.is_empty() else ceili(ids.size() / 3.0)
	var hauteur := 120.0 + lignes * 132 + (90.0 if not echanges.is_empty() else 20.0)
	var fond := Fenetre.ouvrir(page, "TacticsBleusFenetre", "BLEUS · LISTE DES 33", "flag", 900, hauteur)
	var y := 96.0
	if echanges.is_empty():
		for n in ids.size():
			_tuile_joueur(app, fond, Rect2(28 + (n % 3) * 286, y + floorf(n / 3.0) * 132, 270, 116), Selection.player(app.model, ids[n]), "33", Charte.MORAL, "TacticsBleusJoueur%d" % n)
	else:
		for n in echanges.size():
			var e: Dictionary = echanges[n]
			var rang := y + n * 132
			_tuile_joueur(app, fond, Rect2(28, rang, 380, 116), Selection.player(app.model, str(e.get("sortant", ""))), "33", Charte.MORAL, "TacticsBleusSortant%d" % n)
			D.text(fond, 450, rang + 72, "→", 40, Charte.IVOIRE_2, 700, 40, HORIZONTAL_ALIGNMENT_CENTER)
			var entrant := Selection.player(app.model, str(e.get("playerId", "")))
			_tuile_joueur(app, fond, Rect2(492, rang, 380, 116), entrant, "%d %%" % roundi(float(entrant.get("condition", 0))), Charte.CONDITION, "TacticsBleusEntrant%d" % n)
		var lot: Array = bleus.get("lot", [])
		var faire := Entete.bouton(fond, 900 - 28, "Faire souffler", "check", func():
			Fenetre.fermer(page, "TacticsBleusFenetre")
			app._command("set_lineup", {"changes": lot}), "LineupBleusRestAll", true)
		D.place(faire, Rect2(900 - 28 - faire.size.x / C.density, hauteur - 74, faire.size.x / C.density, 48))
		Ferme.si(faire, not Selection.editable(app) and not app.waiting, Ferme.periode(app))
		Ferme.occupe(faire, app.waiting)

## Petite fenêtre des qualifications de la division fédérale : tuiles de chiffres, puis les joueurs de la feuille par carte A/B/C/?.
static func _fenetre_nationale(app: Control, page: Control) -> void:
	var nationale: Dictionary = app.model.get("selection", {}).get("nationaleQualification", {})
	var entrees: Array = nationale.get("entries", [])
	var groupes := {"A": [], "B": [], "C": [], "?": []}
	for e: Variant in entrees:
		if e is Dictionary: groupes[str(e.get("code")) if str(e.get("code")) in ["A", "B", "C"] else "?"].append(str(e.get("playerId", "")))
	var maximum := 1
	for k: String in groupes: maximum = maxi(maximum, (groupes[k] as Array).size())
	var hauteur := 96.0 + 120 + 60 + mini(maximum, 9) * 62 + 30
	var fond := Fenetre.ouvrir(page, "TacticsNationaleFenetre", "QUALIFICATIONS FNR", "shield", 1180, hauteur)
	var v: Dictionary = nationale.get("verified", {})
	var l: Dictionary = nationale.get("limits", {})
	var bc := int(v.get("B", 0)) + int(v.get("C", 0))
	var tuiles := [["%d/%d" % [bc, int(l.get("bc", 0))], "B / C", Pieces.ROUGE if bc > int(l.get("bc", 0)) else Pieces.VERT],
		["%d/%d" % [int(v.get("C", 0)), int(l.get("c", 0))], "C", Pieces.ROUGE if int(v.get("C", 0)) > int(l.get("c", 0)) else Pieces.VERT],
		[str(int(nationale.get("unverified", 0))), "Non vérifiées", Pieces.ORANGE if int(nationale.get("unverified", 0)) > 0 else Charte.IVOIRE_2]]
	for i in tuiles.size():
		Pieces.tuile(fond, Rect2(28 + i * 380, 90, 360, 110), tuiles[i][0], tuiles[i][1], tuiles[i][2], "TacticsNationaleTuile%d" % i, 44, "", "", true)
	var couleurs := {"A": Pieces.VERT, "B": Pieces.ORANGE, "C": Pieces.ROUGE, "?": Charte.IVOIRE_2}
	var x := 28.0
	for k: String in ["A", "B", "C", "?"]:
		Pieces.pastille(fond, x, 222, "Carte %s · %d" % [k, (groupes[k] as Array).size()], "", "TacticsNationaleCarte" + ("X" if k == "?" else k), "", couleurs[k])
		var ids: Array = groupes[k]
		for n in mini(ids.size(), 9):
			var p := Selection.player(app.model, ids[n])
			var court := Kit.casse(str(p.get("name", "")), true)
			var ligne := D.rect(fond, Rect2(x, 270 + n * 62, 272, 54), Charte.PANNEAU_2, Charte.RAYON_CARTE)
			ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
			Kit.marqueur(ligne, Rect2(6, 10, 4, 34), couleurs[k])
			var portrait := Vertical._portrait(p, 42)
			ligne.add_child(portrait)
			portrait.position = Vector2(18, 6) * C.density
			portrait.size = Vector2(42, 42) * C.density
			Kit.nom(app, ligne, Rect2(70, 12, minf(190, Kit.largeur(court, 18) + 6), 30), court, str(p.get("id", "")), "TacticsNationaleNom_%s_%d" % [("X" if k == "?" else k), n], Charte.IVOIRE, 18)
		x += 286

## Tuile joueur des petites fenêtres : portrait, nom (survol = carte, clic = fiche), puce de valeur.
static func _tuile_joueur(app: Control, parent: Control, rect: Rect2, p: Dictionary, valeur: String, couleur: Color, id: String) -> void:
	var tuile := D.rect(parent, rect, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	tuile.name = id
	tuile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var portrait := Vertical._portrait(p, 84)
	tuile.add_child(portrait)
	portrait.position = Vector2(14, 16) * C.density
	portrait.size = Vector2(84, 84) * C.density
	var court := Kit.casse(str(p.get("name", "")), true)
	Kit.nom(app, tuile, Rect2(112, 20, minf(rect.size.x - 124, Kit.largeur(court, 20) + 6), 30), court, str(p.get("id", "")), id + "Nom", Charte.IVOIRE, 20)
	Kit.puce(tuile, Rect2(112, 66, Kit.largeur(valeur, 16) + 24, 28), valeur, couleur, Charte.ENCRE, id + "Puce")
