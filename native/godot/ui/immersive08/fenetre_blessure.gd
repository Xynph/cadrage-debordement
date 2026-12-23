extends RefCounted
## Petite fenêtre « blessure » (revue FM27, idée 3 ; option A choisie par Léo le 22/11/2026) : silhouette face / dos
## avec la zone touchée en halo rouge, retour prévu, puis les jauges en lignes comme l'Effectif (forme, énergie,
## charge en match, charge à l'entraînement, fragilité, risque de blessure au prochain match, risque de rechute).
## Ouverte par la flèche de la petite fenêtre santé (pastilles_sante.gd) et depuis la salle médicale. Aucun pourcentage. Cadre commun fenetre_visuelle.gd : Échap, ✕
## et clic à côté la ferment. Données lues telles que le moteur les envoie (`app.model.squad` : fragilite,
## risqueBlessure, rechute ; `clubLife.clubSupport.medical` : protocole). Silhouette : art/corps (image de Léo, voir CREDITS.md).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Panneaux = preload("res://ui/immersive08/panneaux_effectif.gd")
## Silhouette : corps musclé de face et de dos (image de Léo, art/corps/CREDITS.md), fond transparent.
const CORPS_FACE = preload("res://art/corps/corps-face.png")
const CORPS_DOS = preload("res://art/corps/corps-dos.png")

const NOM := "FenetreBlessure"
const GRIS := Color("5d6866")
const LARGEUR := 1360.0
const HAUTEUR := 830.0
const LIGNE := 52.0
const COULEURS_RISQUE := {"Aucun": Charte.CONDITION, "Faible": Charte.CONDITION, "Moyen": Charte.INTENSIF, "Élevé": Charte.PERTE}

## Zone touchée par type de blessure (données club-mail.json « blessures.types ») : vue (F face, B dos), rayon (part
## de la hauteur du dessin), libellé court.
const ZONES := {
	"commotion": {"vue": "FB", "r": .05, "mot": "Tête", "cote": false},
	"cou": {"vue": "FB", "r": .03, "mot": "Cou", "cote": false},
	"epaule": {"vue": "FB", "r": .045, "mot": "Épaule", "cote": true},
	"cotes": {"vue": "F", "r": .05, "mot": "Côtes", "cote": true},
	"contusion": {"vue": "F", "r": .06, "mot": "Cuisse", "cote": true},
	"ischios": {"vue": "B", "r": .06, "mot": "Ischios", "cote": true},
	"genou": {"vue": "F", "r": .035, "mot": "Genou", "cote": true},
	"croises": {"vue": "FB", "r": .04, "mot": "Genou", "cote": true},
	"mollet": {"vue": "B", "r": .045, "mot": "Mollet", "cote": true},
	"cheville": {"vue": "FB", "r": .025, "mot": "Cheville", "cote": true},
	# Types de la marque « nomsBlessures » (22/12/2026).
	"machoire": {"vue": "F", "r": .03, "mot": "Mâchoire", "cote": false},
	"cervicales": {"vue": "FB", "r": .03, "mot": "Cou", "cote": false},
	"clavicule": {"vue": "F", "r": .035, "mot": "Clavicule", "cote": true},
	"acromio": {"vue": "FB", "r": .04, "mot": "Épaule", "cote": true},
	"epaule_luxation": {"vue": "FB", "r": .045, "mot": "Épaule", "cote": true},
	"pectoral": {"vue": "F", "r": .05, "mot": "Pectoral", "cote": true},
	"cotes_fracture": {"vue": "F", "r": .05, "mot": "Côtes", "cote": true},
	"dos": {"vue": "B", "r": .05, "mot": "Dos", "cote": false},
	"avant_bras": {"vue": "FB", "r": .04, "mot": "Avant-bras", "cote": true},
	"main": {"vue": "FB", "r": .03, "mot": "Main", "cote": true},
	"pubalgie": {"vue": "F", "r": .04, "mot": "Bas-ventre", "cote": false},
	"adducteurs": {"vue": "F", "r": .04, "mot": "Aine", "cote": true},
	"quadriceps": {"vue": "F", "r": .06, "mot": "Cuisse", "cote": true},
	"ischios_grave": {"vue": "B", "r": .06, "mot": "Ischios", "cote": true},
	"ischios_rupture": {"vue": "B", "r": .06, "mot": "Ischios", "cote": true},
	"genou_grave": {"vue": "F", "r": .035, "mot": "Genou", "cote": true},
	"menisque": {"vue": "F", "r": .035, "mot": "Genou", "cote": true},
	"rotulien": {"vue": "F", "r": .035, "mot": "Genou", "cote": true},
	"mollet_grave": {"vue": "B", "r": .045, "mot": "Mollet", "cote": true},
	"perone": {"vue": "F", "r": .04, "mot": "Jambe", "cote": true},
	"tibia": {"vue": "F", "r": .04, "mot": "Jambe", "cote": true},
	"achille": {"vue": "B", "r": .03, "mot": "Tendon d'Achille", "cote": true},
	"cheville_grave": {"vue": "FB", "r": .025, "mot": "Cheville", "cote": true},
	"cheville_fracture": {"vue": "FB", "r": .025, "mot": "Cheville", "cote": true},
	"pied": {"vue": "F", "r": .03, "mot": "Pied", "cote": true},
}
## Type nouveau placé au même point qu'un type d'avant (les autres ont leur propre point dans POINTS).
const MEME_POINT := {"cervicales": "cou", "acromio": "epaule", "epaule_luxation": "epaule", "cotes_fracture": "cotes", "quadriceps": "contusion",
	"ischios_grave": "ischios", "ischios_rupture": "ischios", "genou_grave": "genou", "menisque": "genou", "rotulien": "genou",
	"mollet_grave": "mollet", "cheville_grave": "cheville", "cheville_fracture": "cheville", "tibia": "perone"}
