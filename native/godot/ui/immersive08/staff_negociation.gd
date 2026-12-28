extends RefCounted
## Contrat du staff « fil de discussion » (maquette B choisie par Léo le 07/12/2026) : bandeau du candidat, fil des
## échanges (sa demande, ton offre, sa contre-offre avec trois réponses en un clic, puis ta contre-proposition), à droite le
## coût, l'avis du staff et les autres candidats. Sous la densité 0,75 (1280) la colonne de droite passe sous le fil.
## Moteur : native/engine/staff-negociation.cjs (`clubLife.staffNegociation`). Un clic envoie, aucune confirmation, aucune
## phrase d'aide, jamais sa limite. Embauche et prolongation.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Reglage = preload("res://ui/immersive08/reglage_montant.gd")
const Salary = preload("res://ui/salary_display.gd")
const Notation = preload("res://ui/notation_staff.gd")
const G = preload("res://ui/game_skin.gd")

const TOP := 132.0
const L := 2248.0
const H := 1112.0
const DROITE := 642.0
const CLAUSES := ["formation", "maintien", "relegation"]
const MOT_CLAUSE := {"formation": "Formation ▲", "maintien": "Prime de maintien", "relegation": "Libre si relégation"}
const COURT_CLAUSE := {"formation": "Formation", "maintien": "Maintien", "relegation": "Relégation"}
const MOT_TEMPERAMENT := {"exigeant": "Exigeant", "pose": "Posé", "ambitieux": "Ambitieux", "loyal": "Fidèle"}
const COULEUR_TEMPERAMENT := {"exigeant": Pieces.ORANGE, "pose": Pieces.TURQUOISE, "ambitieux": Pieces.BLEU, "loyal": Pieces.VERT}
const MOT_PRIORITE := {"salaire": "Tient au salaire", "duree": "Tient à la durée", "prime": "Tient à la prime"}
const MOT_ACCORD := {"proche": "Proche", "moyen": "Ouvert", "loin": "Loin"}
const COULEUR_ACCORD := {"proche": Pieces.VERT, "moyen": Pieces.ORANGE, "loin": Pieces.ROUGE}
const MOT_AVIS := {"bon_choix": "Bon choix", "bon_prix": "Bon prix", "moins_bon": "Moins bon", "trop_cher": "Trop cher", "sans_avis": "Sans avis"}
const COULEUR_AVIS := {"bon_choix": Pieces.VERT, "bon_prix": Pieces.VERT, "moins_bon": Pieces.ORANGE, "trop_cher": Pieces.ORANGE, "sans_avis": Charte.IVOIRE_3}
const MOT_CONSEILLER := {"adjoint": "Coordinateur", "medecin": "Médecin", "intendance": "Intendance"}

static func vue(app: Control) -> Dictionary:
	var v: Variant = app.model.get("clubLife", {}).get("staffNegociation")
	return v if v is Dictionary else {}

## Vrai quand ce membre se négocie : carrière Monde en saison, profil négociable ou discussion de la saison.
## `management_ui.staff_devis_simple` garde l'ancien devis (suite qui éprouve son transport).
static func disponible(app: Control, staff_id: String) -> bool:
	if app.management_ui.get("staff_devis_simple", false): return false
	var v := vue(app)
	if not v.get("available", false): return false
	return v.get("dossiers", {}).has(staff_id) or v.get("membres", {}).get(staff_id, {}).has("demande")

static func build(app: Control, canvas: Control, staff_id: String) -> void:
	var v := vue(app)
	var StaffView: Variant = load("res://ui/staff_view.gd")
	var person: Dictionary = StaffView.person_by_id(app.model, staff_id)
	var fiche: Dictionary = v.get("membres", {}).get(staff_id, {})
	var dossier: Dictionary = v.get("dossiers", {}).get(staff_id, {})
	var page := Control.new()
	page.name = "StaffNego"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	D.place(page, Rect2(0, TOP, L, H))
	if person.is_empty():
		Kit.lien(page, Rect2(0, 20, 0, 44), "← Staff", func(): _pages().fermer(app), "ClubRetour", 22)
		return
	var dense := C.dense()
	var statut := str(dossier.get("statut", "ouvert"))
	var fil: Array = dossier.get("fil", [])
	if fil.is_empty() and fiche.has("demande"):
		fil = [(fiche.demande as Dictionary).merged({"qui": "lui", "type": "demande"})]
	var brouillon := _brouillon(app, staff_id, fiche, fil) if statut == "ouvert" and fiche.has("demande") else {}
	_bandeau(app, page, person, fiche, dossier, v, statut)
	# Affaire close sans avis à donner : le panneau disparaît, les candidats prennent sa place.
	var avec_avis: bool = not (fiche.get("avis", []) as Array).is_empty()
	if dense:
		_fil(app, page, Rect2(0, 126, L, 694), person, fiche, fil, statut, dossier, brouillon, true)
		_cout(app, page, Rect2(0, 830, 760, 282), person, fiche, fil, statut, brouillon, true)
		if avec_avis: _avis(app, page, Rect2(772, 830, 600, 282), fiche, true)
		var debut := 1384.0 if avec_avis else 772.0
		_autres(app, page, Rect2(debut, 830, L - debut, 282), person, true)
	else:
		var gauche := L - DROITE - 18.0
		_fil(app, page, Rect2(0, 148, gauche, H - 148), person, fiche, fil, statut, dossier, brouillon, false)
		var x := gauche + 18.0
		_cout(app, page, Rect2(x, 148, DROITE, 268), person, fiche, fil, statut, brouillon, false)
		if avec_avis: _avis(app, page, Rect2(x, 430, DROITE, 232), fiche, false)
		var haut := 676.0 if avec_avis else 430.0
		_autres(app, page, Rect2(x, haut, DROITE, H - haut), person, false)

