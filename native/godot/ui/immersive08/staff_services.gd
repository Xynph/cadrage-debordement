extends RefCounted
## Club › Staff « par service » (revue FM27, idée n° 22 ; maquette « staff-services-renfort » A, choix de Léo du 07/12/2026).
## Deux colonnes façon Effectif : chaque service a son bandeau coloré (postes occupés / visés, avis du staff en ▲ / ▼ avec un
## mot, jamais le pourcentage), ses membres en lignes (visage, rôle, affectation, niveau en lettre), la ligne « En plus »
## réglée d'un clic (− / +) et un pied (prix d'un poste, coût, avis des dirigeants). Bande basse : responsabilités en
## boutons et contrats. « Tout le staff » rend le tableau habituel. Les postes, les membres en plus, les bonus, les salaires
## et l'avis viennent du moteur (native/engine/staff-services.cjs, clubLife.staffServices) ; sans cette projection, le tableau.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const G = preload("res://ui/game_skin.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const EntityLink = preload("res://ui/entity_link.gd")
const Notation = preload("res://ui/notation_staff.gd")
const StaffTable = preload("res://ui/staff_career_view.gd")
const FenetreVisuelle = preload("res://ui/immersive08/fenetre_visuelle.gd")
const FeuilleMatch = preload("res://ui/feuille_match.gd")
const FE = preload("res://ui/fleches_effet.gd")
const Ferme = preload("res://ui/ferme.gd")

const W := 2248.0
## Gabarit de la page (corps du Club : dessiné depuis y = 214).
const HAUT_Y := 214.0
## Bas de la page : au-dessus de la ligne des raccourcis, visible à 1280×720.
const BAS := 1350.0
const ECART := 16.0
const H_BANDE := 188.0
const H_TETE := 52.0
const H_PIED := 42.0
const H_LIGNE := 56.0
const H_LIGNE_MIN := 41.0
const COLONNES := [["coaching", "fitness"], ["medical", "club"]]
## Affectation écrite en pastille sur la ligne des entraîneurs.
const AFFECTATIONS := {"assistant": "Coordinateur", "forwards": "Avants", "backs": "Arrières", "defence": "Défense"}
const CLE_VUE := "staff_services_vue"

## Présentation des services du moteur (mêmes identifiants et fonctions que staff-services.cjs).
const SERVICES := {
	"coaching": {"titre": "Entraîneurs", "icone": "tactic", "bonus": "Progression", "couleur": Pastilles.BLEU},
	"fitness": {"titre": "Préparation physique", "icone": "train", "bonus": "Blessures", "couleur": Pastilles.ORANGE},
	"medical": {"titre": "Médical", "icone": "heart", "bonus": "Soins", "couleur": Pastilles.ROUGE},
	"club": {"titre": "Recrutement et club", "icone": "search", "bonus": "Coût d’observation", "couleur": Pastilles.VIOLET},
}
const FONCTIONS := {"assistant": "Coordinateur", "forwards": "Avants · mêlée, touche", "backs": "Arrières · attaque, pied", "defence": "Défense",
	"fitnessLead": "Responsable", "conditioning": "Préparateur", "rehab": "Réathlétisation", "doctor": "Médecin", "physio": "Kinésithérapeute",
	"scout": "Recruteur", "analyst": "Analyste vidéo", "formation": "Formation", "teamManager": "Team manager", "equipment": "Intendant"}
## Signe du bonus : la prévention et l'observation baissent un risque ou un coût.
const BAISSE := ["prevention", "observation"]
const AVIS := {"ravis": ["Ravis", Pastilles.VERT, "star"], "satisfaits": ["Satisfaits", Pastilles.TURQUOISE, "check"],
	"mitiges": ["Mitigés", Pastilles.ORANGE, "warning"], "inquiets": ["Inquiets", Pastilles.ROUGE, "warning"]}

static func projection(app: Control) -> Dictionary:
	var p: Variant = app.model.get("clubLife", {}).get("staffServices")
	return p if p is Dictionary and p.get("available", false) == true else {}

## La vue par service remplace l'onglet tant qu'aucune fiche n'est ouverte et que « Tout le staff » n'est pas choisi.
static func actif(app: Control) -> bool:
	if app.route != "Staff" or projection(app).is_empty(): return false
	if not str(app.StaffViews.reading(app).get("navigation_id", "")).is_empty(): return false
	return str(app.management_ui.get(CLE_VUE, "services")) != "tous"

static func membres(app: Control) -> Array:
	for team: Dictionary in app.model.get("staff", {}).get("teams", []):
		if int(team.get("id", -1)) == int(app.model.club.id): return team.get("members", []).filter(func(p: Dictionary): return p.get("historical", false) != true)
	return []

## Personnes des postes : {fonction: [personnes], "enplus:<service>": [...], "surnombre:<service>": [...]} d'après les
## identifiants projetés par le moteur.
static func repartition(app: Control) -> Dictionary:
	var par_id := {}
	for p: Dictionary in membres(app): par_id[str(p.get("id", ""))] = p
	var gens := func(ids: Array) -> Array: return ids.map(func(id: Variant): return par_id.get(str(id), {})).filter(func(p: Dictionary): return not p.is_empty())
	var par := {}
	for service: Dictionary in projection(app).get("services", []):
		for f: Dictionary in service.get("fonctions", []): par[str(f.cle)] = gens.call(f.get("ids", []))
		par["enplus:" + str(service.id)] = gens.call(service.get("enPlus", []))
		par["surnombre:" + str(service.id)] = gens.call(service.get("surnombre", []))
	return par

static func _niveau(p: Dictionary) -> int:
	return int(p.get("level", 0)) if p.get("level") != null else 0

static func _couleur_occupation(occupes: int, vises: int) -> Color:
	if occupes >= vises: return Charte.GAIN
	return Charte.INTENSIF if vises - occupes == 1 else Charte.PERTE

