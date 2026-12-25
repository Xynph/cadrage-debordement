extends RefCounted
## Read-only planning: confirmed call-ups and announced windows remain distinct.
const C = preload("res://ui/immersive08/components.gd")
const P = preload("res://ui/immersive08/projection.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")
const Charte = preload("res://ui/charte.gd")

static func data(model: Dictionary) -> Dictionary:
	return model.get("international", {}).get("availability", {})

## Fenêtres internationales annoncées, les fenêtres qui se touchent réunies en une seule (31/10 → 22/11 puis 23/11 → 29/11 =
## 31/10 → 29/11) : la seule liste lue par le Calendrier et par Sélections, pour que la fin d'une fenêtre soit la même partout.
static func fenetres(dispo: Dictionary) -> Array:
	var agenda: GDScript = load("res://ui/immersive08/calendar_agenda.gd")
	var triees: Array = []
	for brute: Variant in dispo.get("windows", []) if dispo.get("windows") is Array else []:
		if brute is Dictionary and agenda.valid_date(brute.get("from")) and agenda.valid_date(brute.get("through")): triees.append(brute)
	triees.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.from) < str(b.from))
	var fenetres: Array = []
	for w: Dictionary in triees:
		var debut := str(w.from)
		var fin := str(w.through)
		if not fenetres.is_empty() and debut <= agenda.shift(str(fenetres[-1].fin), 1):
			if fin > str(fenetres[-1].fin): fenetres[-1].fin = fin
		else: fenetres.append({"debut": debut, "fin": fin, "nom": str(w.get("competitionName", ""))})
	return fenetres

## Première fenêtre qui commence après `aujourd_hui` ({} sinon).
static func prochaine_fenetre(dispo: Dictionary, aujourd_hui: String) -> Dictionary:
	for f: Dictionary in fenetres(dispo):
		if str(f.debut) > aujourd_hui: return f
	return {}

static func _date(value: Variant) -> String:
	return P.fixture_date({"date":value}) if value is String and not value.is_empty() else "—"

static func open(app: Control) -> void:
	# Une fiche nationale restée ouverte ne doit pas masquer la page demandée.
	if app.management_ui.get("international") is Dictionary: app.management_ui.international.navigation_id = ""
	load("res://ui/selections_visuel.gd").filtrer_nation(app, "")
	app.management_ui.international_section = "availability"
	app._navigate("Sélections")

static func _player(app: Control, id: String) -> void:
	app.selected_player = id
	app._navigate("Effectif")

## Bandeau du Calendrier : tuile « N en sélection », pastille de retour (ou « 0 absent »), bouton vers les disponibilités.
## Aucune phrase : le chiffre, un mot et une date suffisent (règle « phrases à retirer » du 21/11/2026).
static func calendar_summary(app: Control) -> Control:
	var state := data(app.model)
	var card := C.card()
	card.name = "InternationalAvailabilitySummary"
	var content := C.content(card)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", C.px(16))
	flow.add_theme_constant_override("v_separation", C.px(8))
	content.add_child(flow)
	var count := int(state.get("absentCount", 0))
	var ouvrir := open.bind(app)
	flow.add_child(PastillesClub.tuile(str(count), "en sélection" if count > 0 else "absent", C.GOLD if count > 0 else Charte.IVOIRE, Charte.PANNEAU_2, 30, "InternationalAvailabilityTile", true, ouvrir))
	if count > 0:
		var retour := _date(state.get("nextReturn"))
		var pastille := PastillesClub.pastille("Retour " + retour, PastillesClub.TURQUOISE, "hourglass", "Convocations confirmées · retour prévu à partir du " + retour, 20, "InternationalAvailabilityDetail", ouvrir)
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		flow.add_child(pastille)
	var action := C.button("Préparer les absences →" if count > 0 else "Fenêtres internationales →", ouvrir)
	action.name = "InternationalAvailabilityOpen"
	flow.add_child(action)
	return card
