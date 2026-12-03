extends RefCounted
## Atelier du 03/12/2026 (propositions, pas d'intégration) : trois refontes de Club › Staff « Tout le staff », choisies par
## management_ui.staff_refonte = "A", "B" ou "C". Toutes les fonctions du tableau d'origine restent (diagnostic,
## mentorat, délégations, recrutement, budget, candidats, archives, autres clubs, recherche) ; les actions sur un membre
## quittent les lignes : fiche du membre (A), survol de la ligne (B), petite fenêtre au clic (C).
## A : une seule liste façon Effectif, groupée par service, chiffres clés en bandeau.
## B : colonne de pilotage à gauche, onglets de service colorés, lignes à deux étages triées par échéance.
## C : échéancier (frise des fins de contrat), liste groupée par saison de fin, petite fenêtre d'actions.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const G = preload("res://ui/game_skin.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const StaffTable = preload("res://ui/staff_career_view.gd")
const StaffServices = preload("res://ui/immersive08/staff_services.gd")
const Pages = preload("res://ui/immersive08/club_pages.gd")
const FenetreVisuelle = preload("res://ui/immersive08/fenetre_visuelle.gd")

const W := 2248.0
const HAUT := 214.0
const BAS := 1244.0
const CLE := "staff_refonte"
const VERT := Color("7fbf7a")
const ORANGE := Color("e0a04a")
const ROUGE := Color("d9634f")
const BLEU := Color("5b9bd5")
const VIOLET := Color("a88bd6")
const TURQUOISE := Color("4fb3a9")
## Services : identifiant du moteur (staff-services.cjs), titre, icône, couleur franche propre au service.
const SERVICES := [
	["coaching", "Entraîneurs", "tactic", Color("5b9bd5")],
	["fitness", "Préparation", "train", Color("7fbf7a")],
	["medical", "Santé", "heart", Color("4fb3a9")],
	["club", "Recrutement et formation", "search", Color("a88bd6")],
]

static func variante(app: Control) -> String:
	var v := str(app.management_ui.get(CLE, ""))
	if not v in ["A", "B", "C"]: return ""
	if not _career(app).get("active", false): return ""
	return v

static func build(app: Control, corps: Control) -> void:
	StaffServices.bascule(app, corps, false)
	var v := variante(app)
	var fiche := StaffViews_person(app)
	if not fiche.is_empty() and v != "C":
		_fiche(app, corps, fiche)
		return
	match v:
		"A": _variante_a(app, corps)
		"B": _variante_b(app, corps)
		"C": _variante_c(app, corps)

# --- Données ------------------------------------------------------------------------------------------------------

static func StaffViews_person(app: Control) -> Dictionary:
	return app.StaffViews.person_by_id(app.model, str(app.StaffViews.reading(app).get("navigation_id", "")))

static func _career(app: Control) -> Dictionary:
	return app.model.get("clubLife", {}).get("staffCareer", {})

static func _emploi(app: Control) -> Dictionary:
	return app.model.get("clubLife", {}).get("staffEmployment", {})

static func _lecture(app: Control) -> Dictionary:
	return app.StaffViews.reading(app)

static func _equipes(app: Control) -> Array:
	return app.model.get("staff", {}).get("teams", _career(app).get("teams", []))

static func _club(app: Control) -> int:
	if not _equipes(app).any(func(t: Dictionary): return int(t.id) == app.selected_staff_club): app.selected_staff_club = int(app.model.club.id)
	return app.selected_staff_club

static func _onglet(app: Control) -> int:
	return clampi(int(_lecture(app).get("tab", 0)), 0, 2)

static func _gens(app: Control, onglet: int) -> Array:
	if onglet == 1: return _career(app).get("candidates", [])
	if onglet == 2: return _career(app).get("retired", [])
	for t: Dictionary in _equipes(app):
		if int(t.id) == _club(app): return t.get("members", [])
	return []

static func _propre(app: Control) -> bool:
	return _onglet(app) == 0 and _club(app) == int(app.model.club.id)

static func _filtres(app: Control, gens: Array) -> Array:
	var q := Etat_fold(str(_lecture(app).get("search", ""))).strip_edges()
	return gens.filter(func(p: Dictionary): return q.is_empty() or Etat_fold(str(p.get("name", "")) + " " + str(p.get("roleLabel", p.get("role", "")))).contains(q))

static func Etat_fold(t: String) -> String:
	return preload("res://ui/management_state.gd").fold(t)

static func _par_id(app: Control) -> Dictionary:
	var m := {}
	for s: Dictionary in StaffServices.projection(app).get("services", []):
		for f: Dictionary in s.get("fonctions", []):
			for id in f.get("ids", []): m[str(id)] = str(s.id)
		for cle in ["enPlus", "surnombre"]:
			for id in s.get(cle, []): m[str(id)] = str(s.id)
	return m

static func _service(p: Dictionary, m: Dictionary) -> String:
	var id := str(p.get("id", ""))
	if m.has(id): return m[id]
	var r := str(p.get("role", ""))
	return "coaching" if r in ["coach", "assistant"] else "fitness" if r == "fitness" else "medical" if r == "medical" else "club"

static func _meta(service: String) -> Array:
	for s: Array in SERVICES:
		if s[0] == service: return s
	return SERVICES[3]

static func _saison(app: Control) -> int:
	return int(app.model.get("meta", {}).get("season", 0))

static func _fin_saison(app: Control, p: Dictionary) -> bool:
	return p.get("contractEnd") != null and int(p.contractEnd) <= _saison(app)

static func _restantes(app: Control, p: Dictionary) -> int:
	return 0 if p.get("contractEnd") == null else maxi(1, int(p.contractEnd) - _saison(app) + 1)

static func _salaire(app: Control, p: Dictionary) -> Variant:
	var e := StaffTable._employment_person(app, str(p.get("id", "")))
	if e.get("employed", false): return e.get("paidSalary", 0)
	if e.has("salary") and e.get("clubId") != null: return e.salary
	return null

static func _remunere(app: Control, p: Dictionary) -> bool:
	return StaffTable._employment_person(app, str(p.get("id", ""))).get("employed", false) == true

static func _role(p: Dictionary) -> String:
	var role := str(p.get("roleLabel", p.get("role", "Staff")))
	if p.get("sourcePlayerId") != null: role += " · ancien joueur"
	if p.get("historical", false): role += " · ancien membre"
	return role

static func _diagnostic(app: Control) -> Dictionary:
	return app.model.get("clubLife", {}).get("clubSupport", {}).get("diagnostic", {})

static func _chiffre(v: Variant) -> String:
	return G.n(v) if v is int or v is float else "—"

static func _bloque(app: Control) -> bool:
	return not app._live().is_empty() or not app.model.get("decisions", {}).has("delegation") or app.model.get("meta", {}).get("phase") == "ended"

static func _delegations(app: Control) -> Array:
	var d: Dictionary = app.model.get("decisions", {}).get("delegation", {})
	return [["lineup", "Composition des 23", "Adjoint", bool(d.get("lineup", false))], ["training", "Charge d’entraînement", "Préparateur", bool(d.get("training", false))]]

# --- Actions (mêmes commandes que le tableau d'origine) -------------------------------------------------------------

