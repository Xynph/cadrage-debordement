extends RefCounted
## Création de carrière, 4e écran du manager « Personnage » (maquette « Personnalisation » validée le 07/12/2026,
## captures/personnalisation-20261207/personnage.html), dans le style « Plein stade » des trois premiers : à droite les
## seuls choix nouveaux (surnom, origine, spécialités, « on t'appelle », tenue, couleurs, accessoire ; l'ancien poste, le
## diplôme et le rugby sont déjà demandés au « Parcours »), à gauche l'aperçu : carte, tenue, réponse de Gabi, titre de
## presse. Aucun effet de jeu. Tant que rien n'est touché, aucune clé `personnage` ne part au moteur.
## Sans club de cœur : teintes neutres et pas d'écusson. « Au hasard » : tirage local, jamais le hasard du jeu.
const I = preload("res://ui/immersive08/creation_identite.gd")
const Canvas = preload("res://ui/immersive08/creation_canvas.gd")
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Base = preload("res://ui/game_skin.gd")
const Visage = preload("res://ui/visage_manager.gd")
const Identity = preload("res://ui/player_identity.gd")
const Club = preload("res://ui/contextual/rooms/room_identity.gd")
const Tenues = preload("res://ui/immersive08/tenues_manager.gd")

## Surnoms proposés (inventés) : [masculin, féminin] ; les premiers en pilules, tous au hasard.
const SURNOMS := [["Le Stratège", "La Stratège"], ["La Pince", "La Pince"], ["L’Horloge", "L’Horloge"], ["Le Sorcier", "La Sorcière"], ["La Boussole", "La Boussole"]]
const SURNOMS_MONTRES := 3
## Pays en pilules ; les autres nations du jeu dans « Autre ».
const PAYS_DIRECTS := ["FRA", "IRL", "RSA", "ARG"]
## [valeur, nom, couleur]
const SPECIALITES := [["preparation", "Préparation physique", Charte.INTENSIF], ["video", "Analyse vidéo", Charte.REPOS], ["formation", "Formation", Charte.CONDITION],
	["melee", "Mêlée", Charte.PERTE], ["pied", "Jeu au pied", Charte.OR], ["mental", "Mental", Charte.CONFIANCE]]
const APPELS := ["coach", "patron", "prenom", "surnom", "civilite"]
const TENUES := [["costume", "Costume"], ["survetement", "Survêtement"], ["polo", "Polo"], ["coupevent", "Coupe-vent"], ["doudoune", "Doudoune"]]
const TEINTES := [["club", "Club"], ["noir", "Noir"], ["marine", "Marine"], ["gris", "Gris"]]
const ACCESSOIRES := [["rien", "Rien"], ["casquette", "Casquette"], ["bonnet", "Bonnet"], ["echarpe", "Écharpe"]]
## Titre de presse selon « Ton rugby » du parcours : aucun club n'est encore choisi, aucun n'est cité.
const UNES := {"conquete": "mise tout sur la conquête", "large": "veut du jeu au large", "occupation": "jouera au pied", "equilibre": "veut un rugby complet"}
## Teintes neutres du jeu quand aucun club de cœur n'est choisi.
const NEUTRE_1 := Color("3a4645")
const NEUTRE_2 := Charte.CREME
const PAPIER_JOURNAL := Color("efe7d3")

# ================================================================ état

static func perso(e: Dictionary) -> Dictionary:
	if not e.get("perso") is Dictionary:
		e.perso = {"surnom": "", "propose": false, "ville": "", "pays": "", "specialites": [], "appel": "coach", "tenue": "survetement", "teinte": "club", "accessoire": "rien"}
	var p: Dictionary = e.perso
	# Un surnom pris dans les propositions suit le genre choisi à « Identité » ; un surnom tapé reste tel qu'écrit.
	if bool(p.get("propose", false)):
		for s: Array in SURNOMS:
			if str(p.surnom) in s: p.surnom = I._accord(e, s[0], s[1])
	return p

static func pays(e: Dictionary) -> String:
	var code := str(perso(e).pays)
	return code if not code.is_empty() else str(e.nation)

static func _texte_ok(texte: String) -> bool:
	return texte.strip_edges().is_empty() or I.nom_valide(texte.strip_edges())