## « ▲▲ » / « ▼ » / « = » : ampleur du bonus du service en flèches (jamais le pourcentage exact), sens selon son effet.
static func texte_bonus(bonus: Dictionary) -> String:
	var pct := roundi(float(bonus.get("total", 0.0)) * 100.0)
	if pct == 0: return FE.fleches(0.0)
	return FE.fleches(-pct / 2.5 if str(bonus.get("type", "")) in BAISSE else pct / 2.5)

# --- Actions --------------------------------------------------------------------------------------------------------

static func _vue(app: Control, vue: String) -> void:
	app.management_ui[CLE_VUE] = vue
	app._render()

## Ouvre le tableau habituel sur l'onglet voulu (0 : encadrement, 1 : candidats).
static func _tableau(app: Control, onglet: int) -> void:
	var lecture: Dictionary = app.StaffViews.reading(app)
	lecture.navigation_id = ""
	lecture.tab = onglet; lecture.page = 0; lecture.search = ""; lecture.scroll = 0
	lecture.service = ""
	app.management_ui.erase("club_page")
	# Depuis une autre page du Club (fenêtre d'un service de l'organigramme) : le tableau est dans l'onglet Staff.
	if app.route != "Staff":
		app.management_ui[CLE_VUE] = "tous"
		app._navigate("Staff")
		return
	_vue(app, "tous")

## Postes visés en plus du minimum : un clic applique (pas de validation).
static func _viser(app: Control, service: String, cible: int) -> void:
	app._command("staff_services_target", {"service": service, "cible": cible})

static func _lier(app: Control, bouton: BaseButton, p: Dictionary) -> void:
	EntityLink.bind(bouton, app, {"kind": "staff", "id": str(p.get("id", ""))}, str(p.get("name", "")))
	bouton.tooltip_text = ""

# --- Petites pièces dessinées ----------------------------------------------------------------------------------------

## Silhouette d'une personne (tête + épaules) : pleine à la couleur de son niveau, en pointillé si le poste est vide,
## estompée pour un membre en surnombre (au club, hors des postes visés).
class Silhouette extends Button:
	var couleur := Charte.IVOIRE
	var vide := false
	var estompe := false
	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var rien := StyleBoxEmpty.new()
		for etat in ["normal", "hover", "pressed", "focus", "hover_pressed"]: add_theme_stylebox_override(etat, rien)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var s := size
		var c := couleur.lightened(.18) if is_hovered() else couleur
		if estompe: c = Color(c, .38 if not is_hovered() else .7)
		var tete := Vector2(s.x * .5, s.y * .27)
		var r := s.x * .23
		var corps := PackedVector2Array()
		var n := 16
		for i in n + 1:
			var a := PI + PI * float(i) / n
			corps.append(Vector2(s.x * .5 + cos(a) * s.x * .44, s.y * .98 + sin(a) * s.y * .44))
		if vide:
			draw_arc(tete, r, 0, TAU, 24, Charte.IVOIRE_3, maxf(1.0, s.x * .06), true)
			corps.append(corps[0])
			draw_polyline(corps, Charte.IVOIRE_3, maxf(1.0, s.x * .06), true)
		else:
			draw_circle(tete, r, c)
			draw_colored_polygon(corps, c)
		if has_focus(): draw_rect(Rect2(Vector2.ZERO, s), Charte.IVOIRE, false, 1.5)

static func _silhouette(parent: Control, zone: Rect2, p: Dictionary, app: Control, nom: String, estompe: bool = false) -> Silhouette:
	var s := Silhouette.new()
	s.name = nom
	s.estompe = estompe
	if p.is_empty():
		s.vide = true
		s.accessibility_name = "Poste à pourvoir · candidats"
		s.tooltip_text = "Poste à pourvoir"
		s.pressed.connect(func(): _tableau(app, 1))
	else:
		s.couleur = Charte.couleur_attribut(_niveau(p))
		s.accessibility_name = "%s · %s · niveau %d" % [p.get("name", ""), p.get("roleLabel", ""), _niveau(p)]
		_lier(app, s, p)
	parent.add_child(s)
	D.place(s, zone)
	return s

static func _ligne(parent: Control, zone: Rect2, nom: String, action: Callable) -> Button:
	var ligne := Button.new()
	ligne.name = nom
	StaffTable.styler_rangee(ligne)
	ligne.pressed.connect(action)
	parent.add_child(ligne)
	D.place(ligne, zone)
	return ligne

static func _gras(l: Label) -> Label:
	l.add_theme_font_override("font", Kit.texte_gras())
	return l

## Bascule « Par service / Tout le staff / Responsabilités », à droite des onglets du Club (corps décalé : y 152 = rangée
## des onglets). « Responsabilités » (staff_responsabilites.gd) n'apparaît que si le moteur le projette.
static func bascule(app: Control, parent: Control, vue_active: String) -> void:
	if projection(app).is_empty(): return
	var x := W
	var vues: Array = [["tous", "Tout le staff"], ["services", "Par service"]]
	var responsabilites: Variant = app.model.get("clubLife", {}).get("responsabilites")
	if responsabilites is Dictionary and responsabilites.get("available", false) == true: vues.push_front(["responsabilites", "Responsabilités"])
	for item: Array in vues:
		var choisi: bool = str(item[0]) == vue_active
		var largeur := C.DISPLAY.get_string_size(str(item[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(20))).x / C.density + 40
		x -= largeur + 8
		var b := Button.new()
		b.name = "StaffVue_" + str(item[0])
		b.text = str(item[1])
		b.toggle_mode = true
		b.button_pressed = choisi
		b.add_theme_font_override("font", C.DISPLAY)
		b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(20)))
		D.tab_state(b, Vector2(largeur, 42), choisi, "")
		b.icon = null
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var vue := str(item[0])
		b.pressed.connect(func(): _vue(app, vue))
		parent.add_child(b)
		D.place(b, Rect2(x, 154, largeur, 42))

