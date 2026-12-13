extends GridContainer
## « La semaine qui défile » (option C choisie par Léo le 08/12/2026) : les 7 jours de la semaine du jour affiché, le jour
## en cours éclairé avec sa barre, et ce qui s'est passé ou est prévu chaque jour en pastilles colorées. Partagé par la
## fenêtre TRAITEMENT de « Continuer » (ui/continue_progress.gd) et le panneau de « Jour suivant »
## (ui/command_wait_overlay.gd). Données du modèle seulement : rencontres et amicaux du club, séances de
## calendarPlanning, blessures datées de l'effectif, courriers du club arrivés. Une donnée absente ne montre rien.

const Charte = preload("res://ui/charte.gd")
const Amicaux = preload("res://ui/amicaux.gd")
const JOURS := ["DIM.", "LUN.", "MAR.", "MER.", "JEU.", "VEN.", "SAM."]
const MOIS := ["janv.", "févr.", "mars", "avril", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
## Types de courriers qui parlent de la sélection nationale.
const TYPES_SELECTION := ["selection_jeune", "doublon", "cellule_repos"]
const HAUTEUR := 214.0
const HAUTEUR_SERREE := 188.0
## Largeur offerte au texte d'une pastille dans la colonne la plus étroite (1280×720).
const LARGEUR_PASTILLE := 146.0


## Barre du jour en cours : `value` quand l'avance a un arrêt prévu (`determinate`), sinon un court éclat qui glisse
## (immobile si mouvements réduits).
class Barre extends Control:
	const Charte = preload("res://ui/charte.gd")
	var value := 0.0:
		set(v):
			value = clampf(v, 0.0, 1.0)
			queue_redraw()
	var determinate := false:
		set(v):
			determinate = v
			queue_redraw()
	var motion := true
	var _clock := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 8)

	func _process(delta: float) -> void:
		if motion:
			_clock += delta
			queue_redraw()

	func _draw() -> void:
		draw_style_box(Charte.style_pilule(Charte.PANNEAU_3), Rect2(Vector2.ZERO, size))
		if determinate and value > 0.0:
			draw_style_box(Charte.style_pilule(Charte.REPOS), Rect2(0, 0, maxf(size.y, size.x * value), size.y))
		if motion and is_processing():
			var large := size.x * 0.22
			var phase := fposmod(_clock, 1.6) / 1.6
			draw_style_box(Charte.style_pilule(Color(Charte.REPOS if not determinate else Charte.IVOIRE, 0.7)), Rect2((size.x - large) * phase, 0, large, size.y))


var barre := Barre.new()
var prefixe := "ContinueProgress"
## Appelé au clic sur un jour (vide : les jours ne se cliquent pas).
var au_clic := Callable()
var serre := false
var _cle := ""
var _jour := ""


func _init(p := "ContinueProgress") -> void:
	prefixe = p
	columns = 7
	name = prefixe + "CalendarGrid"
	barre.name = prefixe + "Bar"
	add_theme_constant_override("h_separation", 4)
	add_theme_constant_override("v_separation", 0)
	add_child(barre)
	barre.hide()


## Montre la semaine `jours` (voir donnees) avec `jour` éclairé. Ne reconstruit que si quelque chose a changé.
func remplir(jours: Array, jour: String) -> void:
	var cle := "%s|%s|%d" % [jour, str(serre), jours.hash()]
	if cle == _cle: return
	_cle = cle
	_jour = jour
	if barre.get_parent() != null: barre.get_parent().remove_child(barre)
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for j: Dictionary in jours: add_child(_case(j))
	# Jour absent de la semaine montrée : la barre reste rangée, cachée (un enfant caché ne prend pas de colonne).
	if barre.get_parent() == null:
		add_child(barre)
		barre.hide()


