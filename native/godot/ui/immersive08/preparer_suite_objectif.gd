extends RefCounted
## « Préparer la suite » › Objectif tactique : touches ou mêlées gagnées, ou pénalités, avec une cible à régler ; puis la
## mesure de chaque match joué depuis ce choix, face à la cible, et ses moments (minute par minute) au clic.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Survol = preload("res://ui/survol_ligne.gd")
const HAUT := 212.0
## [mesure, titre, cible proposée, plus petite, plus grande, pas]
const CHOIX := [["lineouts", "Touches gagnées", 85, 50, 100, 5], ["scrums", "Mêlées gagnées", 80, 50, 100, 5], ["penalties", "Pénalités", 8, 2, 20, 1]]

static func construire(page: Control) -> void:
	var but: Variant = page.data.get("goal")
	for i in CHOIX.size(): _choix(page, i, but)
	if but is Dictionary: _suivi(page, but)
	else: Kit.texte(page, 1124, 330, "Choisis un objectif : il se suit match après match.", Charte.IVOIRE_2, 1400, 22, HORIZONTAL_ALIGNMENT_CENTER).name = "SuiteObjectifVide"

static func _choix(page: Control, i: int, but: Variant) -> void:
	var c: Array = CHOIX[i]
	var w := (2248.0 - 32.0) / 3.0
	var actif: bool = but is Dictionary and but.metric == c[0]
	var cibles: Dictionary = page.e.get_or_add("cibles", {})
	var cible := float(cibles.get(c[0], but.target if actif else c[2]))
	var bloc := D.rect(page, Rect2(i * (w + 16), 70, w, 128), Charte.BANDEAU if actif else Charte.PANNEAU, Charte.RAYON_CARTE, Charte.IVOIRE if actif else Charte.FILET)
	bloc.name = "SuiteObjectif_" + str(c[0])
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	Kit.titre(bloc, 28, 54, c[1], 34, 480).add_theme_font_override("font", Charte.TITRE_GRAS)
	var pct: bool = c[0] != "penalties"
	Kit.texte(bloc, 28, 100, "Au moins" if pct else "Au plus", Charte.IVOIRE_2, 90, 20)
	var valeur := page.gras(Kit.texte(bloc, 216, 101, _valeur(cible, pct), Charte.IVOIRE, 90, 24, HORIZONTAL_ALIGNMENT_CENTER)) as Label
	valeur.name = "SuiteCible_" + str(c[0])
	if not pct: Kit.texte(bloc, 322, 100, "par match", Charte.IVOIRE_2, 110, 20)
	if not page.modifiable: return
	var regler := func(sens: int):
		cibles[c[0]] = clampf(cible + sens * float(c[5]), c[3], c[4])
		page.app._render()
	var moins := Kit.bouton_ivoire(bloc, Rect2(122, 72, 44, 42), "–", regler.bind(-1), "SuiteCibleMoins_" + str(c[0]))
	moins.accessibility_name = "Baisser la cible : " + str(c[1]).to_lower()
	var plus := Kit.bouton_ivoire(bloc, Rect2(266, 72, 44, 42), "+", regler.bind(1), "SuiteCiblePlus_" + str(c[0]))
	plus.accessibility_name = "Relever la cible : " + str(c[1]).to_lower()
	if actif and is_equal_approx(cible, float(but.target)):
		var pilule := D.rect(bloc, Rect2(w - 170, 44, 146, 38), Charte.PANNEAU, Charte.RAYON_PILULE)
		D.text(pilule, 73, 26, "En cours", 18, Charte.V, 600, 140, HORIZONTAL_ALIGNMENT_CENTER, true).name = "SuiteObjectifEnCours"
		return
	Kit.bouton_ivoire(bloc, Rect2(w - 194, 42, 170, 44), "Changer" if actif else "Choisir", func():
		cibles.erase(c[0])
		page.app._command("manager_plan_goal", {"context": page.data.get("context", {}).duplicate(true), "metric": c[0], "target": cible}), "SuiteObjectifChoisir_" + str(c[0]))

static func _valeur(v: float, pct: bool) -> String:
	var texte := str(roundi(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, .1)).replace(".", ",")
	return texte + " %" if pct else texte

static func _tenu(v: float, but: Dictionary) -> bool:
	return v <= float(but.target) if but.metric == "penalties" else v >= float(but.target)