# --- Entrée ---------------------------------------------------------------------------------------------------------

## Deux colonnes façon Effectif (maquette « staff-services-renfort » A, choix de Léo du 07/12/2026), puis la bande basse.
static func build(app: Control, corps: Control) -> void:
	bascule(app, corps, "services")
	var par := repartition(app)
	var services := {}
	for s: Dictionary in projection(app).get("services", []): services[str(s.id)] = s
	var largeur := (W - ECART) / 2.0
	var h_colonne := BAS - HAUT_Y - H_BANDE - ECART
	for i in COLONNES.size():
		var contenu: Array = COLONNES[i].filter(func(id: String): return services.has(id)).map(func(id: String): return services[id])
		var p := _panneau(corps, Rect2(i * (largeur + ECART), HAUT_Y, largeur, h_colonne), "", "StaffColonne%d" % i)
		_colonne(app, p, Vector2(largeur, h_colonne), contenu, par)
	var bas := HAUT_Y + h_colonne + ECART
	var l1 := 1110.0 if _serre() else 1250.0
	_responsabilites(app, _panneau(corps, Rect2(0, bas, l1, H_BANDE), "", "StaffResponsabilites"), l1, par)
	_contrats(app, _panneau(corps, Rect2(l1 + ECART, bas, W - l1 - ECART, H_BANDE), "", "StaffContratsServices"), W - l1 - ECART)

static func _panneau(parent: Control, zone: Rect2, titre: String, id: String) -> Panel:
	var p := D.rect(parent, zone, Charte.PANNEAU, 24)
	p.add_theme_stylebox_override("panel", Charte.style_panneau())
	p.name = id
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	if not titre.is_empty(): Kit.titre(p, 24, 44, titre, 26, zone.size.x - 48).name = "CardTitle"
	return p

## Vrai à 1280×720 : les textes tiennent au plancher de 12 px, rôle à côté du nom.
static func _serre() -> bool:
	return C.density < .6

## Rangée sans fond qui occupe `zone` (unités du gabarit) et centre ses éléments.
static func _boite(parent: Control, zone: Rect2, ecart: int = 10) -> HBoxContainer:
	var rangee := C.h(ecart)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rangee)
	D.place(rangee, zone)
	return rangee

static func _mot(parent: Control, texte: String, taille: int, couleur: Color, gras: int = 700, titre: bool = true) -> Label:
	var l := C.label(texte, taille, couleur, titre, gras)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l

static func _ressort(parent: Control) -> void:
	var r := Control.new()
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)