static func _pages() -> Variant:
	return load("res://ui/immersive08/club_pages.gd")

## Ta réplique en préparation : le milieu entre ta dernière offre et sa dernière demande (à l'ouverture : le salaire de
## référence). Refaite à chaque nouvelle ligne du fil.
static func _brouillon(app: Control, staff_id: String, fiche: Dictionary, fil: Array) -> Dictionary:
	var tous: Dictionary = app.management_ui.get("staff_nego", {})
	var cle := "%s|%d|%s" % [staff_id, fil.size(), JSON.stringify(vue(app).get("context", {}))]
	var b: Dictionary = tous.get(staff_id, {})
	if str(b.get("cle", "")) != cle:
		var lui := _dernier(fil, "lui")
		var toi := _dernier(fil, "offre")
		b = _milieu(fiche, lui, toi) if not toi.is_empty() else {"salaire": _borner(int(fiche.bareme), fiche.bornes.salaire), "saisons": int(lui.saisons), "prime": 0, "clauses": (lui.clauses as Array).duplicate()}
		b["cle"] = cle
		tous[staff_id] = b
		app.management_ui["staff_nego"] = tous
	return b

static func _borner(v: int, bornes: Dictionary) -> int:
	return clampi(v, int(bornes.min), int(bornes.max))

static func _milieu(fiche: Dictionary, lui: Dictionary, toi: Dictionary) -> Dictionary:
	var salaire := int(toi.get("salaire", fiche.bareme))
	var prime := int(toi.get("prime", 0))
	return {"salaire": _borner(roundi((salaire + int(lui.salaire)) / 20.0) * 10, fiche.bornes.salaire),
		"prime": _borner(roundi((prime + int(lui.prime)) / 200.0) * 100, fiche.bornes.prime),
		"saisons": int(lui.saisons), "clauses": (lui.clauses as Array).duplicate()}

static func _dernier(fil: Array, quoi: String) -> Dictionary:
	for i in range(fil.size() - 1, -1, -1):
		var e: Dictionary = fil[i]
		if (quoi == "lui" and str(e.qui) == "lui" and str(e.type) != "rupture") or str(e.type) == quoi: return e
	return {}

## Montants d'une signature : paies, coût d'entrée, engagement et trésorerie, calculés comme le moteur.
static func compte(v: Dictionary, fiche: Dictionary, o: Dictionary) -> Dictionary:
	var paies := maxi(1, int(v.get("paiesParSaison", 29)))
	var total := int(v.get("paiesRestantes", paies)) + (int(o.saisons) - 1) * paies
	var par_paie := roundi(float(o.salaire) * 52.0 / paies)
	var couts: Dictionary = v.get("couts", {})
	var formation := int(couts.get("formation", 4)) * int(o.salaire) if "formation" in o.clauses else 0
	var entree := int(o.prime) + formation
	var apres := int(v.get("tresorerie", 0)) - entree
	var reserve := int(v.get("reserve", 50000))
	var provision := reserve + int(fiche.get("provisionAutres", 0)) + par_paie * mini(8, total)
	# Prolongation sans surcoût : jamais de réserve demandée (comme le moteur).
	var constant: bool = bool(fiche.get("renew", false)) and int(o.salaire) <= int(fiche.get("actuel", 0)) and int(o.prime) == 0 and (o.clauses as Array).is_empty()
	return {"constant": constant, "possible": constant or (apres >= reserve and apres >= provision), "engagement": entree + par_paie * total, "formation": formation, "maintien": int(couts.get("maintien", 6)) * int(o.salaire) if "maintien" in o.clauses else 0,
		"reserve_ok": apres >= reserve, "paies_ok": apres >= provision}

## Un double clic ne vaut qu'une décision : rien tant que la précédente attend le moteur, ni dans la demi-seconde qui suit
## (le second clic tomberait sur le bouton redessiné à la même place).
static func _libre(app: Control) -> bool:
	if app.waiting and (str(app.last_command).begins_with("staff_nego_") or str(app.queued_action.get("command", "")).begins_with("staff_nego_")): return false
	var maintenant := Time.get_ticks_msec()
	if maintenant - int(app.get_meta("staff_nego_clic", -10000)) < 500: return false
	app.set_meta("staff_nego_clic", maintenant)
	return true

static func _envoyer(app: Control, v: Dictionary, staff_id: String, o: Dictionary) -> void:
	if not _libre(app): return
	app._command("staff_nego_offre", {"confirmed": true, "context": (v.context as Dictionary).duplicate(true), "staffId": staff_id,
		"salaire": int(o.salaire), "saisons": int(o.saisons), "prime": int(o.prime), "clauses": (o.clauses as Array).duplicate()})

