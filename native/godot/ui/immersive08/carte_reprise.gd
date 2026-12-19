extends RefCounted
## Carte de reprise de l'Accueil : « où en étais-je ? » (chantier jeu-addictif 04, idée 1 + 10).
## `resume(app)` lit le modèle DÉJÀ chargé (aucune lecture de fichier, aucun appel au moteur, rien d'écrit : une carrière
## rouverte est identique) : dernier résultat, prochain match, classement, ce qui attend une décision (courrier à traiter,
## offres à traiter, blessés) et, seulement si le modèle le porte (`meta.defiConseil`, chantier défis du conseil), le défi en cours.
## `carte(app, club)` rend la carte : quelques lignes courtes, aucune phrase, aucune promesse ; le bouton « Reprendre » reste celui de
## l'Accueil (seul aplat doré). Trois présentations (VARIANTE) proposées à Léo ; défaut = « lignes ».
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const P = preload("res://ui/immersive08/projection.gd")
const JOURS := ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]
const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const VARIANTES := ["lignes", "pastilles", "ruban"]

static func variante() -> String:
	var v := OS.get_environment("CD_REPRISE_VARIANTE")
	return v if v in VARIANTES else VARIANTES[0]

static func resume(app: Control) -> Dictionary:
	var model: Dictionary = app.model
	var club: Variant = model.get("club")
	if not club is Dictionary or club.is_empty(): return {}
	var out := {"dernier": {}, "prochain": {}, "classement": {}, "attente": [], "defi": {}}
	# Dernier résultat : celui que le moteur lit déjà pour « Précédemment » (calendrier joué).
	var p: Variant = model.get("precedemment")
	if p is Dictionary and p.get("dernier") is Dictionary:
		var d: Dictionary = p.dernier
		out.dernier = {"issue": str(d.get("issue", "")), "resultat": str(d.get("resultat", "")), "score": str(d.get("score", "")),
			"adversaire": str(d.get("adversaire", "")), "domicile": bool(d.get("domicile", true))}
	# Prochain match (l'amical passe avant la rencontre officielle, comme au Bureau).
	var suivant: Dictionary = load("res://ui/immersive08/office_bureau_socle.gd").prochain_match(model)
	if suivant.get("home") is Dictionary and suivant.get("away") is Dictionary:
		var domicile: bool = suivant.home.get("id") == club.get("id")
		var adv: Dictionary = suivant.away if domicile else suivant.home
		out.prochain = {"adversaire": str(adv.get("name", "")), "jour": jour(str(suivant.get("date", ""))), "domicile": domicile}
	out["forme"] = _forme(model, club)
	out["dernier_club"] = _dernier_club(model, club)
	out["blesses"] = _joueurs_blesses(model)
	out["adversaire_club"] = {}
	if suivant.get("home") is Dictionary and suivant.get("away") is Dictionary:
		out["adversaire_club"] = suivant.away if suivant.home.get("id") == club.get("id") else suivant.home
	out["moral"] = model.get("meta", {}).get("morale") if model.get("meta") is Dictionary else null
	var rang := int(club.get("rank", 0))
	if rang > 0 and P.standings_open(club): out.classement = {"rang": rang, "points": int(club.get("points", 0)), "equipes": _equipes(model)}
	# À décider : trois compteurs, seulement ceux qui sont au-dessus de zéro.
	var courriers := _courriers(app)
	if courriers > 0: out.attente.append({"cle": "courrier", "n": courriers, "un": "courrier", "plusieurs": "courriers"})
	var offres := _offres(model)
	if offres > 0: out.attente.append({"cle": "offre", "n": offres, "un": "offre", "plusieurs": "offres"})
	var blesses := _blesses(model)
	if blesses > 0: out.attente.append({"cle": "blessure", "n": blesses, "un": "blessé", "plusieurs": "blessés"})
	# Défi du conseil : champ optionnel, absent tant que le chantier défis n'est pas fusionné.
	var defi: Variant = model.get("meta", {}).get("defiConseil") if model.get("meta") is Dictionary else null
	if defi is Dictionary and not str(defi.get("titre", "")).is_empty():
		out.defi = {"titre": str(defi.titre), "avancement": str(defi.get("avancement", ""))}
	return out

## Les cinq derniers matchs du club, du plus ancien au plus récent : « victoire » | « nul » | « defaite ».
static func _forme(model: Dictionary, club: Dictionary) -> Array:
	var joues: Array = []
	for f: Variant in model.get("calendar", []):
		if not f is Dictionary or not f.get("played", false) or not f.get("score") is Array or (f.score as Array).size() < 2: continue
		var dom: bool = f.get("home", {}).get("id") == club.get("id")
		if not dom and f.get("away", {}).get("id") != club.get("id"): continue
		var pour := float(f.score[0] if dom else f.score[1])
		var contre := float(f.score[1] if dom else f.score[0])
		joues.append([str(f.get("date", "")), "victoire" if pour > contre else "defaite" if pour < contre else "nul", f])
	joues.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array = []
	for j: Array in joues.slice(maxi(0, joues.size() - 5)): out.append(j[1])
	return out

