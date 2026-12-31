extends RefCounted
## Finances › Trésorerie « courbe de la saison » (maquette A, 08/12/2026) : le solde relevé semaine par semaine, les
## pointillés de la prévision semaine par semaine du moteur (estimation du staff) avec ses rendez-vous, « d'où vient,
## où va l'argent » et le journal. Lecture seule : aucune valeur ni jalon calculé ici que le moteur ne fournit pas.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const F = preload("res://ui/immersive08/finance_canvas.gd")
const Brique = preload("res://ui/immersive08/finance_briques.gd")

const PERIODE_KEY := "immersive08_finance_periode"
const PERIODES := [["saison", "Saison"], ["annee", "12 mois"], ["six", "6 dernières sem."]]
const BLEU := Color("4da3ff")
## Famille d'un mouvement : [nom, couleur, icône, destination].
const FAMILLES := {
	"partenaire": ["Partenaires", Color("3fcf7e"), "shield", "budget"],
	"billetterie": ["Billetterie", Color("4fd1c5"), "home", "budget"],
	"ligue": ["Ligue", Color("4da3ff"), "star", "budget"],
	"installations": ["Installations", Color("ff9a3d"), "settings", "infrastructures"],
	"formation": ["Formation", Color("ecca35"), "school", "formation"],
	"staff": ["Staff", Color("ff7ab6"), "people", "salaires"],
	"salaires": ["Salaires", Color("a47cff"), "people", "salaires"],
	"contrats": ["Contrats", Color("7fb2ff"), "people", "salaires"],
	"matchs": ["Matchs", Color("ffb86b"), "home", "budget"],
	"fonctionnement": ["Fonctionnement", Color("ff5d57"), "money", "budget"],
	"autre": ["Divers", Color("b8b4a8"), "money", "budget"],
}
const DESTINATIONS := {"budget": "Budget", "salaires": "Salaires", "formation": "Formation", "infrastructures": "Infrastructures"}

static func famille(title: String) -> String:
	var t := title.to_lower()
	if t.contains("sponsor"): return "partenaire"
	if t.begins_with("vente :") or t.begins_with("signature") or t.begins_with("prolongation"): return "contrats"
	# Frais et primes payés sur les recettes de guichet imprévues : une charge à part.
	if t.contains("frais de match"): return "matchs"
	if t.contains("salaires du staff") or t.ends_with("investissements : staff"): return "staff"
	if t.contains("salaires") or t.contains("cotisations"): return "salaires"
	if t.contains("ligue"): return "ligue"
	if t.contains("formation") or t.contains("académie"): return "formation"
	if t.contains("billetterie") or t.contains("abonnements") or t.contains("boutique") or t.contains("recette"): return "billetterie"
	if t.contains("partenaire") or t.contains("sponsor"): return "partenaire"
	if t.contains("installations") or t.contains("investissements"): return "installations"
	if t.contains("fonctionnement") or t.contains("train de vie"): return "fonctionnement"
	return "autre"

static func _aller(app: Control, destination: String) -> Callable:
	match destination:
		"salaires": return func(): F._open_wages(app, false)
		"formation": return func(): app._navigate("Formation")
		"infrastructures": return func(): F._strategy(app)
	return func(): F._ouvrir_onglet(app, "budget")

static func _signe(montant: float, texte: String) -> String:
	return "+" + texte if montant > 0.0 else "−" + texte.trim_prefix("-") if montant < 0.0 else texte

static func construire(app: Control, canvas: Control, zone: Rect2, ledger: Array, v: Dictionary) -> void:
	var haut := 444.0
	_courbe(app, canvas, Brique._panneau(canvas, Rect2(zone.position.x, zone.position.y, zone.size.x, haut), "Solde de la saison", "FinanceChart"), zone.size.x, haut, ledger, v)
	var y := zone.position.y + haut + 24.0
	var hauteur := zone.end.y - y
	var moitie := (zone.size.x - 16.0) / 2.0
	_familles(app, Brique._panneau(canvas, Rect2(zone.position.x, y, moitie, hauteur), "D’où vient, où va l’argent", "FinanceJournalTotals"), ledger, moitie)
	_journal(app, Brique._panneau(canvas, Rect2(zone.position.x + moitie + 16.0, y, moitie, hauteur), "Journal des flux", "FinanceLedger"), ledger, moitie)