static func _portrait(parent: Control, zone: Rect2, person: Dictionary, paresseux: bool = true) -> void:
	var apparence := person.duplicate(true)
	apparence.portraitRole = "staff"
	var photo: Control = G.portrait_lazy(0, C.px(zone.size.x), apparence) if paresseux else G.portrait(0, C.px(zone.size.x), apparence)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(photo)
	D.place(photo, zone)

static func _niveau(parent: Control, x: float, y: float, niveau: Variant, cote: float = 40.0) -> void:
	var note: Dictionary = load("res://ui/conversation_fiche.gd").lettre_staff(niveau)
	var i := int(note.bas)
	if i < 0: return
	var couleur := Color(str(Notation.COULEURS[i]))
	var puce := D.rect(parent, Rect2(x, y, cote + 6, cote), couleur, Charte.RAYON_PETIT)
	puce.name = "StaffNegoNiveau"
	D.text(puce, (cote + 6) / 2.0, cote / 2.0 + 10, str(Notation.LETTRES[i]), 28, Color("10181a") if couleur.get_luminance() > .32 else Charte.IVOIRE, 800, cote, HORIZONTAL_ALIGNMENT_CENTER)

static func _panneau(page: Control, zone: Rect2, titre: String, id: String) -> Panel:
	var p := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	p.name = id
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	if not titre.is_empty(): Kit.titre(p, 24, 40, titre, 28, zone.size.x - 200)
	return p

static func _bandeau(app: Control, page: Control, person: Dictionary, fiche: Dictionary, dossier: Dictionary, v: Dictionary, statut: String) -> void:
	var dense := C.dense()
	var h := 116.0 if dense else 136.0
	var p := _panneau(page, Rect2(0, 0, L, h), "", "StaffNegoBandeau")
	var cote := h - 28.0
	_portrait(p, Rect2(24, 14, cote, cote), person, false)
	var x := 40.0 + cote
	var renew: bool = bool(fiche.get("renew", dossier.get("renew", false)))
	var role := str(person.get("roleLabel", person.get("role", "Staff")))
	var etat := "contrat · fin " + G.season_label(person.contractEnd) if renew and person.get("contractEnd") != null else ("libre" if person.get("clubId") == null else "")
	T.legende(p, x, 34, role + ("" if etat.is_empty() else " · " + etat), 760).add_theme_color_override("font_color", Charte.OR)
	var nom := D.text(p, x, 80 if not dense else 74, str(person.get("name", "")), 44, Charte.IVOIRE, 800, 520)
	nom.name = "StaffNegoNom"
	var details: Array[String] = []
	if person.has("age"): details.append("%s ans" % G.n(person.age))
	var ancien := _ancien_club(app, str(person.get("id", "")))
	if not ancien.is_empty(): details.append("ex-" + ancien)
	T.texte(p, x, 108 if not dense else 102, " · ".join(details), Charte.IVOIRE_2, 19, 520)
	var cx := x + 540.0
	var cy := h / 2.0 - 20.0
	_niveau(p, cx, cy, person.get("level"))
	cx += 60.0
	var temperament := str(fiche.get("temperament", ""))
	if not temperament.is_empty(): cx += T.pastille(p, cx, cy + 3, str(MOT_TEMPERAMENT.get(temperament, temperament)), COULEUR_TEMPERAMENT.get(temperament, Charte.IVOIRE), "", "StaffNegoTemperament") + 10.0
	var priorite := str(fiche.get("priorite", ""))
	if not priorite.is_empty(): T.pastille(p, cx, cy + 3, str(MOT_PRIORITE.get(priorite, priorite)), Charte.IVOIRE_2, "", "StaffNegoPriorite")
	# Droite : retour, fiche, discussion ; puis tour, accord, autres clubs.
	var droite := L - 22.0
	Kit.lien(p, Rect2(droite - 150, h / 2.0 - 24, 150, 48), "Fiche →", func(): app.navigation_controller.open_entity({"kind": "staff", "id": str(person.id)}), "StaffNegoFiche", 22, true)
	droite -= 170.0
	var Panneau: Variant = load("res://ui/conversation_panneau.gd")
	var discussion: Dictionary = Panneau.discussion_staff(app.model, person)
	if not discussion.is_empty():
		droite -= 170.0
		Kit.bouton_ivoire(p, Rect2(droite, h / 2.0 - 26, 160, 52), "Discuter", func(): Panneau.parler_staff(app, str(discussion.staffId), str(discussion.sujet), str(discussion.get("role", ""))), "StaffNegoDiscuter")
		droite -= 20.0
	droite -= 160.0
	Kit.bouton_ivoire(p, Rect2(droite, h / 2.0 - 26, 150, 52), "← Staff", func(): _pages().fermer(app), "ClubRetour")
	var maximum := int(v.get("offresMax", 4))
	var offres := int(dossier.get("offres", 0))
	var rivaux := int(fiche.get("rivaux", 0))
	var colonnes: Array = []
	if fiche.has("rivaux") and statut != "accord": colonnes.append(["%d" % rivaux, "autre club" if rivaux < 2 else "autres clubs", Pieces.ROUGE if rivaux > 0 else Charte.IVOIRE_3, "StaffNegoRivaux"])
	var accord := str(dossier.get("accord", ""))
	if statut == "accord": colonnes.append(["Signé", "accord", Pieces.VERT, "StaffNegoAccord"])
	elif statut == "rompu": colonnes.append(["Rompu", "accord", Pieces.ROUGE, "StaffNegoAccord"])
	elif not accord.is_empty(): colonnes.append([str(MOT_ACCORD[accord]), "accord", COULEUR_ACCORD[accord], "StaffNegoAccord"])
	if statut == "ouvert": colonnes.append(["Tour %d" % mini(offres + 1, maximum), "sur %d au plus" % maximum, Charte.OR, "StaffNegoTour"])
	var cx2 := droite - 30.0
	for colonne: Array in colonnes:
		var largeur := maxf(Kit.largeur(str(colonne[0]), 40), Kit.largeur(str(colonne[1]), 18)) + 36.0
		cx2 -= largeur
		var valeur := T.chiffre(p, cx2, h / 2.0 + 6, str(colonne[0]), colonne[2], 40, largeur)
		valeur.name = str(colonne[3])
		T.legende(p, cx2, h / 2.0 + 36, str(colonne[1]), largeur)

