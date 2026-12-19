extends RefCounted
## Réception : courrier « veille du derby » (Gabi, la veille d'un match contre un rival désigné) : lettre crème de
## Gabi + bandeau du dernier duel (écussons, score, cinq derniers, bilan). Choix de Léo, 19/12/2026.
## Données : mails[].vars du moteur (club-mail.cjs `veille_derby`). Rien n'est calculé ni inventé ici.
## Écho au tableau des duels (Compétitions › Rivalités) : `echo`, pastille « Demain » à la place de la date.
extends RefCounted
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Portrait = preload("res://guide/coach_portrait.gd")
const Arbitre = preload("res://ui/immersive08/reception_arbitre.gd")

const TYPE := "veille_derby"
const ISSUES := {"V": Charte.GAIN, "N": Charte.GRIS_VERT, "D": Charte.PERTE}

# --- Courrier ---------------------------------------------------------------------------------------------------

## Bloc qui remplace la lettre (null : autre courrier). `largeur` en unités du gabarit.
## `place` : hauteur disponible sous l'en-tête (unités) ; le bloc s'y loge sans défiler.
static func bloc_mail(app: Control, message: Dictionary, largeur: float, place: float = 600.0) -> Control:
	var mail: Variant = message.get("club_mail")
	if not mail is Dictionary or str(mail.get("type", "")) != TYPE or not mail.get("vars") is Dictionary: return null
	var f := faits(app, mail)
	var bloc := Control.new()
	bloc.name = "InboxVeille"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	var haut := clampf(place - 34.0, 330.0, 560.0)
	haut = _a(app, message, bloc, f, largeur, haut)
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
	D.text(bandeau, 28, 42, ("DERNIER DUEL · " + f.date) if f.passe and not str(f.date).is_empty() else "DERNIER DUEL" if f.passe else "", 24, Charte.IVOIRE_2, 700, 520).name = "VeilleSurtitre"
	if not suivant.is_empty():
		var demain := "DEMAIN · " + str(suivant.lieu).to_upper()
		R.pastille(bandeau, l - 28 - R.largeur(demain, 22) - 26, 42, demain, Charte.IVOIRE, "", "VeilleDemain", 22)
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

# --- Écho au tableau des duels ----------------------------------------------------------------------------------

## Ligne d'un duel marqué « veille » (courrier reçu, match demain) : pastille « Demain » à la place de la date.
static func echo(row: Control, pair: Dictionary, at: Dictionary, date: Button, largeur: float, hauteur: float) -> void:
	if not pair.get("veille", false) or date == null: return
	date.text = "Demain"
	date.name = date.name + "Demain"
	for look: String in ["normal", "hover", "pressed", "focus"]:
		var s := date.get_theme_stylebox(look).duplicate() as StyleBoxFlat
		if s == null: continue
		s.bg_color = Charte.PANNEAU_3 if look == "normal" else Charte.PANNEAU_3.lightened(.08)
		s.border_color = Charte.IVOIRE_2
		s.set_border_width_all(maxi(1, C.px(1.5)))
		date.add_theme_stylebox_override(look, s)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: date.add_theme_color_override(key, Charte.IVOIRE)
	date.tooltip_text = ""
