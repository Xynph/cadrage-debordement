extends RefCounted
## Club › Organigramme : lecture des données du moteur (aucun état propre, aucun calcul sur les joueurs du monde).
## Staff et services : clubLife.staffServices (staff-services.cjs) ; contrats et paie : clubLife.staffCareer et
## staffEmployment ; direction : club-directions.cjs. Niveaux : toujours une LETTRE ou des crans, jamais le chiffre.
const Charte = preload("res://ui/charte.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const StaffServices = preload("res://ui/immersive08/staff_services.gd")
const ClubSheet = preload("res://ui/immersive08/club_sheet_canvas.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Visages = preload("res://ui/visages.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")

## Services : clé, titre, couleur franche, icône (ordre autour du centre).
const SERVICES := [
	["direction", "Direction", Color("a88bd6"), "shield"],
	["coaching", "Entraîneurs", Color("5b9bd5"), "tactic"],
	["fitness", "Préparation", Color("7fbf7a"), "train"],
	["medical", "Médical", Color("d9634f"), "heart"],
	["club", "Recrutement", Color("e0a04a"), "search"],
]
const RECRUTEMENT := "Responsable du recrutement"
const RESPONSABLES := ["director", "assistant", "fitnessLead", "doctor", "scout"]
const MOTS := ["Faible", "Moyen", "Correct", "Bon", "Excellent"]
const SOINS := ["doctor", "physio", "rehab"]
const ZONES := {"forwards": "Avants", "backs": "Arrières", "defence": "Défense"}
## Mot sous le visage, par poste tenu puis par métier.
const COURTS := {"director": "Dir. sportif", "assistant": "Coordinateur", "forwards": "Avants", "backs": "Arrières", "defence": "Défense",
	"fitnessLead": "Responsable", "conditioning": "Préparateur", "rehab": "Réathlé.", "doctor": "Médecin", "physio": "Kiné",
	"scout": "Recruteur", "analyst": "Analyste", "formation": "Formation", "teamManager": "Team man.", "equipment": "Intendant"}
const COURTS_METIER := {"coach": "Entraîneur", "assistant": "Coordinateur", "medical": "Paraméd.", "fitness": "Prépa",
	"scout": "Recrut.", "analyst": "Analyste", "formation": "Formation", "support": "Encadr."}

static func service(id: String) -> Array:
	for s: Array in SERVICES:
		if s[0] == id: return s
	return SERVICES[4]

static func rang_service(id: String) -> int:
	for i in SERVICES.size():
		if SERVICES[i][0] == id: return i
	return SERVICES.size()

## Direction du club (président, directeur sportif) : la même que la fiche du club et les courriers (moteur
## club-directions.cjs), lue dans la projection Staff par service, déjà là au premier affichage. Aucune lecture
## demandée au moteur : sa réponse reconstruirait la page et fermerait une fenêtre ouverte.
static func direction(app: Control) -> Dictionary:
	var projete: Variant = StaffServices.projection(app).get("direction", {})
	if not projete is Dictionary: projete = {}
	var fiche := ClubSheet.cached(app, int(app.model.club.id))
	var nom := func(cle: String) -> String:
		var v: Variant = projete.get(cle)
		if v == null or str(v).strip_edges().is_empty(): v = fiche.get(cle)
		return str(v).strip_edges() if v != null else ""
	var coach: Variant = projete.get("coach")
	return {"president": nom.call("president"), "director": nom.call("director"), "coach": str(coach) if coach is String else "",
		"table": fiche.get("table") if fiche.get("table") is Dictionary else {}}

static func billetterie_id(app: Control) -> String:
	var fans: Variant = U.strategy(app.model).get("fans", {})
	var t: Variant = fans.get("ticketing", {}) if fans is Dictionary else {}
	var par: Variant = t.get("estimatedBy") if t is Dictionary else null
	if par is Dictionary and par.get("person") is Dictionary: return str(par.person.get("id", ""))
	return ""

static func service_du_role(role: String) -> String:
	match role:
		"coach", "assistant": return "coaching"
		"fitness": return "fitness"
		"medical": return "medical"
	return "club"

## Identifiant du dirigeant en poste (un successeur a le sien), pour son visage.
static func _dirigeant_id(cle: String, app: Control) -> String:
	return str(Visages.dirigeant(cle).get("id", "%s-%d" % [cle, int(app.model.club.id)]))

static func president(app: Control) -> Dictionary:
	var nom: String = direction(app).president
	return {"p": {"id": _dirigeant_id("pres", app), "name": nom if not nom.is_empty() else "Président", "age": 61},
		"cle": "president", "service": "direction", "role": "Président", "rang": 0, "tags": [], "direction": true}

## Membres de l'organigramme (président compris, en tête de la Direction) : {p, cle, service, role, rang, tags}.
static func membres(app: Control) -> Array:
	var out: Array = [president(app)]
	var directeur: String = direction(app).director
	if not directeur.is_empty():
		out.append({"p": {"id": _dirigeant_id("ds", app), "name": directeur, "age": 52}, "cle": "director", "service": "direction", "role": "Directeur sportif", "rang": 1, "tags": [], "direction": true})
	var billet := billetterie_id(app)
	var vus := {}
	var ajouter := func(p: Dictionary, cle: String, sid: String, role: String, tags: Array) -> void:
		var id := str(p.get("id", ""))
		if id.is_empty() or vus.has(id): return
		vus[id] = true
		# Un seul directeur sportif, celui de la direction du club : le membre du staff qui en portait le titre est affiché
		# « Responsable du recrutement » par le moteur (projection seulement) et rangé au Recrutement sur la carte.
		if str(p.get("roleLabel", "")) == RECRUTEMENT and cle != "scout":
			cle = ""
			sid = "club"
			role = RECRUTEMENT
		var rang := 2 if cle in RESPONSABLES and out.any(func(e: Dictionary): return e.cle == cle) else (1 if cle in RESPONSABLES else 2)
		var t := tags.duplicate()
		if id == billet:
			t.append("billetterie")
			rang = 1
		out.append({"p": p, "cle": cle, "service": sid, "role": role, "rang": rang, "tags": t})
	if not StaffServices.projection(app).is_empty():
		var par := StaffServices.repartition(app)
		for s: Dictionary in StaffServices.projection(app).get("services", []):
			for f: Dictionary in s.get("fonctions", []):
				for p: Dictionary in par.get(str(f.cle), []): ajouter.call(p, str(f.cle), str(s.id), str(StaffServices.FONCTIONS.get(str(f.cle), p.get("roleLabel", ""))).get_slice(" · ", 0), [])
			for p: Dictionary in par.get("enplus:" + str(s.id), []): ajouter.call(p, "", str(s.id), str(p.get("roleLabel", "")), ["enplus"])
			for p: Dictionary in par.get("surnombre:" + str(s.id), []): ajouter.call(p, "", str(s.id), str(p.get("roleLabel", "")), ["surnombre"])
	for p: Dictionary in StaffServices.membres(app):
		ajouter.call(p, "", service_du_role(str(p.get("role", ""))), str(p.get("roleLabel", "")), [])
	# Tri stable : service, puis responsables en tête, puis l'ordre des postes du moteur.
	for i in out.size(): out[i]["ordre"] = i
	out.sort_custom(func(a: Dictionary, b: Dictionary):
		if a.service != b.service: return rang_service(a.service) < rang_service(b.service)
		if a.rang != b.rang: return int(a.rang) < int(b.rang)
		return int(a.ordre) < int(b.ordre))
	return out

static func court(e: Dictionary) -> String:
	if str(e.cle) == "president": return "Président"
	if str(e.role) == RECRUTEMENT: return "Recrutement"
	if COURTS.has(str(e.cle)): return COURTS[str(e.cle)]
	return COURTS_METIER.get(str(e.p.get("role", "")), "Staff")

## « Graham Penrose » → « G. Penrose » ; un nom d'un seul mot reste entier.
static func nom_court(nom: String) -> String:
	var mots := Kit.casse(nom, true).split(" ", false)
	if mots.size() < 2: return Kit.casse(nom, true)
	return "%s. %s" % [mots[0].substr(0, 1), " ".join(mots.slice(1))]

## Services du moteur par identifiant ({} sur une carrière sans Staff par service).
static func services_moteur(app: Control) -> Dictionary:
	var out := {}
	for s: Dictionary in StaffServices.projection(app).get("services", []): out[str(s.id)] = s
	return out

## Postes libres d'un service : [{cle, libelle}] (postes du minimum sans titulaire, puis postes en plus visés non tenus).
static func postes_libres(s: Dictionary) -> Array:
	var out: Array = []
	for f: Dictionary in s.get("fonctions", []):
		var cle := str(f.cle)
		for i in maxi(0, int(f.get("minimum", 1)) - f.get("ids", []).size()):
			out.append({"cle": cle, "libelle": str(StaffServices.FONCTIONS.get(cle, cle)).get_slice(" · ", 0)})
	for i in maxi(0, int(s.get("cible", 0)) - s.get("enPlus", []).size()):
		out.append({"cle": "", "libelle": "En plus"})
	return out

## Estimation du staff (crans 1-5) : jamais le niveau exact.
static func crans(niveau: Variant) -> int:
	if not (niveau is int or niveau is float): return 0
	return clampi(roundi((float(niveau) - 35.0) / 10.0), 1, 5)

static func experience(p: Dictionary) -> int:
	var age := int(p.get("age", 0))
	if age <= 0: return 0
	return 1 if age <= 32 else 2 if age <= 38 else 3 if age <= 45 else 4 if age <= 54 else 5

## Salaire affiché d'un membre (contrat signé, sinon la paie ordinaire du club), "" si le moteur n'en donne pas.
static func salaire(app: Control, id: String) -> String:
	var e: Dictionary = load("res://ui/staff_career_view.gd")._employment_person(app, id)
	if e.get("employed", false): return G.salary(e.get("displayPaidSalary", e.get("paidSalary", 0)))
	if e.has("salary") and e.get("clubId") != null: return G.salary(e.get("displaySalary", e.salary))
	return ""

## Paie hebdomadaire du staff du club, "" si le moteur ne la projette pas.
static func masse(app: Control) -> String:
	var d: Dictionary = app.model.get("clubLife", {}).get("staffEmployment", {})
	var v: Variant = d.get("displayWeeklyTotal", d.get("currentWeeklyTotal"))
	return G.salary(v) if v is int or v is float else ""

## Ce qui est en cours pour ce membre : [[texte, couleur, icône, action facultative]].
static func recents(app: Control, e: Dictionary) -> Array:
	var out: Array = []
	var p: Dictionary = e.p
	var cle := str(e.cle)
	var saison := int(app.model.get("meta", {}).get("season", 0))
	if p.get("entrySeason") != null and int(p.entrySeason) >= saison: out.append(["Recrue", Pastilles.TURQUOISE, "star"])
	if cle in SOINS:
		var blesses: int = app.model.get("squad", []).filter(func(j: Variant): return j is Dictionary and float(j.get("injury", 0)) > 0).size()
		out.append(["%d en soins" % blesses, Pastilles.ROUGE if blesses > 0 else Pastilles.VERT, "heart", func(): app._navigate("Effectif")])
	if ZONES.has(cle): out.append([ZONES[cle], Pastilles.BLEU, "tactic", func(): app._navigate("Tactique")])
	var delegation: Dictionary = app.model.get("decisions", {}).get("delegation", {})
	if cle == "assistant": out.append(["Compo des 23" if bool(delegation.get("lineup", false)) else "Compo : toi", Pastilles.VIOLET if bool(delegation.get("lineup", false)) else Pastilles.BLEU, "people", func(): app._navigate("Staff")])
	if cle in ["fitnessLead", "conditioning"]: out.append(["Charge confiée" if bool(delegation.get("training", false)) else "Charge : toi", Pastilles.VIOLET if bool(delegation.get("training", false)) else Pastilles.BLEU, "train", func(): app._navigate("Entraînement")])
	if cle == "scout":
		var rapports: int = app.model.get("decisions", {}).get("recruitment", {}).get("reports", []).size()
		out.append(["%d rapports" % rapports, Pastilles.ORANGE, "search", func(): app._navigate("Recrutement")])
	if "billetterie" in e.tags: out.append(["Billetterie", Pastilles.ORANGE, "money", func(): app._navigate("Stratégie")])
	if "enplus" in e.tags: out.append(["En plus", Pastilles.VIOLET, "check", func(): app._navigate("Staff")])
	if "surnombre" in e.tags: out.append(["Sans poste · aucun bonus", Charte.IVOIRE_2, "people", func(): app._navigate("Staff")])
	return out
