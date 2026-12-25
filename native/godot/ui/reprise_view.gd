extends RefCounted
# Reprise de l'entraînement (reprise.cjs) : date de reprise du club, groupe à la reprise
# (internationaux en congés, jeunes convoqués), conseil de Gabi et bilan de la préparation.
# Lecture du modèle seulement : chaque choix passe par une commande du moteur.
const G = preload("res://ui/carnet_skin.gd")
const Ferme = preload("res://ui/ferme.gd")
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

## Stage : une grande carte par orientation, ses effets écrits avant le choix (la bande d'avant laissait l'écran vide et
## n'annonçait les effets qu'une fois le stage choisi). Mêmes commandes et mêmes noms que les autres décisions.
static func _stage(app: Control, panel: Control, decision: Dictionary) -> void:
	build_decision(app, panel, decision)
	var box := panel.find_child("RepriseDecision_stage", true, false) as Control
	if box == null: return
	var ancienne := box.find_child("RepriseDecisionOptions_stage", true, false) as Control
	var selected := str(decision.get("selected", "")) if decision.get("selected") != null else ""
	var editable := bool(decision.get("editable", false))
	var grille := GridContainer.new()
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", 12)
	grille.add_theme_constant_override("v_separation", 12)
	G.fill(grille)
	box.add_child(grille)
	box.move_child(grille, ancienne.get_index())
	box.remove_child(ancienne)
	ancienne.free()
	grille.name = "RepriseDecisionOptions_stage"
	# Le résumé du choix fait est déjà sur sa carte.
	var resume := box.find_child("RepriseDecisionSummary_stage", true, false) as Control
	if resume != null: resume.visible = false
	for option: Dictionary in decision.get("options", []):
		var id := str(option.get("id", ""))
		var effets := "\n".join(PackedStringArray(Array(str(option.get("summary", "")).trim_suffix(".").split(", ")).map(func(e: String) -> String: return "•  " + e.left(1).to_upper() + e.substr(1))))
		var button := G.button("%s\n%s\n\n%s" % [str(option.get("label", "")).to_upper(), str(option.get("detail", "")), effets], func():
			if editable: app._command("reprise_decide", {"decision": "stage", "option": id}))
		button.name = "RepriseDecisionOption_stage_" + id
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(320, 150)
		button.add_theme_font_size_override("font_size", G.Base.reading_size(16))
		G.fill(button)
		Ferme.si(button, not editable and id != selected, "trop_tard", "", Ferme.ECRAN)
		if id == selected: G.selected(button, app.accent)
		grille.add_child(button)

## Programme de pré-saison proposé par le staff (moteur : calendarPlanning.preSaison) : une carte par phase, celle du jour
## cerclée, les phases passées estompées ; « Régler les semaines » ouvre le calendrier de l'entraînement.
static func _phases(app: Control, panel: Control) -> void:
	var plan: Variant = app.model.get("calendarPlanning", {}).get("preSaison")
	if not plan is Dictionary or (plan.get("phases", []) as Array).is_empty(): return
	panel.add_child(G.label("PROGRAMME DE PRÉ-SAISON", 13, G.GOLD, true))
	var row := HFlowContainer.new()
	row.name = "ReprisePhases"
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	panel.add_child(row)
	for phase: Dictionary in plan.phases:
		var etat := str(phase.get("etat", ""))
		var card := G.card(row, app.accent if etat == "encours" else Color.TRANSPARENT)
		card.name = "ReprisePhase_" + str(phase.get("id", ""))
		card.add_child(G.label(str(phase.get("nom", "")), 15, G.INK, true))
		card.add_child(G.label("%s – %s" % [day_text(str(phase.get("debut", "")), false), day_text(str(phase.get("fin", "")), false)], 13, G.MUTED))
		if etat == "passee": card.modulate = Color(1, 1, 1, .6)
	var regler := G.button("Régler les semaines", func(): load("res://ui/immersive08/shell.gd").open_training(app))
	regler.name = "ReprisePhasesTraining"
	row.add_child(regler)

