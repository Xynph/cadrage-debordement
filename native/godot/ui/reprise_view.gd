extends RefCounted
# Reprise de l'entraînement (reprise.cjs) : date de reprise du club, groupe à la reprise
# (internationaux en congés, jeunes convoqués), conseil de Gabi et bilan de la préparation.
# Lecture du modèle seulement : chaque choix passe par une commande du moteur.
const G = preload("res://ui/carnet_skin.gd")
const Ferme = preload("res://ui/ferme.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Notation = preload("res://ui/notation_staff.gd")
const MONTHS := ["janvier","février","mars","avril","mai","juin","juillet","août","septembre","octobre","novembre","décembre"]
const DAYS := ["lundi","mardi","mercredi","jeudi","vendredi","samedi","dimanche"]

static func day_text(iso: String, weekday: bool = true) -> String:
	var parts := iso.split("-")
	if parts.size() != 3: return iso
	var y := int(parts[0]); var m := int(parts[1]); var d := int(parts[2])
	var unix := Time.get_unix_time_from_datetime_dict({"year":y,"month":m,"day":d,"hour":12,"minute":0,"second":0})
	var dow := int(Time.get_datetime_dict_from_unix_time(unix).weekday) # 0 = dimanche
	var name: String = DAYS[(dow + 6) % 7]
	return ("%s %d %s" % [name, d, MONTHS[m - 1]]) if weekday else ("%d %s" % [d, MONTHS[m - 1]])

static func weeks_text(weeks: float) -> String:
	return ("%.1f" % weeks).replace(".", ",").trim_suffix(",0") + " sem."

static func consequences(effects: Dictionary) -> String:
	var parts: Array[String] = []
	if int(effects.get("fatigue", 0)) > 0: parts.append("joueurs moins reposés (charge ▲)")
	if int(effects.get("lateCondition", 0)) > 0: parts.append("fraîcheur entamée en fin de saison")
	if int(effects.get("conditionGap", 0)) > 0: parts.append("condition en retard aux premiers matchs (▼)")
	if float(effects.get("injuryRisk", 0)) > 0: parts.append("risque de blessure plus élevé en début de saison")
	var auto := int(effects.get("automatismes", 0))
	if auto > 0: parts.append("automatismes en avance (▲)")
	elif auto < 0: parts.append("automatismes en retard au départ (▼), le temps que le groupe soit au complet")
	var morale := int(effects.get("morale", 0))
	if morale > 0: parts.append("effectif frais, bon moral")
	elif morale < 0: parts.append("moral un peu entamé")
	if parts.is_empty(): return "Préparation équilibrée."
	var text := ", ".join(parts)
	return text.substr(0, 1).to_upper() + text.substr(1) + "."

static func relevant(model: Dictionary) -> bool:
	var r: Dictionary = model.get("clubLife", {}).get("reprise", {})
	if not bool(r.get("available", false)): return false
	return r.get("today") != null or bool(r.get("editable", false)) or (r.get("report") is Dictionary and int(model.get("meta", {}).get("week", 99)) <= 6)

## Une décision de la préparation (reprise.cjs, `decisions[]`) : options, conséquences, conseil de Gabi et
## délégation. Chaque choix passe par la commande `reprise_decide`.
static func build_decision(app: Control, panel: Control, decision: Dictionary) -> void:
	var key := str(decision.get("key", ""))
	var editable := bool(decision.get("editable", false))
	var selected := str(decision.get("selected", "")) if decision.get("selected") != null else ""
	var options: Array = decision.get("options", [])
	var state := ""
	if bool(decision.get("pending", false)) and decision.get("due") != null: state = "À DÉCIDER AVANT LE %s" % day_text(str(decision.due)).to_upper()
	elif not selected.is_empty(): state = "CONFIÉ À GABI" if bool(decision.get("staff", false)) else "ARRÊTÉ"
	var box := G.v(6)
	box.name = "RepriseDecision_" + key
	panel.add_child(box)
	var head := G.label(str(decision.get("title", "")).to_upper() + (" · " + state if not state.is_empty() else ""), 13, G.ALERT if bool(decision.get("pending", false)) else G.GOLD, true)
	head.name = "RepriseDecisionTitle_" + key
	box.add_child(head)
	var row := HFlowContainer.new()
	row.name = "RepriseDecisionOptions_" + key
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	box.add_child(row)
	var chosen_summary := ""
	for option: Dictionary in options:
		var id := str(option.get("id", ""))
		var button := G.button("%s\n%s" % [str(option.get("label", "")).to_upper(), str(option.get("detail", ""))], func():
			if editable: app._command("reprise_decide", {"decision": key, "option": id}))
		button.name = "RepriseDecisionOption_%s_%s" % [key, id]
		button.tooltip_text = str(option.get("summary", ""))
		button.custom_minimum_size = Vector2(250, 62)
		Ferme.si(button, not editable and id != selected, "trop_tard", "", Ferme.ECRAN)
		if id == selected:
			G.selected(button, app.accent)
			chosen_summary = str(option.get("summary", ""))
		row.add_child(button)
	if not chosen_summary.is_empty():
		var line := G.wrap(chosen_summary, 14, G.INK)
		line.name = "RepriseDecisionSummary_" + key
		box.add_child(line)
	if not editable and state.is_empty() and not options.is_empty(): Ferme.etiquette(box, Rect2(), "trop_tard", "RepriseDecisionClosed_" + key)
	var advice: Variant = decision.get("advice")
	if not editable or not (advice is Dictionary): return
	var card := G.card(box, app.accent)
	card.name = "RepriseDecisionGabi_" + key
	var line := G.h(12)
	card.add_child(line)
	var words := G.v(2)
	G.fill(words)
	line.add_child(words)
	var advised := options.filter(func(o): return str(o.get("id", "")) == str(advice.get("option", "")))
	words.add_child(G.label("GABI · CONSEIL", 12, G.GOLD, true))
	words.add_child(G.wrap("« %s »%s" % [str(advice.get("text", "")), (" Conseil : %s." % str(advised[0].get("label", "")).to_lower()) if not advised.is_empty() else ""], 15, G.INK))
	if str(advice.get("option", "")) != selected and not advised.is_empty():
		var follow := G.button("Suivre le conseil", func(): app._command("reprise_decide", {"decision": key, "option": str(advice.option)}))
		follow.name = "RepriseDecisionFollow_" + key
		line.add_child(follow)
	if selected.is_empty():
		var staff := G.button("Confier à Gabi", func(): app._command("reprise_decide", {"decision": key, "option": "staff"}))
		staff.name = "RepriseDecisionStaff_" + key
		line.add_child(staff)

# ------------------------------------------------------------------------------- date de reprise (01/01/2027)
# Dessinée avec les pièces de l'écran (`e` : reprise_ecran.gd), en unités du gabarit : une carte par lundi, le conseil de
# Gabi, le groupe (internationaux attendus, jeunes du centre à choisir), le programme de pré-saison.

const HAUT := 104.0
const LARGE := 2248.0
const ECART := 24.0

## Joueur tel que sa fiche le montre (nom, photo ou visage composé) ; absent des fiches : {} plutôt qu'un visage inventé.
static func personne(app: Control, id: String, source: String) -> Dictionary:
	var fiche: Dictionary = load("res://ui/immersive08/fiche_commune.gd").trouver(app, id, source)
	return fiche.get("joueur", {}) if fiche.get("joueur") is Dictionary else {}

## Effets d'une date, sans chiffre : [flèche, mot, favorable].
static func effets(fx: Dictionary) -> Array:
	var liste: Array = []
	if int(fx.get("fatigue", 0)) > 0: liste.append(["haut", "Fatigue", false])
	if int(fx.get("conditionGap", 0)) > 0: liste.append(["bas", "Condition au départ", false])
	if float(fx.get("injuryRisk", 0)) > 0: liste.append(["haut", "Risque de blessure", false])
	var auto := int(fx.get("automatismes", 0))
	if auto != 0: liste.append(["haut" if auto > 0 else "bas", "Automatismes", auto > 0])
	var moral := int(fx.get("morale", 0))
	if moral != 0: liste.append(["haut" if moral > 0 else "bas", "Moral", moral > 0])
	if int(fx.get("lateCondition", 0)) > 0: liste.append(["bas", "Fraîcheur en fin de saison", false])
	return liste

static func amicaux_text(n: int) -> String:
	return "%d %s" % [n, "amicaux" if n > 1 else "amical"]

static func build(e: Control, parent: Control, hauteur: float) -> void:
	var app: Control = e.app
	var r: Dictionary = app.model.get("clubLife", {}).get("reprise", {})
	if not bool(r.get("available", false)): return
	var panel := _calque(parent, Rect2(0, 0, LARGE, hauteur), "RepriseDecision")
	var club: Dictionary = r.get("club", {})
	var editable := bool(r.get("editable", false))
	var options: Array = r.get("options", []) if editable else []
	var bas := _avancer(e, panel, r, club, hauteur)
	bas = _phases(e, panel, bas)
	var conseil: Dictionary = r.get("advice", {}) if r.get("advice") is Dictionary and not options.is_empty() else {}
	var bande := 94.0 + ECART if not conseil.is_empty() else 0.0
	var h := clampf(bas - HAUT - bande - ECART - 372.0, 360.0, 460.0) if not options.is_empty() else 250.0
	if options.is_empty(): _arretee(e, panel, Rect2(0, HAUT, LARGE, h), r, club)
	else: _lundis(e, panel, Rect2(0, HAUT, LARGE, h), options, str(club.get("date", "")), conseil, bool(club.get("finalShift", false)))
	var y := HAUT + h + ECART
	if not conseil.is_empty():
		var suivi := str(conseil.get("date", "")) == str(club.get("date", ""))
		var suivre := func() -> void:
			var hit := options.filter(func(o): return str(o.get("date", "")) == str(conseil.get("date", "")))
			if not hit.is_empty(): _choisir(app, hit[0])
		e._conseil(panel, y, str(conseil.get("text", "")), Callable() if suivi else suivre, "RepriseGabi", "RepriseFollowAdvice")
		y += bande
	_groupe(e, panel, Rect2(0, y, LARGE, minf(bas - y, 460.0)), r, editable)

static func _calque(parent: Node, zone: Rect2, id: String) -> Control:
	var calque := Control.new()
	calque.name = id
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(calque)
	D.place(calque, zone)
	return calque

## Texte d'une ligne, réduit jusqu'à tenir dans `place`.
static func _mot(parent: Node, x: float, baseline: float, texte: String, taille: int, couleur: Color, place: float, police: Font = null) -> Label:
	var fonte: Font = police if police != null else C.font(700)
	while taille > 14 and fonte.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / C.density + 2.0 > place: taille -= 1
	var label := D.text(parent, x, baseline, texte, taille, couleur, 700, place)
	label.add_theme_font_override("font", fonte)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

static func _choisir(app: Control, option: Dictionary) -> void:
	if not app.waiting: app._command("reprise_choose", {"habitual": true} if bool(option.get("habitual", false)) else {"date": str(option.get("date", ""))})

## Grande date : « 20 » géant, mois et précision à côté.
static func _grande_date(carte: Control, iso: String, precision: String, place: float) -> void:
	var parts := iso.split("-")
	var jour := str(int(parts[2])) if parts.size() == 3 else "—"
	D.text(carte, 24, 148, jour, 88, Charte.IVOIRE, 800, 200).add_theme_font_override("font", Charte.TITRE_FICHE)
	var x := 24.0 + Charte.TITRE_FICHE.get_string_size(jour, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(88)).x / C.density + 16.0
	if parts.size() == 3: _mot(carte, x, 110, MONTHS[int(parts[1]) - 1].to_upper(), 36, Charte.IVOIRE, place - x, Charte.TITRE_EXTRA)
	if not precision.is_empty(): _mot(carte, x, 146, precision, 24, Charte.IVOIRE_2, place - x)

static func _effets(e: Control, carte: Control, zone: Rect2, fx: Dictionary) -> void:
	var liste := effets(fx)
	if liste.is_empty():
		e._icone(carte, zone.position.x, zone.position.y + 18, 26, "check", e.PRET)
		_mot(carte, zone.position.x + 40, zone.position.y + 27, "Préparation équilibrée", 26, Charte.IVOIRE, zone.size.x - 40)
		return
	var pas := minf(44.0, zone.size.y / liste.size())
	for i in liste.size():
		var couleur: Color = e.PRET if liste[i][2] else e.ALERTE
		var cy := zone.position.y + (i + .5) * pas
		e._marque(carte, zone.position.x + 3, cy, 20, liste[i][0], couleur)
		_mot(carte, zone.position.x + 40, cy + 9, liste[i][1], 26, Charte.IVOIRE, zone.size.x - 40)

static func _lundis(e: Control, panel: Control, zone: Rect2, options: Array, choisie: String, conseil: Dictionary, apres_finale: bool) -> void:
	var rangee := _calque(panel, zone, "RepriseOptions")
	var w := (zone.size.x - ECART * (options.size() - 1)) / options.size()
	if options.size() < 4: w = minf(w, 735.0)
	for i in options.size():
		var option: Dictionary = options[i]
		var date := str(option.get("date", ""))
		var retenue := date == choisie
		var carte: Panel = e._tuile(rangee, Rect2(i * (w + ECART), 0, w, zone.size.y), "RepriseDate_" + date, retenue)
		var bouton: Button = e._zone_carte(rangee, Rect2(i * (w + ECART), 0, w, zone.size.y), func() -> void:
			if not retenue: _choisir(e.app, option), "RepriseOption_" + date)
		var n := int(option.get("friendlies", 0))
		bouton.accessibility_name = "%s · %s · %s · %s · %s" % ["Retenue" if retenue else "Choisir", day_text(date), weeks_text(float(option.get("weeks", 0))), amicaux_text(n), consequences(option.get("effects", {}))]
		e._etiquette(carte, 24, 44, day_text(date).get_slice(" ", 0), w * .4)
		var etat: Array = ["Retenue", e.PRET, "check"] if retenue else ["Conseillée", e.AVOIR, "star"] if date == str(conseil.get("date", "")) else []
		if not etat.is_empty(): e._pill(carte, w - 16 - e._largeur_pill(etat[0], etat[2], 20), 38, etat[0], etat[1], etat[2], "RepriseEtat_" + date, 20)
		_grande_date(carte, date, ("Habituelle après finale" if apres_finale else "Date habituelle") if bool(option.get("habitual", false)) else "", w - 16)
		e._icone(carte, 24, 188, 24, "calendar", Charte.IVOIRE_2)
		_mot(carte, 56, 197, weeks_text(float(option.get("weeks", 0))), 26, Charte.IVOIRE, w * .5 - 60)
		e._icone(carte, w * .5, 188, 24, "ball", Charte.IVOIRE_2)
		_mot(carte, w * .5 + 32, 197, amicaux_text(n), 26, Charte.IVOIRE, w * .5 - 44)
		D.rect(carte, Rect2(24, 220, w - 48, 1), Color(Charte.IVOIRE, .14))
		_effets(e, carte, Rect2(24, 236, w - 40, zone.size.y - 252), option.get("effects", {}))

## Date qui ne se choisit plus : la reprise en chiffres, puis le bilan quand la préparation est finie.
static func _arretee(e: Control, panel: Control, zone: Rect2, r: Dictionary, club: Dictionary) -> void:
	var report: Dictionary = r.get("report", {}) if r.get("report") is Dictionary else {}
	var bilan := not report.is_empty()
	var carte: Panel = e._tuile(panel, zone, "RepriseReport" if bilan else "RepriseArretee", false)
	var date := str(report.get("date", "")) if bilan else str(club.get("date", "")) if club.get("date") != null else ""
	e._etiquette(carte, 24, 44, "Bilan de la préparation" if bilan else "Reprise du groupe", 420)
	_grande_date(carte, date, "Gérée par le staff" if bool(report.get("auto", false)) else "", 420)
	var source: Dictionary = report if bilan else club
	var n := int(report.get("friendlies", 0)) if bilan else (club.get("friendlies", []) as Array).size()
	var tuiles: Array = [[weeks_text(float(source.get("weeks", 0) if source.get("weeks") != null else 0)).trim_suffix(" sem."), "semaines"], [str(n), "amicaux" if n > 1 else "amical"]]
	var jeunes: Array = report.get("youth", [])
	var recettes := int(report.get("receipts", 0))
	if bilan:
		tuiles.append([str(jeunes.size()), "jeunes lancés" if jeunes.size() > 1 else "jeune lancé"])
		if recettes != 0: tuiles.append([e.G.euros(absi(recettes)), "de recettes" if recettes > 0 else "de déplacement"])
	var x := 460.0
	for tuile: Array in tuiles:
		var large: float = e.R.largeur(str(tuile[0]), 46, 800) + e.R.largeur(str(tuile[1]).to_upper(), 17) + 56.0
		e.R.tuile(carte, Rect2(x, 56, large, 92), str(tuile[0]), str(tuile[1]), Charte.IVOIRE, "", 46)
		x += large + 16.0
	# Choix de la préparation (amicaux, stage) retenus.
	x = 24.0
	for decision: Dictionary in r.get("decisions", []):
		for option: Dictionary in decision.get("options", []):
			if decision.get("selected") == null or str(option.get("id", "")) != str(decision.selected): continue
			x += e._pill(carte, x, 206, str(option.get("label", "")), e.PRET, "check", "RepriseChoix_" + str(decision.get("key", "")), 22) + 12.0
	var fx: Variant = source.get("effects")
	_effets(e, carte, Rect2(zone.size.x - 500, 32, 476, zone.size.y - 56), fx if fx is Dictionary else {})

# ---- Le groupe ----

static func _groupe(e: Control, panel: Control, zone: Rect2, r: Dictionary, editable: bool) -> void:
	var attendus: Array = r.get("internationals", [])
	var report: Dictionary = r.get("report", {}) if r.get("report") is Dictionary else {}
	var youth: Dictionary = r.get("youth", {})
	var jeunes: Array = report.get("youth", []) if not report.is_empty() else youth.get("candidates", [])
	var gauche := zone.size.x if jeunes.is_empty() else 560.0 if attendus.size() <= 4 else 760.0
	_attendus(e, panel, Rect2(zone.position, Vector2(gauche, zone.size.y)), r.get("group", {}), attendus)
	if jeunes.is_empty(): return
	var carte: Panel = e._tuile(panel, Rect2(gauche + ECART, zone.position.y, zone.size.x - gauche - ECART, zone.size.y), "RepriseJeunes", false)
	var w := zone.size.x - gauche - ECART
	var titre := "Jeunes lancés en amical" if not report.is_empty() else "Jeunes du centre en préparation"
	_mot(carte, 24, 48, titre, 32, Charte.IVOIRE, 620, Charte.TITRE_EXTRA)
	var x := 24.0 + Charte.TITRE_EXTRA.get_string_size(titre, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(32)).x / C.density + 20.0
	var choisis: Array = youth.get("selected", [])
	var maximum := int(youth.get("max", 8))
	if report.is_empty():
		x += e._pill(carte, x, 37, "%d / %d" % [choisis.size(), maximum], e.AVOIR if choisis.size() >= maximum else e.PRET, "people", "RepriseYouthCount", 22) + 12.0
		if bool(youth.get("staff", false)): e._pill(carte, x, 37, "Proposés par le staff", Charte.IVOIRE_2, "", "RepriseYouthStaff", 20)
		if not editable: Ferme.etiquette(carte, Rect2(w - 170, 18, 150, 40), "trop_tard", "RepriseYouthClosed")
	_grille(carte, Rect2(12, 70, w - 24, zone.size.y - 80), jeunes.size(), 4, "RepriseYouth", func(grille: Control, i: int, cellule: Rect2) -> void:
		var rangee: Dictionary = jeunes[i]
		var id := str(rangee.get("id", ""))
		if not report.is_empty():
			_personne(e, grille, cellule, id, rangee, "%d min" % int(rangee.get("minutes", 0)), false, false)
			return
		var choisi := choisis.has(id)
		var complet := choisis.size() >= maximum and not choisi
		if choisi: D.rect(grille, cellule.grow(-3), Color(e.PRET, .16), Charte.RAYON_PETIT)
		var bouton: Button = e._zone_carte(grille, cellule.grow(-3), func() -> void:
			if not editable or complet or e.app.waiting: return
			var suite := choisis.duplicate()
			if choisi: suite.erase(id)
			else: suite.append(id)
			e.app._command("reprise_youth", {"playerIds": suite}), "RepriseYouth_" + id, Charte.RAYON_PETIT)
		bouton.accessibility_name = "%s · %s · %s · %d ans" % ["Retirer" if choisi else "Groupe complet" if complet else "Convoquer", str(rangee.get("name", "")), str(rangee.get("pos", "")), int(rangee.get("age", 0))]
		Ferme.si(bouton, not editable, "trop_tard", "", Ferme.ECRAN)
		bouton.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		_personne(e, grille, cellule, id, rangee, "", true, choisi)
		if personne(e.app, id, "academy").is_empty(): return
		load("res://ui/carte_joueur_survol.gd").lier_info(e.app, bouton, id, "academy", Callable(), true))

## Cases d'une grille ; plus de cases que de place : la grille défile.
static func _grille(carte: Control, zone: Rect2, n: int, colonnes: int, id: String, dessiner: Callable) -> void:
	var rangs := ceili(n / float(colonnes))
	var pas := clampf(zone.size.y / rangs, 72.0, 92.0)
	var porte: Control = carte
	var origine := zone.position
	var large := zone.size.x
	if pas * rangs > zone.size.y + 1.0:
		var scroll := ScrollContainer.new()
		scroll.name = id + "Scroll"
		scroll.follow_focus = true
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		carte.add_child(scroll)
		D.place(scroll, zone)
		porte = scroll
		origine = Vector2.ZERO
		large -= 20.0
	var grille := _calque(porte, Rect2(origine, Vector2(large, pas * rangs)), id)
	grille.custom_minimum_size = Vector2(0, C.px(pas * rangs))
	for i in n: dessiner.call(grille, i, Rect2((i % colonnes) * large / colonnes, (i / colonnes) * pas, large / colonnes, pas))

## Visage, nom, poste et âge ; à droite, la lettre du niveau (jeune à choisir) ou `valeur`.
static func _personne(e: Control, grille: Control, zone: Rect2, id: String, rangee: Dictionary, valeur: String, a_choisir: bool, choisi: bool) -> void:
	var fiche := personne(e.app, id, "academy")
	if fiche.is_empty(): fiche = personne(e.app, id, "")
	var d := minf(64.0, zone.size.y - 12.0)
	var cy := zone.position.y + zone.size.y / 2.0
	var x := zone.position.x + 14.0
	e._visage(grille, Rect2(x, cy - d / 2.0, d, d), fiche, e.PRET if choisi else Color(Charte.IVOIRE, .3)).name = "RepriseVisage_" + id
	if a_choisir:
		var rond := D.rect(grille, Rect2(x + d - 20, cy + d / 2.0 - 26, 28, 28), e.PRET if choisi else Charte.PANNEAU, 999, Charte.PANNEAU if choisi else Charte.IVOIRE_3)
		if choisi: e._icone(rond, 5, 14, 18, "check", Charte.PANNEAU)
	var xt := x + d + 18.0
	var fin := zone.end.x - 14.0
	if a_choisir:
		var note: Dictionary = Notation.lettre_champ(fiche, "rating", true, e.app.model) if not fiche.is_empty() else {"bas": -1, "haut": -1}
		var large := Notation.largeur_note(note, 38.0)
		fin -= 30.0 + large
		Notation.pastille_note(grille, fin, cy, note, 38.0, "RepriseYouthNiveau_" + id)
		fin -= 10.0
	elif not valeur.is_empty():
		var large_v: float = e._largeur_pill(valeur, "", 22)
		fin -= large_v
		e._pill(grille, fin, cy, valeur, e.ATTAQUE, "", "", 22)
		fin -= 10.0
	_mot(grille, xt, cy - 4, str(fiche.get("name", rangee.get("name", ""))), 27, Charte.IVOIRE, fin - xt).name = "RepriseNom_" + id
	var poste := str(rangee.get("pos", ""))
	var age := int(rangee.get("age", 0))
	var detail := "%s · %d ans" % [poste, age]
	if C.font(600).get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(18)).x / C.density > fin - xt: detail = "%s · %d" % [poste, age]
	_mot(grille, xt, cy + 24, detail, 22, Charte.IVOIRE_2, fin - xt, C.font(600))

## Présents le jour de la reprise, et les internationaux encore en congés avec leur date de retour.
static func _attendus(e: Control, panel: Control, zone: Rect2, group: Dictionary, attendus: Array) -> void:
	var carte: Panel = e._tuile(panel, zone, "RepriseGroupe", false)
	var present := int(group.get("atReprise", 0))
	var total := int(group.get("total", 0))
	var compte := "%d / %d" % [present, total]
	_mot(carte, 24, 50, compte, 42, Charte.IVOIRE, 200, Charte.TITRE_EXTRA).name = "RepriseGroupeCompte"
	var x := 24.0 + Charte.TITRE_EXTRA.get_string_size(compte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(42)).x / C.density + 14.0
	_mot(carte, x, 48, "à la reprise", 26, Charte.IVOIRE_2, zone.size.x - x - 24)
	if attendus.is_empty():
		var cy := 70.0 + (zone.size.y - 80.0) / 2.0
		var rond := D.rect(carte, Rect2(zone.size.x / 2.0 - 46, cy - 66, 92, 92), Color(e.PRET, .16), 999)
		e._icone(rond, 22, 46, 48, "check", e.PRET)
		D.text(carte, zone.size.x / 2.0, cy + 66, "Aucun international en congés", 27, Charte.IVOIRE, 700, zone.size.x - 48, HORIZONTAL_ALIGNMENT_CENTER)
		return
	_grille(carte, Rect2(12, 70, zone.size.x - 24, zone.size.y - 80), attendus.size(), maxi(1, int(zone.size.x / 370.0)), "RepriseInternationals", func(grille: Control, i: int, cellule: Rect2) -> void:
		var p: Dictionary = attendus[i]
		var id := str(p.get("id", ""))
		var fiche := personne(e.app, id, "squad")
		var conges := str(p.get("status", "")).begins_with("en congés")
		var cy := cellule.position.y + cellule.size.y / 2.0
		var d := minf(64.0, cellule.size.y - 12.0)
		var gx := cellule.position.x + 14.0
		e._visage(grille, Rect2(gx, cy - d / 2.0, d, d), fiche, e.AVOIR if conges else e.PRET).name = "RepriseVisage_" + id
		gx += d + 14.0
		var place := cellule.end.x - gx - 10.0
		e._lien_joueur(grille, Rect2(gx, cy - 32, minf(place, e._largeur_nom(str(fiche.get("name", p.get("name", ""))), 27)), 34), fiche if not fiche.is_empty() else p, 27, "RepriseNom_" + id, int(e.app.model.club.get("id", -1)))
		var xs := gx + 4.0
		if e._drapeau(grille, Rect2(xs, cy + 7, 32, 22), str(p.get("nation", ""))): xs += 42.0
		var retour := "Retour le " + day_text(str(p.get("returnDate", "")), false) if conges else "Programme allégé" if str(p.get("status", "")).contains("allégé") else "De retour"
		_mot(grille, xs, cy + 26, retour, 22, e.AVOIR if conges else e.PRET, cellule.end.x - xs - 10.0))

# ---- Programme et avance ----

## Programme de pré-saison proposé par le staff (moteur : calendarPlanning.preSaison) : une carte par phase, celle du jour
## cerclée, les phases passées estompées ; « Régler les semaines » ouvre le calendrier de l'entraînement. Rend le nouveau bas.
static func _phases(e: Control, panel: Control, bas: float) -> float:
	var plan: Variant = e.app.model.get("calendarPlanning", {}).get("preSaison")
	if not plan is Dictionary or (plan.get("phases", []) as Array).is_empty(): return bas
	var h := 84.0
	var rangee := _calque(panel, Rect2(0, bas - h, LARGE, h), "ReprisePhases")
	var phases: Array = plan.phases
	var ecart := 12.0
	var w := (LARGE - 292.0 - ecart * phases.size()) / phases.size()
	for i in phases.size():
		var phase: Dictionary = phases[i]
		var etat := str(phase.get("etat", ""))
		var carte: Panel = e._tuile(rangee, Rect2(i * (w + ecart), 0, w, h), "ReprisePhase_" + str(phase.get("id", "")), false)
		if etat == "encours": D.rect(carte, Rect2(14, 0, w - 28, 5), e.AVOIR, 2)
		_mot(carte, 18, 38, str(phase.get("court", phase.get("nom", ""))), 26, e.AVOIR if etat == "encours" else Charte.IVOIRE, w - 30, Charte.TITRE_EXTRA)
		_mot(carte, 18, 66, "%s – %s" % [e._court(str(phase.get("debut", ""))), e._court(str(phase.get("fin", "")))], 22, Charte.IVOIRE_2, w - 30, C.font(600))
		if etat == "passee": carte.modulate = Color(1, 1, 1, .6)
	var regler: Button = e._bouton(rangee, Rect2(LARGE - 292, 15, 292, 54), "Régler les semaines", func(): load("res://ui/immersive08/shell.gd").open_training(e.app), "ivoire", "", "ReprisePhasesTraining")
	regler.alignment = HORIZONTAL_ALIGNMENT_CENTER
	return bas - h - ECART