## Surnom et ville acceptés par le moteur (vides compris) ; toujours vrai si l'écran n'a pas été touché.
static func valide(e: Dictionary) -> bool:
	if not bool(e.get("perso_touche", false)): return true
	var p := perso(e)
	return _texte_ok(str(p.surnom)) and _texte_ok(str(p.ville))

static func surnom(e: Dictionary) -> String:
	return str(perso(e).surnom).strip_edges()

## Champ `personnage` envoyé au moteur (identite-manager.cjs).
static func donnees(e: Dictionary) -> Dictionary:
	var p := perso(e)
	var nom := surnom(e) if _texte_ok(str(p.surnom)) else ""
	var ville := str(p.ville).strip_edges() if _texte_ok(str(p.ville)) else ""
	var choisies: Array = []
	for s: Array in SPECIALITES:
		if s[0] in p.specialites: choisies.append(s[0])
	return {"surnom": nom, "ville": ville, "pays": pays(e), "specialites": choisies, "appel": "coach" if str(p.appel) == "surnom" and nom.is_empty() else str(p.appel),
		"tenue": str(p.tenue), "teinte": str(p.teinte), "accessoire": str(p.accessoire)}

static func _changer(app: Control, cle: String, valeur: Variant) -> void:
	var e := I.etat(app)
	var p := perso(e)
	p[cle] = valeur
	if cle == "surnom": p.propose = true
	if cle == "surnom" and str(valeur).is_empty() and str(p.appel) == "surnom": p.appel = "coach"
	e.perso_touche = true
	app._render(false)

static func basculer_specialite(app: Control, valeur: String) -> void:
	var liste: Array = (perso(I.etat(app)).specialites as Array).duplicate()
	if valeur in liste: liste.erase(valeur)
	else: liste.append(valeur)
	_changer(app, "specialites", liste)

## « Au hasard » (côté écran, jamais le hasard du jeu) ; la ville tapée et les spécialités restent.
static func au_hasard(app: Control) -> void:
	var e := I.etat(app)
	var p := perso(e)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var tire := func(liste: Array) -> Variant: return liste[rng.randi_range(0, liste.size() - 1)]
	var surnoms: Array = [""]
	for s: Array in SURNOMS: surnoms.append(I._accord(e, s[0], s[1]))
	p.surnom = tire.call(surnoms)
	p.propose = true
	p.pays = tire.call(PAYS_DIRECTS)
	p.appel = tire.call(["coach", "patron", "prenom", "civilite"])
	p.tenue = tire.call(TENUES)[0]
	p.teinte = tire.call(TEINTES)[0]
	p.accessoire = tire.call(ACCESSOIRES)[0]
	e.perso_touche = true
	app._render(false)

## « Stratège » pour « La Stratège ».
static func surnom_court(texte: String) -> String:
	for article in ["La ", "Le ", "L’", "L'"]:
		if texte.begins_with(article) and texte.length() > article.length(): return texte.substr(article.length())
	return texte

## Libellé d'un « on t'appelle », accordé.
static func libelle_appel(e: Dictionary, code: String) -> String:
	match code:
		"patron": return I._accord(e, "Patron", "Patronne")
		"prenom": return str(e.prenom).strip_edges()
		"surnom": return surnom_court(surnom(e))
		"civilite": return "%s %s" % [I._accord(e, "Monsieur", "Madame"), str(e.nom).strip_edges()]
	return "Coach"

## Réponse de Gabi : « coach » et « patron » en minuscules dans la phrase.
static func reponse(e: Dictionary) -> String:
	var code := str(perso(e).appel)
	if code == "surnom" and surnom(e).is_empty(): code = "coach"
	var qui := libelle_appel(e, code)
	return "Bien reçu, %s." % (qui.to_lower() if code in ["coach", "patron"] else qui)

static func titre_presse(e: Dictionary) -> String:
	var qui := "« %s »" % surnom(e) if not surnom(e).is_empty() else str(e.nom).strip_edges()
	return "%s %s" % [qui, UNES.get(str(e.rugby), UNES.equilibre)]

## [couleur principale, seconde] de la tenue pour la teinte demandée.
static func couleurs(app: Control, e: Dictionary, teinte: String) -> Array:
	var c1 := NEUTRE_1
	var c2 := NEUTRE_2
	var club := I._club_choisi(app, e)
	if not club.is_empty():
		var fiche := Base.identity(club)
		c1 = Club.primary(fiche)
		c2 = Club.secondary(fiche, c1)
	match teinte:
		"noir": return [Color("17191c"), c2]
		"marine": return [Color("13264d"), Color("9aa1a6")]
		"gris": return [Color("4a5056"), c1 if not club.is_empty() else Color("17191c")]
	return [c1, c2]