## Dernier club quitté pendant la carrière (histoire du staff), sinon vide.
static func _ancien_club(app: Control, staff_id: String) -> String:
	var career: Dictionary = app.model.get("clubLife", {}).get("staffCareer", {})
	var historique: Array = career.get("history", [])
	for i in range(historique.size() - 1, -1, -1):
		var e: Dictionary = historique[i]
		if str(e.get("id", "")) != staff_id or str(e.get("kind", "")) not in ["contract-ended", "release"] or e.get("clubId") == null: continue
		return _club(app, int(e.clubId))
	return ""

static func _club(app: Control, id: int) -> String:
	for team: Dictionary in app.model.get("clubLife", {}).get("staffCareer", {}).get("teams", []):
		if int(team.get("id", -1)) == id: return str(team.get("name", ""))
	return ""

static func _termes(o: Dictionary) -> Array:
	var cases: Array = [["salaire " + G.salary_period(true), Salary.exact_amount(int(o.salaire))],
		["durée", "%d saison%s" % [int(o.saisons), "s" if int(o.saisons) > 1 else ""]], ["prime", T.argent(int(o.prime))]]
	var clauses: Array = o.get("clauses", [])
	if not clauses.is_empty():
		var mots: Array[String] = []
		for c: String in CLAUSES:
			if c in clauses: mots.append(str(COURT_CLAUSE[c]))
		cases.append(["clauses", " · ".join(mots)])
	return cases

## Cases « salaire, durée, prime, clauses » posées en ligne ; renvoie le bord droit.
static func _cases(parent: Control, x: float, y: float, o: Dictionary, h: float, maximum: float) -> float:
	for case_: Array in _termes(o):
		var largeur := clampf(maxf(Kit.largeur(str(case_[1]), 30), Kit.largeur(str(case_[0]), 18)) + 34.0, 150.0, maximum - x)
		var fond := D.rect(parent, Rect2(x, y, largeur, h), Charte.PANNEAU, Charte.RAYON_CARTE)
		T.legende(fond, 14, 22 if h >= 64 else 19, str(case_[0]), largeur - 20)
		T.chiffre(fond, 14, h - 10, str(case_[1]), Charte.IVOIRE, 30 if h >= 64 else 24, largeur - 20)
		x += largeur + 12.0
	return x

static func _resume(o: Dictionary) -> String:
	var mots: Array[String] = []
	for case_: Array in _termes(o):
		mots.append(("prime " + str(case_[1])) if str(case_[0]) == "prime" else str(case_[1]))
	return "  ·  ".join(mots)

static func _etiquette(e: Dictionary) -> Array:
	match str(e.type):
		"demande": return ["Demande", Charte.IVOIRE_2]
		"offre": return ["Offre", Charte.OR]
		"contre": return ["Contre-offre", Pieces.ORANGE]
		"accord": return ["Accord", Pieces.VERT]
	return ["Rupture", Pieces.ROUGE]

static func _fil(app: Control, page: Control, zone: Rect2, person: Dictionary, fiche: Dictionary, fil: Array, statut: String, dossier: Dictionary, brouillon: Dictionary, dense: bool) -> void:
	var p := _panneau(page, zone, "La négociation", "StaffNegoFil")
	var largeur := zone.size.x - 44.0
	var y := 56.0
	var courte := str(person.get("name", ""))
	var profil_h := 0.0 if dense else 108.0
	var anciennes := fil.size() - 1
	var editeur := not brouillon.is_empty()
	var h_active := 0.0
	if not fil.is_empty(): h_active = (150.0 if dense else 212.0) if editeur else (132.0 if dense else 150.0)
	var h_editeur := (196.0 if dense else 236.0) if editeur else 0.0
	var place := zone.size.y - y - h_active - h_editeur - profil_h - 20.0
	# Peu d'échanges : grandes cartes comme la maquette ; sinon une ligne par échange.
	var grandes := not dense and anciennes > 0 and anciennes * 112.0 <= place
	var pas := 112.0 if grandes else minf(46.0, place / maxf(1.0, anciennes))
	for i in anciennes:
		var e: Dictionary = fil[i]
		var lui := str(e.qui) == "lui"
		var carte := D.rect(p, Rect2(24, y, largeur, pas - 8), Charte.PANNEAU_2 if lui else Charte.PANNEAU_3, Charte.RAYON_CARTE)
		carte.name = "StaffNegoLigne%d" % i
		var etiquette := _etiquette(e)
		var base := 30.0 if grandes else (pas - 8) / 2.0 + 8
		var qui := D.text(carte, 16, base, courte if lui else "Toi", 22, Charte.IVOIRE, 700, 250)
		var large_nom := minf(250.0, Kit.largeur(qui.text, 22) + 14.0)
		T.legende(carte, 16 + large_nom, base, str(etiquette[0]), 170).add_theme_color_override("font_color", etiquette[1])
		if grandes: _cases(carte, 16, 40, e, 60, largeur - 10)
		else: T.texte(carte, 450, base, _resume(e), Charte.IVOIRE, 20, largeur - 466)
		y += pas
	if fil.is_empty(): return
	var dernier: Dictionary = fil.back()
	_carte_active(app, p, Rect2(22, y, largeur, h_active), person, fiche, fil, dernier, statut, dossier, dense)
	y += h_active + 10.0
	if editeur: _replique(app, p, Rect2(22, y, largeur, h_editeur - 10), person, fiche, brouillon, dense)
	if not dense: _reperes(app, p, Rect2(22, zone.size.y - profil_h, largeur, profil_h), person, fiche)