static func _case(parent: Control, largeur: float, hauteur: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(largeur, hauteur) * C.density
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(c)
	return c

static func _visage(parent: Control, zone: Rect2, p: Dictionary) -> void:
	var visage := p.duplicate(true)
	visage.portraitRole = "staff"
	var portrait := G.portrait_lazy(0, maxi(1, C.px(zone.size.x)), visage)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.custom_minimum_size = Vector2.ZERO
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	parent.add_child(portrait)
	D.place(portrait, zone)

## Niveau d'un membre en lettre (même échelle que sa fiche et ses entretiens), jamais le chiffre.
static func _lettre(parent: Control, x: float, centre_y: float, p: Dictionary, taille: float, nom: String = "") -> void:
	var l: Dictionary = load("res://ui/conversation_fiche.gd").lettre_staff(p.get("level"))
	if int(l.get("bas", -1)) >= 0: Notation.pastille(parent, x, centre_y, int(l.bas), taille, nom)

static func _texte_lettre(p: Dictionary) -> String:
	var l: Dictionary = load("res://ui/conversation_fiche.gd").lettre_staff(p.get("level"))
	return Notation.texte_note(l) if int(l.get("bas", -1)) >= 0 else "—"

# --- Colonnes des services -------------------------------------------------------------------------------------------

## Lignes d'un service : les postes du minimum (vides compris), les postes « en plus » visés (tenus puis à pourvoir), puis
## les membres en surnombre (au club, hors des postes visés). `noeud` : nom du bouton de la ligne.
static func _lignes(service: Dictionary, par: Dictionary, avec_surnombre: bool) -> Array:
	var id := str(service.id)
	var lignes: Array = []
	for f: Dictionary in service.get("fonctions", []):
		var cle := str(f.cle)
		var gens: Array = par.get(cle, [])
		var libelle := str(FONCTIONS.get(cle, cle))
		for i in maxi(gens.size(), int(f.get("minimum", 1))):
			lignes.append({"p": gens[i] if i < gens.size() else {}, "role": libelle, "poste": str(AFFECTATIONS.get(cle, "")),
				"noeud": "StaffSilhouette_%s_%d" % [cle, i], "genre": "titulaire"})
	var tenus: Array = par.get("enplus:" + id, [])
	var rang := 0
	for p: Dictionary in tenus:
		lignes.append({"p": p, "role": str(FONCTIONS.get(str(p.get("role", "")), p.get("roleLabel", ""))), "poste": "En plus",
			"noeud": "StaffEnPlusSilhouette_%s_%d" % [id, rang], "genre": "enplus"})
		rang += 1
	for i in maxi(0, int(service.get("cible", 0)) - tenus.size()):
		lignes.append({"p": {}, "role": "En plus", "poste": "En plus", "noeud": "StaffEnPlusSilhouette_%s_%d" % [id, rang], "genre": "enplus"})
		rang += 1
	if avec_surnombre:
		for p: Dictionary in par.get("surnombre:" + id, []):
			lignes.append({"p": p, "role": str(p.get("roleLabel", "")), "poste": "Sans poste", "noeud": "StaffEnPlusSilhouette_%s_%d" % [id, rang], "genre": "surnombre"})
			rang += 1
	return lignes

static func _colonne(app: Control, p: Panel, taille: Vector2, services: Array, par: Dictionary) -> void:
	var fixe := 20.0 + services.size() * (H_TETE + H_PIED + 4.0) + (services.size() - 1) * 14.0
	# Les membres en surnombre ont leur ligne tant qu'elle reste lisible ; sinon leurs visages passent sur la ligne « En plus ».
	var avec_surnombre := true
	var blocs: Array = []
	var h := H_LIGNE
	while true:
		blocs = services.map(func(s: Dictionary): return _lignes(s, par, avec_surnombre))
		var n := 0
		for b: Array in blocs: n += b.size() + 1
		h = minf(H_LIGNE, (taille.y - fixe) / maxi(1, n))
		if h >= H_LIGNE_MIN or not avec_surnombre: break
		avec_surnombre = false
	var y := 12.0
	for i in services.size():
		var service: Dictionary = services[i]
		var id := str(service.id)
		var bloc := Control.new()
		bloc.name = "StaffService_" + id
		bloc.mouse_filter = Control.MOUSE_FILTER_PASS
		p.add_child(bloc)
		var h_bloc: float = H_TETE + 4.0 + (blocs[i].size() + 1) * h + H_PIED
		D.place(bloc, Rect2(0, y, taille.x, h_bloc))
		_entete(app, bloc, service, taille.x, par)
		var corps_lignes := Control.new()
		# Les affectations des entraîneurs (adjoint, avants, arrières, défense) se lisent sur leurs lignes.
		corps_lignes.name = "StaffAffectations" if id == "coaching" else "StaffLignes_" + id
		corps_lignes.mouse_filter = Control.MOUSE_FILTER_PASS
		bloc.add_child(corps_lignes)
		D.place(corps_lignes, Rect2(12, H_TETE + 4.0, taille.x - 24, blocs[i].size() * h))
		for j in blocs[i].size():
			_membre(app, corps_lignes, Rect2(0, j * h, taille.x - 24, h), blocs[i][j])
		_en_plus(app, bloc, service, par, H_TETE + 4.0 + blocs[i].size() * h, h, taille.x, not avec_surnombre)
		_pied(app, bloc, service, par, h_bloc - H_PIED, taille.x)
		y += h_bloc + 14.0

## Bandeau coloré du service : pictogramme, nom, postes occupés / visés, avis du staff en flèche et en mot. Un clic ouvre la
## petite fenêtre des visages.
static func _entete(app: Control, p: Control, service: Dictionary, largeur: float, par: Dictionary) -> void:
	var id := str(service.id)
	var meta: Dictionary = SERVICES.get(id, {})
	var teinte: Color = meta.get("couleur", Charte.IVOIRE)
	var occupes := int(service.get("occupes", 0))
	var vises := int(service.get("vises", 0))
	D.rect(p, Rect2(12, 0, largeur - 24, H_TETE), Charte.PANNEAU.lerp(teinte, .16), 12)
	var zone := _ligne(p, Rect2(12, 0, largeur - 24, H_TETE), "StaffServiceOuvrir_" + id, func(): _fenetre_service(app, service, par))
	zone.get_node("Filet").hide()
	zone.accessibility_name = "%s · %d postes sur %d" % [meta.get("titre", ""), occupes, vises]
	D.rect(p, Rect2(24, (H_TETE - 36) / 2.0, 36, 36), teinte, Charte.RAYON_PILULE)
	var icone := C.icon(str(meta.get("icone", "people")), 24, Charte.ENCRE)
	p.add_child(icone)
	D.place(icone, Rect2(24, (H_TETE - 24) / 2.0, 24, 24))
	var rangee := _boite(p, Rect2(70, 0, largeur - 94, H_TETE), 12)
	var titre := _mot(rangee, str(meta.get("titre", "")).to_upper(), 28, Charte.IVOIRE, 800)
	titre.add_theme_font_override("font", Charte.TITRE_GRAS)
	var compte := _mot(rangee, "%d/%d" % [occupes, vises], 28, teinte if occupes >= vises else _couleur_occupation(occupes, vises), 800)
	compte.name = "StaffServiceCompte_" + id
	_ressort(rangee)
	_effet(rangee, service)

## « ▲ SOINS · EN HAUSSE » : sens et ampleur en flèches, jamais le pourcentage. Vert = favorable (une blessure ou un coût qui
## baisse l'est aussi), gris = aucun effet.
static func _effet(parent: Control, service: Dictionary) -> void:
	var id := str(service.id)
	var bonus: Dictionary = service.get("bonus", {})
	var actif := float(bonus.get("total", 0.0)) > 0.0
	var couleur := Charte.GAIN if actif else Charte.IVOIRE_2
	var cadre := PanelContainer.new()
	cadre.name = "StaffEffet_" + id
	var fond := C.box(Charte.PANNEAU.lerp(couleur, .14), Color.TRANSPARENT, Charte.RAYON_PILULE, 14)
	Charte.sans_ombre(fond)
	fond.content_margin_top = C.px(2)
	fond.content_margin_bottom = C.px(2)
	cadre.add_theme_stylebox_override("panel", fond)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(cadre)
	var dedans := C.h(8)
	dedans.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(dedans)
	var fleche := _mot(dedans, texte_bonus(bonus), 21, couleur, 800)
	fleche.name = "StaffBonus_" + id
	var sens := "Stable"
	if actif: sens = "En baisse" if str(bonus.get("type", "")) in BAISSE else "En hausse"
	var mot := _mot(dedans, ("%s · %s" % [SERVICES.get(id, {}).get("bonus", ""), sens]).to_upper(), 20, couleur, 700)
	mot.name = "StaffBonusMot_" + id

## Une ligne façon Effectif : visage, nom, rôle, affectation en pastille, niveau en lettre. Clic = fiche du membre ; poste
## vide = les candidats.
static func _membre(app: Control, parent: Control, zone: Rect2, ligne: Dictionary) -> void:
	var p: Dictionary = ligne.p
	var surnombre: bool = ligne.genre == "surnombre"
	var enplus: bool = ligne.genre == "enplus"
	var bouton := _ligne(parent, zone, str(ligne.noeud), func(): if p.is_empty(): _tableau(app, 1))
	if enplus: D.rect(bouton, Rect2(Vector2.ZERO, zone.size), Color(Charte.DORE, .06))
	var h := zone.size.y
	var cote := minf(h - 6.0, 44.0)
	if p.is_empty():
		bouton.accessibility_name = "%s · poste à pourvoir · candidats" % ligne.role
		_fantome(bouton, Rect2(8 + cote * .15, (h - cote) / 2.0, cote * .7, cote))
	else:
		_lier(app, bouton, p)
		bouton.accessibility_name = "%s · %s · niveau %s" % [p.get("name", ""), ligne.role, _texte_lettre(p)]
		_visage(bouton, Rect2(8, (h - cote) / 2.0, cote, cote), p)
	var nom_texte := "À pourvoir" if p.is_empty() else Kit.casse(str(p.get("name", "")), true)
	var couleur_nom := Pastilles.ORANGE if p.is_empty() else (Charte.IVOIRE_2 if surnombre else Charte.IVOIRE)
	var largeur_texte := zone.size.x - 64.0 - 250.0
	var deux_lignes := h * C.density >= 32.0
	if deux_lignes:
		var bloc := C.v(0)
		bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bloc.alignment = BoxContainer.ALIGNMENT_CENTER
		bouton.add_child(bloc)
		D.place(bloc, Rect2(64, 0, largeur_texte, h))
		var nom := C.label(nom_texte, 22, couleur_nom, true, 700)
		nom.clip_text = true
		nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bloc.add_child(nom)
		var role := C.label(str(ligne.role), 16, Charte.IVOIRE_2, false, 500)
		role.clip_text = true
		role.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bloc.add_child(role)
		# Deux lignes serrées : l'interligne se resserre pour tenir dans la rangée.
		bloc.add_theme_constant_override("separation", -C.px(5))
	else:
		var rangee := _boite(bouton, Rect2(64, 0, largeur_texte, h), 10)
		_mot(rangee, nom_texte, 21, couleur_nom, 700)
		# L'affectation en pastille dit déjà le rôle des entraîneurs.
		if str(ligne.poste) in ["", "En plus", "Sans poste"] and str(ligne.role) != "En plus":
			var role := _mot(rangee, str(ligne.role), 18, Charte.IVOIRE_2, 600)
			role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			role.clip_text = true
			role.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var poste := str(ligne.poste)
	if not poste.is_empty():
		var couleur := Charte.DORE if poste == "En plus" else (Charte.IVOIRE_2 if poste == "Sans poste" else Pastilles.BLEU)
		# L'étiquette finit avant la lettre du niveau : « SURNOMBRE » au plancher de 12 px (1280 × 720) recule au lieu de la toucher.
		_etiquette(bouton, zone.size.x - 180.0, h, poste, couleur, zone.size.x - 16.0 - minf(h - 8.0, 38.0))
	if not p.is_empty():
		var t := minf(h - 8.0, 38.0)
		_lettre(bouton, zone.size.x - 8.0 - t, h / 2.0, p, t)

## Petite étiquette d'affectation, dans sa colonne.
static func _etiquette(parent: Control, x: float, h: float, texte: String, couleur: Color, fin: float = INF) -> void:
	var haut := minf(h - 6.0, 28.0)
	var mot := texte.to_upper()
	var police := C.font(700)
	var large := police.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(18))).x / C.density + 22.0
	var fond := D.rect(parent, Rect2(minf(x, fin - large), (h - haut) / 2.0, large, haut), Color(couleur, .15), Charte.RAYON_PILULE)
	var l := C.label(mot, 18, couleur, true, 700)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fond.add_child(l)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)