## Le club adverse du dernier match joué (pour son écusson) ; vide s'il n'y en a pas.
static func _dernier_club(model: Dictionary, club: Dictionary) -> Dictionary:
	var meilleur := {}
	var date := ""
	for f: Variant in model.get("calendar", []):
		if not f is Dictionary or not f.get("played", false) or str(f.get("date", "")) < date: continue
		var dom: bool = f.get("home", {}).get("id") == club.get("id")
		if not dom and f.get("away", {}).get("id") != club.get("id"): continue
		date = str(f.get("date", ""))
		meilleur = f.away if dom else f.home
	return meilleur

## Jusqu'à trois blessés (les plus longs d'abord), pour leurs visages.
static func _joueurs_blesses(model: Dictionary) -> Array:
	var liste: Array = []
	for j: Variant in model.get("squad", []):
		if j is Dictionary and (j.get("injury") is int or j.get("injury") is float) and float(j.injury) > 0: liste.append(j)
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.injury) > float(b.injury))
	return liste.slice(0, 3)

static func vide(r: Dictionary) -> bool:
	return r.is_empty() or (r.dernier.is_empty() and r.prochain.is_empty() and r.classement.is_empty() and r.attente.is_empty() and r.defi.is_empty())

static func _equipes(model: Dictionary) -> int:
	var ligue: Variant = model.get("meta", {}).get("leagueId")
	for l: Variant in model.get("leagues", []):
		if l is Dictionary and l.get("id") == ligue and l.get("rows") is Array: return (l.rows as Array).size()
	return 0

static func _courriers(app: Control) -> int:
	if app.get("Immersive") == null: return 0
	return (load("res://ui/immersive08/office_bureau_socle.gd").messages_essentiels(app).a_faire as Array).size()

static func _offres(model: Dictionary) -> int:
	var v: Variant = model.get("clubLife", {}).get("affairesTransferts") if model.get("clubLife") is Dictionary else null
	var n := 0
	if v is Dictionary and v.get("affaires") is Array:
		for a: Variant in v.affaires:
			if a is Dictionary and str(a.get("statut", "")) == "a_traiter": n += 1
	return n

static func _blesses(model: Dictionary) -> int:
	var n := 0
	for j: Variant in model.get("squad", []):
		if j is Dictionary and (j.get("injury") is int or j.get("injury") is float) and float(j.injury) > 0: n += 1
	return n

## « sam. 20 déc. » ; vide si la date est illisible.
static func jour(iso: String) -> String:
	if iso.length() < 10: return ""
	var parties := iso.substr(0, 10).split("-")
	if parties.size() != 3 or not parties[1].is_valid_int() or not parties[2].is_valid_int(): return ""
	var mois := int(parties[1])
	if mois < 1 or mois > 12: return ""
	var s := int(Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_datetime_string(iso.substr(0, 10) + "T12:00:00"))).get("weekday", 0))
	return "%s %d %s" % [JOURS[s], int(parties[2]), MOIS[mois - 1]]

static func rang_texte(c: Dictionary) -> String:
	var r := int(c.get("rang", 0))
	var t := "%s" % ("1er" if r == 1 else "%de" % r)
	if int(c.get("equipes", 0)) > 0: t += " / %d" % int(c.equipes)
	return t + " · %d pt%s" % [int(c.get("points", 0)), "" if int(c.get("points", 0)) <= 1 else "s"]

static func dernier_texte(d: Dictionary) -> String:
	return "%s %s · %s" % [str(d.get("resultat", "")), str(d.get("score", "")), str(d.get("adversaire", ""))]

static func prochain_texte(n: Dictionary) -> String:
	var morceaux: Array[String] = [str(n.get("adversaire", ""))]
	if not str(n.get("jour", "")).is_empty(): morceaux.append(str(n.jour))
	morceaux.append("dom." if n.get("domicile", true) else "ext.")
	return " · ".join(morceaux)

static func attente_texte(a: Array) -> String:
	var morceaux: Array[String] = []
	for x: Dictionary in a: morceaux.append("%d %s" % [int(x.n), x.un if int(x.n) == 1 else x.plusieurs])
	return " · ".join(morceaux)

static func couleur_issue(issue: String) -> Color:
	return Charte.GAIN if issue == "victoire" else Charte.PERTE if issue == "defaite" else Charte.IVOIRE_2