static func _carte_active(app: Control, p: Control, zone: Rect2, person: Dictionary, fiche: Dictionary, fil: Array, e: Dictionary, statut: String, dossier: Dictionary, dense: bool) -> void:
	var etiquette := _etiquette(e)
	var lui := str(e.qui) == "lui"
	var carte := D.rect(p, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE, Color(etiquette[1], .6))
	carte.name = "StaffNegoActive"
	_portrait(carte, Rect2(16, 10, 34, 34), person)
	var qui := D.text(carte, 60, 36, str(person.get("name", "")) if lui else "Toi", 24, Charte.IVOIRE, 700, 420)
	var x := 74.0 + minf(420.0, Kit.largeur(qui.text, 24))
	x += T.pastille(carte, x, 10, str(etiquette[0]), etiquette[1], "", "StaffNegoEtat") + 10.0
	var rival: Variant = dossier.get("rival")
	if statut == "rompu" and rival != null: x += T.pastille(carte, x, 10, "Parti · " + _club(app, int(rival)), Pieces.ROUGE, "", "StaffNegoParti") + 10.0
	if str(e.type) == "rupture": T.legende(carte, x + 6, 32, "sa dernière demande", 320)
	var valeurs: Dictionary = e
	if str(e.type) == "rupture": valeurs = _dernier(fil, "lui")
	var fin_cases := _cases(carte, 16, 54, valeurs, 70 if not dense else 76, zone.size.x - 10)
	if statut != "ouvert" or not fiche.has("demande"): return
	var v := vue(app)
	var staff_id := str(person.id)
	var toi := _dernier(fil, "offre")
	var milieu := _milieu(fiche, e, toi)
	var abordable: Dictionary = compte(v, fiche, e)
	var accepter_ok: bool = abordable.possible
	var couper: Dictionary = compte(v, fiche, milieu)
	var couper_ok: bool = couper.possible
	var rompre := func():
		if _libre(app): app._command("staff_nego_rompre", {"confirmed": true, "context": (v.context as Dictionary).duplicate(true), "staffId": staff_id})
	var choix: Array = [
		["✓ Accepter", _court(e), Pieces.VERT, "StaffNegoAccept", func(): _envoyer(app, v, staff_id, e), accepter_ok],
		["⇄ Couper la poire en deux", "≈ " + _court(milieu), Charte.IVOIRE, "StaffNegoSplit", func(): _envoyer(app, v, staff_id, milieu), couper_ok],
		["× Rompre", "peut signer ailleurs" if int(fiche.get("rivaux", 0)) > 0 and not bool(fiche.get("renew", false)) else ("il reste au club jusqu’au terme" if fiche.get("renew", false) else "il reste libre"), Pieces.ROUGE, "StaffNegoBreak", rompre, true]]
	# Sa demande est hors de portée : la reconduction au coût actuel prend la place du milieu.
	if fiche.get("reconduction", false):
		var inchange := {"salaire": int(fiche.actuel), "saisons": int(fiche.saisonsMin), "prime": 0, "clauses": []}
		choix[1] = ["↻ Reconduire", _court(inchange), Charte.IVOIRE, "StaffNegoRenew", func(): _envoyer(app, v, staff_id, inchange), true]
	# 1280 : les trois réponses à droite des montants ; au-delà, sous eux.
	var bx := fin_cases + 12.0 if dense else 16.0
	var by := 54.0 if dense else 134.0
	var bh := 76.0 if dense else 68.0
	var bl := (zone.size.x - 16.0 - bx - 24.0) / 3.0
	for c: Array in choix:
		var bouton := D.rect(carte, Rect2(bx, by, bl, bh), Charte.PANNEAU, Charte.RAYON_CARTE, Color(c[2], .55))
		var possible: bool = c[5]
		T.texte(bouton, 16, 30, str(c[0]), c[2] if possible else Charte.IVOIRE_3, 22, bl - 28, HORIZONTAL_ALIGNMENT_LEFT, 700)
		T.texte(bouton, 16, bh - 12, str(c[1]) if possible else "Trésorerie insuffisante", Charte.IVOIRE_2 if possible else Pieces.ROUGE, 18, bl - 28)
		var zone_clic := Pieces.rendre_cliquable(bouton, Vector2(bl, bh), c[4], str(c[3]), str(c[0]).substr(2), "", Charte.RAYON_CARTE)
		zone_clic.disabled = not possible
		bx += bl + 12.0