static func _fantome(parent: Control, zone: Rect2) -> void:
	var s := Silhouette.new()
	s.vide = true
	parent.add_child(s)
	D.place(s, zone)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.focus_mode = Control.FOCUS_NONE

## Ligne « En plus » : postes en plus tenus / visés, réglés d'un clic (− / +). Quand la place manque, les membres en surnombre
## y gardent leur visage (clic = fiche).
static func _en_plus(app: Control, p: Control, service: Dictionary, par: Dictionary, y: float, h: float, largeur: float, replies: bool) -> void:
	var id := str(service.id)
	var cible := int(service.get("cible", 0))
	var maxi_ := int(service.get("max", 3))
	var tenus: Array = par.get("enplus:" + id, [])
	D.rect(p, Rect2(12, y, largeur - 24, h - 2), Color(Charte.DORE, .08), 8).name = "StaffEnPlus_" + id
	var cote := minf(h - 6.0, 44.0)
	_fantome(p, Rect2(20 + cote * .15, y + (h - cote) / 2.0, cote * .7, cote))
	var rangee := _boite(p, Rect2(76, y, largeur - 100, h), 10)
	_mot(rangee, "En plus", 22, Charte.DORE, 700)
	if replies:
		var surnombre: Array = par.get("surnombre:" + id, [])
		var rang := maxi(cible, tenus.size())
		var place := mini(surnombre.size(), 6)
		for i in place:
			var membre: Dictionary = surnombre[i]
			var case := _case(rangee, cote, cote)
			var b := _ligne(case, Rect2(0, 0, cote, cote), "StaffEnPlusSilhouette_%s_%d" % [id, rang + i], func(): pass)
			_lier(app, b, membre)
			b.accessibility_name = "%s · sans poste" % membre.get("name", "")
			_visage(b, Rect2(2, 2, cote - 4, cote - 4), membre)
		if surnombre.size() > place: _mot(rangee, "+%d" % (surnombre.size() - place), 18, Charte.IVOIRE_3)
	_ressort(rangee)
	var bouton := func(sens: String, signe: String, valeur: int, permis: bool) -> void:
		var b := Button.new()
		b.name = "StaffCible_%s_%s" % [id, sens]
		b.text = signe
		C.style_bouton_contour(b, 22)
		b.custom_minimum_size = Vector2(52, h - 8.0) * C.density
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for etat in ["normal", "hover", "pressed", "disabled", "focus"]:
			var style := b.get_theme_stylebox(etat) as StyleBoxFlat
			if style != null:
				style.content_margin_top = 0
				style.content_margin_bottom = 0
		b.disabled = not permis
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.accessibility_name = "%s · postes en plus : %d" % [SERVICES.get(id, {}).get("titre", id), valeur]
		b.pressed.connect(func(): _viser(app, id, valeur))
		rangee.add_child(b)
	bouton.call("moins", "−", cible - 1, cible > int(service.get("plancher", 0)))
	var c := Charte.GAIN if tenus.size() >= cible else Charte.INTENSIF
	if cible == 0: c = Charte.IVOIRE_3
	var compte := _mot(rangee, "%d/%d" % [tenus.size(), cible], 22, c, 800)
	compte.name = "StaffEnPlusCompte_" + id
	compte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compte.custom_minimum_size.x = 56 * C.density
	bouton.call("plus", "+", cible + 1, cible < maxi_)