static func _suivi(page: Control, but: Dictionary) -> void:
	var pct: bool = but.metric != "penalties"
	var joues: Array = but.get("rows", []).duplicate()
	joues.reverse()
	var ouvert := clampi(int(page.e.get("moment", 0)), 0, maxi(0, joues.size() - 1))
	var large := 2248.0 if joues.is_empty() else 1500.0
	var venir: Array = page.matchs()
	var bas: float = page.h - HAUT if not joues.is_empty() else minf(page.h - HAUT, 110.0 + venir.size() * 130.0 + 90.0)
	var bloc := D.rect(page, Rect2(0, HAUT, large, bas), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	bloc.name = "SuiteObjectifSuivi"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	Kit.titre(bloc, 28, 46, "Match après match", 28, 500)
	var resume := "Compté à partir du prochain match"
	if but.get("value") != null: resume = "%s en moyenne sur %d match%s" % [_valeur(snappedf(float(but.value), .1), pct), int(but.measuredMatches), "s" if int(but.measuredMatches) > 1 else ""]
	Kit.texte(bloc, large - 28, 44, resume, Charte.IVOIRE_2 if but.get("value") == null else Charte.V if _tenu(float(but.value), but) else Charte.D, large - 560, 20, HORIZONTAL_ALIGNMENT_RIGHT).name = "SuiteObjectifMoyenne"
	var x0 := 560.0
	var lb := large - x0 - 210.0
	var fond := 100.0 if pct else 20.0
	var xc := x0 + lb * clampf(float(but.target) / fond, 0, 1)
	var defil := ScrollContainer.new()
	defil.name = "SuiteObjectifDefilement"
	defil.follow_focus = true
	defil.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bloc.add_child(defil)
	D.place(defil, Rect2(0, 74, large, bas - 74 - 66))
	var corps := Control.new()
	corps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	corps.custom_minimum_size = Vector2(10, C.px(130.0 * (joues.size() + venir.size())))
	defil.add_child(corps)
	for k in joues.size() + venir.size():
		var joue: bool = k >= venir.size()
		var ligne: Control
		if joue:
			var b := Button.new()
			b.name = "SuiteObjectifMatch%d" % (k - venir.size())
			Survol.appliquer(b, k - venir.size() == ouvert, Color.TRANSPARENT, page.app.accent)
			b.pressed.connect(func():
				page.e.moment = k - venir.size()
				page.app._render())
			ligne = b
		else:
			ligne = Control.new()
			ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		corps.add_child(ligne)
		D.place(ligne, Rect2(8, k * 130.0, large - 32, 126))
		var row: Dictionary = joues[k - venir.size()] if joue else venir[k]
		var chez_nous: bool = bool(row.get("home", false)) if joue else int(row.home.id) == int(page.app.model.club.id)
		var nom: String = str(row.get("opponentName", "Adversaire")) if joue else G.club_name(row.away if chez_nous else row.home)
		if not joue:
			var blason := G.crest(row.away if chez_nous else row.home, C.px(80))
			ligne.add_child(blason)
			D.place(blason, Rect2(20, 22, 80, 84))
			blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			var score: Variant = row.get("score")
			if score is Array and score.size() == 2:
				var nous := int(score[0 if chez_nous else 1])
				var eux := int(score[1 if chez_nous else 0])
				D.text(ligne, 60, 72, "%d-%d" % [nous, eux], 30, Charte.V if nous > eux else Charte.PERTE if nous < eux else Charte.IVOIRE, 800, 110, HORIZONTAL_ALIGNMENT_CENTER)
		Kit.texte(ligne, 120, 58, nom, Charte.IVOIRE, 410, 20)
		Kit.texte(ligne, 120, 92, ("" if joue else page.date(str(row.get("date", ""))) + " · ") + ("Domicile" if chez_nous else "Extérieur"), Charte.IVOIRE_2, 410, 18)
		D.rect(ligne, Rect2(x0 - 8, 50, lb, 28), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		var v: Variant = row.get("value") if joue else null
		if v != null:
			var teinte: Color = Charte.V if _tenu(float(v), but) else Charte.D
			D.rect(ligne, Rect2(x0 - 8, 50, maxf(28.0, lb * clampf(float(v) / fond, 0, 1)), 28), teinte, Charte.RAYON_PILULE)
			page.gras(Kit.texte(ligne, large - 60, 73, _valeur(snappedf(float(v), .1), pct), teinte, 150, 22, HORIZONTAL_ALIGNMENT_RIGHT))
		else: Kit.texte(ligne, large - 60, 72, "Non mesuré" if joue else "À jouer", Charte.IVOIRE_2, 150, 18, HORIZONTAL_ALIGNMENT_RIGHT)
		D.rect(ligne, Rect2(xc - 10, 34, 4, 60), Charte.DORE)
	D.text(bloc, xc, bas - 26, "Cible %s" % _valeur(float(but.target), pct), 20, Charte.D, 700, 240, HORIZONTAL_ALIGNMENT_CENTER, true).name = "SuiteObjectifCible"
	if not joues.is_empty(): _moments(page, joues[ouvert], Rect2(1524, HAUT, 724, bas))

static func _moments(page: Control, row: Dictionary, zone: Rect2) -> void:
	var bloc := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	bloc.name = "SuiteObjectifMoments"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	page.titre(bloc, 28, 46, "Contre " + str(row.get("opponentName", "l’adversaire")), zone.size.x - 56, 28)
	var defil := ScrollContainer.new()
	defil.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defil.focus_mode = Control.FOCUS_ALL
	bloc.add_child(defil)
	D.place(defil, Rect2(28, 74, zone.size.x - 42, zone.size.y - 90))
	var pile := C.v(12)
	pile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defil.add_child(pile)
	var moments: Array = row.get("events", [])
	if moments.is_empty(): pile.add_child(C.wrap("Rien à signaler", 20, Charte.IVOIRE_2))
	for m: Dictionary in moments:
		var minute := "%s′ · " % str(int(m.minute)) if m.get("minute") != null else ""
		pile.add_child(C.wrap(minute + str(m.get("text", "")), 19, Charte.IVOIRE))