static func _court(o: Dictionary) -> String:
	return "%s · %d saison%s · %s" % [Salary.exact_amount(int(o.salaire)), int(o.saisons), "s" if int(o.saisons) > 1 else "", T.argent(int(o.prime))]

## Bascule en pilule : choisie = aplat crème.
static func _choix(parent: Control, zone: Rect2, mot: String, choisi: bool, id: String, action: Callable) -> void:
	var fond := D.rect(parent, zone, Charte.IVOIRE if choisi else Charte.PANNEAU, Charte.RAYON_PILULE, Color.TRANSPARENT if choisi else Charte.FILET)
	T.texte(fond, zone.size.x / 2.0, zone.size.y / 2.0 + 7, mot, Charte.PANNEAU if choisi else Charte.IVOIRE, 19, zone.size.x - 14, HORIZONTAL_ALIGNMENT_CENTER, 700)
	var bouton := Pieces.rendre_cliquable(fond, zone.size, action, id, mot, "", Charte.RAYON_PILULE)
	bouton.set_meta("choisi", choisi)

static func _replique(app: Control, p: Control, zone: Rect2, person: Dictionary, fiche: Dictionary, b: Dictionary, dense: bool) -> void:
	var carte := D.rect(p, zone, Charte.PANNEAU_3, Charte.RAYON_CARTE)
	carte.name = "StaffNegoReplique"
	var qui := D.text(carte, 16, 30, "Toi", 24, Charte.IVOIRE, 700, 80)
	T.legende(carte, 66, 30, "ta proposition", 300).add_theme_color_override("font_color", Charte.OR)
	var v := vue(app)
	var h_montant := 62.0 if dense else 68.0
	var largeur := 430.0
	T.legende(carte, 16, 56, "salaire " + G.salary_period(true), largeur)
	Reglage.poser(app, carte, Rect2(16, 64, largeur, h_montant), "StaffNego_salaire", b, "salaire", fiche.bornes.salaire, Charte.OR, func(x: int) -> String: return Salary.exact_amount(x), false, 1, {}, Salary.period)
	T.legende(carte, 462, 56, "prime de signature", largeur - 60)
	Reglage.poser(app, carte, Rect2(462, 64, largeur - 60, h_montant), "StaffNego_prime", b, "prime", fiche.bornes.prime, Charte.OR, func(x: int) -> String: return T.argent(x), false, 1)
	var x := 462.0 + largeur - 60 + 24.0
	T.legende(carte, x, 56, "durée", 300)
	for n in range(int(fiche.saisonsMin), int(fiche.saisonsMax) + 1):
		var saisons := n
		_choix(carte, Rect2(x, 64 + (h_montant - 52) / 2.0, 150, 52), "%d saison%s" % [n, "s" if n > 1 else ""], int(b.saisons) == n, "StaffNegoYears%d" % n, func():
			b.saisons = saisons
			app._render.call_deferred())
		x += 160.0
	var y := 64.0 + h_montant + (8.0 if dense else 22.0)
	var cx := 16.0
	var couts: Dictionary = v.get("couts", {})
	for cle: String in CLAUSES:
		var clause := cle
		var choisi: bool = cle in b.clauses
		var mot := ("✓ " if choisi else "+ ") + str(MOT_CLAUSE[cle])
		if couts.has(cle): mot += " · " + T.argent(int(couts[cle]) * int(b.salaire))
		var l := Kit.largeur(mot, 19) * 1.08 + 44.0
		_choix(carte, Rect2(cx, y, l, 52), mot, choisi, "StaffNegoClause_" + cle, func():
			if clause in b.clauses: b.clauses.erase(clause)
			else: b.clauses.append(clause)
			app._render.call_deferred())
		cx += l + 12.0
	var etat := compte(v, fiche, b)
	var possible: bool = etat.possible
	var envoyer := Kit.bouton_ivoire(carte, Rect2(zone.size.x - 236, y, 220, 52), "Envoyer →", func(): _envoyer(app, v, str(person.id), b), "StaffNegoSend")
	envoyer.disabled = not possible
	for etat_style in ["normal", "hover", "pressed"]:
		var style := C.box(Charte.OR if etat_style == "normal" else Charte.OR.lightened(.12), Color.TRANSPARENT, Charte.RAYON_PILULE, 4)
		envoyer.add_theme_stylebox_override(etat_style, Charte.sans_ombre(style))
	for couleur in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: envoyer.add_theme_color_override(couleur, Charte.PANNEAU)
	if not possible: T.pastille(carte, zone.size.x - 480, y + 9, "Trésorerie", Pieces.ROUGE, "glyphe:×", "StaffNegoRefus")