## Points des zones, en parts de la largeur et de la hauteur de chaque dessin : [côté droit du joueur, côté gauche].
## De face, la droite du joueur est à gauche de l'image ; de dos, à droite.
const POINTS := {
	"F": {"commotion": [Vector2(.50, .06), Vector2(.50, .06)], "cou": [Vector2(.50, .13), Vector2(.50, .13)], "epaule": [Vector2(.25, .22), Vector2(.76, .22)],
		"cotes": [Vector2(.36, .33), Vector2(.64, .33)], "contusion": [Vector2(.38, .58), Vector2(.63, .58)], "genou": [Vector2(.36, .70), Vector2(.65, .70)],
		"croises": [Vector2(.36, .70), Vector2(.65, .70)], "cheville": [Vector2(.33, .92), Vector2(.68, .92)],
		"machoire": [Vector2(.50, .085), Vector2(.50, .085)], "clavicule": [Vector2(.37, .185), Vector2(.63, .185)], "pectoral": [Vector2(.37, .25), Vector2(.63, .25)],
		"avant_bras": [Vector2(.17, .41), Vector2(.83, .41)], "main": [Vector2(.07, .54), Vector2(.93, .54)], "pubalgie": [Vector2(.50, .48), Vector2(.50, .48)],
		"adducteurs": [Vector2(.41, .58), Vector2(.59, .58)], "perone": [Vector2(.33, .81), Vector2(.68, .81)], "pied": [Vector2(.30, .97), Vector2(.71, .97)]},
	"B": {"commotion": [Vector2(.50, .05), Vector2(.50, .05)], "cou": [Vector2(.50, .12), Vector2(.50, .12)], "epaule": [Vector2(.75, .22), Vector2(.25, .22)],
		"ischios": [Vector2(.65, .60), Vector2(.36, .60)], "croises": [Vector2(.64, .70), Vector2(.36, .70)], "mollet": [Vector2(.66, .78), Vector2(.33, .78)],
		"cheville": [Vector2(.65, .93), Vector2(.36, .93)],
		"dos": [Vector2(.50, .37), Vector2(.50, .37)], "avant_bras": [Vector2(.83, .41), Vector2(.17, .41)], "main": [Vector2(.93, .54), Vector2(.07, .54)],
		"achille": [Vector2(.65, .89), Vector2(.36, .89)]},
}
const CAUSES := {"match": ["Match", "ball"], "entrainement": ["Entraînement", "train"], "rechute": ["Rechute", "renew"]}
const PROTOCOLES := {"prudent": "Prudent", "standard": "Standard", "accelere": "Accéléré"}

## Ouvre la fenêtre du joueur `id` sur `page` (toile de l'écran). `retour` : élément à qui rendre le focus.
static func ouvrir(page: Control, app: Control, id: String, retour: Control = null) -> void:
	var j := _joueur(app, id)
	if j.is_empty(): return
	var d := donnees(app.model, j)
	var apres := func(): if is_instance_valid(retour) and retour.is_visible_in_tree(): retour.grab_focus()
	var fond := Fenetre.ouvrir(page, NOM, "BLESSURE", "heart", LARGEUR, HAUTEUR, apres)
	fond.set_meta("player_id", id)
	_contenu(fond, page, app, j, d)