# ---------------------------------------------------------------- courbe

## Relevés de la période (le solde du jour s'ajoute s'il a bougé depuis le dernier relevé).
static func releves(app: Control, accounts: Dictionary, periode: String) -> Array:
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var lignes: Array = []
	for r: Variant in accounts.get("cashHistory", []):
		if r is Dictionary and r.get("date") is String and r.get("cash") != null:
			lignes.append({"date": str(r.date), "cash": float(r.cash), "saison": int(r.get("saison", saison))})
	var aujourdhui := str(app.model.get("meta", {}).get("calendarToday", ""))
	var cash: Variant = accounts.get("cash", app.model.get("club", {}).get("cash"))
	if cash != null and aujourdhui.length() == 10:
		if lignes.is_empty() or (aujourdhui > str(lignes.back().date) and absf(float(cash) - float(lignes.back().cash)) >= 1.0):
			lignes.append({"date": aujourdhui, "cash": float(cash), "saison": saison})
	for i in lignes.size():
		lignes[i].variation = null
		if i > 0: lignes[i].variation = float(lignes[i].cash) - float(lignes[i - 1].cash)
	match periode:
		"saison": lignes = lignes.filter(func(l: Dictionary) -> bool: return int(l.saison) == saison)
		"annee": lignes = lignes.slice(maxi(0, lignes.size() - 52))
		_: lignes = lignes.slice(maxi(0, lignes.size() - 6))
	return lignes

