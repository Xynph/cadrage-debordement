extends "res://ui/contextual/apres_match_bandeau.gd"
## Le soir du premier amical de la saison (02/01/2027) : avant les barres du bilan et avant l'infirmerie, la soirée. Le
## score, l'homme du match en grand, les essais et leurs visages, un mot de Gabi, le prochain adversaire et une raison d'y
## être. « Continuer » valide le résultat ; « Le bilan en chiffres » montre l'après-match ordinaire, resté dessous.
## Jamais pour un match confié au staff (il passe droit au bilan). Après le tout premier match vu en grand terrain, la vue
## du direct se choisit ici, et le choix est gardé.
## Données : `live.direct`, l'effectif et le calendrier du modèle ; mots : premier-soir.json. Aucune règle, rien d'inventé.

const PremierMatch = preload("res://ui/contextual/premier_match.gd")
const Banque = preload("res://ui/banque_images.gd")
const FOND_SOIR = preload("res://art/immersive08/lockerroom.png")
const MOTS := "res://ui/contextual/premier-soir.json"
const JOURS := ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
const MOIS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]
const VU := "premier_soir_vu"

var _vue := ""
var _vues: Dictionary = {}
var _ferme := false
## Rencontre de cette soirée (live_view_outils.gd cle_apres_match).
var cle := ""

## Ce match finit-il par la soirée ? Premier amical de la saison, dirigé jusqu'au bout, soirée pas encore passée.
static func due(app: Object, model: Dictionary, cle: String) -> bool:
	if app == null or cle.is_empty() or str(app.management_ui.get(VU, "")) == cle: return false
	var live: Variant = model.get("live")
	if not live is Dictionary or not bool(live.get("finished", false)) or not live.get("direct") is Dictionary: return false
	if not Amicaux.est(model.get("next")) or not PremierMatch.premier_de_la_saison(model): return false
	var vie: Variant = model.get("clubLife")
	var causeries: Variant = vie.get("matchTalks") if vie is Dictionary else null
	var recus: Variant = causeries.get("receipts") if causeries is Dictionary else null
	return recus is Array and not (recus as Array).is_empty() and str(recus[-1].get("phase", "")) == "post" and str(recus[-1].get("status", "")) != "delegated"

static func poser(vue: Control, model_: Dictionary, rencontre: String) -> Control:
	var page: Control = load("res://ui/contextual/premier_soir.gd").new()
	page.app = vue.app
	page.director = vue.director
	page.model = model_
	page.cle = rencontre
	vue.add_child(page)
	return page

func _ready() -> void:
	name = "PremierSoir"
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Au-dessus des repères « i » que l'après-match, dessous, dessine en avant.
	z_index = 30
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if PremierMatch.grand_terrain(app, app.get("user_preferences")) and not app.user_preferences.data.has(PremierMatch.VUE): _vue = "terrain"
	get_viewport().size_changed.connect(_reconstruire)
	_reconstruire()

func _mots() -> Dictionary:
	var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOTS))
	return lu if lu is Dictionary else {}

func _tournure(liste: Array) -> String:
	return str(liste[(maxi(1, int(model.get("meta", {}).get("season", 1))) - 1 + int(model.get("club", {}).get("id", 0))) % liste.size()]) if not liste.is_empty() else ""

func cle_gabi() -> String:
	var score: Array = _live().get("score", [0, 0])
	var ecart := absi(int(score[0]) - int(score[1]))
	var i := issue()
	if i == "nul": return i
	if ecart >= 20: return i + "_large"
	return i + "_serree" if i == "victoire" and ecart <= 5 else i

func phrase_gabi() -> String: return _tournure(_mots().get("gabi", {}).get(cle_gabi(), []))