## La carte : null s'il n'y a rien à dire (carrière toute neuve sans match ni échéance connus).
static func carte(app: Control, r: Dictionary = {}) -> Control:
	if r.is_empty(): r = resume(app)
	if vide(r): return null
	var lignes: Array = []  # [clé, titre, texte, couleur, page]
	if not r.dernier.is_empty(): lignes.append(["dernier", "DERNIER MATCH", dernier_texte(r.dernier), couleur_issue(str(r.dernier.issue)), "Calendrier"])
	if not r.prochain.is_empty(): lignes.append(["prochain", "PROCHAIN MATCH", prochain_texte(r.prochain), Charte.IVOIRE, "Calendrier"])
	if not r.classement.is_empty(): lignes.append(["classement", "CLASSEMENT", rang_texte(r.classement), Charte.IVOIRE, "Classements"])
	if not r.attente.is_empty(): lignes.append(["attente", "À DÉCIDER", attente_texte(r.attente), Charte.IVOIRE, "Réception"])
	if not r.defi.is_empty(): lignes.append(["defi", "DÉFI DU CONSEIL", str(r.defi.titre) + (" · " + str(r.defi.avancement) if not str(r.defi.avancement).is_empty() else ""), Charte.IVOIRE, "Bureau"])
	var v := variante()
	var cadre := PanelContainer.new()
	cadre.name = "EntryResumeCard"
	var fond := StyleBoxFlat.new()
	fond.bg_color = Charte.PANNEAU_2
	fond.set_corner_radius_all(maxi(0, C.px(18)))
	for bord in ["left", "right", "top", "bottom"]: fond.set("content_margin_" + bord, C.px(24 if v != "ruban" else 18))
	cadre.add_theme_stylebox_override("panel", fond)
	cadre.set_meta("immersive_style_applied", true)
	if v == "pastilles":
		var grille := GridContainer.new()
		grille.columns = 2
		grille.add_theme_constant_override("h_separation", C.px(16))
		grille.add_theme_constant_override("v_separation", C.px(14))
		cadre.add_child(grille)
		for l: Array in lignes: grille.add_child(_pastille(app, l))
	elif v == "ruban":
		# Pastilles à icône, sans titre : le bandeau se replie sur la ligne suivante quand la place manque.
		var flux := HFlowContainer.new()
		flux.add_theme_constant_override("h_separation", C.px(12))
		flux.add_theme_constant_override("v_separation", C.px(12))
		cadre.add_child(flux)
		for l: Array in lignes: flux.add_child(_pilule(app, l))
	else:
		var pile := C.v(10)
		cadre.add_child(pile)
		for l: Array in lignes: pile.add_child(_ligne(app, l))
	return cadre

static func _ligne(app: Control, l: Array) -> Control:
	var rangee := C.h(18)
	rangee.name = "EntryResume_" + str(l[0])
	var titre := C.label(str(l[1]), 16, Charte.IVOIRE_2, true, 700)
	titre.custom_minimum_size.x = C.px(200)
	rangee.add_child(titre)
	rangee.add_child(_lien(app, l, 23))
	return rangee

static func _pastille(app: Control, l: Array, compact := false) -> Control:
	var bloc := C.v(2)
	bloc.name = "EntryResume_" + str(l[0])
	if not compact: C.fill(bloc)
	bloc.add_child(C.label(str(l[1]), 16, Charte.IVOIRE_2, true, 700))
	# Deux lignes courtes par repère : la valeur, puis son complément.
	var m := l.duplicate()
	var coupe := str(l[2]).find(" · ")
	if coupe > 0: m[2] = str(l[2]).substr(0, coupe) + "\n" + str(l[2]).substr(coupe + 3)
	bloc.add_child(_lien(app, m, 22))
	return bloc

const ICONES := {"dernier": "ball", "prochain": "calendar", "classement": "trophy", "attente": "mail", "defi": "flag"}

static func _pilule(app: Control, l: Array) -> Control:
	var b := _lien(app, l, 22) as Button
	b.name = "EntryResume_" + str(l[0])
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.icon = C.icon_texture(str(ICONES.get(str(l[0]), "check")), l[3])
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", C.px(26))
	var style := StyleBoxFlat.new()
	style.bg_color = Charte.PANNEAU_3
	style.set_corner_radius_all(C.px(30))
	for bord in ["left", "right"]: style.set("content_margin_" + bord, C.px(20))
	for bord in ["top", "bottom"]: style.set("content_margin_" + bord, C.px(10))
	for etat in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(etat, style)
	b.clip_text = false
	return b

static func _lien(app: Control, l: Array, taille: int) -> Control:
	var b := Button.new()
	b.name = "EntryResumeLien_" + str(l[0])
	b.text = str(l[2])
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.clip_text = true
	var page := str(l[4])
	b.pressed.connect(func(): app._navigate(page))
	C.style_bouton_lien(b, taille, true)
	b.add_theme_color_override("font_color", l[3])
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b