## [texte, couleur, icône, action, id, actif]
static func actions(app: Control, p: Dictionary, propre: bool) -> Array:
	var out: Array = []
	var career := _career(app)
	var e := StaffTable._employment_person(app, str(p.get("id", "")))
	var emploi := _emploi(app)
	if p.get("canHire", false): out.append(["Recruter", VERT, "people", func(): StaffTable._contract(app, p, career, false), "RefonteHire", true])
	if propre and p.get("canRenew", false): out.append(["Prolonger", VERT, "renew", func(): StaffTable._contract(app, p, career, true), "RefonteRenew", true])
	if propre and not e.is_empty() and not e.get("employed", false) and emploi.get("enabled", false):
		out.append(["Rémunérer", BLEU, "money", func(): _remunerer(app, p, e), "RefonteAdopt", not emploi.get("locked", true)])
	if propre and p.get("canRelease", false): out.append(["✕ Libérer", ROUGE, "", func(): _depart(app, p, "staff_release", "Libérer", "Le membre du staff redeviendra disponible au recrutement."), "RefonteRelease", true])
	if propre and p.get("canRetire", false): out.append(["Retraite", Charte.IVOIRE_2, "hourglass", func(): _depart(app, p, "staff_retire", "Retraite", "Cette personne quittera définitivement le marché du staff."), "RefonteRetire", true])
	return out

static func _remunerer(app: Control, p: Dictionary, e: Dictionary) -> void:
	var data: Dictionary = app.model.clubLife.staffEmployment
	app.confirm("Rémunérer " + str(p.name), "%s, engagement restant %s €. Les autres dépenses du club continuent. Confirmer l’adoption volontaire ?" % [G.salary(e.salary), G.n(e.adoptionCommitment)], func(): app._command("staff_employment_adopt", {"confirmed": true, "context": data.context.duplicate(true), "staffId": str(p.id), "salary": int(e.salary)}))

static func _depart(app: Control, p: Dictionary, command: String, titre: String, detail: String) -> void:
	var payload := {"confirmed": true, "context": _career(app).context.duplicate(true), "staffId": str(p.id)}
	var e := StaffTable._employment_person(app, str(p.id))
	var destination := command
	var message := detail
	if e.get("employed", false):
		payload.severance = int(e.severance)
		payload.context = app.model.clubLife.staffEmployment.context.duplicate(true)
		destination = "staff_employment_retire" if command == "staff_retire" else "staff_employment_release"
		message += " Indemnité de rupture : %s €, au plus deux paies." % G.n(e.severance)
	app.confirm(titre + " · " + str(p.name), message, func(): app._command(destination, payload))

static func _ouvrir_fiche(app: Control, p: Dictionary) -> void:
	app.navigation_controller.open_entity({"kind": "staff", "id": str(p.get("id", ""))})

static func _vers_onglet(app: Control, onglet: int) -> void:
	var l := _lecture(app)
	l.navigation_id = ""
	l.tab = onglet; l.page = 0; l.search = ""; l.scroll = 0
	app._render()

# --- Pièces dessinées -------------------------------------------------------------------------------------------------

static func _panneau(parent: Control, zone: Rect2, id: String) -> Panel:
	var p := D.rect(parent, zone, Charte.PANNEAU, 24)
	p.add_theme_stylebox_override("panel", Charte.style_panneau())
	p.name = id
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p

## Pilule colorée cliquable (fond teinté, texte de la couleur, ou aplat plein). Rend sa largeur en unités.
static func pilule(parent: Control, x: float, y: float, h: float, texte: String, couleur: Color, action: Callable, id: String, icone: String = "", taille: int = 18, plein: bool = false, a_droite: bool = false) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for etat: Array in [["normal", .16], ["hover", .30], ["pressed", .42], ["hover_pressed", .42], ["disabled", .06]]:
		var fond: Color = Color(couleur, etat[1]) if not plein else (couleur.lightened(.12) if etat[0] == "hover" else couleur)
		var st := C.box(fond, Color.TRANSPARENT, 99, 0)
		Charte.sans_ombre(st)
		st.content_margin_left = C.px(16)
		st.content_margin_right = C.px(16)
		b.add_theme_stylebox_override(etat[0], st)
	b.add_theme_stylebox_override("focus", StaffTable.anneau_focus())
	var encre := Charte.ENCRE if plein else couleur
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(c, encre)
	b.add_theme_color_override("font_disabled_color", Color(encre, .45))
	b.add_theme_font_override("font", Kit.texte_gras())
	b.add_theme_font_size_override("font_size", maxi(12, C.px(taille)))
	if not icone.is_empty():
		b.icon = C.icon_texture(icone, encre)
		b.add_theme_constant_override("icon_max_width", C.px(taille + 2))
		b.add_theme_constant_override("h_separation", C.px(8))
	b.accessibility_name = texte
	if action.is_valid(): b.pressed.connect(action)
	parent.add_child(b)
	var largeur := b.get_combined_minimum_size().x / C.density
	D.place(b, Rect2((x - largeur) if a_droite else x, y, largeur, h))
	return b

static func _largeur(b: Control) -> float:
	return b.size.x / C.density