## Coût de chaque paie d'un poste en plus, affiché comme un salaire (dû sur 52 semaines) selon le réglage Hebdo / Mensuel / Annuel.
static func _texte_par_poste(service: Dictionary) -> String:
	var paie: Dictionary = service.get("salaire", {})
	return "%s / POSTE / %s" % [G.salary_amount(int(paie.get("affiche", paie).get("parPoste", 0))), G.salary_period(true).substr(1).to_upper()]

## Pied du service : prix d'un poste, coût des postes en plus, avis des dirigeants (niveau moyen face au niveau attendu).
static func _pied(app: Control, p: Control, service: Dictionary, par: Dictionary, y: float, largeur: float) -> void:
	var id := str(service.id)
	var paie: Dictionary = service.get("salaire", {})
	var salaire := int(paie.get("affiche", paie).get("semaine", 0))
	var avis: Dictionary = service.get("avis", {})
	var a: Array = AVIS.get(str(avis.get("verdict", "satisfaits")), AVIS.satisfaits)
	var rangee := _boite(p, Rect2(16, y, largeur - 32, H_PIED), 10)
	_mot(rangee, _texte_par_poste(service), 18, Charte.IVOIRE_2, 600).name = "StaffSalaireParPoste_" + id
	_case(rangee, 6)
	var c := Pastilles.ORANGE if salaire > 0 else Charte.IVOIRE_3
	_mot(rangee, "EN PLUS", 18, c, 600)
	_mot(rangee, ("−" + G.salary_amount(salaire)) if salaire > 0 else "0 €", 22, c, 800).name = "StaffSalaire_" + id
	_ressort(rangee)
	var moyenne := int(avis.get("moyenne", 0))
	_mot(rangee, "DIRIGEANTS", 18, Charte.IVOIRE_3, 600)
	_mot(rangee, str(moyenne), 22, Charte.couleur_attribut(moyenne), 800).name = "StaffAvisNiveau_" + id
	_mot(rangee, "/ %d" % int(avis.get("attendu", 0)), 18, Charte.IVOIRE_3, 600)
	var action := func(): _fenetre_service(app, service, par)
	if int(avis.get("manque", 0)) > 0: action = func(): _tableau(app, 1)
	var pastille := Pastilles.pastille(str(a[0]), a[1], str(a[2]), "", 18, "StaffAvis_" + id, action)
	pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(pastille)

# --- Bandeau bas ---------------------------------------------------------------------------------------------------

static func _delegations(app: Control) -> Array:
	var decisions: Dictionary = app.model.get("decisions", {})
	var delegation: Dictionary = decisions.get("delegation", {})
	var mode := FeuilleMatch.mode(app)
	var composition: Array = [["off", "Moi-même", "", {"key": "lineup", "enabled": false}, "Je fais moi-même"],
		["on", "Coordinateur", "assistant", {"key": "lineup", "enabled": true}, "Le staff fait la composition"]]
	var choisi := "on" if bool(delegation.get("lineup", false)) else "off"
	if mode != "historique":
		composition = []
		for m: String in FeuilleMatch.MODES:
			composition.append([m, {"manuel": "Moi-même", "vides": "Absents", "staff": "Coordinateur"}[m], "" if m == "manuel" else "assistant",
				{"key": "feuille", "mode": m}, FeuilleMatch.libelle(m)])
		choisi = mode
	var charge := bool(delegation.get("training", false))
	return [
		{"cle": "training", "titre": "Charge d’entraînement", "porteur": "Prép. physique", "delegue": charge, "choisi": "on" if charge else "off",
			"choix": [["off", "Moi-même", "", {"key": "training", "enabled": false}, "Je dose la charge"],
				["on", "Prép. physique", "fitnessLead", {"key": "training", "enabled": true}, "Le préparateur dose la charge"]]},
		{"cle": "lineup", "titre": "Composition des équipes", "porteur": "Coordinateur", "delegue": choisi in ["on", "staff", "vides"], "choisi": choisi, "choix": composition},
	]