## Repères réels du membre : référence salariale, meilleur au même métier chez nous, contrat actuel.
static func _reperes(app: Control, p: Control, zone: Rect2, person: Dictionary, fiche: Dictionary) -> void:
	var bloc := Control.new()
	bloc.name = "StaffNegoReperes"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(bloc)
	D.place(bloc, zone)
	D.line(bloc, Vector2(0, 4), Vector2(zone.size.x, 4), Charte.FILET)
	var meilleur: Dictionary = {}
	for team: Dictionary in app.model.get("clubLife", {}).get("staffCareer", {}).get("teams", []):
		if int(team.get("id", -1)) != int(app.model.club.id): continue
		for m: Dictionary in team.get("members", []):
			if str(m.get("role", "")) == str(person.get("role", "")) and str(m.id) != str(person.id) and float(m.get("level", 0)) > float(meilleur.get("level", 0)): meilleur = m
	var pas := zone.size.x / 4.0
	T.legende(bloc, 0, 36, "son niveau", pas - 20)
	_niveau(bloc, 0, 48, person.get("level"), 36)
	T.legende(bloc, pas, 36, "meilleur chez nous", pas - 20)
	if meilleur.is_empty(): T.chiffre(bloc, pas, 78, "Personne", Charte.IVOIRE_2, 28, pas - 20)
	else:
		_niveau(bloc, pas, 48, meilleur.get("level"), 36)
		T.texte(bloc, pas + 56, 74, str(meilleur.get("name", "")), Charte.IVOIRE, 20, pas - 76)
	if fiche.has("bareme"):
		T.legende(bloc, pas * 2, 36, "salaire de référence", pas - 20)
		T.chiffre(bloc, pas * 2, 78, Salary.exact_amount(int(fiche.bareme)), Charte.IVOIRE, 30, pas - 20)
	if fiche.get("renew", false) and person.get("contractEnd") != null:
		T.legende(bloc, pas * 3, 36, "payé aujourd’hui · fin " + G.season_label(person.contractEnd), pas - 10)
		T.chiffre(bloc, pas * 3, 78, Salary.exact_amount(int(fiche.actuel)), Charte.IVOIRE, 30, pas - 20)

static func _cout(app: Control, page: Control, zone: Rect2, person: Dictionary, fiche: Dictionary, fil: Array, statut: String, brouillon: Dictionary, dense: bool) -> void:
	var p := _panneau(page, zone, "Ce que ça coûte", "StaffNegoCout")
	var l := zone.size.x - 44.0
	var o: Dictionary = brouillon
	var mot := "ton offre"
	if o.is_empty():
		if statut != "accord":
			# Rien ne change : le budget staff courant seul.
			var courant: Dictionary = app.model.get("clubLife", {}).get("staffEmployment", {})
			T.legende(p, 24, 80, "budget staff " + G.salary_period(true), 240)
			var inchange := T.chiffre(p, zone.size.x - 24, 84, Salary.amount(int(courant.get("displayWeeklyTotal", 0))), Charte.IVOIRE, 34, l - 240, HORIZONTAL_ALIGNMENT_RIGHT)
			inchange.name = "StaffNegoBudget"
			return
		o = fil.back()
		mot = "signé"
	T.legende(p, zone.size.x - 24, 38, mot, 180, HORIZONTAL_ALIGNMENT_RIGHT)
	var v := vue(app)
	var etat := compte(v, fiche, o)
	T.legende(p, 24, 80, "engagement", 220)
	var total := T.chiffre(p, zone.size.x - 24, 84, T.argent(etat.engagement), Charte.IVOIRE, 34, l - 220, HORIZONTAL_ALIGNMENT_RIGHT)
	total.name = "StaffNegoEngagement"
	var emploi: Dictionary = app.model.get("clubLife", {}).get("staffEmployment", {})
	var avant := int(emploi.get("displayWeeklyTotal", 0))
	var sien := 0
	for membre: Dictionary in emploi.get("own", []):
		if str(membre.id) == str(person.id): sien = int(membre.get("displayPaidSalary", 0)) if membre.get("employed", false) else int(membre.get("displaySalary", 0))
	# Signé : le total courant contient déjà le contrat.
	var apres := avant
	if statut == "accord": avant = apres - int(o.salaire)
	else: apres = avant - sien + int(o.salaire)
	T.legende(p, 22, 124, "budget staff " + G.salary_period(true), 240)
	var budget := T.chiffre(p, zone.size.x - 24, 128, ("%s → %s" % [Salary.amount(avant), Salary.amount(apres)]) if statut != "accord" else Salary.amount(apres), Pieces.ORANGE if apres > avant else Charte.IVOIRE, 30, l - 240, HORIZONTAL_ALIGNMENT_RIGHT)
	budget.name = "StaffNegoBudget"
	var maximum := maxf(1.0, float(maxi(avant, apres)))
	D.rect(p, Rect2(24, 142, l, 8), Charte.PANNEAU_3, 4)
	D.rect(p, Rect2(24, 142, l * minf(avant, apres) / maximum, 8), Pieces.TURQUOISE, 4)
	if apres > avant: D.rect(p, Rect2(22 + l * avant / maximum, 142, l * (apres - avant) / maximum, 8), Pieces.ORANGE, 4)
	var x := 22.0
	var y := 166.0
	if statut != "accord" and etat.constant:
		x += T.pastille(p, x, y, "Sans surcoût", Pieces.VERT, "glyphe:✓", "StaffNegoSansSurcout") + 8.0
	elif statut != "accord":
		x += T.pastille(p, x, y, "Réserve", Pieces.VERT if etat.reserve_ok else Pieces.ROUGE, "glyphe:✓" if etat.reserve_ok else "glyphe:×", "StaffNegoReserve") + 8.0
		x += T.pastille(p, x, y, "8 paies", Pieces.VERT if etat.paies_ok else Pieces.ROUGE, "glyphe:✓" if etat.paies_ok else "glyphe:×", "StaffNegoPaies") + 8.0
	if int(etat.maintien) > 0:
		if x > 22.0 and x + 300.0 > zone.size.x:
			x = 22.0
			y += 44.0
		T.pastille(p, x, y, "Maintien +" + T.argent(etat.maintien), Pieces.ORANGE, "", "StaffNegoMaintien")