## Avancer pendant la préparation : à droite des onglets, sinon en bas de page. Rend le bas libre de la page.
static func _avancer(e: Control, panel: Control, r: Dictionary, club: Dictionary, hauteur: float) -> float:
	if r.get("today") == null: return hauteur
	var jour := str(r.get("calendarToday", ""))
	var lignes: Array = []
	if club.get("date") != null and str(club.date) > jour: lignes.append(["Avancer jusqu’à la reprise", "reprise"])
	lignes.append(["Semaine suivante", "semaine"])
	lignes.append(["Aller à l’ouverture du calendrier", "saison"])
	var largeurs := lignes.map(func(l: Array) -> float: return e._large_police(l[0], Charte.TITRE_GRAS, 21) + 48.0)
	var total: float = largeurs.reduce(func(a: float, b: float) -> float: return a + b, 0.0) + 12.0 * (lignes.size() - 1)
	var haut: bool = e.fin_onglets + 24.0 + total <= LARGE
	var actions := _calque(panel, Rect2(LARGE - total, 22 if haut else hauteur - 54, total, 54), "RepriseAdvance")
	var x := 0.0
	for i in lignes.size():
		var jusque := str(lignes[i][1])
		var bouton: Button = e._bouton(actions, Rect2(x, 0, largeurs[i], 54), lignes[i][0], func() -> void:
			if not e.app.waiting: e.app._command("reprise_advance", {"fromDate": jour, "until": jusque}), "ivoire", "", "RepriseAdvance_" + jusque)
		bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
		x += largeurs[i] + 12.0
	return hauteur if haut else hauteur - 54.0 - ECART