## `onglet` : "date" (date de reprise, groupe, avance, bilan) ou "stage" (orientation du stage) ; les amicaux ont leur
## propre onglet (reprise_ecran.gd).
static func build(app: Control, parent: Control, onglet: String = "date") -> void:
	var r: Dictionary = app.model.get("clubLife", {}).get("reprise", {})
	if not bool(r.get("available", false)): return
	var panel := G.panel(parent)
	panel.name = "RepriseDecision"
	var club: Dictionary = r.get("club", {})
	if onglet == "stage":
		for decision: Dictionary in r.get("decisions", []):
			if str(decision.get("key", "")) == "stage": _stage(app, panel, decision)
		return
	var editable := bool(r.get("editable", false))
	var head := G.h(18)
	panel.add_child(head)
	head.add_child(G.metric(day_text(str(club.get("date", "")), false) if club.get("date") != null else "—", "Reprise du groupe"))
	head.add_child(G.metric(weeks_text(float(club.get("weeks", 0))), "De préparation"))
	head.add_child(G.metric(str((club.get("friendlies", []) as Array).size()), "Matchs amicaux"))
	var group: Dictionary = r.get("group", {})
	head.add_child(G.metric("%d / %d" % [int(group.get("atReprise", 0)), int(group.get("total", 0))], "Joueurs à la reprise"))
	if club.get("habitual") != null:
		panel.add_child(G.wrap("Date habituelle du club : %s%s." % [day_text(str(club.habitual)), " (une semaine plus tard après la finale)" if bool(club.get("finalShift", false)) else ""], 14))
	_phases(app, panel)
	# Lundis proposés.
	var options: Array = r.get("options", [])
	if editable and not options.is_empty():
		panel.add_child(G.label("CHOISIR LA DATE DE REPRISE", 13, G.GOLD, true))
		var row := HFlowContainer.new()
		row.name = "RepriseOptions"
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 8)
		panel.add_child(row)
		for option: Dictionary in options:
			var date := str(option.get("date", ""))
			var caption := "%s\n%s · %d amica%s%s" % [day_text(date).to_upper(), weeks_text(float(option.get("weeks", 0))), int(option.get("friendlies", 0)), "ux" if int(option.get("friendlies", 0)) > 1 else "l", " · habituelle" if bool(option.get("habitual", false)) else ""]
			var button := G.button(caption, func():
				var payload := {"habitual": true} if bool(option.get("habitual", false)) else {"date": date}
				app._command("reprise_choose", payload))
			button.name = "RepriseOption_" + date
			button.tooltip_text = consequences(option.get("effects", {}))
			button.custom_minimum_size = Vector2(170, 58)
			if date == str(club.get("date", "")): G.selected(button, app.accent)
			row.add_child(button)
	var effects: Dictionary = club.get("effects", {}) if club.get("effects") is Dictionary else {}
	var effect_line := G.wrap(consequences(effects), 15, G.INK)
	effect_line.name = "RepriseConsequences"
	panel.add_child(effect_line)
	# Conseil de Gabi.
	var advice: Variant = r.get("advice")
	if advice is Dictionary and editable:
		var card := G.card(panel, app.accent)
		card.name = "RepriseGabi"
		var line := G.h(12)
		card.add_child(line)
		var words := G.v(2)
		G.fill(words)
		line.add_child(words)
		words.add_child(G.label("GABI · CONSEIL", 12, G.GOLD, true))
		words.add_child(G.wrap("« %s » Reprise conseillée : %s." % [str(advice.get("text", "")), day_text(str(advice.get("date", "")))], 15, G.INK))
		if str(advice.get("date", "")) != str(club.get("date", "")):
			var follow := G.button("Suivre le conseil", func():
				var hit := options.filter(func(o): return str(o.get("date", "")) == str(advice.get("date", "")))
				if hit.is_empty(): return
				app._command("reprise_choose", {"habitual": true} if bool(hit[0].get("habitual", false)) else {"date": str(advice.date)}))
			follow.name = "RepriseFollowAdvice"
			line.add_child(follow)
	# Internationaux en congés.
	var internationals: Array = r.get("internationals", [])
	if not internationals.is_empty():
		panel.add_child(G.label("INTERNATIONAUX DE LA TOURNÉE D’ÉTÉ · %d" % internationals.size(), 13, G.GOLD, true))
		panel.add_child(G.wrap("Ils rejoignent le groupe après leurs congés, quel que soit le lundi choisi : la cohésion se construit en deux temps.", 13))
		var list := GridContainer.new()
		list.name = "RepriseInternationals"
		list.columns = 2
		list.add_theme_constant_override("h_separation", 16)
		panel.add_child(list)
		for p: Dictionary in internationals.slice(0, 12):
			var text := "%s · %s · %s" % [str(p.get("name", "")), str(p.get("nation", "")), str(p.get("status", "")).replace(str(p.get("returnDate", "")), day_text(str(p.get("returnDate", "")), false))]
			var cell := G.label(text, 13, G.ALERT if str(p.get("status", "")).begins_with("en congés") else G.MUTED)
			cell.clip_text = true
			cell.custom_minimum_size.x = 340
			list.add_child(cell)
		if internationals.size() > 12: panel.add_child(G.wrap("… et %d autres." % (internationals.size() - 12), 13))
	# Jeunes du centre convoqués pour la préparation.
	var youth: Dictionary = r.get("youth", {})
	var candidates: Array = youth.get("candidates", [])
	if not candidates.is_empty():
		var selected: Array = youth.get("selected", [])
		panel.add_child(G.label("JEUNES DU CENTRE EN PRÉPARATION · %d / %d" % [selected.size(), int(youth.get("max", 8))], 13, G.GOLD, true))
		panel.add_child(G.wrap("Ils complètent le groupe et jouent les amicaux : du temps de jeu, une légère progression, l’occasion de se montrer." + (" Sélection proposée par le staff." if bool(youth.get("staff", false)) else ""), 13))
		var flow := HFlowContainer.new()
		flow.name = "RepriseYouth"
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		panel.add_child(flow)
		for p: Dictionary in candidates:
			var id := str(p.get("id", ""))
			var chosen := selected.has(id)
			var button := G.button("%s · %s · %d ans" % [str(p.get("name", "")), str(p.get("pos", "")), int(p.get("age", 0))], func():
				if not editable: return
				var next := selected.duplicate()
				if next.has(id): next.erase(id)
				elif next.size() < int(youth.get("max", 8)): next.append(id)
				app._command("reprise_youth", {"playerIds": next}))
			button.name = "RepriseYouth_" + id
			Ferme.si(button, not editable, "trop_tard", "", Ferme.ECRAN)
			if chosen: G.selected(button, app.accent)
			flow.add_child(button)
		if not editable: Ferme.etiquette(panel, Rect2(), "trop_tard", "RepriseYouthClosed")
	# Avance pendant la préparation.
	if r.get("today") != null:
		var actions := G.h(10)
		actions.name = "RepriseAdvance"
		panel.add_child(actions)
		var today := str(r.get("calendarToday", ""))
		if club.get("date") != null and str(club.date) > today:
			actions.add_child(G.button("Avancer jusqu’à la reprise  →", func(): app._command("reprise_advance", {"fromDate": today, "until": "reprise"})))
		actions.add_child(G.button("Semaine suivante  →", func(): app._command("reprise_advance", {"fromDate": today, "until": "semaine"})))
		actions.add_child(G.button("Aller à l’ouverture du calendrier  →", func(): app._command("reprise_advance", {"fromDate": today, "until": "saison"}), true))
	var report: Variant = r.get("report")
	if report is Dictionary:
		var minutes := 0
		for y: Dictionary in report.get("youth", []): minutes += int(y.get("minutes", 0))
		var done := G.wrap("Bilan de la préparation %s : reprise le %s, %s, %d match%s amica%s, %d jeune%s du centre pour %d minutes de jeu." % ["(gérée par le staff)" if bool(report.get("auto", false)) else "", day_text(str(report.get("date", "")), false), weeks_text(float(report.get("weeks", 0))), int(report.get("friendlies", 0)), "s" if int(report.get("friendlies", 0)) > 1 else "", "ux" if int(report.get("friendlies", 0)) > 1 else "l", (report.get("youth", []) as Array).size(), "s" if (report.get("youth", []) as Array).size() > 1 else "", minutes], 14, G.INK)
		var choices: Array[String] = []
		for decision: Dictionary in r.get("decisions", []):
			for option: Dictionary in decision.get("options", []):
				if decision.get("selected") != null and str(option.get("id", "")) == str(decision.selected): choices.append(str(option.get("label", "")).to_lower())
		var receipts := int(report.get("receipts", 0))
		if not choices.is_empty(): done.text += " Choix : %s%s." % [", ".join(choices), (", recettes %d €" % receipts) if receipts > 0 else ((", frais de déplacement %d €" % -receipts) if receipts < 0 else "")]
		done.name = "RepriseReport"
		panel.add_child(done)