## Notre meilleur homme : {titre, joueur, note, essais, plaquages, metres}.
func heros() -> Dictionary:
	var homme: Variant = _direct().get("hommeDuMatch")
	if homme is Dictionary and int(homme.get("camp", -1)) == _camp():
		var p := _joueur_connu(str(homme.get("joueur", "")))
		if not p.is_empty(): return {"titre": "HOMME DU MATCH", "joueur": p, "note": homme.get("note"), "essais": int(homme.get("essais", 0)), "plaquages": int(homme.get("plaquages", 0)), "metres": int(homme.get("metres", 0))}
	var notes: Variant = _direct().get("notes")
	var meilleur := {}
	if notes is Dictionary:
		for p: Variant in model.get("squad", []):
			if not p is Dictionary or not notes.get(str(p.get("id", ""))) is Dictionary: continue
			var n: Dictionary = notes[str(p.id)]
			if not (n.get("note") is float or n.get("note") is int): continue
			if meilleur.is_empty() or float(n.note) > float(meilleur.note):
				meilleur = {"titre": "NOTRE MEILLEUR", "joueur": p, "note": float(n.note), "essais": int(n.get("essais", 0)), "plaquages": int(n.get("plaquages", 0)), "metres": int(n.get("metres", 0))}
	return meilleur

## Prochain rendez-vous : amical suivant, sinon première rencontre officielle. {} si rien n'est programmé.
func prochain() -> Dictionary:
	var jour := str(_fixture().get("date", model.get("meta", {}).get("calendarToday", "")))
	var out := {}
	for liste: Array in [Amicaux.liste(model), model.get("calendar", [])]:
		for f: Variant in liste:
			if not f is Dictionary or bool(f.get("played", false)) or str(f.get("date", "")) <= jour: continue
			if out.is_empty() or str(f.date) < str(out.date): out = f
	return out

func _note_de(id: String) -> float:
	var n: Variant = _direct().get("notes", {}).get(id)
	return float(n.get("note", 0.0)) if n is Dictionary and (n.get("note") is float or n.get("note") is int) else 0.0

## Une raison d'avoir envie du match suivant, tirée de ce qui vient d'être vu : [clé, phrase, joueur montré].
func envie() -> Array:
	var mots: Dictionary = _mots().get("envie", {})
	var xv: Array = _live().get("lineup", []) if _live().get("lineup") is Array else []
	var tous: Array = xv + (_live().get("reserves", []) if _live().get("reserves") is Array else [])
	var entres := {}
	for e: Variant in _entres(): entres[str(e.get("id", e.get("inId", ""))) if e is Dictionary else str(e)] = true
	# Un blessé (pas un simple saignement), et celui de son poste qui a joué.
	for a: Variant in tous:
		if not a is Dictionary or int(a.get("injury", 0)) <= 0: continue
		var relais := {}
		for b: Variant in tous:
			if b is Dictionary and str(b.get("id", "")) != str(a.get("id", "")) and str(b.get("pos", "")) == str(a.get("pos", "")) and int(b.get("minutes", 0)) > 0 and str(b.get("dispo", "")) != "blesse" and _note_de(str(b.id)) > _note_de(str(relais.get("id", ""))): relais = b
		if not relais.is_empty(): return ["blesse", _tournure(mots.blesse).format({"ancien": str(a.name), "nom": str(relais.name)}), _joueur_connu(str(relais.id))]
	var jeune := {}
	var banc := {}
	for p: Variant in tous:
		if not p is Dictionary or int(p.get("minutes", 0)) <= 0: continue
		var fiche := _joueur_connu(str(p.get("id", "")))
		if fiche.is_empty(): continue
		var note := _note_de(str(p.id))
		if int(fiche.get("age", 99)) <= 21 and note >= 7.0 and note > _note_de(str(jeune.get("id", ""))): jeune = fiche
		if entres.has(str(p.id)) and note >= 7.0 and note > _note_de(str(banc.get("id", ""))): banc = fiche
	if not jeune.is_empty(): return ["jeune", _tournure(mots.jeune).format({"nom": str(jeune.name), "age": int(jeune.age)}), jeune]
	if not banc.is_empty(): return ["banc", _tournure(mots.banc).format({"nom": str(banc.name)}), banc]
	if issue() == "defaite": return ["revanche", _tournure(mots.revanche), {}]
	var reste := 0
	var jour := str(_fixture().get("date", ""))
	for f: Dictionary in Amicaux.liste(model):
		if not bool(f.get("played", false)) and str(f.get("date", "")) > jour: reste += 1
	if reste > 1: return ["essais", _tournure(mots.essais).format({"n": ["zéro", "un", "deux", "trois", "quatre", "cinq", "six"][mini(reste, 6)]}), {}]
	return ["dernier" if reste == 0 else "suite", _tournure(mots.dernier if reste == 0 else mots.suite), {}]