func _case(j: Dictionary) -> Control:
	var iso := str(j.iso)
	var courant := iso == _jour
	var cell := PanelContainer.new()
	cell.name = prefixe + "Day_" + iso
	cell.set_meta("iso", iso)
	cell.set_meta("courant", courant)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.custom_minimum_size = Vector2(0, HAUTEUR_SERREE if serre else HAUTEUR)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(Charte.REPOS, 0.14) if courant else Charte.PANNEAU_2
	fond.border_color = Charte.REPOS
	fond.border_width_top = 4 if courant else 0
	fond.content_margin_left = 9
	fond.content_margin_right = 7
	fond.content_margin_top = 8
	fond.content_margin_bottom = 9
	cell.add_theme_stylebox_override("panel", fond)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3 if serre else 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.modulate.a = 0.5 if iso < _jour else 1.0
	cell.add_child(col)
	var wd := _semaine(iso)
	var nom := _texte(JOURS[wd], 14, Charte.IVOIRE_2, Charte.TITRE_GRAS)
	nom.name = prefixe + "DayName"
	col.add_child(nom)
	var num := _texte(str(int(iso.substr(8, 2))), 34 if serre else 40, Charte.IVOIRE, Charte.TITRE_EXTRA)
	num.name = prefixe + "DayNumber"
	col.add_child(num)
	for p: Dictionary in j.get("pastilles", []): col.add_child(_pastille(p))
	var vide := Control.new()
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(vide)
	if courant:
		col.add_child(barre)
		barre.show()
	if au_clic.is_valid():
		var ouvrir := Button.new()
		ouvrir.name = prefixe + "DayOpen"
		ouvrir.focus_mode = Control.FOCUS_ALL
		ouvrir.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		ouvrir.mouse_filter = Control.MOUSE_FILTER_PASS
		ouvrir.accessibility_name = "%s %d" % [JOURS[wd], int(iso.substr(8, 2))]
		for etat: Array in [["normal", 0.0], ["hover", 0.06], ["pressed", 0.10], ["focus", 0.06]]:
			var voile := StyleBoxFlat.new()
			voile.bg_color = Color(Charte.IVOIRE, etat[1])
			ouvrir.add_theme_stylebox_override(etat[0], voile)
		ouvrir.pressed.connect(func() -> void: au_clic.call())
		cell.add_child(ouvrir)
	return cell


## Une pastille : pictogramme de la couleur du genre et quelques mots.
func _pastille(p: Dictionary) -> Control:
	var rangee := HBoxContainer.new()
	rangee.name = prefixe + str(p.genre)
	rangee.set_meta("icone", str(p.icone))
	rangee.add_theme_constant_override("separation", 5)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image := TextureRect.new()
	image.name = prefixe + "DayIcon"
	image.texture = load("res://ui/immersive08/components.gd").icon_texture(str(p.icone), p.couleur)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(14, 16)
	image.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(image)
	var texte := _texte(str(p.texte).to_upper(), 14, Charte.IVOIRE, Charte.TITRE_GRAS)
	texte.name = prefixe + "DayTag"
	texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texte.custom_minimum_size = Vector2(40, 0)
	texte.add_theme_constant_override("line_spacing", -4)
	rangee.add_child(texte)
	return rangee


static func _texte(valeur: String, taille: int, couleur: Color, police: Font) -> Label:
	var l := Label.new()
	l.text = valeur
	l.add_theme_font_override("font", police)
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ---------------------------------------------------------------- données

static func date_valide(iso: String) -> bool:
	var p := iso.split("-")
	return iso.length() == 10 and p.size() == 3 and p[0].is_valid_int() and p[1].is_valid_int() and p[2].is_valid_int() and int(p[1]) >= 1 and int(p[1]) <= 12


static func decaler(iso: String, jours: int) -> String:
	if not date_valide(iso): return ""
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(iso + "T12:00:00") + jours * 86400)


static func _semaine(iso: String) -> int:
	return int(Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_string(iso + "T12:00:00")).weekday)


static func lundi_de(iso: String) -> String:
	return decaler(iso, -posmod(_semaine(iso) + 6, 7)) if date_valide(iso) else ""


## « SEMAINE 6 » quand le jour montré est dans la semaine du modèle (même numéro que le Bureau) ; sinon « SEMAINE DU
## 28 SEPT. » : le numéro d'une semaine pas encore atteinte par le modèle n'est pas calculé ici.
static func titre(model: Dictionary, jour: String) -> String:
	if not date_valide(jour): return ""
	var meta: Dictionary = model.get("meta", {}) if model.get("meta") is Dictionary else {}
	var lundi := lundi_de(jour)
	if meta.has("week") and lundi_de(str(meta.get("calendarToday", ""))) == lundi: return "SEMAINE %d" % (int(meta.week) + 1)
	return ("SEMAINE DU %d %s" % [int(lundi.substr(8, 2)), MOIS[int(lundi.substr(5, 2)) - 1]]).to_upper()


## « sam. 26 → dim. 27 » ; la seule date d'arrivée quand le jour n'a pas changé.
static func intervalle(de: String, a: String) -> String:
	if not date_valide(a): return ""
	if not date_valide(de) or de >= a: return _jour_court(a)
	return "%s → %s" % [_jour_court(de), _jour_court(a)]


static func _jour_court(iso: String) -> String:
	return "%s %d" % [str(JOURS[_semaine(iso)]).to_lower(), int(iso.substr(8, 2))]


## Moral du groupe (meta.morale), -1 quand le modèle ne le donne pas.
static func moral(model: Dictionary) -> int:
	var meta: Variant = model.get("meta")
	var v: Variant = meta.get("morale") if meta is Dictionary else null
	return int(v) if v is float or v is int else -1