static func _responsabilites(app: Control, p: Panel, largeur: float, par: Dictionary) -> void:
	var items := _delegations(app)
	var deleguees := items.filter(func(e: Dictionary): return e.delegue).size()
	var tete := _boite(p, Rect2(24, 16, 280, 44), 10)
	var cadenas := C.icon("lock", 26, Charte.IVOIRE)
	cadenas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(cadenas)
	var titre := _mot(tete, "RESPONSABILITÉS", 28, Charte.IVOIRE, 800)
	titre.add_theme_font_override("font", Charte.TITRE_GRAS)
	titre.name = "CardTitle"
	var bloquee: bool = not app._live().is_empty() or not app.model.get("decisions", {}).has("delegation") or app.model.meta.get("phase") == "ended"
	# Fermé : chaque compteur tient sur une ligne, la raison prend la place du bas sans sortir du panneau.
	var compteurs := _boite(p, Rect2(24, 68, 280, 56 if bloquee else 106), 26)
	for c: Array in [[str(items.size() - deleguees), "SOUS TON CONTRÔLE" if not _serre() else "À TOI", Pastilles.BLEU, "StaffSousControle"], [str(deleguees), "DÉLÉGUÉES", Pastilles.VIOLET, "StaffDeleguees"]]:
		var bloc: BoxContainer = C.h(8) if bloquee else C.v(0)
		bloc.name = str(c[3])
		bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		compteurs.add_child(bloc)
		bloc.add_child(C.label(str(c[0]), 30 if bloquee else 46, c[2], true, 800))
		var libelle := C.label("À TOI" if bloquee and str(c[3]) == "StaffSousControle" else str(c[1]), 15, Charte.IVOIRE_3, true, 600)
		libelle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bloc.add_child(libelle)
	if bloquee: Ferme.entete(p, Rect2(24, 132, 280, 46), Ferme.periode(app) if app.model.get("decisions", {}).has("delegation") else "indisponible", "StaffDelegationFerme")
	var x := 318.0
	for i in items.size():
		var e: Dictionary = items[i]
		var y := 18.0 + i * 80.0
		if i > 0: D.line(p, Vector2(x, y - 4), Vector2(largeur - 18, y - 4), Charte.FILET)
		var rangee := _boite(p, Rect2(x, y, largeur - x - 18, 72), 12)
		var nom := _mot(rangee, str(e.titre), 22, Charte.IVOIRE, 700)
		nom.custom_minimum_size.x = 250 * C.density
		if not _serre():
			var etat := Pastilles.pastille(str(e.porteur) if e.delegue else "Toi", Pastilles.VIOLET if e.delegue else Pastilles.BLEU, "people" if e.delegue else "lock", "", 17, "StaffEtat_" + str(e.cle))
			etat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rangee.add_child(etat)
		_ressort(rangee)
		_segments(app, rangee, e, par, bloquee)

## Choix en boutons accolés (plus de liste déroulante) : un clic choisit et applique.
static func _segments(app: Control, parent: Control, e: Dictionary, par: Dictionary, bloquee: bool) -> void:
	var cadre := PanelContainer.new()
	cadre.name = "StaffDelegation_" + str(e.cle)
	var fond := C.box(Color.TRANSPARENT, Charte.FILET, Charte.RAYON_PILULE, 4)
	fond.content_margin_top = C.px(4)
	fond.content_margin_bottom = C.px(4)
	cadre.add_theme_stylebox_override("panel", fond)
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(cadre)
	var rangee := C.h(4)
	cadre.add_child(rangee)
	for choix: Array in e.choix:
		var choisi := str(choix[0]) == str(e.choisi)
		var b := Button.new()
		b.name = "StaffDelegation_%s_%s" % [e.cle, choix[0]]
		b.text = str(choix[1])
		b.toggle_mode = true
		b.button_pressed = choisi
		Ferme.si(b, bloquee, Ferme.periode(app) if app.model.get("decisions", {}).has("delegation") else "indisponible", "", Ferme.ECRAN)
		b.add_theme_font_override("font", C.DISPLAY)
		b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(21)))
		D.tab_state(b, Vector2(120, 42), choisi, "")
		b.icon = null
		b.add_theme_color_override("font_disabled_color", Charte.PANNEAU if choisi else Charte.IVOIRE_3)
		b.add_theme_stylebox_override("disabled", b.get_theme_stylebox("normal"))
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.accessibility_name = "%s · %s" % [e.titre, choix[4]]
		b.tooltip_text = str(choix[4])
		var membre := _coach(par, str(choix[2])) if not str(choix[2]).is_empty() else {}
		var large := C.DISPLAY.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(21))).x + C.px(36)
		var avec_visage := not membre.is_empty() and not _serre()
		if avec_visage:
			large += C.px(34)
			for etat in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
				var style := (b.get_theme_stylebox(etat) as StyleBoxFlat).duplicate() as StyleBoxFlat
				style.content_margin_left = C.px(46)
				b.add_theme_stylebox_override(etat, style)
		b.custom_minimum_size = Vector2(large, C.px(44))
		rangee.add_child(b)
		if avec_visage: _visage(b, Rect2(10, 8, 28, 28), membre)
		if not choisi:
			var charge: Dictionary = choix[3]
			b.pressed.connect(func(): app._command("set_delegation", charge.duplicate()))
		else:
			b.pressed.connect(func(): b.set_pressed_no_signal(true))

static func _coach(par: Dictionary, cle: String) -> Dictionary:
	var gens: Array = par.get(cle, [])
	return gens[0] if not gens.is_empty() else {}