## Fenêtre posée sur un écran plein (salle médicale) : un hôte centré porte la toile du gabarit.
static func ouvrir_sur_salle(salle: Control, app: Control, id: String, retour: Control = null) -> void:
	var hote := salle.get_node_or_null("FenetreBlessureHote") as Control
	if hote == null:
		hote = Control.new()
		hote.name = "FenetreBlessureHote"
		hote.mouse_filter = Control.MOUSE_FILTER_IGNORE
		salle.add_child(hote)
	var largeur := 2248.0 * C.density
	hote.position = Vector2(maxf(0.0, (salle.size.x - largeur) / 2.0), maxf(0.0, (salle.size.y - 1230.0 * C.density) / 2.0))
	hote.size = Vector2(largeur, 1230.0 * C.density)
	ouvrir(hote, app, id, retour)

static func _joueur(app: Control, id: String) -> Dictionary:
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == id: return p
	return {}

# ---------------------------------------------------------------- données (moteur)

static func _n(v: Variant, defaut: float = -1.0) -> float:
	return float(v) if (v is int or v is float) and is_finite(float(v)) else defaut

static func _date(model: Dictionary, jours: int) -> String:
	var meta: Dictionary = model.get("meta", {})
	var aujourdhui := str(meta.get("calendarToday", meta.get("date", "")))
	if aujourdhui.length() < 10: return ""
	var instant := Time.get_unix_time_from_datetime_string(aujourdhui.substr(0, 10) + "T00:00:00")
	if instant <= 0: return ""
	var date := Time.get_datetime_dict_from_unix_time(int(instant) + jours * 86400)
	return "%02d/%02d" % [date.day, date.month]

static func _jj_mm(iso: String) -> String:
	return "%s/%s" % [iso.substr(8, 2), iso.substr(5, 2)] if iso.length() >= 10 else ""

## Tout ce que la fenêtre affiche, calculé une fois (et lisible par les tests).
## « Genou droit », « Côtes gauches » : le côté s'accorde en genre et en nombre avec la zone (fenêtre et fiche).
static func cote_ecrit(mot: String, droite: bool) -> String:
	var masculin := mot in ["Genou", "Mollet", "Ischios", "Pectoral", "Avant-bras", "Tendon d'Achille", "Pied"]
	var accord := "s" if mot in ["Côtes", "Ischios"] else ""
	return mot + " " + ((("droit" if masculin else "droite") if droite else "gauche") + accord)