## Pastille du niveau : aplat à la couleur de l'attribut, chiffre encre.
static func niveau(parent: Control, cx: float, cy: float, valeur: Variant, l: float = 50.0, h: float = 30.0) -> void:
	if not (valeur is int or valeur is float):
		D.text(parent, cx, cy + 7, "—", 18, Charte.IVOIRE_3, 600, l, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var r := D.rect(parent, Rect2(cx - l / 2.0, cy - h / 2.0, l, h), Charte.couleur_attribut(valeur), 7)
	r.name = "RefonteNiveau"
	D.text(r, l / 2.0, h / 2.0 + 7, G.n(valeur), 19, Charte.ENCRE, 800, l, HORIZONTAL_ALIGNMENT_CENTER)

static func portrait(parent: Control, zone: Rect2, p: Dictionary) -> void:
	var visage := p.duplicate(true)
	visage.portraitRole = "staff"
	var photo := G.portrait_lazy(0, C.px(zone.size.x), visage)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(photo)
	D.place(photo, zone)

## Pastille « Rémunéré » (coche verte + mot).
static func pastille_paie(parent: Control, x: float, y: float) -> void:
	Pastilles.poser(parent, Pastilles.pastille("Rémunéré", VERT, "check", "", 16, "RefontePaie"), x, y)

## Ligne cliquable (style de l'Effectif : survol arrondi, filet de pied).
static func rangee(parent: Container, largeur: float, h: float, nom: String, action: Callable) -> Button:
	var row := Button.new()
	row.name = nom
	StaffTable.styler_rangee(row)
	row.custom_minimum_size = Vector2(C.px(largeur), C.px(h))
	row.clip_contents = true
	if action.is_valid(): row.pressed.connect(action)
	parent.add_child(row)
	return row

static func liste(parent: Control, zone: Rect2, nom: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = nom
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	D.place(scroll, zone)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 0)
	scroll.add_child(l)
	return l

static func vider(l: Container) -> void:
	for c in l.get_children():
		l.remove_child(c)
		c.queue_free()

static func entete(parent: Control, y: float, colonnes: Array) -> void:
	for c: Array in colonnes:
		var a: HorizontalAlignment = c[3] if c.size() > 3 else HORIZONTAL_ALIGNMENT_LEFT
		D.text(parent, float(c[1]), y, str(c[0]).to_upper(), 14, Charte.IVOIRE_3, 700, float(c[2]), a)

## Choix du club, recherche : contrôles de la charte posés dans une rangée.
static func outils(app: Control, parent: Control, zone: Rect2, remplir: Callable, club: bool = true, onglets_liste: bool = false) -> HBoxContainer:
	var r := StaffTable.rangee(12)
	r.name = "RefonteOutils"
	parent.add_child(r)
	D.place(r, zone)
	if club:
		var chooser := OptionButton.new()
		chooser.name = "StaffClub"
		for t: Dictionary in _equipes(app):
			chooser.add_item(str(t.name)); chooser.set_item_metadata(chooser.item_count - 1, int(t.id))
			if int(t.id) == _club(app): chooser.select(chooser.item_count - 1)
		chooser.item_selected.connect(func(i: int):
			app.selected_staff_club = int(chooser.get_item_metadata(i)); app._render())
		StaffTable.styler_liste(chooser, 300)
		r.add_child(chooser)
	if onglets_liste:
		var tabs := OptionButton.new()
		tabs.name = "StaffCareerTab"
		for t in ["Équipe du club", "Candidats disponibles", "Retraites et archives"]: tabs.add_item(t)
		tabs.select(_onglet(app))
		tabs.item_selected.connect(func(i: int): _vers_onglet(app, i))
		StaffTable.styler_liste(tabs, 260)
		r.add_child(tabs)
	var search := LineEdit.new()
	search.name = "StaffSearch"
	search.placeholder_text = "Nom ou fonction…"
	search.text = str(_lecture(app).get("search", ""))
	StaffTable.styler_champ(search)
	search.custom_minimum_size.x = C.px(300)
	search.text_changed.connect(func(q: String): _lecture(app).search = q; remplir.call())
	r.add_child(search)
	return r

## Onglets en pilules avec leur compte : Équipe / Candidats / Archives.
static func onglets(app: Control, parent: Control, x: float, y: float, h: float) -> float:
	var career := _career(app)
	var items := [["Équipe", _gens(app, 0).size(), Charte.IVOIRE], ["Candidats", career.get("candidates", []).size(), TURQUOISE], ["Archives", career.get("retired", []).size(), Charte.IVOIRE_2]]
	var cx := x
	for i in items.size():
		var it: Array = items[i]
		var choisi := _onglet(app) == i
		var b := pilule(parent, cx, y, h, "%s  %d" % [it[0], it[1]], Charte.IVOIRE if choisi else it[2], func(): _vers_onglet(app, i), "RefonteOnglet%d" % i, "", 18, choisi)
		cx += _largeur(b) + 10
	return cx

static func bouton_recruter(app: Control, parent: Control, x_droit: float, y: float, h: float) -> void:
	if _onglet(app) == 1: return
	pilule(parent, x_droit, y, h, "Recruter un membre", TURQUOISE, func(): _vers_onglet(app, 1), "StaffRecruitOpen", "people", 18, false, true)

## Délégations : intitulé + pilule « Toi » (bleu, cadenas) / nom du délégué (violet) ; un clic bascule tout de suite.
static func delegation(app: Control, parent: Control, x: float, y: float, h: float, e: Array) -> float:
	var cle := str(e[0])
	var actif: bool = e[3]
	var t := D.text(parent, x, y + h / 2.0 + 7, str(e[1]), 18, Charte.IVOIRE, 600)
	var lx := x + t.size.x / C.density + 10
	var b := pilule(parent, lx, y, h, str(e[2]) if actif else "Toi", VIOLET if actif else BLEU, func(): app._command("set_delegation", {"key": cle, "enabled": not actif}), "Delegate" + cle.capitalize(), "people" if actif else "lock", 17)
	b.disabled = _bloque(app)
	return lx + _largeur(b) + 28

static func liens_bas(app: Control, parent: Control, x_droit: float, y: float, h: float) -> void:
	var r := pilule(parent, x_droit, y, h, "Recrutement", Charte.IVOIRE_2, func(): app._navigate("Recrutement"), "StaffRecruitment", "search", 17, false, true)
	var s := pilule(parent, x_droit - _largeur(r) - 10, y, h, "Demander une sélection", Charte.IVOIRE_2, func(): app._command("auto_lineup"), "StaffAutoLineup", "people", 17, false, true)
	s.disabled = not app._live().is_empty() or app.model.get("meta", {}).get("phase") == "ended"

## Contrats rémunérés pas encore activés : le lien d'activation d'origine (et la pastille du recruteur).
static func activation(app: Control, parent: Control, x: float, y: float) -> void:
	var emploi := _emploi(app)
	if not emploi.get("available", false) or emploi.get("enabled", false): return
	var r := StaffTable.rangee(12)
	parent.add_child(r)
	D.place(r, Rect2(x, y, 900, 40))
	StaffTable._employment(app, r)

## Contrat : saison de fin (pastille orange sablier si fin de saison) et crans des saisons restantes.
static func contrat(app: Control, parent: Control, x: float, cy: float, p: Dictionary, crans: bool = true) -> void:
	if p.get("contractEnd") == null:
		D.text(parent, x, cy + 7, "—", 18, Charte.IVOIRE_3, 500)
		return
	if _fin_saison(app, p):
		Pastilles.poser(parent, Pastilles.pastille(G.season_label(p.contractEnd), ORANGE, "hourglass", "Fin de contrat en fin de saison", 16, "RefonteFin"), x, cy - 15)
	else:
		D.text(parent, x, cy + 7, G.season_label(p.contractEnd), 18, Charte.IVOIRE_2, 500, 120)
	if crans:
		var n := mini(_restantes(app, p), 4)
		for i in 4:
			D.rect(parent, Rect2(x + 150 + i * 20, cy - 4, 14, 8), (ORANGE if _fin_saison(app, p) else TURQUOISE) if i < n else Charte.PANNEAU_3, 3)

# --- Variante A : une liste façon Effectif, groupée par service ----------------------------------------------------

static func _variante_a(app: Control, corps: Control) -> void:
	# Bandeau des chiffres clés (chacun mène quelque part).
	var bandeau := _panneau(corps, Rect2(0, HAUT, W, 118), "RefonteBandeau")
	_tuiles(app, bandeau, 24, 16)
	var p := _panneau(corps, Rect2(0, HAUT + 136, W, BAS - HAUT - 136), "ClubStaffTable")
	var hp := BAS - HAUT - 136
	var xo := onglets(app, p, 24, 22, 46)
	var lst: VBoxContainer
	var remplir := func(): pass
	var etat := {"liste": null}
	remplir = func():
		var l: VBoxContainer = etat.liste
		if l == null: return
		vider(l)
		_remplir_a(app, l, W - 64)
	outils(app, p, Rect2(xo + 10, 20, 900, 50), func(): remplir.call())
	bouton_recruter(app, p, W - 24, 22, 46)
	activation(app, p, 24, 74)
	var cols := [["Membre", 110, 380], ["Fonction", 514, 560], ["Âge", 1194, 60, HORIZONTAL_ALIGNMENT_RIGHT], ["Niveau", 1279, 90, HORIZONTAL_ALIGNMENT_CENTER], ["Contrat", 1314, 260], ["Paie", 1624, 200], ["Salaire " + G.salary_period(true), W - 104, 260, HORIZONTAL_ALIGNMENT_RIGHT]]
	entete(p, 112, cols)
	D.line(p, Vector2(24, 124), Vector2(W - 24, 124), Charte.FILET)
	lst = liste(p, Rect2(24, 128, W - 48, hp - 128 - 78), "StaffList")
	etat.liste = lst
	remplir.call()
	# Pied : délégations et accès.
	D.line(p, Vector2(24, hp - 72), Vector2(W - 24, hp - 72), Charte.FILET)
	var x := D.text(p, 24, hp - 30, "DÉLÉGATIONS", 14, Charte.IVOIRE_3, 700).size.x / C.density + 44
	for e: Array in _delegations(app): x = delegation(app, p, x, hp - 58, 42, e)
	liens_bas(app, p, W - 24, hp - 58, 42)

static func _tuiles(app: Control, parent: Control, x0: float, y: float) -> void:
	var career := _career(app)
	var membres := _gens(app, 0)
	var fin := membres.filter(func(q: Dictionary): return _fin_saison(app, q)).size()
	var emploi := _emploi(app)
	var mentorat: Dictionary = app.model.get("clubLife", {}).get("staffMentoring", {})
	var diag := _diagnostic(app)
	var travail := func(): app._navigate("Travail du club")
	var tuiles: Array = [[G.n(membres.size()), "Membres", Charte.IVOIRE, func(): _vers_onglet(app, 0)], [G.n(fin), "Fin de saison", ORANGE if fin > 0 else Charte.IVOIRE, func(): _vers_onglet(app, 0)], [G.n(career.get("candidates", []).size()), "Candidats", TURQUOISE, func(): _vers_onglet(app, 1)]]
	if emploi.get("enabled", false):
		tuiles.append([G.salary_amount(emploi.get("currentWeeklyTotal", emploi.get("weeklyWages", 0))), "Budget staff " + G.salary_period(true), ORANGE, func(): Pages.ouvrir(app, "engagements")])
		var payes := membres.filter(func(q: Dictionary): return _remunere(app, q)).size()
		tuiles.append(["%d/%d" % [payes, membres.size()], "Rémunérés", VERT, func(): Pages.ouvrir(app, "engagements")])
	if mentorat.get("available", false):
		var duos: int = mentorat.get("assignments", []).size()
		tuiles.append([G.n(duos), "Duos de mentorat", VIOLET, func(): Pages.ouvrir(app, "mentorat")])
	tuiles.append(["|"])
	if not diag.is_empty():
		var fatigue: Variant = diag.get("fatigue")
		var tired: Variant = diag.get("tired")
		tuiles.append([_chiffre(diag.get("mean")), "Condition", Charte.CONDITION, travail])
		tuiles.append([_chiffre(diag.get("morale")), "Moral", Charte.MORAL, travail])
		tuiles.append([_chiffre(fatigue), "Sous 65", ROUGE if (fatigue is int or fatigue is float) and float(fatigue) > 0 else Charte.IVOIRE, travail])
		if tired is int or tired is float: tuiles.append([_chiffre(tired), "Sous 85", ORANGE if float(tired) > 0 else Charte.IVOIRE, travail])
	var x := x0
	var i := 0
	for t: Array in tuiles:
		if t[0] == "|":
			D.rect(parent, Rect2(x + 6, y + 10, 2, 66), Charte.FILET)
			x += 26
			continue
		var tuile := Pastilles.tuile(str(t[0]), str(t[1]), t[2], Charte.PANNEAU_2, 34, "RefonteTuile%d" % i, false, t[3])
		x += Pastilles.poser(parent, tuile, x, y) + 14
		i += 1

static func _remplir_a(app: Control, l: VBoxContainer, lw: float) -> void:
	var gens := _filtres(app, _gens(app, _onglet(app)))
	var m := _par_id(app)
	var propre := _propre(app)
	var projection := StaffServices.projection(app)
	var par := StaffServices.repartition(app) if propre else {}
	for s: Array in SERVICES:
		var groupe := gens.filter(func(q: Dictionary): return _service(q, m) == s[0])
		if groupe.is_empty(): continue
		groupe.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.get("level", 0) if a.get("level") != null else 0) > int(b.get("level", 0) if b.get("level") != null else 0))
		var service: Dictionary = {}
		for x: Dictionary in projection.get("services", []):
			if str(x.id) == s[0]: service = x
		var action := Callable()
		if propre and not service.is_empty(): action = func(): StaffServices._fenetre_service(app, service, par)
		var h := rangee(l, lw, 54, "RefonteService_" + str(s[0]), action)
		D.rect(h, Rect2(0, 12, 6, 30), s[3], 3)
		var icone := C.icon(str(s[2]), 26, s[3])
		h.add_child(icone)
		D.place(icone, Rect2(22, 14, 26, 26))
		var titre := Kit.titre(h, 60, 37, str(s[1]).to_upper(), 24, 600)
		titre.add_theme_color_override("font_color", s[3])
		D.text(h, 60 + Kit.largeur(str(s[1]).to_upper(), 24) * 1.08 + 14, 36, G.n(groupe.size()), 22, Charte.IVOIRE_2, 800, 60)
		var fin := groupe.filter(func(q: Dictionary): return _fin_saison(app, q)).size()
		if fin > 0: Pastilles.poser(h, Pastilles.pastille("%d fin de saison" % fin, ORANGE, "hourglass", "", 16), 1290, 12)
		var total := 0
		for q: Dictionary in groupe:
			var v: Variant = _salaire(app, q)
			if v is int or v is float: total += int(v)
		if total > 0: D.text(h, lw - 64, 36, G.salary_amount(total), 19, Charte.IVOIRE_2, 700, 260, HORIZONTAL_ALIGNMENT_RIGHT)
		for q: Dictionary in groupe: _ligne_a(app, l, q, lw)