## Pastille de Gabi : le moral du groupe, avec ▲ ou ▼ seulement s'il a bougé depuis `avant` (-1 : inconnu).
static func puce_gabi(valeur: int, avant: int, nom: String) -> PanelContainer:
	var puce := PanelContainer.new()
	puce.name = nom
	puce.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	puce.mouse_filter = Control.MOUSE_FILTER_IGNORE
	puce.add_theme_stylebox_override("panel", Charte.style_pilule(Charte.PANNEAU_3, Color(Charte.PANNEAU_3, 0.0), 12, 4))
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 8)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	puce.add_child(rangee)
	var rond := PanelContainer.new()
	rond.add_theme_stylebox_override("panel", Charte.style_pilule(Charte.IVOIRE, Color(Charte.IVOIRE, 0.0), 7, 0))
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.add_child(_texte("G", 14, Charte.ENCRE, Charte.TITRE_EXTRA))
	rangee.add_child(rond)
	var l := _texte("GABI · MORAL DU GROUPE %d" % valeur, 16, Charte.IVOIRE, Charte.TITRE_GRAS)
	l.name = nom + "Text"
	rangee.add_child(l)
	if avant >= 0 and avant != valeur:
		var t := _texte("▲" if valeur > avant else "▼", 16, Charte.GAIN if valeur > avant else Charte.PERTE, Charte.TEXTE)
		t.name = nom + "Trend"
		rangee.add_child(t)
	return puce


## Courriers du club déjà arrivés d'après l'horloge du modèle (ceux du jour après l'heure ne sont pas encore là).
static func courriers_du_modele(model: Dictionary) -> Array:
	var vie: Variant = model.get("clubLife")
	var boite: Variant = vie.get("clubMail") if vie is Dictionary else null
	var mails: Variant = boite.get("mails") if boite is Dictionary else null
	if not mails is Array: return []
	var meta: Dictionary = model.get("meta", {}) if model.get("meta") is Dictionary else {}
	var horloge: Dictionary = meta.get("horloge", {}) if meta.get("horloge") is Dictionary else {}
	var heures: Dictionary = horloge.get("courriers", {}) if horloge.get("courriers") is Dictionary else {}
	var today := str(meta.get("calendarToday", ""))
	var maintenant := str(horloge.get("heure", ""))
	return (mails as Array).filter(func(m: Variant) -> bool:
		if not m is Dictionary: return false
		var d := str(m.get("date", ""))
		if not today.is_empty() and d > today: return false
		var h := str(heures.get(str(m.get("id", "")), ""))
		return not (d == today and maintenant.length() == 5 and h.length() == 5 and h > maintenant))


## Dates des amicaux de la préparation en cours (La reprise), saison en cours seulement : celles des amicaux figés dès
## qu'ils le sont.
static func dates_amicaux(model: Dictionary) -> Array:
	var figes := Amicaux.liste(model)
	if not figes.is_empty(): return figes.map(func(f: Dictionary): return str(f.get("date", "")))
	var vie: Variant = model.get("clubLife")
	var r: Variant = vie.get("reprise") if vie is Dictionary else null
	if not r is Dictionary or not bool(r.get("available", false)) or bool(r.get("nextSeason", false)): return []
	var club: Variant = r.get("club")
	var dates: Variant = club.get("friendlies") if club is Dictionary else null
	if not dates is Array: return []
	return (dates as Array).map(func(d: Variant): return str(d).left(10))


## Famille d'une séance → [pictogramme, couleur].
static func style_seance(s: Dictionary) -> Array:
	match str(s.get("kind", "")):
		"recovery": return ["heart", Charte.CONDITION]
		"strength", "speed": return ["train", Charte.CONDITION]
		"video": return ["search", Charte.CONDITION]
		"tactics": return ["check", Charte.CONDITION] if str(s.get("label", "")).begins_with("Mise en place") else ["tactic", Charte.CONDITION]
		"team": return ["people", Charte.CONDITION]
	return ["ball", Charte.CONDITION]