static func _avis(app: Control, page: Control, zone: Rect2, fiche: Dictionary, dense: bool) -> void:
	var p := _panneau(page, zone, "Le staff en pense", "StaffNegoAvis")
	var avis: Array = fiche.get("avis", [])
	var conseillers: Array = vue(app).get("conseillers", [])
	var StaffView: Variant = load("res://ui/staff_view.gd")
	var pas := 70.0 if dense else 56.0
	for i in mini(avis.size(), conseillers.size()):
		var membre: Dictionary = StaffView.person_by_id(app.model, str(conseillers[i].staffId))
		var y := 58.0 + i * pas
		D.line(p, Vector2(24, y), Vector2(zone.size.x - 24, y), Charte.FILET)
		_portrait(p, Rect2(24, y + 8, 40, 40), membre)
		D.text(p, 74, y + 28, str(MOT_CONSEILLER.get(str(conseillers[i].cle), "")), 21, Charte.IVOIRE, 700, 200)
		T.texte(p, 74, y + 50, str(membre.get("name", "")), Charte.IVOIRE_3, 16, zone.size.x - 280)
		var code := str(avis[i])
		var mot := str(MOT_AVIS.get(code, code))
		var largeur := Pieces.largeur_pastille(mot, "")
		T.pastille(p, zone.size.x - 22 - largeur, y + 11, mot, COULEUR_AVIS.get(code, Charte.IVOIRE_3), "", "StaffNegoAvis%d" % i)

static func _autres(app: Control, page: Control, zone: Rect2, person: Dictionary, dense: bool) -> void:
	var p := _panneau(page, zone, "Autres candidats", "StaffNegoAutres")
	var v := vue(app)
	var membres: Dictionary = v.get("membres", {})
	var dossiers: Dictionary = v.get("dossiers", {})
	var liste: Array = app.model.get("clubLife", {}).get("staffCareer", {}).get("candidates", []).filter(func(c: Dictionary):
		return str(c.id) != str(person.id) and str(c.get("role", "")) == str(person.get("role", "")) and membres.get(str(c.id), {}).has("demande") and str(dossiers.get(str(c.id), {}).get("statut", "ouvert")) == "ouvert")
	liste.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.get("level", 0)) > float(b.get("level", 0)) if a.get("level") != b.get("level") else str(a.id) < str(b.id))
	T.legende(p, zone.size.x - 22 - 60, 38, "%d" % liste.size(), 60)
	var pas := 50.0 if dense else 62.0
	var nombre := mini(liste.size(), mini(5, int((zone.size.y - 52.0 - (48.0 if not dense else 4.0)) / pas)))
	var StaffView: Variant = load("res://ui/staff_view.gd")
	for i in nombre:
		var c: Dictionary = liste[i]
		var y := 52.0 + i * pas
		D.line(p, Vector2(24, y), Vector2(zone.size.x - 24, y), Charte.FILET)
		_portrait(p, Rect2(24, y + 6, pas - 12, pas - 12), c)
		var lien: Button = StaffView.name_link(app, c, 20)
		p.add_child(lien)
		D.place(lien, Rect2(30 + pas, y + 4, zone.size.x - pas - 380, pas - 8))
		var x := zone.size.x - 342.0
		_niveau(p, x, y + (pas - 36) / 2.0, c.get("level"), 36)
		T.texte(p, x + 54, y + pas / 2.0 + 7, "≈ " + Salary.amount(roundi(float(membres[str(c.id)].bareme) / 50.0) * 50), Charte.IVOIRE_2, 19, 130)
		var autre := str(c.id)
		var large_nego := maxf(140.0, Kit.largeur("Négocier →", 20) + 14.0)
		Kit.lien(p, Rect2(zone.size.x - 22 - large_nego, y + 4, large_nego, pas - 8), "Négocier →", func(): _pages().ouvrir(app, "contrat", {"staff_id": autre, "renew": false}), "StaffNegoOther_" + autre.validate_node_name(), 20, true)
	if not dense:
		Kit.lien(p, Rect2(zone.size.x - 22 - 260, zone.size.y - 48, 260, 40), "Tous les candidats →", func():
			var lecture: Dictionary = app.StaffViews.reading(app)
			lecture.navigation_id = ""
			lecture.tab = 1
			lecture.page = 0
			lecture.search = ""
			lecture.scroll = 0
			app.management_ui[load("res://ui/immersive08/staff_services.gd").CLE_VUE] = "tous"
			_pages().fermer(app), "StaffNegoTous", 19, true)