static func _ligne_a(app: Control, l: VBoxContainer, p: Dictionary, lw: float) -> void:
	var row := rangee(l, lw, 52, "RefonteRow_" + str(p.get("id", "")).validate_node_name(), func(): _ouvrir_fiche(app, p))
	row.accessibility_name = "Fiche · " + str(p.get("name", ""))
	portrait(row, Rect2(28, 5, 40, 42), p)
	var nom := D.text(row, 86, 34, str(p.get("name", "")), 20, Charte.IVOIRE, 700, 390)
	nom.add_theme_font_override("font", Kit.texte_gras())
	D.text(row, 490, 34, _role(p), 18, Charte.IVOIRE_2, 500, 650, HORIZONTAL_ALIGNMENT_LEFT, true)
	D.text(row, 1170, 35, _chiffre(p.get("age")), 21, Charte.IVOIRE_2, 600, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	niveau(row, 1255, 26, p.get("level"))
	contrat(app, row, 1290, 26, p)
	if _remunere(app, p): pastille_paie(row, 1600, 11)
	var v: Variant = _salaire(app, p)
	D.text(row, lw - 64, 35, G.salary_amount(v) if v != null else "—", 22, Charte.IVOIRE, 700, 260, HORIZONTAL_ALIGNMENT_RIGHT)

# --- Variante B : pilotage à gauche, onglets de service, lignes à deux étages, actions au survol -------------------

const GAUCHE_B := 560.0

static func _variante_b(app: Control, corps: Control) -> void:
	_pilotage(app, _panneau(corps, Rect2(0, HAUT, GAUCHE_B, BAS - HAUT), "RefontePilotage"))
	var x0 := GAUCHE_B + 22
	var lp := W - x0
	var hp := BAS - HAUT
	var p := _panneau(corps, Rect2(x0, HAUT, lp, hp), "ClubStaffTable")
	var etat := {"liste": null, "service": str(app.management_ui.get("staff_refonte_service", ""))}
	var remplir := func(): pass
	remplir = func():
		var l: VBoxContainer = etat.liste
		if l == null: return
		vider(l)
		_remplir_b(app, l, lp - 64, str(etat.service))
	# Rangée 1 : services (filtre), en pilules colorées avec leur compte.
	var gens := _gens(app, _onglet(app))
	var m := _par_id(app)
	var x := 24.0
	var tous := pilule(p, x, 22, 46, "Tous  %d" % gens.size(), Charte.IVOIRE, func(): app.management_ui.staff_refonte_service = ""; app._render(), "RefonteServiceTous", "people", 18, etat.service == "")
	x += _largeur(tous) + 10
	for s: Array in SERVICES:
		var n := gens.filter(func(q: Dictionary): return _service(q, m) == s[0]).size()
		var cle := str(s[0])
		var b := pilule(p, x, 22, 46, "%s  %d" % [s[1], n], s[3], func(): app.management_ui.staff_refonte_service = cle; app._render(), "RefonteService_" + cle, str(s[2]), 18, etat.service == cle)
		x += _largeur(b) + 10
	# Rangée 2 : club, liste, recherche, recruter.
	outils(app, p, Rect2(24, 84, 1100, 50), func(): remplir.call(), true, true)
	bouton_recruter(app, p, lp - 24, 86, 46)
	activation(app, p, 24, 138)
	var cols := [["Membre", 110, 500], ["Âge", 699, 60, HORIZONTAL_ALIGNMENT_RIGHT], ["Niv.", 756, 70, HORIZONTAL_ALIGNMENT_CENTER], ["Salaire " + G.salary_period(true), 949, 200, HORIZONTAL_ALIGNMENT_RIGHT], ["Contrat", 974, 230]]
	entete(p, 176, cols)
	D.line(p, Vector2(24, 188), Vector2(lp - 24, 188), Charte.FILET)
	etat.liste = liste(p, Rect2(24, 192, lp - 48, hp - 192 - 20), "StaffList")
	remplir.call()

static func _remplir_b(app: Control, l: VBoxContainer, lw: float, service: String) -> void:
	var m := _par_id(app)
	var gens := _filtres(app, _gens(app, _onglet(app))).filter(func(q: Dictionary): return service.is_empty() or _service(q, m) == service)
	# Échéance la plus proche d'abord, puis service.
	var ordre := {}
	for i in SERVICES.size(): ordre[SERVICES[i][0]] = i
	gens.sort_custom(func(a: Dictionary, b: Dictionary):
		var ea := int(a.get("contractEnd", 99)) if a.get("contractEnd") != null else 99
		var eb := int(b.get("contractEnd", 99)) if b.get("contractEnd") != null else 99
		if ea != eb: return ea < eb
		return int(ordre[_service(a, m)]) < int(ordre[_service(b, m)]))
	var propre := _propre(app)
	for q: Dictionary in gens: _ligne_b(app, l, q, lw, m, propre)
	if gens.is_empty(): l.add_child(StaffTable.texte("—", 18, Charte.IVOIRE_3))

static func _ligne_b(app: Control, l: VBoxContainer, p: Dictionary, lw: float, m: Dictionary, propre: bool) -> void:
	var s := _meta(_service(p, m))
	var row := rangee(l, lw, 66, "RefonteRow_" + str(p.get("id", "")).validate_node_name(), func(): _ouvrir_fiche(app, p))
	D.rect(row, Rect2(0, 10, 6, 46), s[3], 3)
	portrait(row, Rect2(24, 9, 46, 48), p)
	var nom := D.text(row, 86, 30, str(p.get("name", "")), 20, Charte.IVOIRE, 700, 545)
	nom.add_theme_font_override("font", Kit.texte_gras())
	D.text(row, 86, 55, _role(p), 16, s[3].lerp(Charte.IVOIRE_2, .45), 500, 545, HORIZONTAL_ALIGNMENT_LEFT, true)
	D.text(row, 675, 41, _chiffre(p.get("age")), 21, Charte.IVOIRE_2, 600, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	niveau(row, 732, 33, p.get("level"))
	# Contrat : saison de fin en haut, cinq crans de saisons restantes dessous.
	if p.get("contractEnd") != null:
		var fin := _fin_saison(app, p)
		D.text(row, 950, 29, ("⧗ " if fin else "") + G.season_label(p.contractEnd), 18, ORANGE if fin else Charte.IVOIRE_2, 600 if fin else 500, 200)
		var n := mini(_restantes(app, p), 5)
		for i in 5: D.rect(row, Rect2(950 + i * 40, 42, 34, 9), (ORANGE if fin else TURQUOISE) if i < n else Charte.PANNEAU_3, 4)
	else:
		D.text(row, 950, 40, "—", 18, Charte.IVOIRE_3, 500)
	var v: Variant = _salaire(app, p)
	D.text(row, 925, 34, G.salary_amount(v) if v != null else "—", 22, Charte.IVOIRE, 700, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	if _remunere(app, p): D.text(row, 925, 56, "✓ rémunéré", 15, VERT, 600, 220, HORIZONTAL_ALIGNMENT_RIGHT)
	# Actions : seulement sur la ligne survolée.
	var zone := Control.new()
	zone.name = "RefonteActions"
	zone.mouse_filter = Control.MOUSE_FILTER_PASS
	zone.visible = false
	row.add_child(zone)
	D.place(zone, Rect2(0, 0, lw, 66))
	var x := lw - 16
	var liste_actions := actions(app, p, propre)
	liste_actions.reverse()
	for a: Array in liste_actions:
		var b := pilule(zone, x, 14, 38, str(a[0]), a[1], a[3], str(a[4]), "", 16, false, true)
		b.disabled = not bool(a[5])
		b.mouse_entered.connect(func(): zone.visible = true)
		x -= _largeur(b) + 8
	if not liste_actions.is_empty():
		var montrer := func(oui: bool):
			if is_instance_valid(zone): zone.visible = oui or row.get_global_rect().has_point(row.get_global_mouse_position())
		row.mouse_entered.connect(func(): zone.visible = true)
		row.mouse_exited.connect(func(): montrer.call(false))

static func _pilotage(app: Control, p: Panel) -> void:
	var l := GAUCHE_B
	Kit.titre(p, 24, 50, "DIAGNOSTIC", 24, l - 48)
	var diag := _diagnostic(app)
	var travail := func(): app._navigate("Travail du club")
	var y := 70.0
	if diag.is_empty():
		D.text(p, 24, y + 30, "—", 18, Charte.IVOIRE_3, 500)
		y += 50
	else:
		for j: Array in [["Condition moyenne", diag.get("mean"), Charte.CONDITION], ["Moral du groupe", diag.get("morale"), Charte.MORAL]]:
			var r := rangee_libre(p, Rect2(12, y, l - 24, 62), "RefonteDiag_" + str(j[0]).validate_node_name(), travail)
			D.text(r, 12, 26, str(j[0]), 18, Charte.IVOIRE, 600, 300)
			D.text(r, l - 36, 28, _chiffre(j[1]), 26, j[2], 800, 80, HORIZONTAL_ALIGNMENT_RIGHT)
			D.bar(r, Rect2(12, 42, l - 48, 8), float(j[1]) if j[1] is int or j[1] is float else 0.0, j[2])
			y += 66
		for j: Array in [["Sous 65 de condition", diag.get("fatigue"), ROUGE], ["Sous 85 de condition", diag.get("tired"), ORANGE]]:
			if not (j[1] is int or j[1] is float): continue
			var r := rangee_libre(p, Rect2(12, y, l - 24, 42), "RefonteDiag_" + str(j[0]).validate_node_name(), travail)
			r.tooltip_text = str(diag.get("reason", ""))
			D.text(r, 12, 28, str(j[0]), 18, Charte.IVOIRE, 600, 300)
			D.text(r, l - 36, 29, ("! " if float(j[1]) > 0 else "") + G.n(j[1]), 22, j[2] if float(j[1]) > 0 else Charte.IVOIRE_2, 800, 80, HORIZONTAL_ALIGNMENT_RIGHT)
			y += 44
	y += 22
	D.line(p, Vector2(20, y), Vector2(l - 20, y), Charte.FILET)
	var emploi := _emploi(app)
	if emploi.get("enabled", false):
		Kit.titre(p, 24, y + 46, "BUDGET DU STAFF", 24, l - 48)
		var r := rangee_libre(p, Rect2(12, y + 60, l - 24, 72), "RefonteBudget", func(): Pages.ouvrir(app, "engagements"))
		var montant := G.salary_amount(emploi.get("currentWeeklyTotal", emploi.get("weeklyWages", 0)))
		var t := D.text(r, 12, 48, montant, 38, ORANGE, 800)
		D.text(r, 12 + t.size.x / C.density + 10, 46, G.salary_period(true), 18, Charte.IVOIRE_2, 600, 120)
		var membres := _gens(app, 0)
		var payes := membres.filter(func(q: Dictionary): return _remunere(app, q)).size()
		D.text(r, l - 36, 46, "%d/%d rémunérés" % [payes, membres.size()], 17, VERT, 700, 220, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 150
	else:
		activation(app, p, 24, y + 16)
		y += 70
	var membres_b := _gens(app, 0)
	var fin_b := membres_b.filter(func(q: Dictionary): return _fin_saison(app, q)).size()
	y += chiffres(p, 24, y, l - 48, [[G.n(membres_b.size()), "Membres", Charte.IVOIRE, func(): _vers_onglet(app, 0)], [G.n(fin_b), "Fin de saison", ORANGE if fin_b > 0 else Charte.IVOIRE, func(): _vers_onglet(app, 0)], [G.n(_career(app).get("candidates", []).size()), "Candidats", TURQUOISE, func(): _vers_onglet(app, 1)]], 3) + 6
	var mentorat: Dictionary = app.model.get("clubLife", {}).get("staffMentoring", {})
	if mentorat.get("available", false):
		var duos: int = mentorat.get("assignments", []).size()
		var r := rangee_libre(p, Rect2(12, y, l - 24, 52), "StaffMentoringOpen", func(): Pages.ouvrir(app, "mentorat"))
		D.text(r, 12, 33, "Mentorat des jeunes", 18, Charte.IVOIRE, 600, 300)
		Pastilles.poser_a_droite(r, Pastilles.pastille("aucun duo" if duos == 0 else "%d duo%s" % [duos, "s" if duos > 1 else ""], VIOLET, "school", "", 16), l - 36, 11)
		y += 56
	y += 16
	D.line(p, Vector2(20, y), Vector2(l - 20, y), Charte.FILET)
	Kit.titre(p, 24, y + 46, "DÉLÉGATIONS", 24, l - 48)
	y += 64
	for e: Array in _delegations(app):
		var cle := str(e[0])
		var actif: bool = e[3]
		var r := rangee_libre(p, Rect2(12, y, l - 24, 52), "Delegate" + cle.capitalize(), func(): app._command("set_delegation", {"key": cle, "enabled": not actif}))
		r.disabled = _bloque(app)
		D.text(r, 12, 33, str(e[1]), 18, Charte.IVOIRE, 600, 300)
		Pastilles.poser_a_droite(r, Pastilles.pastille(str(e[2]) if actif else "Toi", VIOLET if actif else BLEU, "people" if actif else "lock", "", 16), l - 36, 11)
		y += 56
	var hb := BAS - HAUT
	var s := pilule(p, 24, hb - 124, 44, "Demander une sélection", Charte.IVOIRE_2, func(): app._command("auto_lineup"), "StaffAutoLineup", "people", 17)
	s.disabled = not app._live().is_empty() or app.model.get("meta", {}).get("phase") == "ended"
	pilule(p, 24, hb - 70, 44, "Recrutement", Charte.IVOIRE_2, func(): app._navigate("Recrutement"), "StaffRecruitment", "search", 17)

## Cases de chiffres : [valeur, légende, couleur, action, pleine largeur] ; colonnes égales, fond teinté, clic = action.
static func chiffres(parent: Control, x0: float, y0: float, largeur: float, items: Array, colonnes: int, h: float = 92.0) -> float:
	var ecart := 12.0
	var lc := (largeur - ecart * (colonnes - 1)) / colonnes
	var col := 0
	var y := y0
	for i in items.size():
		var t: Array = items[i]
		var large: bool = t.size() > 4 and bool(t[4])
		if large and col > 0:
			col = 0; y += h + ecart
		var l := largeur if large else lc
		var x := x0 + col * (lc + ecart)
		var b := rangee_libre(parent, Rect2(x, y, l, h), "RefonteChiffre%d" % i, t[3])
		var fond := D.rect(b, Rect2(0, 0, l, h), Charte.PANNEAU_2.lerp(t[2], .14) if t[2] != Charte.IVOIRE else Charte.PANNEAU_2, 12)
		fond.name = "Fond"
		D.text(b, 16, 46, str(t[0]), 34, t[2], 800, l - 24)
		D.text(b, 16, 76, str(t[1]).to_upper(), 14, Charte.IVOIRE_2, 700, l - 24)
		if large: col = colonnes
		else: col += 1
		if col >= colonnes:
			col = 0; y += h + ecart
	return (y if col == 0 else y + h + ecart) - y0

static func rangee_libre(parent: Control, zone: Rect2, nom: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = nom
	StaffTable.styler_rangee(b)
	if action.is_valid(): b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	return b

# --- Variante C : échéancier, liste par saison de fin, petite fenêtre d'actions ------------------------------------

const DROITE_C := 600.0

static func _variante_c(app: Control, corps: Control) -> void:
	var lp := W - DROITE_C - 22
	var hp := BAS - HAUT
	var p := _panneau(corps, Rect2(0, HAUT, lp, hp), "ClubStaffTable")
	var etat := {"liste": null}
	var remplir := func(): pass
	remplir = func():
		var l: VBoxContainer = etat.liste
		if l == null: return
		vider(l)
		_remplir_c(app, l, lp - 64)
	var xo := onglets(app, p, 24, 22, 46)
	outils(app, p, Rect2(xo + 10, 20, 760, 50), func(): remplir.call())
	activation(app, p, 24, 74)
	# Frise des fins de contrat : une barre par saison de fin, longueur = nombre de membres.
	_frise(app, p, Rect2(24, 80, lp - 48, 96))
	var cols := [["Service", 30, 100], ["Membre", 148, 360], ["Fonction", 474, 540], ["Niv.", 1049, 70, HORIZONTAL_ALIGNMENT_CENTER], ["Âge", 1124, 60, HORIZONTAL_ALIGNMENT_RIGHT], ["Salaire " + G.salary_period(true), 1354, 240, HORIZONTAL_ALIGNMENT_RIGHT]]
	entete(p, 206, cols)
	D.line(p, Vector2(24, 218), Vector2(lp - 24, 218), Charte.FILET)
	etat.liste = liste(p, Rect2(24, 222, lp - 48, hp - 222 - 20), "StaffList")
	remplir.call()
	_colonne_c(app, _panneau(corps, Rect2(lp + 22, HAUT, DROITE_C, hp), "RefonteClub"))

static func _groupes_fin(app: Control, gens: Array) -> Array:
	var par := {}
	for q: Dictionary in gens:
		var k := int(q.contractEnd) if q.get("contractEnd") != null else 9999
		if not par.has(k): par[k] = []
		par[k].append(q)
	var cles := par.keys()
	cles.sort()
	return cles.map(func(k: int): return [k, par[k]])

static func _couleur_fin(app: Control, k: int) -> Color:
	var reste := k - _saison(app)
	return ORANGE if reste <= 0 else Color("d4e35c") if reste == 1 else TURQUOISE if reste == 2 else VERT

static func _titre_fin(app: Control, k: int) -> String:
	if k == 9999: return "Sans échéance"
	return ("Fin de saison · " if k <= _saison(app) else "Jusqu’en ") + G.season_label(k)

static func _frise(app: Control, p: Control, zone: Rect2) -> void:
	var gens := _gens(app, _onglet(app))
	var groupes := _groupes_fin(app, gens)
	if gens.is_empty(): return
	var x := zone.position.x
	var choisi := int(app.management_ui.get("staff_refonte_fin", -1))
	for g: Array in groupes:
		var k: int = g[0]
		var n: int = g[1].size()
		var l := maxf(170.0, (zone.size.x - 8.0 * groupes.size()) * float(n) / float(gens.size()))
		var c := _couleur_fin(app, k)
		var b := rangee_libre(p, Rect2(x, zone.position.y + 10, l, zone.size.y - 10), "RefonteFrise_%d" % k, func():
			app.management_ui.staff_refonte_fin = -1 if choisi == k else k
			app._render())
		var fond := D.rect(b, Rect2(0, 0, l, zone.size.y - 10), Color(c, .30 if choisi == k else .16), 12)
		fond.name = "Fond"
		D.text(b, 16, 40, G.n(n), 34, c, 800, 80)
		D.text(b, 16 + Kit.largeur(G.n(n), 34) + 8, 38, "membre%s" % ("s" if n > 1 else ""), 16, Charte.IVOIRE_2, 600, l - 100)
		D.text(b, 16, 70, (G.season_label(k) if k != 9999 else "—").to_upper(), 16, Charte.IVOIRE, 700, l - 24)
		x += l + 8

static func _remplir_c(app: Control, l: VBoxContainer, lw: float) -> void:
	var m := _par_id(app)
	var propre := _propre(app)
	var filtre := int(app.management_ui.get("staff_refonte_fin", -1))
	var ordre := {}
	for i in SERVICES.size(): ordre[SERVICES[i][0]] = i
	for g: Array in _groupes_fin(app, _filtres(app, _gens(app, _onglet(app)))):
		var k: int = g[0]
		if filtre >= 0 and filtre != k: continue
		var groupe: Array = g[1]
		groupe.sort_custom(func(a: Dictionary, b: Dictionary): return int(ordre[_service(a, m)]) < int(ordre[_service(b, m)]))
		var c := _couleur_fin(app, k)
		var h := rangee(l, lw, 50, "RefonteFin_%d" % k, Callable())
		h.disabled = true
		D.rect(h, Rect2(0, 12, 6, 26), c, 3)
		var icone := C.icon("hourglass" if k <= _saison(app) else "calendar", 24, c)
		h.add_child(icone)
		D.place(icone, Rect2(20, 13, 24, 24))
		var t := Kit.titre(h, 56, 35, _titre_fin(app, k).to_upper(), 22, 700)
		t.add_theme_color_override("font_color", c)
		var total := 0
		for q: Dictionary in groupe:
			var v: Variant = _salaire(app, q)
			if v is int or v is float: total += int(v)
		D.text(h, 1330, 35, G.salary_amount(total), 18, Charte.IVOIRE_2, 700, 260, HORIZONTAL_ALIGNMENT_RIGHT)
		for q: Dictionary in groupe: _ligne_c(app, l, q, lw, m, propre)

static func _ligne_c(app: Control, l: VBoxContainer, p: Dictionary, lw: float, m: Dictionary, propre: bool) -> void:
	var s := _meta(_service(p, m))
	var row := rangee(l, lw, 52, "RefonteRow_" + str(p.get("id", "")).validate_node_name(), func(): _fenetre(app, p, s, propre))
	var rond := D.rect(row, Rect2(20, 7, 38, 38), Color(s[3], .20), 19)
	rond.tooltip_text = str(s[1])
	rond.mouse_filter = Control.MOUSE_FILTER_PASS
	var icone := C.icon(str(s[2]), 22, s[3])
	rond.add_child(icone)
	D.place(icone, Rect2(8, 8, 22, 22))
	portrait(row, Rect2(72, 5, 40, 42), p)
	var nom := StaffTable.lien(str(p.get("name", "")), func(): _ouvrir_fiche(app, p), "StaffOpenName_" + str(p.get("id", "")).validate_node_name(), 20, Charte.IVOIRE)
	nom.add_theme_font_override("font", Kit.texte_gras())
	nom.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nom.clip_text = true
	row.add_child(nom)
	D.place(nom, Rect2(124, 8, 316, 36))
	D.text(row, 450, 34, _role(p), 18, Charte.IVOIRE_2, 500, 548, HORIZONTAL_ALIGNMENT_LEFT, true)
	niveau(row, 1025, 26, p.get("level"))
	D.text(row, 1100, 35, _chiffre(p.get("age")), 21, Charte.IVOIRE_2, 600, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	var v: Variant = _salaire(app, p)
	D.text(row, 1330, 35, G.salary_amount(v) if v != null else "—", 22, Charte.IVOIRE, 700, 240, HORIZONTAL_ALIGNMENT_RIGHT)
	if _remunere(app, p): pastille_paie(row, 1360, 11)

static func _colonne_c(app: Control, p: Panel) -> void:
	var l := DROITE_C
	var career := _career(app)
	var membres := _gens(app, 0)
	var emploi := _emploi(app)
	var diag := _diagnostic(app)
	var travail := func(): app._navigate("Travail du club")
	# Tuiles 2 × n : chiffres du staff, puis diagnostic.
	var tuiles: Array = []
	if emploi.get("enabled", false):
		tuiles.append([G.salary_amount(emploi.get("currentWeeklyTotal", emploi.get("weeklyWages", 0))), "Budget " + G.salary_period(true), ORANGE, func(): Pages.ouvrir(app, "engagements"), true])
	tuiles.append([G.n(career.get("candidates", []).size()), "Candidats", TURQUOISE, func(): _vers_onglet(app, 1), false])
	var mentorat: Dictionary = app.model.get("clubLife", {}).get("staffMentoring", {})
	if mentorat.get("available", false): tuiles.append([G.n(mentorat.get("assignments", []).size()), "Duos de mentorat", VIOLET, func(): Pages.ouvrir(app, "mentorat"), false])
	if not diag.is_empty():
		tuiles.append([_chiffre(diag.get("mean")), "Condition", Charte.CONDITION, travail, false])
		tuiles.append([_chiffre(diag.get("morale")), "Moral", Charte.MORAL, travail, false])
		var f: Variant = diag.get("fatigue")
		tuiles.append([_chiffre(f), "Sous 65", ROUGE if (f is int or f is float) and float(f) > 0 else Charte.IVOIRE, travail, false])
		var t2: Variant = diag.get("tired")
		if t2 is int or t2 is float: tuiles.append([_chiffre(t2), "Sous 85", ORANGE if float(t2) > 0 else Charte.IVOIRE, travail, false])
	var y := 24.0 + chiffres(p, 24, 24, l - 48, tuiles, 2) + 4
	D.line(p, Vector2(20, y), Vector2(l - 20, y), Charte.FILET)
	Kit.titre(p, 24, y + 46, "DÉLÉGATIONS", 24, l - 48)
	y += 64
	for e: Array in _delegations(app):
		var cle := str(e[0])
		var actif: bool = e[3]
		var r := rangee_libre(p, Rect2(12, y, l - 24, 52), "Delegate" + cle.capitalize(), func(): app._command("set_delegation", {"key": cle, "enabled": not actif}))
		r.disabled = _bloque(app)
		D.text(r, 12, 33, str(e[1]), 18, Charte.IVOIRE, 600, 300)
		Pastilles.poser_a_droite(r, Pastilles.pastille(str(e[2]) if actif else "Toi", VIOLET if actif else BLEU, "people" if actif else "lock", "", 16), l - 36, 11)
		y += 56
	var hb := BAS - HAUT
	if _onglet(app) != 1: pilule(p, 24, hb - 128, 46, "Recruter un membre", TURQUOISE, func(): _vers_onglet(app, 1), "StaffRecruitOpen", "people", 18)
	var s := pilule(p, 24, hb - 70, 44, "Demander une sélection", Charte.IVOIRE_2, func(): app._command("auto_lineup"), "StaffAutoLineup", "people", 17)
	s.disabled = not app._live().is_empty() or app.model.get("meta", {}).get("phase") == "ended"
	pilule(p, l - 24, hb - 70, 44, "Recrutement", Charte.IVOIRE_2, func(): app._navigate("Recrutement"), "StaffRecruitment", "search", 17, false, true)

## Petite fenêtre visuelle d'un membre : visage, chiffres colorés, actions en un clic, fiche complète.
static func _fenetre(app: Control, p: Dictionary, s: Array, propre: bool) -> void:
	var page := app.find_child("ImmersiveClub", true, false) as Control
	if page == null: return
	var fond := FenetreVisuelle.ouvrir(page, "RefonteFenetre", str(p.get("name", "")).to_upper(), str(s[2]), 1040, 400)
	portrait(fond, Rect2(32, 92, 140, 160), p)
	Pastilles.poser(fond, Pastilles.pastille(str(s[1]), s[3], str(s[2]), "", 17), 200, 96)
	D.text(fond, 200, 168, _role(p), 20, Charte.IVOIRE, 600, 800, HORIZONTAL_ALIGNMENT_LEFT, true)
	_tuiles_membre(app, fond, p, 200, 190, 808)
	var x := 32.0
	for a: Array in actions(app, p, propre):
		var b := pilule(fond, x, 300, 50, str(a[0]), a[1], a[3], str(a[4]), str(a[2]), 19, str(a[4]) in ["RefonteRenew", "RefonteHire"])
		b.disabled = not bool(a[5])
		x += _largeur(b) + 12
	pilule(fond, 1008, 300, 50, "Fiche complète", Charte.IVOIRE_2, func():
		FenetreVisuelle.fermer(page, "RefonteFenetre")
		_ouvrir_fiche(app, p), "RefonteFicheComplete", "folder", 18, false, true)
	var e := StaffTable._employment_person(app, str(p.get("id", "")))
	if e.get("employed", false) and e.get("severance") != null:
		D.text(fond, 32, 384, "Indemnité de rupture", 16, Charte.IVOIRE_3, 600, 300)
		D.text(fond, 32 + 230, 384, G.n(e.severance) + " €", 18, ROUGE, 800, 300)

## Tuiles d'un membre : niveau, âge, fin de contrat, salaire (période des réglages), paies restantes.
static func _tuiles_membre(app: Control, parent: Control, p: Dictionary, x0: float, y: float, largeur: float, taille: int = 30) -> void:
	var e := StaffTable._employment_person(app, str(p.get("id", "")))
	var v: Variant = _salaire(app, p)
	var fin := _fin_saison(app, p)
	var tuiles: Array = [[_chiffre(p.get("level")), "Niveau", Charte.couleur_attribut(p.get("level"))], [_chiffre(p.get("age")), "Âge", Charte.IVOIRE], [G.season_label(p.contractEnd) if p.get("contractEnd") != null else "—", "Fin de saison" if fin else "Fin de contrat", ORANGE if fin else TURQUOISE], [G.salary_amount(v) if v != null else "—", "Salaire " + G.salary_period(true), BLEU if e.get("employed", false) else Charte.IVOIRE]]
	if e.get("employed", false): tuiles.append([G.n(e.get("remainingPayments", 0)), "Paies restantes", VERT])
	var x := x0
	for i in tuiles.size():
		var t: Array = tuiles[i]
		var tuile := Pastilles.tuile(str(t[0]), str(t[1]), t[2], Charte.PANNEAU_2, taille, "RefonteMembreTuile%d" % i)
		x += Pastilles.poser(parent, tuile, x, y) + 12
		if x > x0 + largeur: tuile.visible = false

# --- Fiche d'un membre (A, B) : identité, chiffres, actions, parcours --------------------------------------------------

static func _fiche(app: Control, corps: Control, p: Dictionary) -> void:
	var hp := BAS - HAUT
	var f := _panneau(corps, Rect2(0, HAUT, W, hp), "StaffProfile")
	f.set_meta("staff_id", str(p.get("id", "")))
	pilule(f, 24, 20, 44, "← Staff", Charte.IVOIRE_2, func():
		_lecture(app).navigation_id = ""
		app._render(false), "StaffProfileDirectory", "", 17)
	var m := _par_id(app)
	var s := _meta(_service(p, m))
	portrait(f, Rect2(40, 90, 180, 206), p)
	var nom := D.text(f, 260, 150, str(p.get("name", "")).to_upper(), 54, Charte.IVOIRE, 800, 1400)
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	nom.name = "StaffProfileName"
	var x := 260.0
	x += Pastilles.poser(f, Pastilles.pastille(str(s[1]), s[3], str(s[2]), "", 18, "RefonteFicheService"), x, 176) + 14
	D.text(f, x, 200, _role(p), 20, Charte.IVOIRE_2, 600, 1200, HORIZONTAL_ALIGNMENT_LEFT, true)
	var equipe := ""
	var propre := false
	for t: Dictionary in _equipes(app):
		if t.get("members", []).any(func(q: Dictionary): return str(q.get("id", "")) == str(p.id)):
			equipe = str(t.get("name", ""))
			propre = int(t.id) == int(app.model.club.id)
	if not equipe.is_empty(): D.text(f, 260, 248, equipe, 18, Charte.IVOIRE_3, 600, 900)
	_tuiles_membre(app, f, p, 40, 330, W - 80, 40)
	# Actions : rangée de pilules, Prolonger en aplat.
	var ax := 40.0
	for a: Array in actions(app, p, propre and _career(app).get("active", false)):
		var b := pilule(f, ax, 460, 56, str(a[0]), a[1], a[3], str(a[4]), str(a[2]), 21, str(a[4]) in ["RefonteRenew", "RefonteHire"])
		b.disabled = not bool(a[5])
		ax += _largeur(b) + 14
	var e := StaffTable._employment_person(app, str(p.id))
	if e.get("employed", false) and e.get("severance") != null:
		D.text(f, ax + 10, 494, "Indemnité de rupture", 16, Charte.IVOIRE_3, 600, 220)
		D.text(f, ax + 230, 494, G.n(e.severance) + " €", 19, ROUGE, 800, 200)
	# Son service : les collègues (visage, niveau, nom), chacun ouvre sa fiche.
	var y := 580.0
	D.line(f, Vector2(24, y), Vector2(W - 24, y), Charte.FILET)
	var titre_s := Kit.titre(f, 40, y + 50, ("SON SERVICE · " + str(s[1])).to_upper(), 24, 1000)
	titre_s.add_theme_color_override("font_color", s[3])
	var collegues: Array = []
	for t: Dictionary in _equipes(app):
		if t.get("members", []).any(func(q: Dictionary): return str(q.get("id", "")) == str(p.id)):
			collegues = t.get("members", []).filter(func(q: Dictionary): return str(q.get("id", "")) != str(p.id) and _service(q, m) == s[0])
	var cx := 40.0
	for q: Dictionary in collegues.slice(0, 10):
		var carte := rangee_libre(f, Rect2(cx, y + 74, 204, 200), "RefonteCollegue_" + str(q.get("id", "")).validate_node_name(), func(): _ouvrir_fiche(app, q))
		portrait(carte, Rect2(62, 8, 80, 90), q)
		niveau(carte, 102, 118, q.get("level"), 46, 28)
		D.text(carte, 102, 158, Kit.casse(str(q.get("name", "")), true), 15, Charte.IVOIRE, 700, 200, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(carte, 102, 182, G.season_label(q.contractEnd) if q.get("contractEnd") != null else "—", 14, ORANGE if _fin_saison(app, q) else Charte.IVOIRE_3, 600, 200, HORIZONTAL_ALIGNMENT_CENTER)
		cx += 212
	if collegues.is_empty(): D.text(f, 40, y + 110, "—", 18, Charte.IVOIRE_3, 500)
	# Parcours.
	var events: Array = _career(app).get("history", []).filter(func(ev: Dictionary): return str(ev.get("id", "")) == str(p.id))
	y += 300
	D.line(f, Vector2(24, y), Vector2(W - 24, y), Charte.FILET)
	Kit.titre(f, 40, y + 50, "PARCOURS", 24, 600)
	y += 70
	var labels := {"reference-already-retired": "Retraite", "player-conversion": "Reconversion dans le staff", "retirement": "Retraite", "voluntary-retirement": "Départ à la retraite", "contract-ended": "Fin de contrat", "ai-renewal": "Prolongation", "ai-hire": "Arrivée au club", "hire": "Arrivée au club", "renew": "Prolongation", "release": "Départ du club"}
	if p.get("sourcePlayerId") != null:
		Pastilles.poser(f, Pastilles.pastille("Ancien joueur", BLEU, "ball", "", 17), 40, y)
		y += 50
	if events.is_empty(): D.text(f, 40, y + 26, "—", 18, Charte.IVOIRE_3, 500)
	for ev: Dictionary in events:
		D.text(f, 40, y + 26, "Saison " + G.season_label(ev.get("season", "—")), 18, Charte.IVOIRE_2, 600, 300)
		D.text(f, 360, y + 26, str(labels.get(ev.get("kind", ""), "Évolution du parcours")), 18, Charte.IVOIRE, 600, 800)
		y += 40
