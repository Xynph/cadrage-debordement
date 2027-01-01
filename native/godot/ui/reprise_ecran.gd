extends "res://ui/immersive08/preparation_socle.gd"
## La reprise en trois onglets : date de reprise, matchs amicaux, stage. Matchs amicaux (maquette B, 08/12/2026) : une
## colonne par date, l'affiche choisie puis quatre propositions ; un clic choisit et valide. Les « ≈ » sont les estimations
## du staff (reprise.cjs). Lecture du modèle seulement : chaque choix passe par une commande du moteur.
const DateReprise = preload("res://ui/reprise_date.gd")
const Ferme = preload("res://ui/ferme.gd")
const Tag = preload("res://ui/competition_tag.gd")
const Delegation = preload("res://ui/immersive08/avant_match_delegation.gd")
const Identity = preload("res://ui/player_identity.gd")

## Écart de niveau estimé, de -2 à 2 : signe, mot, couleur.
const NIVEAUX := [["▼▼", "Bien plus faible", Color("8fdc8f")], ["▼", "Plus faible", Color("d2e05a")], ["=", "Notre niveau", Color("6db7ff")], ["▲", "Plus fort", Color("ffab4a")], ["▲▲", "Bien plus fort", Color("ff6f61")]]
const FATIGUES := [["Faible", Color("7fd68f")], ["Moyenne", Color("ffab4a")], ["Forte", Color("ff6f61")]]
const DOMICILE := Color("6fd6cf")
const EXTERIEUR := Color("c7a6f5")
const PROGRAMMES := [["rodage", "Rodage"], ["equilibre", "Équilibré"], ["releve", "Relevé"]]
const JOURS := ["DIM.", "LUN.", "MAR.", "MER.", "JEU.", "VEN.", "SAM."]
const MOIS := ["JANV.", "FÉVR.", "MARS", "AVRIL", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]

var hauteur := 1230.0
var corps: Control
## Bord droit du dernier onglet (unités du gabarit) : les commandes de l'en-tête commencent après.
var fin_onglets := 0.0

## Pose la reprise dans `parent` (unités du gabarit : 2248 de large, `haut` de haut).
static func embed(application: Control, parent: Control, haut: float) -> Control:
	var ecran = load("res://ui/reprise_ecran.gd").new()
	# La reprise n’a pas de commandes de match : le contexte créé par le socle (un Node hors de l’arbre) est rendu.
	ecran.match_context.free()
	ecran.app = application
	ecran.state = application.management_ui.preparation
	ecran.hauteur = haut
	ecran.name = "RepriseDialog"
	ecran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(ecran)
	D.place(ecran, Rect2(0, 0, 2248, haut))
	ecran._monter()
	return ecran

func _monter() -> void:
	app.heading = D.text(self, 0, 72, "LA REPRISE.", 76, Charte.IVOIRE, 800, _large_police("LA REPRISE.", Charte.TITRE_FICHE, 76) + 14.0)
	app.heading.add_theme_font_override("font", Charte.TITRE_FICHE)
	app.bridge.model_changed.connect(_model_changed)
	tree_exiting.connect(func():
		if app.bridge.model_changed.is_connected(_model_changed): app.bridge.model_changed.disconnect(_model_changed))
	_dessiner()

func _model_changed(_model: Dictionary) -> void:
	_dessiner.call_deferred()

func _donnees() -> Dictionary:
	var r: Variant = app.model.get("clubLife", {}).get("reprise", {})
	return r if r is Dictionary else {}

func _decision(cle: String) -> Dictionary:
	for decision: Dictionary in _donnees().get("decisions", []):
		if str(decision.get("key", "")) == cle: return decision
	return {}

## Onglet ouvert, gardé tant que la page le reste (aucun saut après un clic) : à l'ouverture, la décision attendue
## aujourd'hui, sinon la première à prendre, sinon les amicaux.
func _onglet() -> String:
	var choisi := str(state.get("reprise_onglet", ""))
	if not choisi.is_empty(): return choisi
	var r := _donnees()
	choisi = "amicaux" if r.get("amicaux") is Dictionary else "date"
	for cle in ["stage", "amicaux"]:
		if bool(_decision(cle).get("pending", false)): choisi = cle
	for cle in ["stage", "amicaux"]:
		if (r.get("due", []) as Array).has(cle): choisi = cle
	state.reprise_onglet = choisi
	return choisi

func _ouvrir_onglet(cle: String) -> void:
	state.reprise_onglet = cle
	_dessiner()
	var bouton := find_child("RepriseOnglet_" + cle, true, false) as Button
	if bouton != null: FocusLater.grab(bouton)

func _dessiner() -> void:
	if not is_inside_tree(): return
	var focus := ""
	var proprietaire := get_viewport().gui_get_focus_owner()
	if proprietaire != null and corps != null and corps.is_ancestor_of(proprietaire): focus = str(proprietaire.name)
	if corps != null:
		remove_child(corps)
		corps.queue_free()
	corps = Control.new()
	corps.name = "RepriseCorps"
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corps)
	D.place(corps, Rect2(0, 0, 2248, hauteur))
	if not bool(_donnees().get("available", false)): return
	var onglet := _onglet()
	_onglets(onglet)
	if onglet == "amicaux": _amicaux()
	elif onglet == "stage" and not _decision("stage").is_empty(): _stage()
	else: DateReprise.build(self, corps, hauteur)
	if not focus.is_empty():
		var retrouve := corps.find_child(focus, true, false) as Control
		if retrouve != null: FocusLater.grab(retrouve)

static func _court(iso: String) -> String:
	var p := iso.split("-")
	return "%s/%s" % [p[2], p[1]] if p.size() == 3 else ""

func _onglets(actif: String) -> void:
	var r := _donnees()
	var club: Dictionary = r.get("club", {})
	var amicaux: Variant = r.get("amicaux")
	var lignes: Array = []
	var date := str(club.get("date", "")) if club.get("date") != null else ""
	lignes.append(["date", "Date de reprise  " + _court(date), not date.is_empty() and date <= str(r.get("calendarToday", ""))])
	var programme := _decision("amicaux")
	var texte := "Matchs amicaux  %d" % ((amicaux as Dictionary).get("matches", []) as Array).size() if amicaux is Dictionary else "Matchs amicaux"
	if bool(programme.get("pending", false)) and programme.get("due") != null: texte += "  · à valider aujourd’hui" if str(programme.due) == str(r.get("calendarToday", "")) else "  · avant le " + _court(str(programme.due))
	lignes.append(["amicaux", texte, false])
	var stage := _decision("stage")
	texte = "Stage"
	if bool(stage.get("pending", false)) and stage.get("due") != null: texte += "  avant le " + _court(str(stage.due))
	lignes.append(["stage", texte, stage.get("selected") != null])
	var x: float = app.heading.size.x / maxf(.01, C.density) + 44.0
	for ligne: Array in lignes:
		var libelle: String = ("✓ " if ligne[2] else "") + str(ligne[1]).to_upper()
		var large := _large_police(libelle, Charte.TITRE_GRAS, 21) + 44.0
		var bouton := _bouton(corps, Rect2(x, 20, large, 56), libelle, _ouvrir_onglet.bind(ligne[0]), "onglet", "", "RepriseOnglet_" + str(ligne[0]), ligne[0] == actif)
		bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
		x += large + 8.0
	fin_onglets = x

## Carte de « Date de reprise » et de « Stage » : coins et ombre des tuiles ; retenue : voile et contour verts.
func _tuile(parent: Node, rectangle: Rect2, id: String, retenue: bool) -> Panel:
	var carte := D.rect(parent, rectangle, Charte.PANNEAU.lerp(PRET, .14) if retenue else Charte.PANNEAU, Charte.RAYON_CARTE, PRET if retenue else Color.TRANSPARENT)
	carte.name = id
	if retenue: (carte.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(3)))
	return carte

## Carte entière cliquable : survol en voile, aux coins de la carte.
func _zone_carte(parent: Node, rectangle: Rect2, action: Callable, id: String, rayon: int = Charte.RAYON_CARTE) -> Button:
	var zone := _zone(parent, rectangle, action, id, "")
	zone.add_theme_stylebox_override("hover", Charte.sans_ombre(C.box(Color(Charte.IVOIRE, .06), Color.TRANSPARENT, rayon, 0)))
	zone.add_theme_stylebox_override("pressed", Charte.sans_ombre(C.box(Color(Charte.IVOIRE, .1), Color.TRANSPARENT, rayon, 0)))
	return zone

## Conseil de Gabi en bande : son visage, sa phrase et, s'il n'est pas déjà suivi, le bouton doré.
func _conseil(parent: Control, y: float, texte: String, suivre: Callable, id: String, id_bouton: String) -> void:
	var bande := _tuile(parent, Rect2(0, y, 2248, 94), id, false)
	Delegation._visage_gabi(_disque(bande, Rect2(20, 12, 70, 70)), float(C.px(70)))
	var large := 1760.0 if suivre.is_valid() else 2110.0
	var parole := C.label("« %s »" % texte, 24, Charte.IVOIRE, false, 500)
	parole.name = id + "Parole"
	parole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bande.add_child(parole)
	D.place(parole, Rect2(112, 8, large, 78))
	parole.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parole.clip_text = true
	parole.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parole.custom_minimum_size = Vector2.ZERO
	parole.size = Vector2(C.px(large), C.px(78))
	if suivre.is_valid(): _bouton_or(bande, Rect2(2248 - 324, 20, 300, 54), "Suivre le conseil", suivre, id_bouton, false)

func _disque(parent: Node, rectangle: Rect2) -> Panel:
	var disque := D.rect(parent, rectangle, Charte.PANNEAU_3, 999)
	disque.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	return disque

## Drapeau d'une nation (code de l'équipe) ; faux s'il n'y en a pas.
func _drapeau(parent: Node, zone: Rect2, nation: String) -> bool:
	var international: Variant = app.model.get("international")
	for equipe: Variant in international.get("teams", []) if international is Dictionary else []:
		if not equipe is Dictionary or str(equipe.get("id", "")) != nation: continue
		var texture := Identity.flag_texture(str(equipe.get("flagCode", "")).to_lower())
		if texture == null: return false
		var image := TextureRect.new()
		image.texture = texture
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(image)
		D.place(image, zone)
		return true
	return false

# ------------------------------------------------------------------------------------------------------- stage

## Pictogramme, couleur et photo de chaque stage (photos du jeu ; la partie vide de l'image est à gauche, on garde la droite).
const STAGES := {"physique": ["train", ATTAQUE, "res://art/actus/actu-entrainement-3.webp"], "cohesion": ["people", PRET, "lockerroom"],
	"technique": ["tactic", DEFENSE, "analysis-room"], "equilibre": ["calendar", AVOIR, "club-centre-entrainement-niveau-4"]}
## Les six effets possibles, toujours à la même place d'une carte à l'autre : [début du texte du moteur, mot sans effet].
const EFFETS := [["condition", "Condition aux premiers matchs"], ["risque", "Risque de blessure"], ["charge", "Charge physique"], ["automatismes", "Automatismes"], ["moral", "Moral"], ["cohésion", "Cohésion du vestiaire"]]

## Une carte par orientation : sa photo, son programme et ses effets en jauges, écrits avant le choix. Un clic choisit ; Gabi
## conseille ou décide.
func _stage() -> void:
	var decision := _decision("stage")
	var racine := Control.new()
	racine.name = "RepriseDecision"
	racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(racine)
	D.place(racine, Rect2(0, 0, 2248, hauteur))
	var bloc := Control.new()
	bloc.name = "RepriseDecision_stage"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	racine.add_child(bloc)
	D.place(bloc, Rect2(0, 0, 2248, hauteur))
	var options: Array = decision.get("options", [])
	var editable := bool(decision.get("editable", false))
	var retenu := str(decision.get("selected", "")) if decision.get("selected") != null else ""
	var conseil: Dictionary = decision.get("advice", {}) if decision.get("advice") is Dictionary else {}
	var choisir := func(id: String) -> void:
		if editable and not app.waiting: app._command("reprise_decide", {"decision": "stage", "option": id})
	if editable and retenu.is_empty(): _gabi(bloc, Rect2(2248 - 292, 22, 292, 54), "Confier à Gabi", choisir.bind("staff"), "RepriseDecisionStaff_stage")
	var pied := 118.0 if editable and not conseil.is_empty() else 0.0
	var rangee := Control.new()
	rangee.name = "RepriseDecisionOptions_stage"
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.add_child(rangee)
	var h := minf(1010.0, hauteur - 104 - pied)
	D.place(rangee, Rect2(0, 104, 2248, h))
	var ecart := 24.0
	var w := (2248.0 - ecart * (options.size() - 1)) / maxf(1.0, options.size())
	var sommets := _sommets(options)
	for i in options.size():
		var o: Dictionary = options[i]
		var id := str(o.get("id", ""))
		var style: Array = STAGES.get(id, ["calendar", AVOIR, ""])
		var choisi := id == retenu
		var carte := _tuile(rangee, Rect2(i * (w + ecart), 0, w, h), "RepriseStage_" + id, choisi)
		_photo(carte, Rect2(4, 4, w - 8, 290), str(style[2]), Charte.PANNEAU.lerp(PRET, .14) if choisi else Charte.PANNEAU)
		# Posée dans la rangée, sur la carte : l'option est un enfant direct des options, comme pour les autres décisions.
		var zone := _zone_carte(rangee, Rect2(i * (w + ecart), 0, w, h), choisir.bind(id), "RepriseDecisionOption_stage_" + id)
		zone.accessibility_name = ("Retenu · " if choisi else "Choisir · ") + str(o.get("label", ""))
		Ferme.si(zone, not editable and not choisi, "trop_tard", "", Ferme.ECRAN)
		var rond := D.rect(carte, Rect2(24, 242, 76, 76), Charte.PANNEAU.lerp(style[1], .22), 999, style[1])
		_icone(rond, 16, 38, 44, str(style[0]), style[1])
		var titre := D.text(carte, 116, 294, str(o.get("label", "")), 36, Charte.IVOIRE, 800, w - 132)
		titre.add_theme_font_override("font", Charte.TITRE_EXTRA)
		var detail := C.label(str(o.get("detail", "")), 24, Charte.IVOIRE_2, false, 500)
		detail.name = "RepriseStageDetail_" + id
		detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(detail)
		D.place(detail, Rect2(24, 332, w - 48, 92))
		detail.clip_text = true
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.custom_minimum_size = Vector2.ZERO
		detail.size = Vector2(C.px(w - 48), C.px(92))
		_jauges(carte, Rect2(24, 436, w - 48, h - 444), id, str(o.get("summary", "")), sommets)
		if choisi: _pastille_photo(carte, "Confié à Gabi" if bool(decision.get("staff", false)) else "Retenu", PRET, "check", "RepriseStageRetenu")
		elif str(conseil.get("option", "")) == id and editable: _pastille_photo(carte, "Conseillé par Gabi", AVOIR, "star", "RepriseStageConseil")
	if pied > 0.0:
		var avis := str(conseil.get("option", "")) != retenu
		_conseil(bloc, 104 + h + 24, str(conseil.get("text", "")), choisir.bind(str(conseil.get("option", ""))) if avis else Callable(), "RepriseDecisionGabi_stage", "RepriseDecisionFollow_stage")

## Pastille posée sur la photo : fond plein pour rester lisible.
func _pastille_photo(carte: Control, texte: String, couleur: Color, icone: String, id: String) -> void:
	D.rect(carte, Rect2(20, 20, _largeur_pill(texte, icone, 24), 37), Charte.PANNEAU, Charte.RAYON_PETIT)
	_pill(carte, 20, 38, texte, couleur, icone, id, 24)

## Photo en tête de carte : recadrée à droite, aux coins de la carte, fondue dans son fond.
func _photo(carte: Control, zone: Rect2, id: String, fond: Color) -> void:
	var source: Texture2D = load(id) if id.begins_with("res://") else C.texture(id)
	if source == null: return
	var cadre := D.rect(carte, zone, fond, Charte.RAYON_PETIT)
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var taille := source.get_size()
	var coupe := Vector2(minf(taille.x, taille.y * zone.size.x / zone.size.y), 0)
	coupe.y = coupe.x * zone.size.y / zone.size.x
	var decoupe := AtlasTexture.new()
	decoupe.atlas = source
	decoupe.region = Rect2(Vector2(taille.x - coupe.x, (taille.y - coupe.y) / 2.0) if not id.begins_with("res://") else (taille - coupe) / 2.0, coupe)
	var image := TextureRect.new()
	image.name = "RepriseStagePhoto"
	image.texture = decoupe
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(image)
	D.place(image, Rect2(Vector2.ZERO, zone.size))
	var voile := _degrade(cadre, Rect2(Vector2.ZERO, zone.size), [[0.0, Color(fond, 0.0)], [.45, Color(fond, 0.0)], [1.0, fond]], 0.0)
	voile.vertical = true

static func _rang_effet(effet: String) -> int:
	for i in EFFETS.size():
		if effet.to_lower().begins_with(EFFETS[i][0]): return i
	return -1

## Valeur écrite dans l'effet (« moral +4 » → 4) ; sans chiffre (risque), 0.
static func _valeur_effet(effet: String) -> float:
	for mot: String in effet.replace("−", "-").split(" ", false):
		if (mot.begins_with("+") or mot.begins_with("-")) and mot.substr(1).replace(",", ".").is_valid_float(): return mot.replace(",", ".").to_float()
	return 0.0

## Plus grand effet de chaque sorte parmi les stages : la jauge pleine.
static func _sommets(options: Array) -> Array:
	var sommets: Array = EFFETS.map(func(_e): return 0.0)
	for o: Dictionary in options:
		for effet: String in str(o.get("summary", "")).trim_suffix(".").split(", ", false):
			var rang := _rang_effet(effet)
			if rang >= 0: sommets[rang] = maxf(sommets[rang], absf(_valeur_effet(effet)))
	return sommets

## Six jauges partant du milieu : à droite ce qui monte, à gauche ce qui baisse ; vert un plus, rouge un moins. Le texte du
## moteur reste écrit en entier au-dessus de sa jauge ; sans effet, le mot est estompé et la jauge vide.
func _jauges(carte: Control, zone: Rect2, id: String, resume: String, sommets: Array) -> void:
	var par_rang := {}
	var hors: Array[String] = []
	for effet: String in resume.trim_suffix(".").split(", ", false):
		var rang := _rang_effet(effet)
		if rang >= 0: par_rang[rang] = effet
		else: hors.append(effet)
	# Ce qui n'a pas de jauge (« Aucun écart… ») s'écrit sous elles : les six lignes restent alignées d'une carte à l'autre.
	var y := zone.position.y
	var pas := (zone.size.y - 44.0) / EFFETS.size()
	for i in hors.size(): _ligne_effet(carte, zone.position.x, zone.end.y - 16.0 - 30.0 * (hors.size() - 1 - i), hors[i], Charte.IVOIRE, zone.size.x, "RepriseStageEffet_%s_h%d" % [id, i])
	for i in EFFETS.size():
		var effet := str(par_rang.get(i, ""))
		var present := not effet.is_empty()
		var couleur := _couleur_effet(effet) if present else Charte.IVOIRE_3
		if present: _ligne_effet(carte, zone.position.x, y + 30, effet, couleur, zone.size.x, "RepriseStageEffet_%s_%d" % [id, i])
		else: _ligne_effet(carte, zone.position.x, y + 30, EFFETS[i][1], couleur, zone.size.x, "RepriseStageNeutre_%s_%d" % [id, i])
		var rail := D.rect(carte, Rect2(zone.position.x, y + 44, zone.size.x, 12), Charte.PANNEAU_3, 999)
		var milieu := zone.size.x / 2.0
		if present:
			var valeur := _valeur_effet(effet)
			var part := absf(valeur) / float(sommets[i]) if valeur != 0.0 and float(sommets[i]) > 0.0 else .5
			var monte := valeur > 0.0 or effet.to_lower().contains("en hausse")
			var long := maxf(14.0, milieu * part)
			D.rect(rail, Rect2(milieu if monte else milieu - long, 0, long, 12), couleur, 999)
		D.rect(rail, Rect2(milieu - 2, -4, 4, 20), Charte.IVOIRE if present else Charte.IVOIRE_3, 2)
		y += pas

func _ligne_effet(carte: Control, x: float, baseline: float, effet: String, couleur: Color, place: float, id: String) -> void:
	var mot := effet.left(1).to_upper() + effet.substr(1)
	# Petite fenêtre : la fin de phrase commune part avant que le texte ne soit coupé.
	if _largeur(mot, 14) + 4.0 > place: mot = mot.trim_suffix(" en début de saison").replace("préparation habituelle", "préparation")
	var taille := 25
	while taille > 14 and _largeur(mot, taille) + 4.0 > place: taille -= 1
	_texte(carte, x, baseline, mot, taille, couleur, place).name = id

## Vert : un plus pour le groupe ; rouge : un moins (condition en retard, risque ou charge en hausse).
static func _couleur_effet(effet: String) -> Color:
	var bas := effet.to_lower()
	if bas.begins_with("aucun"): return Charte.IVOIRE_2
	if bas.contains("en hausse"): return ALERTE
	if bas.contains("en baisse"): return PRET
	var moins := bas.contains("−") or bas.contains(" -")
	if bas.begins_with("charge"): moins = not moins
	return ALERTE if moins else PRET

# ---------------------------------------------------------------------------------------------- matchs amicaux

func _commande(payload: Dictionary) -> void:
	if not app.waiting: app._command("reprise_amical", payload)

func _amicaux() -> void:
	var racine := Control.new()
	racine.name = "RepriseDecision"
	racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(racine)
	D.place(racine, Rect2(0, 0, 2248, hauteur))
	var bloc := Control.new()
	bloc.name = "RepriseDecision_amicaux"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	racine.add_child(bloc)
	D.place(bloc, Rect2(0, 0, 2248, hauteur))
	var valeur: Variant = _donnees().get("amicaux")
	var matchs: Array = (valeur as Dictionary).get("matches", []) if valeur is Dictionary else []
	_programme(bloc, str((valeur as Dictionary).get("programme", "")) if valeur is Dictionary else "")
	if matchs.is_empty():
		var vide := _panneau(bloc, Rect2(0, 104, 2248, 240), "", "AmicauxAucun")
		_pill(vide, 1000, 120, "Aucun amical à choisir", Charte.IVOIRE, "calendar", "AmicauxAucunTexte", 24)
		return
	if matchs.any(func(m: Dictionary): return bool(m.get("editable", false))):
		_gabi(bloc, Rect2(2248 - 292, 22, 292, 54), "Gabi choisit tout", _commande.bind({"gabi": true}), "AmicalGabiTout")
	var ecart := 22.0 if matchs.size() < 4 else 16.0
	var large := (2248.0 - ecart * (matchs.size() - 1)) / matchs.size() if matchs.size() > 2 else 735.0
	for i in matchs.size():
		_colonne(bloc, Rect2(i * (large + ecart), 104, large, hauteur - 104), matchs[i], i, matchs.size() >= 4)

## Programme des amicaux pas encore arrêté : tout ce qui est affiché n'est qu'une proposition. Rien n'est donc coché ni
## allumé, et un clic sur la proposition retenue par défaut la valide (avant le 25/12/2026, elle était déjà cochée et son
## clic ne faisait rien : « Continuer » ramenait ici sans fin).
func _a_valider() -> bool:
	return bool(_decision("amicaux").get("pending", false))

## Sélecteur du programme (Rodage / Équilibré / Relevé).
func _programme(parent: Control, retenu: String) -> void:
	var decision := _decision("amicaux")
	if decision.is_empty(): return
	var editable := bool(decision.get("editable", false))
	var selection := str(decision.get("selected", "")) if decision.get("selected") != null else retenu
	var barre := D.rect(parent, Rect2(2248 - 292 - 18 - 444, 20, 444, 58), Charte.PANNEAU, 999, Charte.FILET)
	barre.name = "RepriseDecisionOptions_amicaux"
	barre.mouse_filter = Control.MOUSE_FILTER_PASS
	for i in PROGRAMMES.size():
		var id := str(PROGRAMMES[i][0])
		var bouton := _bouton(barre, Rect2(6 + i * 145.0, 4, 142, 50), str(PROGRAMMES[i][1]), func():
			if editable and not app.waiting and str(decision.get("selected", "")) != id: app._command("reprise_decide", {"decision": "amicaux", "option": id}),
			"choix", "", "RepriseDecisionOption_amicaux_" + id, id == selection and not _a_valider())
		bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
		bouton.add_theme_font_override("font", Charte.TITRE_GRAS)
		bouton.add_theme_font_size_override("font_size", C.font_px(22))
		Ferme.si(bouton, not editable and id != selection, "trop_tard", "", Ferme.ECRAN)
	if not editable: Ferme.etiquette(parent, Rect2(2248 - 292 - 18 - 444 - 200, 20, 190, 58), "trop_tard", "RepriseDecisionClosed_amicaux")

## Bouton « Gabi choisit » : son visage et le libellé, en pilule verte.
func _gabi(parent: Control, rectangle: Rect2, libelle: String, action: Callable, id: String) -> void:
	var bouton := Button.new()
	bouton.name = id
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.accessibility_name = libelle
	bouton.add_theme_stylebox_override("normal", _pilule(Color(PRET, .14), PRET.darkened(.2)))
	bouton.add_theme_stylebox_override("hover", _pilule(Color(PRET, .26), PRET))
	bouton.add_theme_stylebox_override("pressed", _pilule(Color(PRET, .34), PRET))
	bouton.add_theme_stylebox_override("focus", _pilule(Color.TRANSPARENT, Charte.IVOIRE))
	bouton.pressed.connect(action)
	parent.add_child(bouton)
	D.place(bouton, C.reach_rect(rectangle))
	var h := rectangle.size.y - 10.0
	var disque := Delegation.Disque.new()
	disque.couleur = PRET
	bouton.add_child(disque)
	D.place(disque, Rect2(8, 5, h, h))
	Delegation._visage_gabi(disque.fond, float(C.px(h)))
	var texte := D.text(bouton, h + 20, rectangle.size.y / 2.0 + 8, libelle, 23, Charte.IVOIRE, 700, rectangle.size.x - h - 28)
	texte.add_theme_font_override("font", Charte.TITRE_GRAS)

static func _jour(iso: String) -> String:
	var p := iso.split("-")
	if p.size() != 3: return iso
	var unix := Time.get_unix_time_from_datetime_dict({"year": int(p[0]), "month": int(p[1]), "day": int(p[2]), "hour": 12, "minute": 0, "second": 0})
	return "%s %d %s" % [JOURS[int(Time.get_datetime_dict_from_unix_time(unix).weekday)], int(p[2]), MOIS[int(p[1]) - 1]]

func _teinte(club: Dictionary) -> Color:
	var nous: bool = int(club.get("id", -1)) == int(app.model.club.get("id", -2))
	var couleur := _couleur_club(club, nous)
	return Charte.club_trait(couleur if couleur.a > 0.0 else Charte.CLUB)

## Nom de club cliquable (fiche complète), sans rien au survol ; le corps se réduit jusqu'à tenir. Renvoie sa largeur.
func _nom(parent: Control, x: float, centre_y: float, place: float, club: Dictionary, taille: int, id: String, centre: bool = false) -> float:
	var nom := G.club_name(club)
	while taille > 17 and _large_police(nom, C.font(700), taille) + 10.0 > place: taille -= 1
	var large := minf(place, _large_police(nom, C.font(700), taille) + 12.0)
	var gauche := x - large / 2.0 if centre else x
	var lien := Link.name_link(app, parent, Rect2(gauche, centre_y - 20, large, 40), "club", str(int(club.get("id", -1))), nom, taille, Charte.IVOIRE, id)
	lien.tooltip_text = ""
	return large

func _colonne(parent: Control, rectangle: Rect2, m: Dictionary, i: int, etroit: bool) -> void:
	var w := rectangle.size.x
	var h := rectangle.size.y
	var carte := _panneau(parent, rectangle, "", "AmicalColonne_%d" % i)
	D.rect(carte, Rect2(14, 0, w - 28, 6), ATTAQUE, 3).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var jour := D.text(carte, 24, 52, _jour(str(m.date)), 36, Charte.IVOIRE, 800, w * .55)
	jour.add_theme_font_override("font", Charte.TITRE_EXTRA)
	jour.name = "AmicalDate_%d" % i
	var numero := "Amical %d/%d" % [int(m.numero), int(m.total)]
	_pill(carte, w - 20 - _largeur_pill(numero, "ball", 20), 38, numero, ATTAQUE, "ball", "AmicalNumero_%d" % i, 20)

	# Affiche du match retenu.
	var choisi: Dictionary = m.get("selected", {})
	var nous: Dictionary = app.model.club
	var eux := _club(choisi.get("adv"))
	for club: Dictionary in app.model.get("meta", {}).get("catalogue", []):
		if int(club.get("id", -1)) == int(choisi.get("adv", -2)): eux = club
	var dom := bool(choisi.get("dom", true))
	var gauche: Dictionary = nous if dom else eux
	var droite: Dictionary = eux if dom else nous
	var fond: Color = Charte.PANNEAU
	_degrade(carte, Rect2(0, 70, w, 286), [[0.0, fond.lerp(_teinte(gauche), .5)], [.5, fond.lerp(Color.BLACK, .25)], [1.0, fond.lerp(_teinte(droite), .5)]], 0.0)
	for k in 2:
		var club: Dictionary = gauche if k == 0 else droite
		var centre := w * (.24 if k == 0 else .76)
		_zone(carte, Rect2(centre - 46, 80, 92, 98), _ouvrir_club.bind(club), "AmicalBlason_%d_%d" % [i, k], "").add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .1), Color.TRANSPARENT, 12, 0))
		_crest(carte, club, Rect2(centre - 42, 84, 84, 90))
		_nom(carte, centre, 204, w * .46, club, 26, "AmicalAffiche_%d_%d" % [i, k], true)
	var score: Variant = m.get("score")
	var milieu := "-"
	if score is Array: milieu = "%d - %d" % ([int(score[0]), int(score[1])] if dom else [int(score[1]), int(score[0])])
	D.text(carte, w / 2.0, 142, milieu, 40 if score is Array else 46, Charte.IVOIRE, 800, 150, HORIZONTAL_ALIGNMENT_CENTER).name = "AmicalScore_%d" % i
	var lieu := "Domicile" if dom else "Extérieur"
	var stade := str(choisi.get("stadium", "")) if choisi.get("stadium") != null else ""
	var corps_stade := 21
	var large_lieu := _largeur_pill(lieu, "home" if dom else "away", 19)
	while corps_stade > 15 and large_lieu + _largeur(stade, corps_stade) + 10.0 > w - 28: corps_stade -= 1
	var large_stade := minf(_largeur(stade, corps_stade) + 4.0, w - 28 - large_lieu)
	var x := (w - large_lieu - large_stade - 8.0) / 2.0
	_pill(carte, x, 243, lieu, DOMICILE if dom else EXTERIEUR, "home" if dom else "away", "AmicalLieu_%d" % i, 19)
	_texte(carte, x + large_lieu + 8.0, 249, stade, corps_stade, Charte.IVOIRE, large_stade)
	var bande := D.rect(carte, Rect2(16, 274, w - 32, 64), Color(0, 0, 0, .38), 14)
	bande.name = "AmicalBilan_%d" % i
	if score is Array:
		_pill(bande, (w - 36 - _largeur_pill("Disputé", "check", 20)) / 2.0, 32, "Disputé", Charte.IVOIRE, "check", "AmicalDispute_%d" % i, 20)
		_compte_rendu(carte, w, m, i, int(score[0]) - int(score[1]))
		return
	_niveau(bande, 0, 32, (w - 36) * .42, int(choisi.get("level", 0)), "AmicalNiveauAffiche_%d" % i, 19, true)
	_recette(bande, (w - 36) * .56, 32, int(choisi.get("receipts", 0)), 24, "AmicalRecetteAffiche_%d" % i)
	_fatigue(bande, w - 36 - 16, 32, int(choisi.get("fatigue", 0)), 20, "AmicalFatigueAffiche_%d" % i, not etroit and C.density >= .6)

	# Propositions.
	var propositions: Array = m.get("proposals", [])
	if _a_valider() and bool(m.get("editable", false)): _pill(carte, 24, 378, "À valider", ATTAQUE, "", "AmicalAValider_%d" % i, 18)
	else: _etiquette(carte, 24, 386, "Propositions · %d" % propositions.size(), w - 48)
	# Les trois barres de chaque proposition disent la fatigue du match : le mot est en tête de colonne.
	_etiquette(carte, w - 16 - 200, 386, "Fatigue", 200, HORIZONTAL_ALIGNMENT_RIGHT).name = "AmicalFatigueTitre_%d" % i
	var bas := h - 82.0
	var pas := (bas - 398.0) / 4.0
	for k in propositions.size():
		_ligne(carte, Rect2(0, 398.0 + k * pas, w, pas), m, propositions[k], i, k, etroit)
	if bool(m.get("editable", false)):
		_gabi(carte, Rect2((w - 330) / 2.0, h - 70, 330, 56), "Gabi choisit ce match", _commande.bind({"date": str(m.date), "gabi": true}), "AmicalGabi_%d" % i)
	else:
		Ferme.etiquette(carte, Rect2((w - 150) / 2.0, h - 70, 150, 56), "trop_tard", "AmicalFerme_%d" % i)

## Amical joué : issue, blessés et jeunes alignés (noms cliquables).
func _compte_rendu(carte: Control, w: float, m: Dictionary, i: int, ecart: int) -> void:
	var issue: Array = ["Victoire", PRET, "check"] if ecart > 0 else ["Défaite", ALERTE, ""] if ecart < 0 else ["Match nul", AVOIR, ""]
	_pill(carte, (w - _largeur_pill(issue[0], issue[2], 24)) / 2.0, 398, issue[0], issue[1], issue[2], "AmicalIssue_%d" % i, 24)
	var rendu: Dictionary = m.report if m.get("report") is Dictionary else {}
	var y := 466.0
	for bloc: Array in [["blesses", "Blessés", "Aucun blessé", ALERTE], ["jeunes", "Jeunes alignés", "Aucun jeune aligné", ATTAQUE]]:
		var lignes: Array = rendu.get(bloc[0], [])
		if lignes.is_empty():
			_pill(carte, 24, y + 12, bloc[2], Charte.IVOIRE_2, "", "AmicalVide_%s_%d" % [bloc[0], i], 19)
			y += 62.0
			continue
		_etiquette(carte, 24, y, "%s · %d" % [bloc[1], lignes.size()], w - 48)
		y += 18.0
		for k in mini(lignes.size(), 5):
			var joueur: Dictionary = lignes[k]
			var valeur := "%d sem." % int(joueur.semaines) if bloc[0] == "blesses" else "%d min" % int(joueur.minutes)
			var large_valeur := _largeur_pill(valeur, "", 19)
			D.rect(carte, Rect2(0, y + 51, w, 1), Color(Charte.IVOIRE, .1))
			Link.name_link(app, carte, Rect2(24, y + 6, w - 60 - large_valeur, 40), "academy" if bool(joueur.get("academy", false)) else "player", str(joueur.id), str(joueur.name), 25, Charte.IVOIRE, "AmicalJoueur_%s_%d_%d" % [bloc[0], i, k])
			_pill(carte, w - 20 - large_valeur, y + 26, valeur, bloc[3], "", "", 19)
			y += 52.0
		y += 44.0

func _niveau(parent: Control, x: float, centre_y: float, place: float, niveau: int, id: String, taille: int, centre: bool = false) -> float:
	var info: Array = NIVEAUX[clampi(niveau, -2, 2) + 2]
	var texte := "%s  %s" % [info[0], info[1]]
	while taille > 14 and _largeur_pill(texte, "", taille) > place: taille -= 1
	var large := _largeur_pill(texte, "", taille)
	_pill(parent, x + (place - large) / 2.0 if centre else x, centre_y, texte, info[2], "", id, taille)
	return large

static func _montant(valeur: int) -> String:
	if valeur == 0: return "≈ 0 k€"
	return "≈ %s%d k€" % ["+" if valeur > 0 else "−", absi(roundi(valeur / 1000.0))]

## `place` : largeur libre entre ses voisins ; trop juste (12 px réels en 1280 × 720), le « ≈ » se colle au montant.
func _recette(parent: Control, centre: float, centre_y: float, valeur: int, taille: int, id: String, place: float = INF) -> void:
	var couleur: Color = PRET if valeur > 0 else ALERTE if valeur < 0 else Charte.IVOIRE_2
	var montant := _montant(valeur)
	if _largeur(montant, taille, true) > place: montant = montant.replace("≈ ", "≈")
	D.text(parent, centre, centre_y + taille * .36, montant, taille, couleur, 800, 150, HORIZONTAL_ALIGNMENT_CENTER).name = id

## Trois barres (une, deux ou trois allumées) et le mot, calés à droite.
func _fatigue(parent: Control, droite: float, centre_y: float, niveau: int, taille: int, id: String, nommer: bool = false) -> void:
	var info: Array = FATIGUES[clampi(niveau, 0, 2)]
	var mot := "Fatigue " + str(info[0]).to_lower() if nommer else str(info[0])
	var large := R.largeur(mot, taille) + 2.0
	D.text(parent, droite - large, centre_y + taille * .36, mot, taille, info[1], 700, large).name = id
	for k in 3:
		var haut := 12.0 + k * 6.0
		D.rect(parent, Rect2(droite - large - 44.0 + k * 13.0, centre_y + 12.0 - haut, 9, haut), info[1] if k <= niveau else Color(Charte.IVOIRE, .16), 2)

static func _duree(minutes: int) -> String:
	if minutes < 60: return "≈ %d min" % minutes
	return "≈ %d h" % (minutes / 60) if minutes % 60 == 0 else "≈ %d h %02d" % [minutes / 60, minutes % 60]

func _ligne(carte: Control, zone: Rect2, m: Dictionary, p: Dictionary, i: int, k: int, etroit: bool) -> void:
	var retenu := int(p.get("adv", -1)) == int(m.get("adv", -2)) and bool(p.get("dom", false)) == bool(m.get("dom", true))
	var editable := bool(m.get("editable", false))
	var club := {"id": int(p.get("adv", -1)), "name": str(p.get("name", ""))}
	for autre: Dictionary in app.model.get("meta", {}).get("catalogue", []):
		if int(autre.get("id", -1)) == int(club.id): club = autre
	# Pas encore validé : la proposition par défaut est cerclée, jamais cochée ; son clic la valide.
	var propose := retenu and _a_valider() and editable
	var teinte := ATTAQUE if propose else PRET
	var fond := D.rect(carte, zone, Color(teinte, .07 if propose else .16) if retenu else Color.TRANSPARENT)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.rect(carte, Rect2(zone.position.x, zone.end.y - 1, zone.size.x, 1), Color(Charte.IVOIRE, .1))
	if retenu: D.rect(carte, Rect2(zone.position.x, zone.position.y, 6, zone.size.y), teinte)
	var choisir := _zone(carte, zone, func():
		if editable and (not retenu or propose): _commande({"date": str(m.date), "adv": int(p.adv)}), "AmicalProposition_%d_%d" % [i, k], "")
	choisir.accessibility_name = ("Proposé, à valider · " if propose else "Retenu · " if retenu else "Choisir · ") + str(p.get("name", ""))
	choisir.add_theme_stylebox_override("hover", _style(Color(Charte.IVOIRE, .07)))
	Ferme.si(choisir, not editable, "trop_tard", "", Ferme.ECRAN)
	choisir.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	var y := zone.position.y + zone.size.y / 2.0
	var rond := 26.0 if etroit else 32.0
	var marge := 14.0 if etroit else 24.0
	var pastille := D.rect(carte, Rect2(marge, y - rond / 2.0, rond, rond), PRET if retenu and not propose else Color.TRANSPARENT, 999, teinte if retenu else Charte.IVOIRE_3)
	pastille.name = "AmicalRond_%d_%d" % [i, k]
	if retenu and not propose: _icone(carte, marge + 5, y, rond - 10.0, "check", Charte.PANNEAU)
	var blason := 38.0 if etroit else 46.0
	var xb := marge + rond + (8.0 if etroit else 28.0)
	_crest(carte, club, Rect2(xb, y - blason / 2.0, blason, blason))
	var x := xb + blason + (10.0 if etroit else 22.0)
	var place := zone.size.x - x - 8.0
	var large_nom := _nom(carte, x - 4.0, y - 42, place - 40.0, club, 29, "AmicalNom_%d_%d" % [i, k])
	_info(carte, Rect2(x + large_nom + 2.0, y - 54, 24, 24), club, p, "AmicalInfo_%d_%d" % [i, k])
	# Championnat, terrain, trajet.
	var ligue := str(p.get("league", ""))
	var championnat := Tag.texte(ligue, app.model)
	var dom := bool(p.get("dom", true))
	var lieu := "Domicile" if dom else "Extérieur"
	var trajet: Variant = p.get("trip")
	var duree := _duree(int(trajet.minutes)) if trajet is Dictionary else ""
	var taille := 20
	var ecart := 10.0 if etroit else 18.0
	var total := func(corps_police: int, mot: bool) -> float:
		var n := 20.0 + R.largeur(championnat, corps_police) + ecart + corps_police
		if mot: n += 6.0 + R.largeur(lieu, corps_police)
		if not duree.is_empty(): n += ecart + corps_police + 8.0 + _largeur(duree, corps_police)
		return n
	while taille > 14 and total.call(taille, true) > place: taille -= 1
	# Colonne trop étroite (quatre amicaux en 1280) : la police a son plancher, l'icône colorée dit seule le terrain.
	var avec_mot: bool = total.call(taille, true) <= place
	D.rect(carte, Rect2(x, y - 11, 11, 11), Tag.couleur(ligue, app.model), 999)
	var xx := x + 20.0
	D.text(carte, xx, y + 1, championnat, taille, Tag.couleur(ligue, app.model), 700, R.largeur(championnat, taille) + 4.0).name = "AmicalLigue_%d_%d" % [i, k]
	xx += R.largeur(championnat, taille) + ecart
	_icone(carte, xx, y - 6, float(taille), "home" if dom else "away", DOMICILE if dom else EXTERIEUR)
	xx += float(taille)
	if avec_mot:
		D.text(carte, xx + 6.0, y + 1, lieu, taille, DOMICILE if dom else EXTERIEUR, 700, R.largeur(lieu, taille) + 4.0).name = "AmicalTerrain_%d_%d" % [i, k]
		xx += 6.0 + R.largeur(lieu, taille)
	xx += ecart
	if not duree.is_empty():
		var moyen := str(trajet.mode)
		_icone(carte, xx, y - 6, float(taille) + 2.0, "bus" if moyen == "bus" else "rail" if moyen == "train" else "plane", Charte.IVOIRE_2)
		xx += taille + 8.0
		_texte(carte, xx, y + 1, duree, taille, Charte.IVOIRE, _largeur(duree, taille) + 4.0).name = "AmicalTrajet_%d_%d" % [i, k]
	# Estimations du staff.
	var base := y + 36
	var large_niveau := _niveau(carte, x, base, place * .48, int(p.get("level", 0)), "AmicalNiveau_%d_%d" % [i, k], 18 if etroit else 19)
	var gauche_fatigue := zone.size.x - 18.0 - 130.0
	_recette(carte, (x + large_niveau + gauche_fatigue) / 2.0, base, int(p.get("receipts", 0)), 21 if etroit else 23, "AmicalRecette_%d_%d" % [i, k], gauche_fatigue - x - large_niveau - 14.0)
	_fatigue(carte, zone.size.x - 16.0, base, int(p.get("fatigue", 0)), 17 if etroit else 19, "AmicalFatigue_%d_%d" % [i, k])

## (i) près du nom : mini-fiche du club après 0,5 s de survol (ou à la touche I), jamais au survol du nom.
func _info(parent: Control, rectangle: Rect2, club: Dictionary, p: Dictionary, id: String) -> void:
	var bouton := Button.new()
	bouton.name = id
	bouton.flat = true
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_HELP
	bouton.accessibility_name = "En bref · " + G.club_name(club)
	for etat in ["normal", "hover", "pressed"]: bouton.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	bouton.add_theme_stylebox_override("focus", _pilule(Color.TRANSPARENT, Charte.IVOIRE))
	parent.add_child(bouton)
	D.place(bouton, C.reach_rect(rectangle))
	var image := C.icon("info", 18, Charte.IVOIRE_2)
	image.name = "Pictogramme"
	bouton.add_child(image)
	# Centré sur la ligne du nom (posé à la main : les ancres le décalaient d'une demi-icône vers le bas).
	image.size = image.custom_minimum_size
	image.position = ((bouton.size - image.size) / 2.0).round()
	var delai := Timer.new()
	delai.one_shot = true
	delai.wait_time = 0.5
	bouton.add_child(delai)
	delai.timeout.connect(_mini.bind(club, p, bouton))
	bouton.mouse_entered.connect(func(): delai.start())
	bouton.mouse_exited.connect(func():
		delai.stop()
		MiniFiche.cacher(app, bouton))
	bouton.pressed.connect(_mini.bind(club, p, bouton))
	bouton.focus_exited.connect(func(): MiniFiche.cacher(app, bouton))
	bouton.tree_exiting.connect(func(): MiniFiche.cacher(app, bouton))

func _mini(club: Dictionary, p: Dictionary, ancre: Control) -> void:
	MiniFiche.cacher(app)
	if not is_instance_valid(ancre) or not ancre.is_inside_tree(): return
	var fiche := Panel.new()
	fiche.name = MiniFiche.NOM
	fiche.set_meta("ancre", ancre)
	fiche.z_index = 100
	fiche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := C.box(Charte.PANNEAU_3, Charte.FILET, Charte.RAYON_CARTE, 0)
	fiche.add_theme_stylebox_override("panel", Charte.ombrer(style))
	app.add_child(fiche)
	var stade := str(club.get("stadium", ""))
	var niveau := int(p.get("level", 0))
	var large := maxf(440.0, maxf(_large_police(G.club_name(club), Charte.TITRE_EXTRA, 28) + 120.0, _largeur(stade, 20) + 48.0))
	fiche.size = Vector2(C.px(large), C.px(196))
	_crest(fiche, club, Rect2(18, 18, 64, 68))
	D.text(fiche, 100, 50, G.club_name(club), 28, Charte.IVOIRE, 800, large - 116).name = "MiniFicheNom"
	var ligue := str(p.get("league", ""))
	D.text(fiche, 100, 82, Tag.texte(ligue, app.model), 20, Tag.couleur(ligue, app.model), 700, large - 116)
	_icone(fiche, 22, 118, 22, "home", Charte.IVOIRE_2)
	_texte(fiche, 54, 125, stade, 20, Charte.IVOIRE, large - 70)
	_niveau(fiche, 20, 164, large - 40, niveau, "MiniFicheNiveau", 19)
	MiniFiche.placer(fiche, ancre, app.get_viewport_rect().size)