static func donnees(model: Dictionary, j: Dictionary) -> Dictionary:
	var d := {}
	var semaines := ceili(maxf(0.0, _n(j.get("injury"), 0.0)))
	d.semaines = semaines
	d.type = str(j.get("injuryType", ""))
	d.libelle = str(preload("res://ui/club_mail.gd").injury_label(model, j))
	d.retour = _date(model, semaines * 7)
	var protocole := str(preload("res://ui/club_mail.gd").retour_commotion(j))
	d.commotion = not protocole.is_empty()
	if d.commotion: d.retour = protocole
	d.depuis = _jj_mm(str(j.get("injuryDate", "")))
	d.cause = str(j.get("injuryCause", ""))
	var suivi := {}
	for row: Variant in model.get("clubLife", {}).get("clubSupport", {}).get("medical", {}).get("players", []):
		if row is Dictionary and str(row.get("id", "")) == str(j.get("id", "")): suivi = row
	d.protocole = str(suivi.get("protocol", ""))
	# Côté touché : stable par joueur (le moteur ne le tire pas).
	d.droite = hash(str(j.get("id", "")) + ":cote") % 2 == 0
	var zone: Dictionary = ZONES.get(d.type, {})
	var mot := str(zone.get("mot", ""))
	d.zone = mot
	if not zone.is_empty() and bool(zone.cote):
		d.zone = cote_ecrit(mot, d.droite)
	# Les jauges.
	var condition := _n(j.get("condition"))
	var fatigue := _n(j.get("physicalLoad"))
	if j.get("physicalLoad") is Dictionary: fatigue = _n(j.physicalLoad.get("fatigue"))
	var minutes := _n(j.get("minutes"), 0.0)
	var matchs := int(_n(j.get("appearances"), 0.0))
	var max_minutes := 1.0
	for p: Variant in model.get("squad", []):
		if p is Dictionary: max_minutes = maxf(max_minutes, _n(p.get("minutes"), 0.0))
	# Intensité appliquée à la prochaine séance (moteur : loadMode, règle Auto par forme comprise).
	var plan := str(j.get("loadMode", j.get("loadPlan", "collective")))
	if semaines > 0: plan = "repos"  # un blessé est au repos pendant la séance (moteur : physicalModeFor)
	var jauges: Array = []
	jauges.append(_jauge("forme", "Forme", "heart", Charte.CONDITION, condition / 100.0, "%d" % roundi(condition) if condition >= 0 else "?",
		"Affûté" if condition >= 90 else "Correct" if condition >= 75 else "Juste" if condition >= 60 else "Peu affûté"))
	var energie := 100.0 - fatigue if fatigue >= 0 else -1.0
	jauges.append(_jauge("energie", "Énergie", "clock", Charte.REPOS, energie / 100.0, "%d" % roundi(energie) if energie >= 0 else "?",
		"Frais" if energie >= 75 else "Entamé" if energie >= 50 else "Fatigué" if energie >= 30 else "Épuisé"))
	var ratio := minutes / max_minutes
	jauges.append(_jauge("match", "Charge en match", "ball", Charte.INTENSIF, ratio, "%d min" % roundi(minutes),
		"Légère" if ratio < .34 else "Moyenne" if ratio < .67 else "Lourde", "%d match%s" % [matchs, "s" if matchs > 1 else ""]))
	var niveaux := {"repos": [.25, "Repos", Charte.REPOS], "normal": [.5, "Normale", Charte.NORMAL], "collective": [.5, "Auto", Charte.NORMAL], "intense": [1.0, "Intensive", Charte.INTENSIF]}
	var n: Array = niveaux.get(plan, niveaux.collective)
	jauges.append(_jauge("entrainement", "Charge à l'entraînement", "train", n[2], n[0], "", n[1]))
	# Fragilité (moteur : fragilite.cjs, 0 à 100) : module le risque de blessure de −25 % à +25 %.
	var fragilite := _n(j.get("fragilite"))
	jauges.append(_jauge("fragilite", "Fragilité", "shield", R.VIOLET, fragilite / 100.0, "%d" % roundi(fragilite) if fragilite >= 0 else "?",
		"Très solide" if fragilite < 20 else "Solide" if fragilite < 40 else "Dans la moyenne" if fragilite < 60 else "Fragile" if fragilite < 80 else "Très fragile"))
	# Risque de blessure au prochain match (moteur : model.cjs risqueBlessure, règle d'après match × fragilité).
	var risque := _n(j.get("risqueBlessure"))
	# Risques : un niveau et sa couleur, jamais de pourcentage.
	var niveau := "?" if risque < 0 else "Élevé" if risque >= 6 else "Moyen" if risque > 3 else "Faible"
	jauges.append(_jauge("risque", "Risque de blessure", "warning", COULEURS_RISQUE.get(niveau, GRIS), risque / 8.75, "",
		niveau, "prochain match"))
	# Risque de rechute à la guérison (moteur : model.cjs rechute, suivi du médecin × fragilité).
	if j.has("rechute"):
		var rechute := _n(j.get("rechute"), 0.0)
		var degre := "Aucun" if rechute <= 0 else "Élevé" if rechute >= 15 else "Moyen" if rechute >= 8 else "Faible"
		jauges.append(_jauge("rechute", "Risque de rechute", "renew", COULEURS_RISQUE[degre], rechute / 25.0, "",
			degre, "au retour"))
	d.jauges = jauges
	return d

static func _jauge(id: String, titre: String, icone: String, couleur: Color, valeur: float, chiffre: String, mot: String, detail: String = "") -> Dictionary:
	var sans := valeur < 0.0
	return {"id": id, "titre": titre, "icone": icone, "couleur": GRIS if sans else couleur, "valeur": -1.0 if sans else clampf(valeur, 0.0, 1.0), "chiffre": chiffre, "mot": mot, "detail": detail}

# ---------------------------------------------------------------- destinations

static func _fiche(page: Control, app: Control, id: String) -> void:
	Fenetre.fermer(page, NOM)
	Panneaux._fiche(page, app, id)

static func _semaine(page: Control, app: Control) -> void:
	Fenetre.fermer(page, NOM)
	preload("res://ui/immersive08/shell.gd").open_training(app)

## Forme, énergie et entraînement → la Semaine (charge des séances) ; le reste → la fiche du joueur.
static func _action_jauge(page: Control, app: Control, id: String, jauge: Dictionary) -> Callable:
	if float(jauge.valeur) < 0.0: return Callable()
	if jauge.id in ["forme", "energie", "entrainement"]: return func(): _semaine(page, app)
	return func(): _fiche(page, app, id)

static func _bouton(parent: Control, rect: Rect2, action: Callable, id: String, aide: String) -> void:
	if not action.is_valid(): return
	var cible := Control.new()
	cible.name = id + "Zone"
	parent.add_child(cible)
	D.place(cible, rect)
	R.cliquable(cible, action, id, aide)

# ---------------------------------------------------------------- contenu

static func _contenu(fond: Panel, page: Control, app: Control, j: Dictionary, d: Dictionary) -> void:
	var id := str(j.get("id", ""))
	# Silhouettes face / dos, zone touchée en halo rouge.
	var cadre := D.rect(fond, Rect2(28, 92, 470, HAUTEUR - 120), Charte.PANNEAU_3, Charte.RAYON_CARTE)
	cadre.name = "FenetreBlessureCorps"
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_silhouette(cadre, Rect2(22, 30, 205, 492), d, "F")
	_silhouette(cadre, Rect2(243, 30, 205, 492), d, "B")
	D.text(cadre, 124, 556, "FACE", 18, Charte.IVOIRE_3, 700, 120, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(cadre, 345, 556, "DOS", 18, Charte.IVOIRE_3, 700, 120, HORIZONTAL_ALIGNMENT_CENTER)
	if not d.zone.is_empty():
		var p := R.pastille(cadre, 0, 640, "✚ " + d.zone, R.ROUGE, "", "FenetreBlessureZoneCorps", 22)
		p.position.x = (470 * C.density - p.size.x) / 2.0
	# Droite : joueur, blessure, retour.
	var x := 530.0
	var l := LARGEUR - x - 36.0
	Panneaux._portrait(fond, j, Rect2(x, 96, 84, 84), R.ROUGE, 3)
	var nom := D.text(fond, x + 104, 134, str(j.get("name", "")).to_upper(), 32, Charte.IVOIRE, 700, l - 110)
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	nom.name = "FenetreBlessureNom"
	D.text(fond, x + 104, 170, str(j.get("pos", "")), 20, Charte.IVOIRE_2, 600, l - 110)
	_bouton(fond, Rect2(x - 6, 90, l, 96), func(): _fiche(page, app, id), "FenetreBlessureFiche", "Fiche du joueur")
	var titre := D.text(fond, x, 238, d.libelle.to_upper(), 34, R.ROUGE, 700, l)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.name = "FenetreBlessureLibelle"
	var cx := x
	if CAUSES.has(d.cause):
		cx += R.pastille(fond, cx, 284, CAUSES[d.cause][0], R.ORANGE, CAUSES[d.cause][1], "FenetreBlessureCause", 21).size.x / C.density + 10
	if PROTOCOLES.has(d.protocole):
		R.pastille(fond, cx, 284, PROTOCOLES[d.protocole], R.BLEU, "heart", "FenetreBlessureProtocole", 21)
	# Retour : gros chiffre + date + une case par semaine restante ; en protocole commotion, la date seule.
	R.tuile(fond, Rect2(x, 312, 330, 84), d.retour if d.commotion else str(d.semaines), "retour" if d.commotion else "sem. · retour " + (d.retour if not d.retour.is_empty() else "?"), R.ROUGE, "FenetreBlessureRetour", 46, true)
	var cases := 0 if d.commotion else mini(d.semaines, 12)
	for i in cases:
		var cse := D.rect(fond, Rect2(x + 350 + i * 36, 336, 28, 36), Color(R.ROUGE, 1.0 - .5 * float(i) / maxf(1.0, cases)), 4)
		cse.name = "FenetreBlessureSemaine%d" % (i + 1)
	if d.semaines > 12 and not d.commotion: D.text(fond, x + 350 + 12 * 36, 362, "+%d" % (d.semaines - 12), 20, R.ROUGE, 700, 60)
	if not d.depuis.is_empty(): D.text(fond, x + 350, 392, "depuis le " + d.depuis, 17, Charte.IVOIRE_3, 600, 260)
	# Jauges en lignes (grammaire de l'Effectif : libellé, barre, mot coloré, chiffre).
	var y := 424.0
	D.line(fond, Vector2(x, y - 4), Vector2(x + l, y - 4), Charte.FILET, 1)
	for jauge: Dictionary in d.jauges:
		var ligne := Control.new()
		ligne.name = "FenetreBlessureJauge_" + str(jauge.id)
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.add_child(ligne)
		D.place(ligne, Rect2(x, y, l, LIGNE))
		var ic := C.icon(str(jauge.icone), 24, jauge.couleur)
		ligne.add_child(ic)
		D.place(ic, Rect2(6, 14, 24, 24))
		D.text(ligne, 42, 34, str(jauge.titre), 21, Charte.IVOIRE_2, 600, 230)
		_segments(ligne, Rect2(270, 17, 190, 18), float(jauge.valeur), jauge.couleur, 7)
		D.text(ligne, 478, 34, str(jauge.mot), 22, jauge.couleur if float(jauge.valeur) >= 0 else Charte.IVOIRE_3, 700, 150)
		var droite := " · ".join(PackedStringArray([str(jauge.chiffre), str(jauge.detail)].filter(func(t: String): return not t.is_empty())))
		D.text(ligne, l - 8, 34, droite, 19, Charte.IVOIRE_3, 600, 170, HORIZONTAL_ALIGNMENT_RIGHT)
		D.line(ligne, Vector2(0, LIGNE - 1), Vector2(l, LIGNE - 1), Charte.FILET, 1)
		_bouton(ligne, Rect2(0, 0, l, LIGNE), _action_jauge(page, app, id, jauge), "FenetreBlessureJaugeClic_" + str(jauge.id), str(jauge.titre) + " · " + str(jauge.mot))
		y += LIGNE

static func _segments(parent: Control, rect: Rect2, valeur: float, couleur: Color, nombre: int) -> void:
	var ecart := 6.0
	var w := (rect.size.x - ecart * (nombre - 1)) / float(nombre)
	var pleins := 0 if valeur <= 0 else maxi(1, roundi(valeur * nombre))
	for i in nombre:
		var seg := D.rect(parent, Rect2(rect.position.x + i * (w + ecart), rect.position.y, w, rect.size.y), couleur if i < pleins else Charte.PANNEAU_3.lightened(.06), 4)
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE

# ---------------------------------------------------------------- silhouette

## Dessin face (« F ») ou dos (« B »).
static func texture(vue: String) -> Texture2D:
	return CORPS_FACE if vue == "F" else CORPS_DOS

## Point de la zone en parts du dessin (0-1), ou (-1, -1) si la vue ne la montre pas.
static func point_zone(type: String, droite: bool, vue: String) -> Vector2:
	var zone: Dictionary = ZONES.get(type, {})
	if zone.is_empty() or not str(zone.vue).contains(vue): return Vector2(-1, -1)
	var paire: Array = POINTS[vue].get(str(MEME_POINT.get(type, type)), [])
	if paire.is_empty(): return Vector2(-1, -1)
	return paire[0] if droite or not bool(zone.cote) else paire[1]

static func _silhouette(parent: Control, rect: Rect2, d: Dictionary, vue: String) -> void:
	var s := Silhouette.new()
	s.name = "FenetreBlessureSilhouette" + vue
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.dessin = texture(vue)
	s.point = point_zone(d.type, bool(d.droite), vue)
	s.rayon = float(ZONES.get(d.type, {}).get("r", 0.0))
	parent.add_child(s)
	D.place(s, rect)

## Dessin du corps (face ou dos) ajusté au cadre, et la zone touchée en halo rouge.
class Silhouette extends Control:
	var dessin: Texture2D
	var point := Vector2(-1, -1)
	var rayon := 0.0

	func _draw() -> void:
		if dessin == null: return
		var taille := Vector2(dessin.get_size())
		var k := minf(size.x / taille.x, size.y / taille.y)
		var o := (size - taille * k) / 2.0
		draw_texture_rect(dessin, Rect2(o, taille * k), false)
		if point.x < 0: return
		var c := o + point * taille * k
		var r := rayon * taille.y * k
		var rouge := Color("d9634f")
		for i in 6:
			draw_circle(c, r * (1.0 + .3 * (5 - i)), Color(rouge, .08 + .06 * i))
		draw_circle(c, r * .45, rouge)