# ================================================================ page

static func construire(app: Control, scene: Control, e: Dictionary) -> void:
	perso(e)
	var de := I._pil("Au hasard", false, null, func(): au_hasard(app), "CreationPersoRandom", "p", I._icone(I.TRACE_DE, Charte.CREME, I._ri(1.15) * 2))
	I._poser(scene, de, 96, 2.9, 21.5, 2.4, "droite")
	var apercu := I._panneau("CreationPersoPreview", .95, 0, 0)
	I._poser(scene, apercu, 2.5, 7, 41.5, 46)
	_apercu(app, apercu, e)
	var cadre := I._panneau("CreationPersoFields", .93, 1.5, .4)
	I._poser(scene, cadre, 45.5, 7, 72, 46)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	cadre.add_child(col)
	# Surnom.
	var noms := _ligne(col, "CreationRowPersoNickname", "Surnom", "CreationNicknameRow")
	noms.add_child(_champ(app, "surnom", "CreationNickname", 14.0, "Surnom", ""))
	_pilules_surnom(app, noms, e)
	# Origine.
	var origine := _ligne(col, "CreationRowPersoOrigin", "Origine", "CreationOriginRow")
	origine.add_child(_champ(app, "ville", "CreationTown", 10.0, "Ville", "Ville"))
	for code: String in PAYS_DIRECTS:
		var n := I._nation(code)
		var valeur := code
		origine.add_child(I._pil(n[2], pays(e) == code, null, func(): _changer(app, "pays", valeur), "CreationOrigin_" + code, "p", Identity.flag_texture(n[1])))
	origine.add_child(_autres_pays(app, e))
	# Spécialités : plusieurs.
	var spes := _ligne(col, "CreationRowPersoSpecialties", "Spécialités", "CreationSpecialtyRow")
	for s: Array in SPECIALITES:
		var valeur: String = s[0]
		spes.add_child(I._pil(s[1], valeur in perso(e).specialites, s[2], func(): basculer_specialite(app, valeur), "CreationSpecialty_" + valeur))
	# On t'appelle.
	_pilules_appel(app, _ligne(col, "CreationRowPersoAddress", "On t’appelle", "CreationAddressRow"), e)
	# Tenue.
	var tenues := _ligne(col, "CreationRowPersoOutfit", "Tenue", "CreationOutfitRow", 1.5)
	var teintes := couleurs(app, e, str(perso(e).teinte))
	var nom_tenue := ""
	for t: Array in TENUES:
		var valeur: String = t[0]
		var actif := str(perso(e).tenue) == valeur
		if actif: nom_tenue = t[1]
		tenues.add_child(_vignette_tenue(valeur, t[1], actif, teintes, func(): _changer(app, "tenue", valeur)))
	var nom_l := I._t(nom_tenue.to_upper(), 1.2, Charte.CREME, Charte.TITRE_EXTRA, .04)
	nom_l.name = "CreationOutfitName"
	nom_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nom_l.custom_minimum_size.y = I._r(5.0)
	tenues.add_child(nom_l)
	# Couleurs.
	var teints := _ligne(col, "CreationRowPersoColors", "Couleurs", "CreationColorsRow")
	for t: Array in TEINTES:
		var valeur: String = t[0]
		var paire := couleurs(app, e, valeur)
		var b := I._pil(t[1], str(perso(e).teinte) == valeur, null, func(): _changer(app, "teinte", valeur), "CreationColors_" + valeur, "n", Tenues.texture(Tenues.svg_pastilles(paire[0], paire[1], I._ri(1.2) * 2)))
		b.add_theme_constant_override("icon_max_width", I._ri(2.0))
		teints.add_child(b)
	# Accessoire.
	var avec := _ligne(col, "CreationRowPersoAccessory", "Avec", "CreationAccessoryRow", 1.0, false)
	for a: Array in ACCESSOIRES:
		var valeur: String = a[0]
		avec.add_child(I._pil(a[1], str(perso(e).accessoire) == valeur, null, func(): _changer(app, "accessoire", valeur), "CreationAccessory_" + valeur))

## Ligne du panneau : surtitre à gauche, choix à droite (à la ligne s'ils ne tiennent pas), filet dessous.
static func _ligne(col: VBoxContainer, id: String, titre: String, id_choix: String, poids := 1.0, filet := true) -> HFlowContainer:
	var ligne := PanelContainer.new()
	ligne.name = id
	var s := StyleBoxFlat.new()
	s.draw_center = false
	if filet:
		s.border_color = Charte.FILET
		s.border_width_bottom = 1
	ligne.add_theme_stylebox_override("panel", s)
	ligne.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ligne.size_flags_stretch_ratio = poids
	col.add_child(ligne)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", I._ri(.5))
	ligne.add_child(r)
	var sur := I._sur(titre)
	sur.custom_minimum_size.x = I._r(9.4)
	r.add_child(sur)
	var choix := HFlowContainer.new()
	choix.name = id_choix
	choix.add_theme_constant_override("h_separation", I._ri(.5))
	choix.add_theme_constant_override("v_separation", I._ri(.375))
	choix.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choix.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(choix)
	return choix

static func _champ(app: Control, cle: String, id: String, largeur: float, libelle: String, indication: String) -> LineEdit:
	var champ := LineEdit.new()
	champ.name = id
	champ.text = str(perso(I.etat(app))[cle])
	champ.placeholder_text = indication
	champ.max_length = 24
	var taille := I._fs(1.3)
	champ.add_theme_font_override("font", I._police(Charte.TEXTE, 0, taille, 600))
	champ.add_theme_font_size_override("font_size", taille)
	champ.add_theme_color_override("font_placeholder_color", Charte.IVOIRE_3)
	champ.custom_minimum_size = Vector2(_largeur_champ(champ, largeur), I._r(2.9))
	champ.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	champ.accessibility_name = libelle
	I._style_champ(champ, _texte_ok(champ.text))
	champ.text_changed.connect(func(texte: String):
		var e := I.etat(app)
		var p := perso(e)
		p[cle] = texte
		if cle == "surnom": p.propose = false
		e.perso_touche = true
		I._style_champ(champ, _texte_ok(texte))
		champ.custom_minimum_size.x = _largeur_champ(champ, largeur)
		_rafraichir(app, cle))
	return champ

## Le champ s'élargit avec son texte : un surnom ou une ville longs restent lisibles en entier.
static func _largeur_champ(champ: LineEdit, unites: float) -> float:
	var police := champ.get_theme_font("font")
	return maxf(I._r(unites), police.get_string_size(champ.text, HORIZONTAL_ALIGNMENT_LEFT, -1, champ.get_theme_font_size("font_size")).x + I._r(2.6) + 8.0)

static func _pilules_surnom(app: Control, choix: HFlowContainer, e: Dictionary) -> void:
	var actuel := surnom(e)
	for k in SURNOMS_MONTRES:
		var valeur := I._accord(e, SURNOMS[k][0], SURNOMS[k][1])
		choix.add_child(I._pil(valeur, actuel == valeur, null, func(): _changer(app, "surnom", valeur), "CreationNicknameChoice%d" % k))
	choix.add_child(I._pil("Aucun", actuel.is_empty(), null, func(): _changer(app, "surnom", ""), "CreationNicknameNone"))

static func _pilules_appel(app: Control, choix: HFlowContainer, e: Dictionary) -> void:
	var actuel := str(perso(e).appel)
	# Surnom effacé alors qu'on se fait appeler par lui : « Coach » s'allume (retaper un surnom rend l'ancien choix).
	if actuel == "surnom" and surnom(e).is_empty(): actuel = "coach"
	for code: String in APPELS:
		if code == "surnom" and surnom(e).is_empty(): continue
		var valeur := code
		choix.add_child(I._pil(libelle_appel(e, code), actuel == code, null, func(): _changer(app, "appel", valeur), "CreationAddress_" + code))

## « Autre ▾ » : les nations sans pilule ; la nation choisie dedans s'y affiche avec son drapeau.
static func _autres_pays(app: Control, e: Dictionary) -> OptionButton:
	var autres: Array = I.NATIONS.filter(func(n: Array) -> bool: return not n[0] in PAYS_DIRECTS)
	var libelles: Array = []
	var choisi := -1
	for n: Array in autres:
		if pays(e) == n[0]: choisi = libelles.size()
		libelles.append(str(n[2]).to_upper())
	var o := I._menu(libelles, choisi, func(k: int): _changer(app, "pays", autres[k][0]), "CreationOriginOther")
	for k in autres.size(): o.set_item_icon(k, Identity.flag_texture(autres[k][1]))
	# Le titre « Autre » est celui du bouton, pas une ligne du menu.
	o.select(choisi)
	if choisi < 0: o.text = "AUTRE"
	o.accessibility_name = "Autre pays"
	var dims: Array = I.PILULES["p"]
	var taille := I._fs(dims[1])
	o.add_theme_font_override("font", I._police(Charte.TITRE_GRAS, .03, taille))
	o.add_theme_font_size_override("font_size", taille)
	I._habiller(o, choisi >= 0, null, dims)
	o.custom_minimum_size.y = maxf(25.0, I._r(dims[0]))
	o.add_theme_constant_override("icon_max_width", I._ri(1.45))
	o.add_theme_constant_override("h_separation", I._ri(.5))
	o.add_theme_icon_override("arrow", Tenues.texture(Tenues.svg_fleche(Charte.ENCRE if choisi >= 0 else Charte.CREME, maxi(8, I._ri(.75)))))
	o.add_theme_constant_override("arrow_margin", I._ri(dims[2]))
	o.set_meta("choisi", choisi >= 0)
	return o

static func _vignette_tenue(type: String, nom: String, actif: bool, teintes: Array, action: Callable) -> Button:
	var b := Button.new()
	b.name = "CreationOutfit_" + type
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = nom
	b.set_meta("choisi", actif)
	var bord: Color = Charte.OR if actif else Charte.FILET
	for look in ["normal", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(look, I._boite(Charte.PANNEAU_3 if actif else Charte.PANNEAU_2, .6, bord, 2 if actif else 1))
	b.add_theme_stylebox_override("hover", I._boite(Charte.PANNEAU_3, .6, Charte.OR if actif else Charte.CREME, 2 if actif else 1))
	b.add_theme_stylebox_override("focus", I._boite(Color.TRANSPARENT, .6, Charte.CREME, 2))
	b.custom_minimum_size = Vector2(I._r(5.0), I._r(5.0))
	var image := I._icone_rect(Tenues.texture(Tenues.svg_tenue(type, teintes[0], teintes[1], false, I._ri(4.0) * 2)), I._r(4.0), "Dessin")
	image.custom_minimum_size = Vector2.ZERO
	b.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.offset_left = I._r(.4); image.offset_right = -I._r(.4)
	image.offset_top = I._r(.4); image.offset_bottom = -I._r(.4)
	b.pressed.connect(action)
	return b

## Frappe dans un champ : aperçu et pilules qui en dépendent, sans redessiner la page (le champ garde le curseur).
static func _rafraichir(app: Control, cle: String) -> void:
	var e := I.etat(app)
	var apercu := app.find_child("CreationPersoPreview", true, false) as PanelContainer
	if apercu != null:
		_vider(apercu, 0)
		_apercu(app, apercu, e)
	if cle == "surnom":
		var noms := app.find_child("CreationNicknameRow", true, false) as HFlowContainer
		if noms != null:
			_vider(noms, 1)
			_pilules_surnom(app, noms, e)
		var appels := app.find_child("CreationAddressRow", true, false) as HFlowContainer
		if appels != null:
			_vider(appels, 0)
			_pilules_appel(app, appels, e)
	var go := app.find_child("CreationIdentityNext", true, false) as Button
	if go != null: go.disabled = not I.page_ok(e, "personnage")
	var mot := app.find_child("CreationIdentityMissing", true, false) as Label
	if mot != null: mot.text = I.manque(e, "personnage")
	var club := app.find_child("CreationStepClub", true, false) as Button
	if club != null: club.disabled = not I.pret(e)

static func _vider(parent: Node, garder: int) -> void:
	for n in parent.get_children().slice(garder):
		parent.remove_child(n)
		n.queue_free()

# ---------------------------------------------------------------- gauche : aperçu

static func _apercu(app: Control, cadre: PanelContainer, e: Dictionary) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	cadre.add_child(col)
	col.add_child(_carte(e))
	var p := perso(e)
	var teintes := couleurs(app, e, str(p.teinte))
	var portant := Portant.new()
	portant.name = "CreationPersoWardrobe"
	portant.u = I.U
	portant.type = str(p.tenue)
	portant.accessoire = str(p.accessoire)
	portant.c1 = teintes[0]
	portant.c2 = teintes[1]
	portant.club = I._club_choisi(app, e)
	portant.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portant.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(portant)
	var marge := MarginContainer.new()
	for bord in ["left", "right", "bottom"]: marge.add_theme_constant_override("margin_" + bord, I._ri(1))
	col.add_child(marge)
	# Réaction et presse côte à côte ; l'une sous l'autre sur les petites fenêtres.
	var effets: BoxContainer = HBoxContainer.new() if I.U >= 14.0 else VBoxContainer.new()
	effets.name = "CreationPersoEffects"
	effets.add_theme_constant_override("separation", I._ri(.5))
	marge.add_child(effets)
	effets.add_child(_reaction(e))
	effets.add_child(_presse(e))

## Carte : visage, prénom, NOM, surnom, puis ville (ou pays), âge, ancien poste et diplôme.
static func _carte(e: Dictionary) -> PanelContainer:
	var carte := PanelContainer.new()
	carte.name = "CreationPersoCard"
	var s := I._boite(Charte.NOIR_PANNEAU.lerp(Charte.OR, .1), 1.125, Color.TRANSPARENT, 1, 1.1, .7)
	s.corner_radius_bottom_left = 0
	s.corner_radius_bottom_right = 0
	carte.add_theme_stylebox_override("panel", s)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", I._ri(1))
	carte.add_child(r)
	var tex := I.texture(e)
	if tex != null:
		var rond := Visage.disque(tex, I._r(7.2), Charte.OR, maxf(2.0, I._r(.24)), "CreationPersoFace")
		rond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(rond)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -I._ri(.2))
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(col)
	var place := I._r(41.5 - 2.2 - 7.2 - 1.2)
	var prenom := I._t(str(e.prenom).strip_edges(), 1.5, Charte.GRIS_VERT, Charte.TITRE_GRAS, .02)
	prenom.name = "CreationPersoFirst"
	prenom.clip_text = true
	prenom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(prenom)
	var nom := _ajuste(str(e.nom).strip_edges().to_upper(), 3.0, Charte.CREME, Charte.TITRE_FICHE, place)
	nom.name = "CreationPersoLast"
	col.add_child(nom)
	if not surnom(e).is_empty():
		var penche := FontVariation.new()
		penche.base_font = Charte.TITRE_GRAS
		penche.variation_transform = Transform2D(Vector2(1, .2), Vector2(0, 1), Vector2.ZERO)
		var sn := _ajuste("« %s »" % surnom(e), 1.45, Charte.OR, penche, place - I._r(.5))
		sn.name = "CreationPersoNickname"
		col.add_child(sn)
	var infos := HFlowContainer.new()
	infos.name = "CreationPersoTags"
	infos.add_theme_constant_override("h_separation", I._ri(.5))
	infos.add_theme_constant_override("v_separation", I._ri(.375))
	var haut := MarginContainer.new()
	haut.add_theme_constant_override("margin_top", I._ri(.5))
	haut.add_child(infos)
	col.add_child(haut)
	var nation := I._nation(pays(e))
	var ville := str(perso(e).ville).strip_edges()
	infos.add_child(_etiquette(ville if not ville.is_empty() else str(nation[2]), Charte.CREME, false, Identity.flag_texture(nation[1]), "CreationPersoOrigin"))
	var ans := I._t("%d ans" % I.age(e), 1.25, Charte.CREME, Charte.TITRE_EXTRA)
	ans.name = "CreationPersoAge"
	infos.add_child(ans)
	if I.passe_joueur(str(e.passe)):
		var poste := "demi d’ouverture" if int(e.poste) == 6 else I.nom_poste(e, int(e.poste)).to_lower()
		infos.add_child(_etiquette("Ex-" + poste, Charte.MORAL, true, null, "CreationPersoPosition"))
	for d: Array in I.DIPLOMES:
		if d[0] == str(e.diplome): infos.add_child(_etiquette("Diplôme " + str(d[1]).to_lower(), d[2], false, null, "CreationPersoDiploma"))
	return carte

## Texte réduit tant qu'il ne tient pas dans la place (jamais sous 14 px).
static func _ajuste(texte: String, unites: float, couleur: Color, police: Font, place: float) -> Label:
	var l := I._t(texte, unites, couleur, police)
	var taille := l.get_theme_font_size("font_size")
	var largeur := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	if largeur > place and largeur > 0.0: l.add_theme_font_size_override("font_size", maxi(14, floori(taille * place / largeur)))
	return l

## Étiquette d'information (non cliquable) : pleine ou en contour de sa teinte, drapeau éventuel.
static func _etiquette(texte: String, teinte: Color, pleine: bool, drapeau: Texture2D, id: String) -> PanelContainer:
	var tag := PanelContainer.new()
	tag.name = id
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.add_theme_stylebox_override("panel", I._boite(teinte if pleine else Charte.NOIR_PANNEAU.lerp(teinte, .08), 99, teinte if pleine else Color(teinte, .55), 1, .7, .15))
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", I._ri(.375))
	tag.add_child(r)
	if drapeau != null:
		var image := I._icone_rect(drapeau, I._r(1.0), "Drapeau")
		image.custom_minimum_size = Vector2(I._r(1.4), I._r(1.0))
		image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(image)
	var l := I._t(texte.to_upper(), .98, Charte.ENCRE if pleine else teinte, Charte.TITRE_EXTRA, .03)
	l.name = "Texte"
	r.add_child(l)
	return tag

## Réponse de Gabi en bulle de BD.
static func _reaction(e: Dictionary) -> PanelContainer:
	var boite := PanelContainer.new()
	boite.name = "CreationPersoReaction"
	boite.add_theme_stylebox_override("panel", I._boite(Charte.PANNEAU_3, .75, Color.TRANSPARENT, 1, .5, .4))
	boite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", I._ri(.75))
	boite.add_child(r)
	var medal := Canvas.Medaillon.new()
	medal.name = "CreationPersoGabi"
	medal.custom_minimum_size = Vector2(I._r(3.4), I._r(3.4))
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(medal)
	var face := Canvas.PORTRAIT.new() as TextureRect
	medal.disc.add_child(face)
	face.set_context("territoire")
	var bulle := Pointe.new()
	bulle.u = I.U
	bulle.add_theme_stylebox_override("panel", I._boite(Charte.CREME, .6, Color.TRANSPARENT, 1, .8, .4))
	bulle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bulle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := I._t(reponse(e), 1.1, Charte.ENCRE, I._police(Charte.TEXTE, 0, I._fs(1.1), 700))
	l.name = "CreationPersoReply"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = I._r(8)
	bulle.add_child(l)
	r.add_child(bulle)
	return boite

static func _presse(e: Dictionary) -> PanelContainer:
	var journal := PanelContainer.new()
	journal.name = "CreationPersoPress"
	journal.add_theme_stylebox_override("panel", I._boite(PAPIER_JOURNAL, .75, Color.TRANSPARENT, 1, .9, .4))
	journal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	journal.add_child(col)
	col.add_child(I._t("LA PRESSE", .85, Charte.CLUB, Charte.TITRE_EXTRA, .12))
	var titre := I._t(titre_presse(e).to_upper(), 1.2, Charte.ENCRE, Charte.TITRE_EXTRA)
	titre.name = "CreationPersoHeadline"
	titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titre.custom_minimum_size.x = I._r(12)
	titre.add_theme_constant_override("line_spacing", -I._ri(.15))
	col.add_child(titre)
	return journal

## Pointe d'une bulle de BD, vers la gauche.
class Pointe extends PanelContainer:
	var u := 16.0
	func _ready() -> void: resized.connect(queue_redraw)
	func _draw() -> void:
		var style := get_theme_stylebox("panel") as StyleBoxFlat
		if style == null: return
		var y := size.y / 2.0
		draw_colored_polygon(PackedVector2Array([Vector2(1, y - .45 * u), Vector2(-.6 * u, y), Vector2(1, y + .45 * u)]), style.bg_color)