## Les 7 jours de la semaine de `jour` : [{iso, pastilles: [{genre, texte, icone, couleur}]}]. `courriers` : courriers
## arrivés ({id, date, type, joueur}), doublons d'identifiant ignorés. Blessures, sélections et courriers jamais après
## `jour` ; rencontres et séances sur toute la semaine.
static func donnees(model: Dictionary, jour: String, courriers: Array) -> Array:
	if not date_valide(jour): return []
	var own: Variant = model.get("club", {}).get("id") if model.get("club") is Dictionary else null
	var matchs := {}
	var calendrier: Variant = model.get("calendar")
	if own != null and calendrier is Array:
		for f: Variant in calendrier:
			if not f is Dictionary or str(f.get("date", "")).length() < 10: continue
			var h: Dictionary = f.get("home", {}) if f.get("home") is Dictionary else {}
			var a: Dictionary = f.get("away", {}) if f.get("away") is Dictionary else {}
			if h.get("id") == own or a.get("id") == own: matchs[str(f.date).left(10)] = f
	var figes := {}
	for f: Dictionary in Amicaux.liste(model): figes[str(f.get("date", ""))] = f
	var amicaux := {}
	for d: String in dates_amicaux(model): amicaux[d] = figes.get(d, {})
	var seances := {}
	var planning: Variant = model.get("calendarPlanning")
	var sessions: Array = planning.sessions if planning is Dictionary and planning.get("sessions") is Array else []
	for s: Variant in sessions:
		if s is Dictionary: (seances.get_or_add(str(s.get("date", "")), []) as Array).append(s)
	var blesses := {}
	var selections := {}
	var recus := {}
	var vus := {}
	for c: Variant in courriers:
		if not c is Dictionary or vus.has(str(c.get("id", ""))): continue
		vus[str(c.get("id", ""))] = true
		var d := str(c.get("date", ""))
		recus[d] = int(recus.get(d, 0)) + 1
		if str(c.get("type", "")) in TYPES_SELECTION: selections[d] = true
		if str(c.get("type", "")) == "blessure" and c.get("joueur") != null: (blesses.get_or_add(d, {}) as Dictionary)[str(c.joueur)] = true
	var effectif: Variant = model.get("squad")
	if effectif is Array:
		for p: Variant in effectif:
			if p is Dictionary and int(p.get("injury", 0)) > 0 and not str(p.get("injuryDate", "")).is_empty():
				(blesses.get_or_add(str(p.injuryDate), {}) as Dictionary)[str(p.get("id", ""))] = true
	var out: Array = []
	var lundi := lundi_de(jour)
	for i in 7:
		var iso := decaler(lundi, i)
		var pastilles: Array = []
		var rencontre: Dictionary = matchs.get(iso, {})
		var joue := true
		if not rencontre.is_empty():
			pastilles.append({"genre": "Match", "texte": _avec_adversaire("Match", rencontre, own), "icone": "trophy", "couleur": Charte.REPOS})
		elif amicaux.has(iso):
			pastilles.append({"genre": "Friendly", "texte": _avec_adversaire("Amical", amicaux[iso], own), "icone": "ball", "couleur": Charte.REPOS})
		else:
			joue = false
			var principale: Dictionary = {}
			for s: Dictionary in seances.get(iso, []):
				if principale.is_empty() or str(principale.get("kind", "")) == "video": principale = s
			if not principale.is_empty():
				var style := style_seance(principale)
				var libelle := str(principale.get("label", ""))
				pastilles.append({"genre": "Session", "texte": libelle if not libelle.is_empty() else "Séance", "icone": style[0], "couleur": style[1]})
		if iso <= jour:
			var n: int = (blesses.get(iso, {}) as Dictionary).size()
			if n > 0: pastilles.append({"genre": "Injury", "texte": "Blessure" if n == 1 else "%d blessures" % n, "icone": "cross", "couleur": Charte.PERTE})
			if selections.has(iso): pastilles.append({"genre": "Selection", "texte": "Sélections", "icone": "flag", "couleur": Charte.MORAL})
			if int(recus.get(iso, 0)) > 0: pastilles.append({"genre": "Mail", "texte": "Courrier +%d" % int(recus[iso]), "icone": "mail", "couleur": Charte.CONFIANCE})
		# Repos : aucun match ni séance, quand le programme du club est connu.
		if not joue and not seances.has(iso) and not sessions.is_empty():
			pastilles.push_front({"genre": "Rest", "texte": "Repos", "icone": "moon", "couleur": Charte.IVOIRE_2})
		out.append({"iso": iso, "pastilles": pastilles})
	return out


## « Match · Nom » : le nom perd ses derniers mots jusqu'à tenir sur la ligne, sinon le sigle ; adversaire inconnu : seul.
static func _avec_adversaire(mot: String, f: Dictionary, own: Variant) -> String:
	if not f.get("home") is Dictionary or not f.get("away") is Dictionary: return mot
	var rival: Dictionary = f.away if f.home.get("id") == own else f.home
	var G: Variant = load("res://ui/game_skin.gd")
	var mots: PackedStringArray = str(G.club_name(rival)).split(" ", false)
	for n in range(mots.size(), 0, -1):
		var essai := " ".join(mots.slice(0, n))
		if Charte.TITRE_GRAS.get_string_size(essai.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x <= LARGEUR_PASTILLE: return "%s · %s" % [mot, essai]
	var sigle := str(G.club_abbr(rival))
	return "%s · %s" % [mot, sigle] if not sigle.is_empty() else mot