static func _courbe(app: Control, canvas: Control, carte: Panel, largeur: float, hauteur: float, ledger: Array, v: Dictionary) -> void:
	var accounts: Dictionary = app.model.get("finance", {})
	var finance: Dictionary = U.strategy(app.model).get("finance", {})
	var periode := str(app.management_ui.get(PERIODE_KEY, "saison"))
	var brut: Variant = finance.get("previsionSaison")
	var ps: Dictionary = brut if brut is Dictionary and app.model.meta.get("phase", "") != "ended" else {}
	var entrees := 0.0
	var sorties := 0.0
	var portee := "SAISON"
	if ps.is_empty():
		# Sans budget de saison, seuls les mouvements du journal sont connus : le titre le dit.
		portee = "%d MOUV." % ledger.size()
		for e: Dictionary in ledger:
			entrees += maxf(0.0, float(e.get("amount", 0)))
			sorties += maxf(0.0, -float(e.get("amount", 0)))
	else:
		entrees = float(ps.entrees)
		sorties = float(ps.sorties)
	var x := 470.0
	for tuile: Array in [["ENTRÉES", _signe(entrees, U.amount(entrees)), Charte.GAIN], ["SORTIES", _signe(-sorties, U.amount(sorties)), Charte.PERTE]]:
		var lien := Brique._zone(carte, Rect2(x - 10, 8, 250, 74), _aller(app, "budget"), "FinanceTotalLink%d" % (0 if tuile[0] == "ENTRÉES" else 1), "Ouvrir · Budget")
		Brique._etiquette(carte, x, 30, "%s · %s" % [tuile[0], portee], 240).mouse_filter = Control.MOUSE_FILTER_IGNORE
		Brique._titre(carte, x, 72, tuile[1], 40, tuile[2], 230).mouse_filter = Control.MOUSE_FILTER_IGNORE
		lien.set_meta("montant", tuile[1])
		x += 270.0
	if v.get("autonomie") != null:
		var palier := int(v.get("palier", 0))
		Brique._zone(carte, Rect2(x - 10, 8, 200, 74), _aller(app, "budget"), "FinanceTotalLink2", "Semaines que la trésorerie tient au rythme actuel")
		Brique._etiquette(carte, x, 30, "TIENT", 180).mouse_filter = Control.MOUSE_FILTER_IGNORE
		Brique._titre(carte, x, 72, "%d sem." % int(v.autonomie), 40, Charte.PERTE if palier == 2 else Pieces.ORANGE if palier == 1 else Charte.GAIN, 180).mouse_filter = Control.MOUSE_FILTER_IGNORE
	Brique._bouton(carte, Rect2(largeur - 190, 18, 170, 44), "Budget →", _aller(app, "budget"), "ivoire", "", "FinanceChartBudget").alignment = HORIZONTAL_ALIGNMENT_CENTER
	var px := largeur - 206.0
	for i in range(PERIODES.size() - 1, -1, -1):
		var cle := str(PERIODES[i][0])
		var large := 220.0 if cle == "six" else 130.0
		px -= large + 8.0
		Brique._bouton(carte, Rect2(px, 20, large, 40), str(PERIODES[i][1]), func(): app.management_ui[PERIODE_KEY] = cle; app._render(); U.focus(app, "FinancePeriode_" + cle, ""), "onglet", "", "FinancePeriode_" + cle, cle == periode)

	var lignes := releves(app, accounts, periode)
	var restantes := 0
	var prevue: Variant = null
	var chemin: Array = []
	var debut := 0
	if periode == "saison" and not ps.is_empty():
		# La saison part de la caisse du 1er jour : la courbe retombe sur les entrées moins les sorties.
		var depart := float(ps.depart)
		if not lignes.is_empty(): lignes[0].variation = float(lignes[0].cash) - depart
		lignes.push_front({"date": "", "cash": depart, "variation": null})
		debut = 1
		for p: Dictionary in ps.semaines: chemin.append(float(p.cash))
		restantes = chemin.size()
		prevue = float(ps.fin)
	var trace := Trace.new()
	trace.name = "FinanceSaisonPlot"
	trace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trace.preparer(lignes, prevue, restantes, chemin)
	carte.add_child(trace)
	var gauche := 140.0
	var sommet := 112.0
	var large_trace := largeur - gauche - 40.0
	var haut_trace := hauteur - sommet - 42.0
	D.place(trace, Rect2(gauche, sommet, large_trace, haut_trace))
	if lignes.is_empty():
		Brique._titre(carte, largeur * .5, 250, "Premier relevé à la fin de la semaine", 32, Charte.IVOIRE_2, 900, HORIZONTAL_ALIGNMENT_CENTER)
		return
	for valeur: float in trace.graduations():
		Brique._texte(carte, gauche - 14, sommet + haut_trace * trace.part(valeur) + 6, "0 €" if is_zero_approx(valeur) else U.amount(valeur), 16, Charte.IVOIRE_2, 110, HORIZONTAL_ALIGNMENT_RIGHT)
	var cases := trace.cases()
	var pas := large_trace / cases
	var saut := maxi(1, ceili(cases / 8.0))
	# Numéros de semaine alignés sur l'en-tête : le point du jour porte la semaine en cours.
	var semaine_du_jour := int(app.model.meta.get("week", 0)) + 1
	for i in cases:
		if i == 0 or i % saut == 0 or i == cases - 1:
			if i == cases - 1 or cases - 1 - i >= saut / 2.0 or i == 0:
				var numero := semaine_du_jour - (lignes.size() - 1) + i
				var repere := "Début" if i < debut else "Fin" if restantes > 0 and i == cases - 1 else "S%d" % numero if numero > 0 else ""
				if periode != "saison": repere = _date_axe(str(lignes[i].date)) if i < lignes.size() else ""
				Brique._texte(carte, gauche + pas * (i + .5), sommet + haut_trace + 28, repere, 16, Charte.IVOIRE_2, 80, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Chaque semaine relevée est cliquable : petite fenêtre date, solde, variation.
	for i in range(debut, lignes.size()):
		var semaine: Dictionary = lignes[i]
		var centre := gauche + pas * (i + .5)
		var bouton := Brique._zone(carte, Rect2(centre - pas * .5, sommet, pas, haut_trace), func(): load("res://ui/immersive08/finance_solde.gd")._fenetre_semaine(app, canvas, semaine, centre), "FinanceSaisonSemaine_%d" % (i - debut), "%s · %s" % [str(semaine.date), U.amount(semaine.cash)])
		bouton.add_theme_stylebox_override("hover", Brique._style(Color(Charte.IVOIRE, .08)))
		bouton.add_theme_stylebox_override("pressed", Brique._style(Color(Charte.IVOIRE, .12)))
	var dernier: Dictionary = lignes.back()
	var xa := gauche + pas * (lignes.size() - .5)
	var ya := sommet + haut_trace * trace.part(float(dernier.cash))
	var apres := xa + 330.0 < gauche + large_trace
	# L'étiquette se met du côté que la courbe laisse libre : au-dessus quand elle descend, sinon elle la barrait.
	var voisin := float(dernier.cash)
	if apres and not chemin.is_empty(): voisin = float(chemin[mini(chemin.size(), ceili(300.0 / pas)) - 1])
	elif not apres and lignes.size() > 1: voisin = float(lignes[maxi(0, lignes.size() - 1 - ceili(300.0 / pas))].cash)
	var dessus := voisin < float(dernier.cash) and ya - sommet > 40.0
	Brique._titre(carte, xa + (14 if apres else -14), ya + (-12 if dessus else 34), "%s · auj." % U.amount(dernier.cash), 24, Charte.IVOIRE, 300, HORIZONTAL_ALIGNMENT_LEFT if apres else HORIZONTAL_ALIGNMENT_RIGHT).name = "FinanceSaisonAujourdhui"
	if prevue != null:
		var yf := sommet + haut_trace * trace.part(float(prevue))
		# Au-dessus (ou au-dessous) de tout le bout de courbe que l'étiquette recouvre, pas seulement du dernier point.
		var haut_local := yf
		var bas_local := yf
		for i in range(maxi(0, chemin.size() - 1 - ceili(280.0 / pas)), chemin.size()):
			var y_point := sommet + haut_trace * trace.part(float(chemin[i]))
			haut_local = minf(haut_local, y_point)
			bas_local = maxf(bas_local, y_point)
		var bas := haut_local < sommet + 70
		var repere_y := bas_local if bas else haut_local
		Brique._titre(carte, gauche + large_trace - pas - 16, repere_y + (38 if bas else -36), "≈ %s" % U.amount(prevue), 28, Charte.PERTE if float(prevue) < 0.0 else BLEU, 260, HORIZONTAL_ALIGNMENT_RIGHT).name = "FinanceSaisonPrevue"
		Brique._texte(carte, gauche + large_trace - pas - 16, repere_y + (64 if bas else -12), "estimation du staff", 16, Charte.IVOIRE_2, 260, HORIZONTAL_ALIGNMENT_RIGHT).name = "FinanceSaisonEstimation"
		_rendez_vous(app, carte, ps.get("rendezVous", []), Rect2(gauche, sommet, large_trace, haut_trace), trace, xa, pas)

static func _date_axe(date: String) -> String:
	return "%s/%s" % [date.substr(8, 2), date.substr(5, 2)] if date.length() == 10 else ""

## Les rendez-vous de la prévision, sous la courbe à venir (là où le passé a ses barres) : chacun ouvre son écran.
static func _rendez_vous(app: Control, carte: Panel, rendez_vous: Array, cadre: Rect2, trace: Control, xa: float, pas: float) -> void:
	var rangs := [-INF, -INF]
	var n := 0
	for r: Dictionary in rendez_vous:
		var type := str(r.type)
		var x := xa + pas * int(r.semaine)
		# « Classement ≈ +1,66 M€ » : plus long que les autres repères.
		var large := (190.0 if C.density > .6 else 250.0) + (60.0 if type != "derby" and type != "partenaire" else 0.0)
		var gauche := clampf(x - large * .5, xa + 6.0, cadre.end.x - large)
		var rang := 0 if gauche >= float(rangs[0]) else 1 if gauche >= float(rangs[1]) else -1
		if rang < 0: continue
		rangs[rang] = gauche + large + 8.0
		var y := cadre.end.y - 38.0 - rang * 40.0
		var cash := float(trace.get("chemin")[int(r.semaine) - 1])
		var sommet := cadre.position.y + cadre.size.y * float(trace.call("part", cash))
		var couleur: Color = Pieces.ORANGE if type == "derby" else Color("3fcf7e") if type == "partenaire" else Color("ecca35")
		D.rect(carte, Rect2(x - 1, sommet, 2, maxf(2.0, y - sommet)), Color(couleur, .6)).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var texte := "Partenaire à signer" if type == "partenaire" else "%s ≈ +%s" % ["Derby" if type == "derby" else "Classement", U.amount(r.montant)]
		var aller: Callable = func(): app._navigate("Calendrier") if type == "derby" else _aller(app, "infrastructures" if type == "partenaire" else "budget").call()
		var bouton := Brique._bouton(carte, Rect2(gauche, y, large, 34), texte, aller, "onglet", "", "FinanceRendezVous_%d" % n)
		bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
		bouton.add_theme_color_override("font_color", couleur)
		bouton.set_meta("type", type)
		n += 1

class Trace extends Control:
	var lignes: Array = []
	var prevue: Variant = null
	var restantes := 0
	var chemin: Array = []
	var minimum := 0.0
	var maximum := 1.0
	var pas := 1.0
	var variation_max := 1.0
	const PART_COURBE := .72

	func preparer(releves_lus: Array, fin: Variant, semaines_restantes: int, soldes_prevus: Array = []) -> void:
		lignes = releves_lus
		chemin = soldes_prevus
		prevue = fin
		restantes = semaines_restantes if fin != null else 0
		var bas := INF
		var haut := -INF
		for l: Dictionary in lignes:
			bas = minf(bas, float(l.cash))
			haut = maxf(haut, float(l.cash))
			if l.get("variation") != null: variation_max = maxf(variation_max, absf(float(l.variation)))
		if prevue != null:
			bas = minf(bas, float(prevue))
			haut = maxf(haut, float(prevue))
		for solde: float in chemin:
			bas = minf(bas, solde)
			haut = maxf(haut, solde)
		if lignes.is_empty(): bas = 0.0; haut = 1.0
		if bas < 0.0: haut = maxf(haut, 0.0)
		if haut - bas < 1.0:
			bas -= maxf(1000.0, absf(bas) * .1)
			haut += maxf(1000.0, absf(haut) * .1)
		var brut := (haut - bas) / 4.0
		var ordre := pow(10.0, floorf(log(brut) / log(10.0)))
		var rapport := brut / ordre
		pas = (1.0 if rapport <= 1.0 else 2.0 if rapport <= 2.0 else 5.0 if rapport <= 5.0 else 10.0) * ordre
		maximum = ceilf(haut / pas - 1e-9) * pas
		minimum = floorf(bas / pas + 1e-9) * pas
		if is_equal_approx(maximum, minimum): maximum += pas

	func cases() -> int:
		return maxi(6, lignes.size() + restantes)

	func graduations() -> Array:
		var valeurs := []
		for i in roundi((maximum - minimum) / pas) + 1: valeurs.append(maximum - i * pas)
		return valeurs

	## Hauteur relative (0 en haut) d'un solde dans la zone du tracé.
	func part(valeur: float) -> float:
		return PART_COURBE * (maximum - valeur) / (maximum - minimum)

	func _draw() -> void:
		for valeur in graduations():
			draw_line(Vector2(0, size.y * part(valeur)), Vector2(size.x, size.y * part(valeur)), Color(Charte.FILET, .7))
		if minimum < 0.0 and maximum > 0.0:
			draw_dashed_line(Vector2(0, size.y * part(0)), Vector2(size.x, size.y * part(0)), Charte.PERTE, maxf(1, C.px(2)), maxf(4, C.px(8)))
		if lignes.is_empty(): return
		var largeur := size.x / cases()
		var points := PackedVector2Array()
		var pied := size.y
		var demi := size.y * (1.0 - PART_COURBE) * .85
		for i in lignes.size():
			var x := largeur * (i + .5)
			var variation: Variant = lignes[i].get("variation")
			if variation != null and absf(float(variation)) >= 1.0:
				var h := maxf(2.0, demi * absf(float(variation)) / variation_max)
				var epaisseur := minf(largeur * .6, C.px(22))
				draw_rect(Rect2(x - epaisseur * .5, pied - h, epaisseur, h), Charte.GAIN if float(variation) > 0.0 else Charte.PERTE)
			points.append(Vector2(x, size.y * part(float(lignes[i].cash))))
		var ici: Vector2 = points[points.size() - 1]
		draw_line(Vector2(ici.x, 0), Vector2(ici.x, size.y), Color(Charte.IVOIRE_3, .8), 1.0)
		if prevue != null:
			var avant := ici
			for i in chemin.size():
				var suivant := Vector2(ici.x + largeur * (i + 1), size.y * part(float(chemin[i])))
				draw_dashed_line(avant, suivant, BLEU, maxf(2, C.px(4)), maxf(6, C.px(14)), true, true)
				avant = suivant
			var fin := avant
			draw_circle(fin, C.px(9), Charte.PERTE if float(prevue) < 0.0 else BLEU)
		if points.size() > 1: draw_polyline(points, BLEU, maxf(2, C.px(4)), true)
		draw_circle(ici, C.px(13), Charte.PANNEAU)
		draw_circle(ici, C.px(10), BLEU)

# ---------------------------------------------------------------- d'où vient, où va l'argent

static func _familles(app: Control, carte: Panel, ledger: Array, largeur: float) -> void:
	var sommes := {}
	for e: Dictionary in ledger:
		var cle := famille(str(e.get("title", "")))
		sommes[cle] = float(sommes.get(cle, 0.0)) + float(e.get("amount", 0))
	if ledger.is_empty():
		Brique._titre(carte, 24, 130, "Aucune opération enregistrée", 30, Charte.IVOIRE, largeur - 48)
		return
	Pieces.pastille(carte, largeur - 350, 10, "%d derniers mouvements" % ledger.size(), "", "FinanceLedgerCount")
	var cles := sommes.keys().filter(func(k: String) -> bool: return not is_zero_approx(float(sommes[k])))
	if cles.is_empty(): return
	cles.sort_custom(func(a: String, b: String) -> bool:
		var ea: bool = float(sommes[a]) >= 0.0
		var eb: bool = float(sommes[b]) >= 0.0
		if ea != eb: return ea
		return absf(float(sommes[a])) > absf(float(sommes[b])) if ea else absf(float(sommes[a])) < absf(float(sommes[b])))
	var plus_grande := 1.0
	for cle: String in cles: plus_grande = maxf(plus_grande, absf(float(sommes[cle])))
	var pas := minf(56.0, (carte.size.y / maxf(C.density, .01) - 78.0) / cles.size())
	for i in cles.size():
		var cle: String = cles[i]
		var f: Array = FAMILLES[cle]
		var montant := float(sommes[cle])
		var y := 66.0 + i * pas
		var m := y + pas / 2.0
		Brique._zone(carte, Rect2(12, y, largeur - 24, pas - 3), _aller(app, str(f[3])), "FinanceFamille_" + cle, "Ouvrir · " + str(DESTINATIONS[f[3]]), true)
		U.icon(carte, f[2], Vector2(26, m - 13), f[1], 24)
		Brique._titre(carte, 64, m + 8, str(f[0]).to_upper(), 21, Charte.IVOIRE, 230).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var barre := largeur - 300.0 - 460.0
		D.rect(carte, Rect2(300, m - 5, barre, 10), Charte.PANNEAU_3, 5).mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.rect(carte, Rect2(300, m - 5, maxf(8.0, barre * absf(montant) / plus_grande), 10), f[1], 5).mouse_filter = Control.MOUSE_FILTER_IGNORE
		Brique._titre(carte, largeur - 278, m + 8, _signe(montant, G.euros(absf(montant))), 23, Charte.GAIN if montant > 0.0 else Charte.PERTE, 170, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE
		Brique._texte(carte, largeur - 24, m + 7, str(DESTINATIONS[f[3]]) + " →", 18, Charte.IVOIRE_2, 240, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE

# ---------------------------------------------------------------- journal

static func _journal(app: Control, carte: Panel, ledger: Array, largeur: float) -> void:
	var Journal = load("res://ui/immersive08/finance_journal.gd")
	var limite: int = F.LEDGER_PAGE
	var choisi: int = F.ledger_index(app, app.management_ui.get(F.LEDGER_SELECTION_KEY, ""))
	var indices: Array = range(ledger.size()).filter(func(i: int) -> bool: return i == choisi or not is_zero_approx(float(ledger[i].get("amount", 0))))
	var premier: int = Journal._pagination(app, carte, indices.size(), limite, "cash", largeur)
	if indices.is_empty():
		Brique._titre(carte, 24, 130, "Aucune opération enregistrée", 30, Charte.IVOIRE, largeur - 48)
		return
	var pas := (carte.size.y / maxf(C.density, .01) - 70.0) / limite
	for i in mini(limite, indices.size() - premier):
		var index: int = indices[premier + i]
		var e: Dictionary = ledger[index]
		var brut := str(e.get("title", "Opération"))
		var cle := famille(brut)
		var f: Array = FAMILLES[cle]
		var titre: String = Journal.titre_affiche(brut)
		var montant := float(e.get("amount", 0))
		var y := 62.0 + i * pas
		var m := y + pas / 2.0
		var selectionne := choisi == index
		if selectionne: Brique._bloc(carte, Rect2(12, y, largeur - 24, pas - 2), Charte.PANNEAU_3, Charte.IVOIRE).name = "FinanceLedgerSelection"
		Brique._zone(carte, Rect2(12, y, largeur - 24, pas - 2), _aller(app, str(f[3])), "FinanceLedgerRow_%d" % index, "Ouvrir · %s : %s" % [DESTINATIONS[f[3]], titre], true)
		var journee := ""
		var libelle := titre
		var parties := titre.split(" · ")
		if parties.size() >= 3 and parties[1].begins_with("Journée"):
			journee = "J" + parties[1].trim_prefix("Journée").strip_edges()
			libelle = " · ".join(parties.slice(2))
		elif parties.size() >= 3 and parties[0].begins_with("Semaine "):
			# Hors journée : « S46 » tient dans la même colonne et le libellé n'est plus coupé (d30).
			journee = "S" + parties[0].trim_prefix("Semaine ").strip_edges()
			libelle = " · ".join(parties.slice(2))
		Brique._texte(carte, 24, m + 7, journee, 18, Charte.IVOIRE_2, 56).mouse_filter = Control.MOUSE_FILTER_IGNORE
		U.icon(carte, f[2], Vector2(88, m - 11), f[1], 21)
		# La ligne visée par un lien garde son libellé complet.
		if selectionne: libelle = titre
		var texte := Brique._texte(carte, 122, m + 7, libelle, 19, Charte.IVOIRE, largeur - 122 - 400)
		texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if selectionne:
			texte.name = "FinanceLedgerTarget"
			texte.focus_mode = Control.FOCUS_ALL
			texte.set_meta("ledger_index", choisi)
			texte.set_meta("ledger_entry", e.duplicate(true))
			texte.accessibility_name = "Mouvement n° %d · %s · %s" % [choisi + 1, titre, G.euros(montant)]
		Brique._titre(carte, largeur - 246, m + 8, _signe(montant, G.euros(absf(montant))), 21, Charte.GAIN if montant > 0.0 else Charte.PERTE if montant < 0.0 else Charte.IVOIRE_2, 170, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE
		Brique._texte(carte, largeur - 24, m + 7, str(DESTINATIONS[f[3]]) + " →", 17, Charte.IVOIRE_2, 214, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE
