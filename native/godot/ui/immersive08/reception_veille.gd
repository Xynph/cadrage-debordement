extends RefCounted
## Réception : courrier « veille du derby » (Gabi, la veille d'un match contre un rival désigné), propositions visuelles
## du 19/12/2026 à faire choisir par Léo. CD_VEILLE_VARIANTE = A (lettre de Gabi + bandeau du duel), B (trois tuiles :
## Gabi, tribunes, dernier duel) ou C (lettre courte + tableau des derniers derbys) ; absente = lettre actuelle.
## Données : mails[].vars du moteur (club-mail.cjs `veille_derby` : dernier score, cinq derniers, bilan) et, pour le
## tableau, les rencontres du registre (clubLife.clubWorld.pairs[].meetings). Rien n'est calculé ni inventé ici.
## Écho au tableau des duels (Compétitions › Rivalités) : `echo`, trois traitements discrets selon la même variable.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Portrait = preload("res://guide/coach_portrait.gd")
const Arbitre = preload("res://ui/immersive08/reception_arbitre.gd")

const TYPE := "veille_derby"
const ISSUES := {"V": Charte.GAIN, "N": Charte.GRIS_VERT, "D": Charte.PERTE}
const PHASES := {"league": "Championnat", "pool": "Poules", "barrage": "Barrage", "r16": "Huitième", "quarter": "Quart", "semi": "Demi-finale", "final": "Finale"}

static func variante() -> String:
	var v := OS.get_environment("CD_VEILLE_VARIANTE").strip_edges().to_upper()
	return v if v in ["A", "B", "C"] else ""

# --- Courrier ---------------------------------------------------------------------------------------------------

## Bloc qui remplace la lettre (null : variante absente ou autre courrier). `largeur` en unités du gabarit.
## `place` : hauteur disponible sous l'en-tête (unités) ; le bloc s'y loge sans défiler.
static func bloc_mail(app: Control, message: Dictionary, largeur: float, place: float = 600.0) -> Control:
	var v := variante()
	var mail: Variant = message.get("club_mail")
	if v.is_empty() or not mail is Dictionary or str(mail.get("type", "")) != TYPE or not mail.get("vars") is Dictionary: return null
	var f := faits(app, mail)
	var bloc := Control.new()
	bloc.name = "InboxVeille" + v
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	var haut := clampf(place - 34.0, 330.0, {"A": 560.0, "B": 560.0, "C": 580.0}[v])
	match v:
		"A": haut = _a(app, message, bloc, f, largeur, haut)
		"B": haut = _b(app, message, bloc, f, largeur, haut)
		"C": haut = _c(app, message, bloc, f, largeur, haut)
	bloc.custom_minimum_size = Vector2(C.px(largeur), C.px(haut))
	bloc.set_meta("hauteur_px", float(C.px(haut)))
	# Règle : ni bulle ni son au survol (les textes et blasons du gabarit en posent d'office).
	for noeud: Node in bloc.find_children("*", "Control", true, false): (noeud as Control).tooltip_text = ""
	return bloc

## Faits du courrier, tels que le moteur les a écrits.
static func faits(app: Control, mail: Dictionary) -> Dictionary:
	var v: Dictionary = mail.vars
	var own: Variant = app.model.get("club", {}).get("id")
	var opp: Variant = mail.get("club")
	var passe := v.has("dernierPour") and v.has("dernierContre")
	var nous := Arbitre._club(app, own)
	if nous.is_empty(): nous = app.model.get("club", {})
	return {"own": own, "opp": opp, "nous": nous, "eux": Arbitre._club(app, opp), "adversaire": str(v.get("adversaire", "")),
		"gabi": str(v.get("gabi", "")), "supporters": str(v.get("supporters", "")), "passe": passe,
		"pour": int(v.get("dernierPour", 0)), "contre": int(v.get("dernierContre", 0)), "date": court(str(v.get("dernierDate", ""))),
		"cinq": str(v.get("cinq", "")) if passe else "", "bv": int(v.get("bilanV", 0)), "bn": int(v.get("bilanN", 0)), "bd": int(v.get("bilanD", 0)),
		"suivant": _suivant(app, opp)}

static func court(iso: String) -> String:
	return "%s/%s" % [iso.substr(8, 2), iso.substr(5, 2)] if iso.length() >= 10 else ""

## Rencontre de demain contre ce club (calendrier du modèle) : {lieu} ou {}.
static func _suivant(app: Control, opp: Variant) -> Dictionary:
	var fixtures: Array = app.model.get("calendar", [])
	var own: Variant = app.model.get("club", {}).get("id")
	var choisi := {}
	for f: Variant in fixtures:
		if not f is Dictionary or f.get("played", false): continue
		var home: Dictionary = f.get("home", {}) if f.get("home") is Dictionary else {}
		var away: Dictionary = f.get("away", {}) if f.get("away") is Dictionary else {}
		var contre := (_meme(home.get("id"), own) and _meme(away.get("id"), opp)) or (_meme(away.get("id"), own) and _meme(home.get("id"), opp))
		if contre and (choisi.is_empty() or str(f.get("date", "")) < str(choisi.get("date", ""))): choisi = f
	if choisi.is_empty(): return {}
	var dom: bool = _meme(choisi.get("home", {}).get("id"), own)
	return {"lieu": "Terrain neutre" if choisi.get("neutral", false) else ("Domicile" if dom else "Extérieur"), "date": str(choisi.get("date", ""))}

static func _meme(a: Variant, b: Variant) -> bool:
	return a != null and b != null and str(G.n(a)) == str(G.n(b))

## Duel du registre (meetings) entre notre club et l'adversaire.
static func duel(app: Control, opp: Variant) -> Dictionary:
	var own: Variant = app.model.get("club", {}).get("id")
	for p: Variant in app.model.get("clubLife", {}).get("clubWorld", {}).get("pairs", []):
		if not p is Dictionary: continue
		if (_meme(p.get("a"), own) and _meme(p.get("b"), opp)) or (_meme(p.get("b"), own) and _meme(p.get("a"), opp)): return p
	return {}

# --- Actions (clic direct) --------------------------------------------------------------------------------------

static func _rivalites(app: Control, f: Dictionary) -> void:
	var a := mini(int(f.own), int(f.opp))
	var b := maxi(int(f.own), int(f.opp))
	app.management_ui["rivalry"] = {"selected_pair": "%d:%d" % [a, b]}
	app._navigate("Rivalités")

static func _club(app: Control, id: Variant) -> void:
	if is_instance_valid(app.navigation_controller): app.navigation_controller.open_entity({"kind": "club", "id": str(G.n(id))})

static func _lien(cible: Control, action: Callable, id: String, libelle: String) -> void:
	var b := R.cliquable(cible, action, id, libelle)
	b.tooltip_text = ""

# --- Pièces communes --------------------------------------------------------------------------------------------

## Écusson cliquable (fiche du club).
static func _ecusson(app: Control, parent: Control, club: Dictionary, id: Variant, zone: Rect2, nom: String) -> void:
	var cadre := Control.new()
	cadre.name = nom
	parent.add_child(cadre)
	D.place(cadre, zone)
	Arbitre._blason(cadre, club, Rect2(Vector2.ZERO, zone.size))
	_lien(cadre, _club.bind(app, id), nom + "Lien", "Fiche · " + G.club_name(club))

## Cinq derniers duels, le plus récent à gauche : une pastille ronde par issue, lettre dedans (couleur + mot).
static func _cinq(parent: Control, x: float, y: float, cinq: String, cote: float, ecart: float) -> float:
	for i in cinq.length():
		var issue := cinq[i]
		var rond := D.rect(parent, Rect2(x + i * (cote + ecart), y, cote, cote), ISSUES.get(issue, Charte.GRIS_VERT), Charte.RAYON_PILULE)
		rond.name = "VeillePastille%d" % i
		rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(rond, cote / 2.0, cote / 2.0 + cote * .26, issue, int(cote * .62), Charte.PANNEAU, 800, cote, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cinq.length() * (cote + ecart) - ecart

## Gabi en buste, détouré.
static func _gabi(parent: Control, zone: Rect2, cadrage: String = "portrait") -> Control:
	var cadre := Control.new()
	cadre.name = "VeilleGabi"
	cadre.clip_contents = true
	parent.add_child(cadre)
	D.place(cadre, zone)
	var p := Portrait.new()
	p.framing = cadrage
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(p)
	D.place(p, Rect2(Vector2.ZERO, zone.size))
	return cadre

## Texte qui passe à la ligne dans `zone` (unités du gabarit).
static func _phrase(parent: Control, zone: Rect2, texte: String, taille: int, couleur: Color, poids: int = 600, nom: String = "") -> Label:
	var l := C.wrap(texte, taille, couleur, false, poids)
	if not nom.is_empty(): l.name = nom
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	D.place(l, zone)
	return l

static func _score(parent: Control, cx: float, base: float, f: Dictionary, taille: int, demi: float = 200.0) -> Label:
	var l := D.text(parent, cx, base, "%d – %d" % [f.pour, f.contre], taille, Charte.IVOIRE, 800, 2.0 * demi, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", Charte.TITRE_FICHE)
	l.name = "VeilleScore"
	return l

## Bilan V · N · D en trois chiffres colorés (chiffre + lettre).
static func _bilan(parent: Control, x: float, base: float, f: Dictionary, taille: int, pas: float) -> void:
	var specs := [[f.bv, "V", Charte.GAIN], [f.bn, "N", Charte.GRIS_VERT], [f.bd, "D", Charte.PERTE]]
	for i in 3:
		var l := D.text(parent, x + i * pas, base, "%d %s" % [int(specs[i][0]), specs[i][1]], taille, specs[i][2], 800, pas - 8)
		l.name = "VeilleBilan" + str(specs[i][1])

# --- A : lettre de Gabi + bandeau du duel -------------------------------------------------------------------------

static func _a(app: Control, message: Dictionary, bloc: Control, f: Dictionary, l: float, h: float) -> float:
	var hp := clampf(h * .34, 124.0, 210.0)
	# Lettre crème courte : Gabi en buste, sa phrase, le mot des tribunes.
	var papier := D.rect(bloc, Rect2(0, 0, l, hp), Charte.PAPIER, Charte.RAYON_CARTE)
	papier.name = "VeillePapier"
	papier.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_gabi(papier, Rect2(18, 6, hp - 6, hp - 6))
	_lien(papier.get_node("VeilleGabi"), func(): app._navigate("Préparation"), "VeilleGabiLien", "Préparer le match")
	var x := hp + 34.0
	_phrase(papier, Rect2(x, 22, l - x - 30, hp * .5), f.gabi, 34, Charte.ENCRE, 700, "VeilleGabiPhrase")
	_phrase(papier, Rect2(x, hp * .56, l - x - 30, hp * .42), f.supporters, 27, Charte.ENCRE_2, 600, "VeilleSupporters")
	# Bandeau du duel, sur fond sombre : écussons, dernier score, cinq derniers, bilan ; un clic mène au tableau des duels.
	var y := hp + 16.0
	var hb := h - y
	var bandeau := D.rect(bloc, Rect2(0, y, l, hb), Charte.BANDEAU, Charte.RAYON_CARTE)
	bandeau.name = "VeilleBandeau"
	_lien(bandeau, _rivalites.bind(app, f), "VeilleBandeauLien", "Rivalités")
	var suivant: Dictionary = f.suivant
	D.text(bandeau, 28, 42, ("DERNIER DUEL · " + f.date) if f.passe and not str(f.date).is_empty() else "DERNIER DUEL" if f.passe else "PREMIER DUEL", 24, Charte.IVOIRE_2, 700, 520).name = "VeilleSurtitre"
	if not suivant.is_empty():
		var demain := "DEMAIN · " + str(suivant.lieu).to_upper()
		R.pastille(bandeau, l - 28 - R.largeur(demain, 22) - 26, 42, demain, Charte.DORE, "", "VeilleDemain", 22)
	# Rangée du duel : place réservée en bas pour les cinq derniers et le bilan.
	var bas_h := 64.0
	var cote := clampf(hb - 60.0 - bas_h - 16.0, 56.0, 124.0)
	var cy := 56.0
	var milieu := cy + cote / 2.0
	_ecusson(app, bandeau, f.nous, f.own, Rect2(36, cy, cote, cote), "VeilleEcussonNous")
	D.text(bandeau, 36 + cote + 20, milieu + 11, G.club_name(f.nous), 30, Charte.VERT_CLAIR, 700, 340).name = "VeilleNomNous"
	_ecusson(app, bandeau, f.eux, f.opp, Rect2(l - 36 - cote, cy, cote, cote), "VeilleEcussonEux")
	D.text(bandeau, l - 36 - cote - 20, milieu + 11, G.club_name(f.eux), 30, Charte.IVOIRE, 700, 340, HORIZONTAL_ALIGNMENT_RIGHT).name = "VeilleNomEux"
	var ligne := hb - bas_h
	D.line(bandeau, Vector2(28, ligne), Vector2(l - 28, ligne), Charte.FILET)
	var base := ligne + bas_h / 2.0 + 10.0
	if f.passe:
		_score(bandeau, l / 2.0, milieu + 34, f, int(clampf(cote * .78, 64, 96)))
		D.text(bandeau, 28, base, "5 DERNIERS", 24, Charte.IVOIRE_2, 700, 200)
		_cinq(bandeau, 196, ligne + (bas_h - 42.0) / 2.0, f.cinq, 42, 12)
	else:
		var t := D.text(bandeau, l / 2.0, milieu + 24, "PREMIER DUEL", int(clampf(cote * .6, 48, 72)), Charte.IVOIRE, 800, 600, HORIZONTAL_ALIGNMENT_CENTER)
		t.add_theme_font_override("font", Charte.TITRE_FICHE)
		t.name = "VeillePremier"
	D.text(bandeau, l - 470, base, "BILAN", 24, Charte.IVOIRE_2, 700, 110)
	_bilan(bandeau, l - 350, base + 2, f, 32, 108)
	return h

# --- B : trois tuiles (Gabi, tribunes, dernier duel) ------------------------------------------------------------

static func _b(app: Control, message: Dictionary, bloc: Control, f: Dictionary, l: float, h: float) -> float:
	var ecart := 20.0
	var w := (l - 2 * ecart) / 3.0
	# Gabi.
	var t1 := D.rect(bloc, Rect2(0, 0, w, h), Charte.PANNEAU_3, Charte.RAYON_CARTE)
	t1.name = "VeilleTuileGabi"
	t1.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	D.text(t1, 24, 42, "GABI", 24, Charte.IVOIRE_2, 700, w - 48)
	var g := clampf(h * .46, 150.0, 260.0)
	_gabi(t1, Rect2((w - g) / 2.0, 52, g, g))
	_phrase(t1, Rect2(24, 66 + g, w - 48, h - 66 - g - 12), f.gabi, 30, Charte.IVOIRE, 700, "VeilleGabiPhrase")
	_lien(t1, func(): app._navigate("Préparation"), "VeilleTuileGabiLien", "Préparer le match")
	# Tribunes : notre stade, le mot des supporters.
	var t2 := D.rect(bloc, Rect2(w + ecart, 0, w, h), Charte.PANNEAU_3, Charte.RAYON_CARTE)
	t2.name = "VeilleTuileTribunes"
	t2.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var photo := G.club_picture(f.nous, "stadium", true)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t2.add_child(photo)
	D.place(photo, Rect2(0, 0, w, h * .5))
	D.text(t2, 24, 42, "TRIBUNES", 24, Charte.IVOIRE, 700, w - 48)
	var suivant: Dictionary = f.suivant
	if not suivant.is_empty(): R.pastille(t2, 24, h * .5 - 26, "DEMAIN · " + str(suivant.lieu).to_upper(), Charte.DORE, "", "VeilleDemain", 22)
	_phrase(t2, Rect2(24, h * .5 + 20, w - 48, h * .5 - 32), f.supporters, 30, Charte.IVOIRE, 700, "VeilleSupporters")
	_lien(t2, _club.bind(app, f.own), "VeilleTuileTribunesLien", "Notre club")
	# Dernier duel.
	var t3 := D.rect(bloc, Rect2(2 * (w + ecart), 0, w, h), Charte.PANNEAU_3, Charte.RAYON_CARTE)
	t3.name = "VeilleTuileDuel"
	t3.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_lien(t3, _rivalites.bind(app, f), "VeilleTuileDuelLien", "Rivalités")
	D.text(t3, 24, 42, ("DERNIER DUEL · " + f.date) if f.passe and not str(f.date).is_empty() else "DERNIER DUEL" if f.passe else "PREMIER DUEL", 24, Charte.IVOIRE_2, 700, w - 48).name = "VeilleSurtitre"
	var cote := clampf(h * .19, 76.0, 104.0)
	var cy := 62.0
	_ecusson(app, t3, f.nous, f.own, Rect2(24, cy, cote, cote), "VeilleEcussonNous")
	_ecusson(app, t3, f.eux, f.opp, Rect2(w - 24 - cote, cy, cote, cote), "VeilleEcussonEux")
	D.text(t3, 24 + cote + 12, cy + cote / 2.0 + 10, str(G.club_abbr(f.nous)), 28, Charte.VERT_CLAIR, 700, 90)
	D.text(t3, w - 24 - cote - 12, cy + cote / 2.0 + 10, str(G.club_abbr(f.eux)), 28, Charte.IVOIRE, 700, 90, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := cy + cote + 8.0
	if f.passe:
		_score(t3, w / 2.0, y + 62, f, 70, w / 2.0 - 24.0)
	else:
		var t := D.text(t3, w / 2.0, y + 58, "PREMIER DUEL", 52, Charte.IVOIRE, 800, w, HORIZONTAL_ALIGNMENT_CENTER)
		t.add_theme_font_override("font", Charte.TITRE_FICHE)
		t.name = "VeillePremier"
	y += 84.0
	D.line(t3, Vector2(24, y), Vector2(w - 24, y), Charte.FILET)
	if f.passe:
		var cote_p := 44.0
		var large := 5 * cote_p + 4 * 12.0
		_cinq(t3, (w - large) / 2.0, y + 20, f.cinq, cote_p, 12)
		y += 20 + cote_p
	D.text(t3, 24, y + 52, "BILAN", 24, Charte.IVOIRE_2, 700, 110)
	_bilan(t3, w - 24 - 3 * 92.0, y + 54, f, 30, 92)
	return h

# --- C : lettre courte + tableau des derniers derbys ------------------------------------------------------------

## Libellé d'une rencontre lu dans son identifiant (« Championnat · J4 »).
static func _rencontre(id: String) -> String:
	var parts := id.split(":")
	if parts.size() < 3: return "Rencontre"
	var label: String = PHASES.get(parts[2], "Rencontre")
	if parts[2] in ["league", "pool"] and parts.size() >= 5: label += " · J%d" % (int(parts[parts.size() - 2]) + 1)
	return label

static func _c(app: Control, message: Dictionary, bloc: Control, f: Dictionary, l: float, h: float) -> float:
	var lg := 470.0
	# Lettre courte : Gabi, sa phrase, les tribunes.
	var papier := D.rect(bloc, Rect2(0, 0, lg, h), Charte.PAPIER, Charte.RAYON_CARTE)
	papier.name = "VeillePapier"
	papier.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var g := clampf(h * .36, 120.0, 230.0)
	_gabi(papier, Rect2((lg - g) / 2.0, 10, g, g))
	_lien(papier.get_node("VeilleGabi"), func(): app._navigate("Préparation"), "VeilleGabiLien", "Préparer le match")
	var reste := h - g - 30.0
	_phrase(papier, Rect2(28, g + 14, lg - 56, reste * .6), f.gabi, 28, Charte.ENCRE, 700, "VeilleGabiPhrase")
	_phrase(papier, Rect2(28, g + 14 + reste * .6, lg - 56, reste * .4), f.supporters, 24, Charte.ENCRE_2, 600, "VeilleSupporters")
	# Tableau des derniers derbys (style classement du Bureau) : en-tête, prochaine rencontre en tête, puis les duels.
	var x := lg + 20.0
	var w := l - x
	var tab := D.rect(bloc, Rect2(x, 0, w, h), Charte.PANNEAU_3, Charte.RAYON_CARTE)
	tab.name = "VeilleTableau"
	_lien(tab, _rivalites.bind(app, f), "VeilleTableauLien", "Rivalités")
	D.text(tab, 24, 44, "DERNIERS DERBYS", 28, Charte.IVOIRE, 700, 360).name = "VeilleSurtitre"
	_bilan(tab, w - 24 - 3 * 92.0, 44, f, 28, 92)
	# Colonnes (repères des lignes, décalées de 12) : nous, score, eux, sans chevauchement.
	var xn := w * .46
	var xs := xn + 64.0
	var xe := xs + 170.0
	var lr := xn - 130.0
	var colonnes := [[24, "DATE"], [130, "RENCONTRE"], [xn + 4, "NOUS"], [xs + 12, "SCORE"], [xe + 12, "EUX"]]
	for c: Array in colonnes: D.text(tab, c[0], 86, c[1], 22, Charte.IVOIRE_3, 600, 180)
	var lignes := _lignes(app, f)
	var suivant: Dictionary = f.suivant
	var n := mini(5, lignes.size()) + (0 if suivant.is_empty() else 1)
	var ligne := clampf((h - 104.0 - 70.0) / maxf(6.0, float(n)), 46.0, 62.0)
	var y := 100.0
	if not suivant.is_empty():
		var rang := D.rect(tab, Rect2(12, y, w - 24, ligne), Charte.VOILE_DORE, Charte.RAYON_PETIT)
		rang.name = "VeilleLigneDemain"
		rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.rect(rang, Rect2(0, 0, 5, ligne), Charte.DORE).mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(rang, 12, ligne / 2.0 + 9, "Demain", 24, Charte.DORE, 700, 100)
		D.text(rang, 118, ligne / 2.0 + 9, str(suivant.lieu), 24, Charte.IVOIRE, 600, lr)
		_ecusson(app, rang, f.nous, f.own, Rect2(xn, (ligne - 40) / 2.0, 40, 40), "VeilleLigneNous")
		D.text(rang, xs + 60, ligne / 2.0 + 9, "—", 26, Charte.IVOIRE_2, 800, 120)
		_ecusson(app, rang, f.eux, f.opp, Rect2(xe, (ligne - 40) / 2.0, 40, 40), "VeilleLigneEux")
		D.text(rang, xe + 50, ligne / 2.0 + 9, str(G.club_abbr(f.eux)), 24, Charte.IVOIRE, 700, 160)
		y += ligne
	if lignes.is_empty():
		R.pastille(tab, 24, y + 46, "Premier duel", Charte.GRIS_VERT, "tactic", "VeillePremier", 24)
	for i in mini(5, lignes.size()):
		var m: Dictionary = lignes[i]
		var rang := Control.new()
		rang.name = "VeilleLigne%d" % i
		rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.add_child(rang)
		D.place(rang, Rect2(12, y, w - 24, ligne))
		D.line(rang, Vector2(0, 0), Vector2(w - 24, 0), Color(Charte.IVOIRE, .06)).mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(rang, 12, ligne / 2.0 + 9, str(m.date), 24, Charte.IVOIRE_2, 600, 100)
		D.text(rang, 118, ligne / 2.0 + 9, str(m.label), 24, Charte.IVOIRE, 600, lr)
		_ecusson(app, rang, f.nous, f.own, Rect2(xn, (ligne - 40) / 2.0, 40, 40), "VeilleLigneNous%d" % i)
		var couleur: Color = ISSUES.get(str(m.issue), Charte.GRIS_VERT)
		var score := D.rect(rang, Rect2(xs, (ligne - 40) / 2.0, 150, 40), couleur, Charte.RAYON_PILULE)
		score.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(score, 75, 29, "%s · %d–%d" % [m.issue, int(m.pour), int(m.contre)], 24, Charte.PANNEAU, 800, 146, HORIZONTAL_ALIGNMENT_CENTER)
		_ecusson(app, rang, f.eux, f.opp, Rect2(xe, (ligne - 40) / 2.0, 40, 40), "VeilleLigneEux%d" % i)
		D.text(rang, xe + 50, ligne / 2.0 + 9, str(G.club_abbr(f.eux)), 24, Charte.IVOIRE, 700, 160)
		y += ligne
	# Pied du tableau : tension du duel en mot seul (pas de chiffre caché).
	var tension := int(duel(app, f.opp).get("heat", duel(app, f.opp).get("tension", -1)))
	if tension >= 0:
		var niveau: Array = load("res://ui/immersive08/competition_rivalites.gd").level(tension)
		var py := h - 62.0
		D.line(tab, Vector2(24, py), Vector2(w - 24, py), Charte.FILET)
		D.text(tab, 24, py + 42, "TENSION", 24, Charte.IVOIRE_2, 700, 130)
		if not niveau.is_empty(): R.pastille(tab, 160, py + 42, str(niveau[1]).to_upper(), niveau[2], "", "VeilleNiveau", 22)
	return h

## Derniers duels, du plus récent : rencontres du registre, sinon le dernier score du courrier.
static func _lignes(app: Control, f: Dictionary) -> Array:
	var p := duel(app, f.opp)
	var out: Array = []
	var bas := mini(int(f.own), int(f.opp))
	for m: Variant in p.get("meetings", []):
		if not m is Array or (m as Array).size() < 6: continue
		var nous_bas := int(f.own) == bas
		var pour := int(m[3] if nous_bas else m[4])
		var contre := int(m[4] if nous_bas else m[3])
		var issue := "N" if m[5] == null else ("V" if _meme(m[5], f.own) else "D")
		out.append({"date": court(str(m[1])), "label": _rencontre(str(m[2])), "pour": pour, "contre": contre, "issue": issue})
	if out.is_empty() and f.passe:
		out.append({"date": f.date, "label": "Dernier duel", "pour": f.pour, "contre": f.contre, "issue": str(f.cinq).substr(0, 1)})
	return out

# --- Écho au tableau des duels ----------------------------------------------------------------------------------

## Ligne d'un duel marqué « veille » (courrier reçu, match demain) : A pastille « Demain » à la place de la date,
## B liseré doré et voile de la ligne, C point doré sur l'écusson adverse. Rien sans variante ni sans `veille`.
static func echo(row: Control, pair: Dictionary, at: Dictionary, date: Button, largeur: float, hauteur: float) -> void:
	var v := variante()
	if v.is_empty() or not pair.get("veille", false): return
	match v:
		"A":
			if date == null: return
			date.text = "Demain"
			date.name = date.name + "Demain"
			for look: String in ["normal", "hover", "pressed", "focus"]:
				var s := date.get_theme_stylebox(look).duplicate() as StyleBoxFlat
				if s == null: continue
				s.bg_color = Charte.VOILE_DORE if look == "normal" else Charte.VOILE_DORE.lightened(.08)
				s.border_color = Charte.DORE
				s.set_border_width_all(maxi(1, C.px(1.5)))
				date.add_theme_stylebox_override(look, s)
			for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: date.add_theme_color_override(key, Charte.DORE)
			date.tooltip_text = ""
		"B":
			var voile := D.rect(row, Rect2(0, 0, largeur, hauteur), Charte.VOILE_DORE)
			voile.name = "RivalryVeilleVoile"
			voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.move_child(voile, 0)
			var lisere := D.rect(row, Rect2(0, 0, 6, hauteur), Charte.DORE)
			lisere.name = "RivalryVeilleLisere"
			lisere.mouse_filter = Control.MOUSE_FILTER_IGNORE
		"C":
			var point := D.rect(row, Rect2(float(at.b) + 26, 12, 16, 16), Charte.DORE, Charte.RAYON_PILULE)
			point.name = "RivalryVeillePoint"
			point.mouse_filter = Control.MOUSE_FILTER_IGNORE
