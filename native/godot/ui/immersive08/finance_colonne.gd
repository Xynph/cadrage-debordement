extends RefCounted
## Finances : pièces du verdict (panneau de la Synthèse, lecture de la prévision, dernières dépenses, vigilances).
## La colonne répétée sur les autres onglets a disparu avec les onglets chiffrés (finance_onglets.gd).
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const F = preload("res://ui/immersive08/finance_canvas.gd")
const Brique = preload("res://ui/immersive08/finance_briques.gd")
const Journal = preload("res://ui/immersive08/finance_journal.gd")

# ---- Verdict ------------------------------------------------------------------------------------------------

static func _verdict_panneau(app: Control, canvas: Control, rectangle: Rect2, v: Dictionary, compact: bool, tab: String) -> void:
	var largeur := rectangle.size.x
	var panel := Brique._panneau(canvas, rectangle, "Verdict" if compact else "Verdict de la semaine", "FinanceVerdict")
	if tab != "budget":
		var ouvrir := Brique._zone(panel, Rect2(0, 0, largeur, rectangle.size.y), func(): F._ouvrir_onglet(app, "budget"), "FinanceVerdictLink", "Voir le budget et ajuster les engagements")
		F._lier(app, ouvrir, F._onglet_cible("budget"), "Ouvrir · Budget")
		panel.move_child(ouvrir, 0)
		# La zone couvre le panneau mais reste sous les libellés (ils laissent passer la souris).
	var palier: int = v.palier
	var mot := Brique._titre(panel, 64, 100, str(v.mot).to_upper(), 42, Charte.IVOIRE, largeur - 318)
	mot.name = "FinanceVerdictWord"
	mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Brique._symbole(panel, Rect2(20, 68, 34, 34), Brique._forme_palier(palier) if palier >= 0 else "exclam", [Pieces.VERT, Pieces.ORANGE, Pieces.ROUGE][palier] if palier >= 0 else Charte.IVOIRE)
	var palier_texte := "palier %d sur 3" % (palier + 1) if palier >= 0 else "chiffres indisponibles"
	Brique._etiquette(panel, largeur - 20, 96, palier_texte, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	var largeur_colonne := (largeur - 40.0 - 16.0) / 3.0
	# Les trois paliers : barre, symbole et mot ; le barème de chacun passe derrière un petit « i ».
	# Sans phrase dessous, le bloc est centré dans le panneau.
	var bas_bloc := 170.0 + (46.0 if v.margin != null else 0.0)
	var decalage := maxf(0.0, (rectangle.size.y - bas_bloc - 60.0) * .5)
	for composant: Node in panel.get_children():
		if composant.name in ["FinanceVerdictLink", "CardTitle"]: continue
		if composant is Control: (composant as Control).position.y += C.px(decalage)
	for i in 3:
		var x := 20.0 + i * (largeur_colonne + 8.0)
		var actif := i == palier
		var teinte: Color = [Pieces.VERT, Pieces.ORANGE, Pieces.ROUGE][i]
		Brique._bloc(panel, Rect2(x, 120 + decalage, largeur_colonne, 10), teinte if actif else Charte.PANNEAU_3)
		Brique._symbole(panel, Rect2(x, 142 + decalage, 20, 20), Brique._forme_palier(i), teinte if actif else Charte.IVOIRE_2)
		D.text(panel, x + 28, 159 + decalage, str(F.PALIERS[i][0]), 20, Charte.IVOIRE if actif else Charte.IVOIRE_2, 700, largeur_colonne - 64).mouse_filter = Control.MOUSE_FILTER_IGNORE
		Pieces.info(panel, x + largeur_colonne - 28, 139 + decalage, "%s : %s" % [F.PALIERS[i][0], F.PALIERS[i][1]], "Palier%d" % i)
	# Deux pastilles sous les paliers : marge de la semaine (→ Budget) et autonomie de trésorerie (→ Trésorerie).
	if v.margin != null:
		var marge := float(v.margin)
		var texte_marge := ("▲ +" if marge > 0.0 else "▼ " if marge < 0.0 else "") + U.amount(marge) + " / sem."
		var largeur_marge := Pieces.pastille(panel, 20, 180 + decalage, texte_marge, "", "FinanceVerdictMargin", "", Pieces.ROUGE if marge < 0.0 else Pieces.VERT, Charte.PANNEAU_3, func(): F._vers(app, "budget"))
		var texte_autonomie := "tient la saison" if v.autonomie == null else "tient " + P.plural(int(v.autonomie), "semaine", "semaines")
		var teinte_autonomie: Color = [Pieces.VERT, Pieces.ORANGE, Pieces.ROUGE][palier] if palier >= 0 else Charte.IVOIRE
		Pieces.pastille(panel, 20 + largeur_marge + 10, 180 + decalage, texte_autonomie, "clock", "FinanceVerdictAutonomy", "", teinte_autonomie, Charte.PANNEAU_3, func(): F._vers(app, "cash"))
	panel.accessibility_name = "%s, trésorerie %s" % [v.mot, U.amount(v.cash)]

# ---- Lectures -------------------------------------------------------------------------------------------------

static func _dernieres_depenses(ledger: Array) -> String:
	var parts := PackedStringArray()
	for entry: Dictionary in ledger:
		if parts.size() >= 2: break
		var title := str(entry.get("title", ""))
		if Journal._category(title)[0] != "Contrat" or float(entry.get("amount", 0)) >= 0.0: continue
		var nom := title.get_slice(":", 1).strip_edges() if title.contains(":") else title
		parts.append("%s %s" % [nom, U.amount(absf(float(entry.amount)))])
	return " · ".join(parts)

## Détail de la prévision (trésorerie + marge courante + autres apports = prévision), en infobulle de la carte.
static func _projection_reading(finance: Dictionary) -> String:
	var detail: Variant = finance.get("projection")
	if not (detail is Dictionary) or not finance.has("budget"): return "Hors billetterie aléatoire, primes et transferts futurs"
	if absf(float(detail.otherInflows)) < 1.0: return "Trésorerie + marge courante sur %d semaines" % int(detail.remainingWeeks)
	return "Trésorerie %s · marge courante %s · guichet, primes et soutien %s" % [U.amount(detail.cash), U.amount(detail.marginTotal), ("+" if float(detail.otherInflows) > 0.0 else "") + U.amount(detail.otherInflows)]

# ---- Vigilances ------------------------------------------------------------------------------------------------

## Vigilances réelles : contrats à anticiper, devis d'infrastructures, masse salariale proche du plafond de la ligue.
static func _vigilances(app: Control, finance: Dictionary) -> Array:
	var lignes: Array = []
	var counts := P.contract_counts(app.model)
	var count := int(counts.by_horizon)
	if count > 0:
		lignes.append({"id": "FinanceWatchContracts", "titre": "Contrats à anticiper", "detail": "%s · %s en fin de saison · horizon fin %s" % [P.plural(count, "contrat à anticiper", "contrats à anticiper"), counts.end_of_season, G.season_label(counts.horizon_season)], "lien": "Contrats", "action": func(): F._open_wages(app, true), "tuiles": [[str(count), "contrats", "FinanceWatchContractsCount", Pieces.BLEU], [str(counts.end_of_season), "cette saison", "FinanceWatchContractsSeason", Pieces.ORANGE]]})
	var quote: Variant = finance.get("facility")
	if quote is Dictionary:
		lignes.append({"id": "FinanceWatchFacilities", "titre": "Infrastructures", "detail": "Devis indicatif · " + G.euros(quote.cost), "lien": "Infrastructures", "action": func(): F._strategy(app)})
	var budget: Variant = finance.get("budget")
	if budget is Dictionary and budget.get("plafondSalarial") != null and float(budget.plafondSalarial) > 0.0 and budget.get("masseSalariale") != null:
		var part := roundi(100.0 * float(budget.masseSalariale) / float(budget.plafondSalarial))
		if part >= 80:
			var marge := LF.paie_annuelle(budget.get("margePlafond"), int(P.payroll(app.model).weeks))
			lignes.append({"id": "FinanceWatchCap", "titre": LF.libelle("masse_plafond"), "detail": "%d %% du plafond de la ligue · marge restante : %s" % [part, marge], "court": "%d %% du plafond" % part, "lien": "Budget" if F._onglet_courant(app) == "wages" else "Salaires", "action": func(): F._ouvrir_onglet(app, "budget") if F._onglet_courant(app) == "wages" else F._open_wages(app, false)})
	return lignes