## La tenue en grand, l'écusson du club de cœur posé dessus, la casquette ou le bonnet à côté.
class Portant extends Control:
	## Côté minimal de l'écusson : en dessous, ses initiales passeraient sous 14 px.
	const COTE_ECUSSON := 56.0
	var u := 16.0
	var type := "survetement"
	var accessoire := "rien"
	var c1 := Color.WHITE
	var c2 := Color.BLACK
	var club := {}

	func _ready() -> void:
		resized.connect(_poser)
		_poser()

	func _image(nom: String, tex: Texture2D, rect: Rect2) -> void:
		var image := TextureRect.new()
		image.name = nom
		image.texture = tex
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(image)
		image.position = rect.position
		image.size = rect.size

	## Écusson sur la poitrine, assez grand pour porter les initiales du club (14 px au moins).
	func _ecusson(nom: String, cle: String, zone: Rect2) -> void:
		if club.is_empty(): return
		var place: Array = Tenues.ECUSSONS[cle]
		var v := Tenues.boite(cle)
		var echelle := zone.size.x / v.size.x
		var cote := maxf(COTE_ECUSSON, roundf(float(place[2]) * echelle * 1.2))
		var rayon := roundf(cote * .54)
		var centre := zone.position + (Vector2(place[0], place[1]) - v.position) * echelle
		# Jamais à cheval sur la fermeture ou la cravate.
		var milieu := zone.position.x + (150.0 - v.position.x) * echelle
		centre.x = minf(centre.x, milieu - rayon) if float(place[0]) < 150.0 else maxf(centre.x, milieu + rayon)
		# Pastille claire derrière : l'écusson reste lisible sur un vêtement de sa propre couleur.
		var fond := Panel.new()
		fond.name = nom + "Patch"
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Charte.CREME
		style.set_corner_radius_all(999)
		style.anti_aliasing = true
		fond.add_theme_stylebox_override("panel", style)
		add_child(fond)
		fond.position = centre - Vector2(rayon, rayon)
		fond.size = Vector2(rayon, rayon) * 2.0
		var ecu := Base.crest(club, int(cote), 14.0)
		ecu.name = nom
		ecu.custom_minimum_size = Vector2.ZERO
		ecu.tooltip_text = ""
		ecu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ecu)
		ecu.position = centre - Vector2(cote, cote) / 2.0
		ecu.size = Vector2(cote, cote)

	## Casquette, trop petite pour un écusson lisible : les initiales du club brodées (ou son blason fourni).
	func _broderie(nom: String, zone: Rect2) -> void:
		if club.is_empty(): return
		var echelle := zone.size.x / Tenues.boite("casquette").size.x
		var centre := zone.position + Vector2(73, 46) * echelle
		var blason := Base.crest_texture(club)
		if blason != null:
			var cote := 40.0 * echelle
			_image(nom, blason, Rect2(centre - Vector2(cote, cote) / 2.0, Vector2(cote, cote)))
			return
		var clair := c1.get_luminance() < .55
		var l := Label.new()
		l.name = nom
		l.text = str(Base.identity(club).get("abbr", "XV"))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font", Charte.TITRE_EXTRA)
		l.add_theme_font_size_override("font_size", maxi(14, roundi(zone.size.x * .17)))
		l.add_theme_color_override("font_color", Charte.CREME if clair else Charte.ENCRE)
		l.add_theme_color_override("font_outline_color", c1.darkened(.5) if clair else Charte.CREME)
		l.add_theme_constant_override("outline_size", 3)
		add_child(l)
		l.size = l.get_minimum_size()
		l.position = centre - l.size / 2.0

	func _poser() -> void:
		for n in get_children():
			remove_child(n)
			n.queue_free()
		if size.x < 10.0 or size.y < 10.0: return
		var a_cote := accessoire in ["casquette", "bonnet"]
		var v := Tenues.boite(type)
		var echelle := minf((size.y - u) / v.size.y, (size.x - (16.0 * u if a_cote else 2.0 * u)) / v.size.x)
		var zone := Rect2((size - v.size * echelle) / 2.0, v.size * echelle)
		_image("CreationPersoOutfitDrawing", Tenues.texture(Tenues.svg_tenue(type, c1, c2, accessoire == "echarpe", maxi(8, roundi(zone.size.x)))), zone)
		# L'écharpe couvre l'écusson de la veste de costume.
		if not (type == "costume" and accessoire == "echarpe"): _ecusson("CreationPersoCrest", type, zone)
		if not a_cote: return
		var boite := Tenues.boite(accessoire)
		var largeur := minf(8.0 * u, (size.x - zone.size.x) / 2.0 - .4 * u)
		var place := Rect2(Vector2(size.x - largeur - .8 * u, 1.2 * u), Vector2(largeur, largeur * boite.size.y / boite.size.x))
		var px := maxi(8, roundi(largeur))
		_image("CreationPersoAccessory", Tenues.texture(Tenues.svg_casquette(c1, c2, px) if accessoire == "casquette" else Tenues.svg_bonnet(c1, c2, px)), place)
		if accessoire == "casquette": _broderie("CreationPersoCapCrest", place)