static func _contrats(app: Control, p: Panel, largeur: float) -> void:
	var people := membres(app)
	var saison := int(app.model.get("meta", {}).get("season", 0))
	var fin := people.filter(func(x: Dictionary): return x.get("contractEnd") != null and int(x.contractEnd) <= saison).size()
	var carriere: Dictionary = app.model.get("clubLife", {}).get("staffCareer", {})
	var tete := _boite(p, Rect2(24, 16, 396, 44), 10)
	var picto := C.icon("news", 26, Charte.IVOIRE)
	picto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(picto)
	var titre := _mot(tete, "CONTRATS", 28, Charte.IVOIRE, 800)
	titre.add_theme_font_override("font", Charte.TITRE_GRAS)
	titre.name = "CardTitle"
	var moitie := largeur * (.55 if _serre() else .47)
	var rangee := _boite(p, Rect2(24, 76, moitie - 22, 100), 10)
	for t: Array in [[str(people.size()), "Membres", Charte.IVOIRE, "StaffTuileMembres", 0],
			[str(fin), "Fin de saison", Pastilles.ORANGE if fin > 0 else Charte.IVOIRE, "StaffTuileFin", 0],
			[str(carriere.get("candidates", []).size()), "Candidats", Pastilles.TURQUOISE, "StaffTuileCandidats", 1]]:
		var onglet := int(t[4])
		var tuile := Pastilles.tuile(str(t[0]), str(t[1]), t[2], Charte.PANNEAU_2, 30 if _serre() else 38, str(t[3]), false, func(): _tableau(app, onglet))
		tuile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tuile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rangee.add_child(tuile)
		# La tuile cliquable pose son contenu à sa taille propre : il suit la largeur du bouton.
		var contenu := tuile.get_node_or_null("Contenu") as Control
		if contenu != null: tuile.resized.connect(func(): contenu.size.x = tuile.size.x)
	# Salaires des postes en plus (moteur) : total de la semaine, en orange s'il y en a, et les services concernés.
	var total := int(projection(app).get("salaireSemaineAffiche", projection(app).get("salaireSemaine", 0)))
	var x := moitie + 22.0
	var l := largeur - x - 22.0
	Kit.texte(p, x, 38, "POSTES EN PLUS · " + G.salary_period().substr(4).to_upper(), Charte.IVOIRE_3, l, 15)
	var somme := _boite(p, Rect2(x, 50, l, 66), 10)
	_mot(somme, ("−" + G.salary_amount(total)) if total > 0 else "0 €", 46, Pastilles.ORANGE if total > 0 else Charte.IVOIRE_3, 800).name = "StaffSalaireTotal"
	for s: Dictionary in projection(app).get("services", []):
		var n: int = s.get("enPlus", []).size()
		if n == 0: continue
		var meta: Dictionary = SERVICES.get(str(s.id), {})
		var pastille := Pastilles.pastille(str(n), meta.get("couleur", Charte.IVOIRE), str(meta.get("icone", "people")), "%s · %d en plus" % [meta.get("titre", ""), n], 17, "StaffPlusService_" + str(s.id))
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		somme.add_child(pastille)
	var emploi: Dictionary = app.model.get("clubLife", {}).get("staffEmployment", {})
	if emploi.get("enabled", false):
		D.line(p, Vector2(x, 124), Vector2(largeur - 22, 124), Charte.FILET)
		var montant := G.salary_amount(emploi.get("displayWeeklyTotal", emploi.get("currentWeeklyTotal", emploi.get("weeklyWages", 0))))
		var lien := _ligne(p, Rect2(x - 8, 132, l + 16, 44), "StaffMasse", func(): load("res://ui/immersive08/club_pages.gd").ouvrir(app, "engagements"))
		lien.get_node("Filet").hide()
		lien.accessibility_name = "Masse du staff · %s %s" % [montant, G.salary_period(true)]
		Kit.texte(lien, 8, 28, "MASSE DU STAFF", Charte.IVOIRE_3, l - 200, 15)
		_gras(Kit.texte(lien, l + 8, 29, montant + " →", Charte.IVOIRE, 220, 20, HORIZONTAL_ALIGNMENT_RIGHT))

## Petite fenêtre visuelle d'un service : un visage par personne (niveau coloré), postes vides en silhouette.
static func _fenetre_service(app: Control, service: Dictionary, par: Dictionary) -> void:
	var page := app.find_child("ImmersiveClub", true, false) as Control
	if page == null: return
	var id := str(service.id)
	var gens: Array = []
	for f: Dictionary in service.get("fonctions", []):
		var liste: Array = par.get(str(f.cle), [])
		for p in liste: gens.append([p, str(FONCTIONS.get(str(f.cle), ""))])
		for i in maxi(0, int(f.get("minimum", 1)) - liste.size()): gens.append([{}, str(FONCTIONS.get(str(f.cle), ""))])
	for p in par.get("enplus:" + id, []): gens.append([p, "En plus"])
	for i in maxi(0, int(service.get("cible", 0)) - par.get("enplus:" + id, []).size()): gens.append([{}, "En plus"])
	for p in par.get("surnombre:" + id, []): gens.append([p, str(p.get("roleLabel", ""))])
	var colonnes := 5
	var rangees := ceili(gens.size() / float(colonnes))
	var meta: Dictionary = SERVICES.get(id, {})
	var fond := FenetreVisuelle.ouvrir(page, "StaffFenetreService", str(meta.get("titre", "")).to_upper(), str(meta.get("icone", "people")), 1000, 120 + rangees * 190 + 20)
	for i in gens.size():
		var p: Dictionary = gens[i][0]
		var x := 28 + (i % colonnes) * 190.0
		var y := 90 + (i / colonnes) * 190.0
		var carte := D.rect(fond, Rect2(x, y, 178, 178), Charte.PANNEAU_2, 12)
		if p.is_empty():
			_silhouette(carte, Rect2(59, 18, 60, 84), {}, app, "StaffFenetreVide_%d" % i)
			D.text(carte, 89, 128, "À pourvoir", 18, Pastilles.ORANGE, 700, 170, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var visage := p.duplicate(true)
			visage.portraitRole = "staff"
			var portrait := G.portrait_lazy(0, C.px(80), visage)
			portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
			carte.add_child(portrait)
			D.place(portrait, Rect2(49, 10, 80, 90))
			_lettre(carte, 132, 24, p, 38, "StaffFenetreLettre_%d" % i)
			D.text(carte, 89, 128, Kit.casse(str(p.get("name", "")), true), 18, Charte.IVOIRE, 700, 170, HORIZONTAL_ALIGNMENT_CENTER)
			var zone := Button.new()
			zone.name = "StaffFenetreFiche_%d" % i
			StaffTable.styler_rangee(zone)
			carte.add_child(zone)
			D.place(zone, Rect2(0, 0, 178, 178))
			_lier(app, zone, p)
		D.text(carte, 89, 158, str(gens[i][1]), 15, Charte.IVOIRE_2 if str(gens[i][1]) != "En plus" else Pastilles.VIOLET, 600, 170, HORIZONTAL_ALIGNMENT_CENTER)