static func jour_lisible(date: String) -> String:
	var d := Time.get_datetime_dict_from_datetime_string(date, true)
	return "%s %s %s" % [JOURS[int(d.get("weekday", 0))], "1er" if int(d.day) == 1 else str(int(d.day)), MOIS[int(d.month) - 1]] if not d.is_empty() else ""

# ── Dessin ───────────────────────────────────────────────────────────────────────────────────────────

func update_frame(valeur: Dictionary) -> void:
	model = valeur

func _reconstruire() -> void:
	if not is_inside_tree(): return
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	_vues.clear()
	_indexer_clubs()
	var vue := get_viewport_rect().size
	_e = clampf(minf(vue.x / 1920.0, vue.y / 1080.0), 0.5, 2.0)
	var fond := TextureRect.new()
	fond.texture = FOND_SOIR
	fond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fond.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	add_child(_degrade(Color(Charte.PANNEAU, 0.35), Color(Charte.PANNEAU, 0.9), Vector2(0.5, 0.0), Vector2(0.5, 1.0)))
	add_child(_lueur_issue())
	if issue() == "victoire":
		var fete := Confettis.new()
		var club := _couleur(_equipe(_camp()))
		fete.tons = [Charte.IVOIRE, Charte.VERT_CLAIR, Charte.club_trait(club) if club.a > 0 else Charte.GAIN]
		fete.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		fete.offset_bottom = _d(330)
		add_child(fete)
	var marge := MarginContainer.new()
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for bord: Array in [["left", 72], ["right", 72], ["top", 28], ["bottom", 36]]: marge.add_theme_constant_override("margin_" + str(bord[0]), _d(bord[1]))
	add_child(marge)
	var page := _v(24)
	marge.add_child(page)
	page.add_child(_haut())
	var corps := _h(28)
	C.fill(corps, true)
	page.add_child(corps)
	corps.add_child(_carte_heros())
	corps.add_child(_carte_essais())
	corps.add_child(_carte_suite())
	page.add_child(_pied())
	var bouton := find_child("PremierSoirContinuer", true, false) as Button
	# Après le focus que l'après-match, dessous, prend à sa construction.
	_prendre_focus.call_deferred(bouton)

func _prendre_focus(bouton: Button) -> void:
	await get_tree().process_frame
	if is_instance_valid(bouton) and bouton.is_inside_tree() and not _ferme: bouton.grab_focus()

func _haut() -> Control:
	var bloc := _v(4)
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mot: String = {"victoire": "VICTOIRE", "defaite": "DÉFAITE", "nul": "MATCH NUL"}[issue()]
	var titre := _texte("%s · %s" % [str(_mots().get("titre", "Ce soir")).to_upper(), mot], 26, {"victoire": Charte.VERT_CLAIR, "defaite": Charte.PERTE, "nul": Charte.IVOIRE_2}[issue()], Charte.TITRE_EXTRA)
	titre.name = "PremierSoirTitre"
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bloc.add_child(titre)
	var ligne := _h(36)
	ligne.alignment = BoxContainer.ALIGNMENT_CENTER
	bloc.add_child(ligne)
	var score: Array = _live().get("score", [0, 0])
	for k in 2:
		var nom := _texte(G.club_name(_equipe(k)), 34, Charte.IVOIRE, Charte.TITRE_EXTRA)
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if k == 0 else HORIZONTAL_ALIGNMENT_LEFT
		nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		C.fill(nom)
		var ecusson := _blason(_equipe(k), 104)
		if k == 0:
			ligne.add_child(nom)
			ligne.add_child(ecusson)
			var marque := _texte("%d – %d" % [int(score[0]), int(score[1])], 120, Charte.IVOIRE, Charte.TITRE_FICHE)
			marque.name = "PremierSoirScore"
			ligne.add_child(_serre(marque, 128, "PremierSoirScoreCadre"))
		else:
			ligne.add_child(ecusson)
			ligne.add_child(nom)
	return bloc

func _carte(nom: String, part: float) -> Array:
	var cadre := _panneau(Color(Charte.PANNEAU, 0.9), 26, 22)
	cadre.name = nom
	C.fill(cadre, true, part)
	var col := _v(12)
	cadre.add_child(col)
	return [cadre, col]

func _portrait(joueur: Dictionary, cote: float) -> TextureRect:
	var image := G.portrait(int(joueur.get("portraitIndex", 0)), _d(cote), joueur)
	image.tooltip_text = ""
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image

func _carte_heros() -> Control:
	var h := heros()
	var cadre := PanelContainer.new()
	cadre.name = "PremierSoirHeros"
	cadre.add_theme_stylebox_override("panel", _fond(Charte.PANNEAU, 0, 0, -1, -1, Charte.RAYON_PANNEAU))
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	C.fill(cadre, true, 1.05)
	var toile := Control.new()
	toile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toile.clip_contents = true
	cadre.add_child(toile)
	if h.is_empty(): return cadre
	var club := _couleur(_equipe(_camp()))
	var teinte := C.readable_primary_fill(club) if club.a > 0.0 else Charte.PANNEAU
	var fond := ColorRect.new()
	fond.color = teinte
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	toile.add_child(fond)
	# Le portrait entier, carré, à la largeur de la carte ; son bas se fond dans la couleur du club.
	var image := _portrait(h.joueur, 560)
	image.name = "PremierSoirVisage"
	image.custom_minimum_size = Vector2.ZERO
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	toile.add_child(image)
	var voile := _degrade(Color(teinte, 0.0), teinte, Vector2(0.5, 0.0), Vector2(0.5, 1.0))
	toile.add_child(voile)
	var caler := func():
		var cote := minf(toile.size.x, toile.size.y * 0.86)
		image.set_anchors_preset(Control.PRESET_TOP_LEFT)
		image.position = Vector2((toile.size.x - maxf(cote, toile.size.x)) * 0.5, 0)
		image.size = Vector2(toile.size.x, cote)
		voile.set_anchors_preset(Control.PRESET_TOP_LEFT)
		voile.position = Vector2(0, cote * 0.68)
		voile.size = Vector2(toile.size.x, cote * 0.32 + 1.0)
	toile.resized.connect(caler)
	var bas := _v(4)
	bas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bas.alignment = BoxContainer.ALIGNMENT_END
	toile.add_child(bas)
	bas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for cote: Array in [["offset_left", 28], ["offset_top", 20], ["offset_right", -28], ["offset_bottom", -22]]: bas.set(cote[0], _d(cote[1]))
	bas.add_child(_texte(str(h.titre), 20, Charte.IVOIRE, Charte.TITRE_GRAS))
	var nom := _texte(str(h.joueur.get("name", "")), 46, Charte.IVOIRE, Charte.TITRE_EXTRA)
	nom.name = "PremierSoirHerosNom"
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bas.add_child(nom)
	var chiffres := _h(16)
	bas.add_child(chiffres)
	if h.note is float or h.note is int: chiffres.add_child(_pastille_note(float(h.note), 30))
	var faits: Array[String] = []
	if int(h.essais) > 0: faits.append(P.plural(int(h.essais), "essai", "essais"))
	if int(h.plaquages) > 0: faits.append(P.plural(int(h.plaquages), "plaquage", "plaquages"))
	if int(h.metres) > 0: faits.append("%d m" % int(h.metres))
	var resume := _texte(" · ".join(PackedStringArray(faits)), 22, Charte.IVOIRE, Charte.TITRE_GRAS)
	resume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chiffres.add_child(resume)
	return cadre

## Nos essais, un visage et une minute chacun ; sans essai, les points au pied.
func _carte_essais() -> Control:
	var paire := _carte("PremierSoirEssais", 1.0)
	var col: VBoxContainer = paire[1]
	var marques: Array = _direct().get("marques", []) if _direct().get("marques") is Array else []
	var essais: Array = marques.filter(func(m: Variant) -> bool: return m is Dictionary and int(m.get("equipe", -1)) == _camp() and str(m.get("kind", "")) == "try")
	var lignes := essais
	if essais.is_empty(): lignes = marques.filter(func(m: Variant) -> bool: return m is Dictionary and int(m.get("equipe", -1)) == _camp())
	col.add_child(_texte(("NOS ESSAIS" if essais.size() != 1 else "NOTRE ESSAI") if not essais.is_empty() else ("NOS POINTS" if not lignes.is_empty() else "PAS UN POINT CE SOIR"), 24, Charte.IVOIRE, Charte.TITRE_EXTRA))
	# Un joueur par ligne, toutes ses minutes ensemble.
	var groupes: Array = []
	for m: Dictionary in lignes:
		var id := str(m.get("joueur")) if m.get("joueur") != null else ""
		var heure := str(m.get("horloge", "")).trim_suffix("′").trim_suffix("'") + "′"
		var deja := groupes.filter(func(g: Dictionary) -> bool: return not id.is_empty() and g.id == id)
		if deja.is_empty(): groupes.append({"id": id, "nom": str(m.get("nom", "")) if not id.is_empty() else "Essai de pénalité", "heures": [heure]})
		else: deja[0].heures.append(heure)
	var place := 5
	var cote := 96.0 if groupes.size() <= 3 else 72.0
	for g: Dictionary in groupes.slice(0, place if groupes.size() <= place else place - 1):
		col.add_child(_ligne_essai(str(g.id), str(g.nom), "  ".join(PackedStringArray(g.heures)), cote, "PremierSoirEssai"))
	if groupes.size() > place: col.add_child(_texte("et %d autres" % (groupes.size() - place + 1), 20, Charte.IVOIRE_2, Charte.TITRE_GRAS))
	var vide := Control.new()
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(vide)
	# Celui qui a passé les coups de pied.
	var pied := buteur(marques, _camp())
	if not pied.is_empty() and not essais.is_empty():
		var filet := ColorRect.new()
		filet.color = Charte.FILET
		filet.custom_minimum_size.y = 1
		filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(filet)
		col.add_child(_texte("AU PIED", 24, Charte.IVOIRE_2, Charte.TITRE_EXTRA))
		col.add_child(_ligne_essai(str(pied.id), str(pied.nom), P.plural(int(pied.points), "point", "points"), 72.0, "PremierSoirButeur"))
	return paire[0]

## Notre meilleur botteur du match : {id, nom, points} (transformations 2, pénalités et drops 3).
static func buteur(marques: Array, camp: int) -> Dictionary:
	var totaux := {}
	for m: Variant in marques:
		if not m is Dictionary or int(m.get("equipe", -1)) != camp: continue
		var qui: Variant = m.get("buteur") if str(m.get("nature", "")) == "essai-transforme" else (m if str(m.get("nature", "")) in ["penalite", "drop"] else null)
		if not qui is Dictionary or qui.get("joueur") == null: continue
		var id := str(qui.joueur)
		if not totaux.has(id): totaux[id] = {"id": id, "nom": str(qui.get("nom", "")), "points": 0}
		totaux[id].points += 2 if str(m.nature) == "essai-transforme" else 3
	var meilleur := {}
	for id: String in totaux:
		if meilleur.is_empty() or int(totaux[id].points) > int(meilleur.points): meilleur = totaux[id]
	return meilleur

func _ligne_essai(id: String, nom_: String, droite: String, cote: float, nom_noeud: String) -> Control:
	var rang := _h(18)
	rang.name = nom_noeud
	var p := _joueur_connu(id) if not id.is_empty() else {}
	var visage: Control = _portrait(p, cote) if not p.is_empty() else _blason(_equipe(_camp()), cote * 0.85)
	visage.custom_minimum_size = Vector2(_d(cote), _d(cote))
	visage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rang.add_child(visage)
	var nom := _texte(nom_, 30, Charte.IVOIRE, Charte.TITRE_EXTRA)
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	C.fill(nom)
	rang.add_child(nom)
	var valeur := _texte(droite, 30, Charte.VERT_CLAIR, Charte.TITRE_EXTRA)
	valeur.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rang.add_child(valeur)
	return rang

## Le mot de Gabi, puis le prochain adversaire et ce qui donne envie d'y être.
func _carte_suite() -> Control:
	var paire := _carte("PremierSoirSuite", 1.15)
	var col: VBoxContainer = paire[1]
	var gabi := _h(18)
	col.add_child(gabi)
	var tete := PORTRAIT.new()
	tete.framing = "visage"
	tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tete.custom_minimum_size = Vector2(_d(128), _d(128))
	tete.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gabi.add_child(tete)
	var mot := _texte("« %s »" % phrase_gabi(), 31, Charte.IVOIRE, Charte.TITRE_GRAS, true)
	mot.name = "PremierSoirGabi"
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	C.fill(mot)
	gabi.add_child(mot)
	var filet := ColorRect.new()
	filet.color = Charte.FILET
	filet.custom_minimum_size.y = 1
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(filet)
	var f := prochain()
	if f.is_empty():
		C.fill(filet)
		return paire[0]
	var nous: Variant = model.get("club", {}).get("id")
	var dehors: bool = f.get("away", {}).get("id") == nous
	var adverse: Dictionary = f.home if dehors else f.away
	col.add_child(_texte("LE PROCHAIN", 24, Charte.IVOIRE_2, Charte.TITRE_EXTRA))
	var rang := _h(20)
	col.add_child(rang)
	rang.add_child(_blason(adverse, 140))
	var infos := _v(2)
	infos.alignment = BoxContainer.ALIGNMENT_CENTER
	C.fill(infos)
	rang.add_child(infos)
	var nom := _texte(G.club_name(adverse), 42, Charte.IVOIRE, Charte.TITRE_EXTRA, true)
	nom.name = "PremierSoirAdversaire"
	infos.add_child(nom)
	infos.add_child(_texte("%s · %s" % [jour_lisible(str(f.date)), "à l’extérieur" if dehors else "à domicile"], 25, Charte.IVOIRE_2, Charte.TITRE_GRAS))
	var raison := envie()
	# La raison d'y être, dans son propre cadre : c'est elle qui reste en tête.
	var cadre := _panneau(Charte.PANNEAU_3, 20, 16, Charte.RAYON_CARTE)
	C.fill(cadre, true)
	col.add_child(cadre)
	var bas := _h(20)
	cadre.add_child(bas)
	if not (raison[2] as Dictionary).is_empty():
		var p := _portrait(raison[2], 132)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bas.add_child(p)
	var phrase := _texte(str(raison[1]), 31, Charte.IVOIRE, Charte.TITRE_EXTRA, true)
	phrase.name = "PremierSoirEnvie"
	phrase.set_meta("raison", raison[0])
	phrase.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	C.fill(phrase)
	bas.add_child(phrase)
	return paire[0]

func _bouton(texte: String, nom: String, fond: Color, encre: Color, contour: Color, action: Callable) -> Button:
	var b := Button.new()
	b.name = nom
	b.text = texte
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("contextual_enabled", true)
	b.add_theme_font_override("font", Charte.TITRE_EXTRA)
	b.add_theme_font_size_override("font_size", _f(24))
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(c, encre)
	b.add_theme_stylebox_override("normal", Charte.style_pilule(fond, contour, _d(30), _d(12)))
	for etat: String in ["hover", "pressed"]: b.add_theme_stylebox_override(etat, Charte.style_pilule(fond.lightened(0.12) if fond.a > 0.0 else Charte.PANNEAU_3, contour, _d(30), _d(12)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.custom_minimum_size.y = _d(64)
	b.pressed.connect(action)
	return b

func _pied() -> Control:
	var rang := _h(20)
	rang.name = "PremierSoirPied"
	rang.add_child(_bouton("LE BILAN EN CHIFFRES", "PremierSoirBilan", Color(Charte.PANNEAU, 0.85), Charte.IVOIRE, Color(Charte.IVOIRE, 0.45), voir_bilan))
	var milieu := _h(12)
	milieu.alignment = BoxContainer.ALIGNMENT_CENTER
	C.fill(milieu)
	rang.add_child(milieu)
	if not _vue.is_empty():
		var question := _texte("Au prochain match :", 22, Charte.IVOIRE, Charte.TITRE_GRAS)
		question.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		milieu.add_child(question)
		for choix: Array in [["terrain", "GRAND TERRAIN"], ["complete", "VUE COMPLÈTE"]]:
			var b := _bouton(choix[1], "PremierSoirVue_" + str(choix[0]), Charte.PANNEAU, Charte.IVOIRE, Charte.IVOIRE, _choisir_vue.bind(choix[0]))
			b.icon = load("res://art/vues/vue-%s.webp" % choix[0])
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", _d(104))
			b.add_theme_font_size_override("font_size", _f(20))
			b.custom_minimum_size = Vector2(_d(300), _d(64))
			_vues[choix[0]] = b
			milieu.add_child(b)
		_montrer_vue()
	rang.add_child(_bouton("CONTINUER  →", "PremierSoirContinuer", Charte.OR, Charte.PANNEAU, Color.TRANSPARENT, continuer))
	return rang

func _montrer_vue() -> void:
	for id: String in _vues:
		var choisi := id == _vue
		var style := Charte.style_pilule(Charte.SELECTION if choisi else Color(Charte.PANNEAU, 0.85), Charte.VERT_CLAIR if choisi else Color(Charte.IVOIRE, 0.3), _d(14), _d(6))
		if choisi: style.set_border_width_all(maxi(2, _d(3)))
		(_vues[id] as Button).add_theme_stylebox_override("normal", style)

func _choisir_vue(id: String) -> void:
	_vue = id
	_garder_vue()
	_montrer_vue()

func _garder_vue() -> void:
	var reglages: Variant = app.get("user_preferences")
	if _vue.is_empty() or reglages == null or str(reglages.data.get(PremierMatch.VUE, "")) == _vue: return
	if not reglages.set_value(PremierMatch.VUE, _vue): app.notice("Réglage non enregistré", reglages.last_error)

func _passer() -> void:
	_ferme = true
	_garder_vue()
	app.management_ui[VU] = cle

## L'après-match ordinaire, dessous, garde sa validation.
func voir_bilan() -> void:
	if _ferme: return
	_passer()
	var dessous: Variant = get_parent().get("apres_match")
	queue_free()
	if dessous is Control and is_instance_valid(dessous): dessous.call_deferred("_focus_valider")

func continuer() -> void:
	if _ferme or app.waiting: return
	_passer()
	director.command("finish_round")

## Échap va au bilan ; les raccourcis du direct, dessous, restent sans effet.
func _input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed or touche.echo or not is_visible_in_tree() or _ferme: return
	if touche.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		voir_bilan()
