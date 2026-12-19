extends "res://ui/contextual/apres_match_finisseurs.gd"
## Après-match, variante B « la carte du soir » : après une défaite marquante, une carte dans la colonne de droite (sous les
## notes et Gabi) : le visage de celui qui parle, le fil en pastille, une ligne de sa phrase, l'écusson d'en face et le score.
## Un clic ouvre Club › Histoire › Souvenirs, le visage ouvre sa fiche. Données : le courrier « defaite_recit » écrit par le
## moteur le soir du match (mail.recit) ; rien si le match n'est pas une défaite ou n'a pas laissé d'histoire.
const Recit = preload("res://ui/immersive08/recit_defaite.gd")
const Souvenirs = preload("res://ui/immersive08/histoire_souvenirs.gd")

## Courrier de récit de CE match (même score que le direct montré), {} sinon.
func _courrier_recit() -> Dictionary:
	if issue() != "defaite": return {}
	var m := Recit.dernier(model)
	if m.is_empty(): return {}
	var score: Array = _live().get("score", [0, 0])
	var c := _camp()
	if score.size() < 2: return {}
	return m if int(m.recit.get("pour", -1)) == int(score[c]) and int(m.recit.get("contre", -1)) == int(score[1 - c]) else {}

func _recit(parent: VBoxContainer) -> void:
	var mail := _courrier_recit()
	if mail.is_empty(): return
	var recit: Dictionary = mail.recit
	var genre := str(recit.get("genre", "lourde"))
	var carte := _panneau(Charte.PANNEAU, 12, 8)
	carte.name = "ApresMatchRecit"
	parent.add_child(carte)
	var rang := _h(12)
	carte.add_child(rang)
	# Visage de celui qui parle (rond), ouvre sa fiche.
	var id := str(mail.get("joueur", "")) if mail.get("joueur") is String else ""
	var joueur: Dictionary = {}
	for p: Variant in model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == id: joueur = p
	var cadre := PanelContainer.new()
	var rond := StyleBoxFlat.new()
	rond.bg_color = Charte.PANNEAU_2
	rond.set_corner_radius_all(Charte.RAYON_PILULE)
	rond.anti_aliasing = true
	cadre.add_theme_stylebox_override("panel", rond)
	cadre.custom_minimum_size = Vector2(_d(52), _d(52))
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_child(cadre)
	if not joueur.is_empty():
		var index := int(joueur.get("portraitIndex", posmod(hash(id), 32)))
		var photo := G.portrait(index, _d(52), joueur)
		photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cadre.add_child(photo)
	var col := _v(2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	C.fill(col)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_child(col)
	var haut := _h(8)
	col.add_child(haut)
	haut.add_child(_pastille_fil(genre))
	var auteur := _texte(str(mail.get("expediteur", "")), 13, Charte.GRIS_VERT, Charte.TITRE_GRAS)
	auteur.name = "ApresMatchRecitAuteur"
	auteur.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	C.fill(auteur)
	haut.add_child(auteur)
	var phrase := _texte(_premiere_phrase(str(mail.get("corps", ""))), 16, Charte.IVOIRE, Charte.TITRE_GRAS, true)
	phrase.name = "ApresMatchRecitPhrase"
	col.add_child(phrase)
	# Écusson d'en face et score ; le tout mène à la mémoire du club.
	var droite := _h(8)
	droite.alignment = BoxContainer.ALIGNMENT_END
	droite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rang.add_child(droite)
	var club := {}
	for l: Variant in _live().get("teams", []):
		if l is Dictionary and l.get("id") == recit.get("club"): club = l
	droite.add_child(_sigle(club, 34, 34, 11))
	var s := _texte("%s – %s" % [recit.get("pour", 0), recit.get("contre", 0)], 22, Charte.PERTE, Charte.TITRE_EXTRA)
	s.name = "ApresMatchRecitScore"
	droite.add_child(s)
	var ouvrir_histoire := Button.new()
	ouvrir_histoire.name = "ApresMatchRecitOuvrir"
	ouvrir_histoire.flat = true
	ouvrir_histoire.focus_mode = Control.FOCUS_ALL
	for look: String in ["normal", "focus"]: ouvrir_histoire.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	ouvrir_histoire.add_theme_stylebox_override("hover", _fond(Color(Charte.CREME, 0.06), 0, 0, -1, -1, Charte.RAYON_PANNEAU))
	ouvrir_histoire.add_theme_stylebox_override("pressed", _fond(Color(Charte.CREME, 0.1), 0, 0, -1, -1, Charte.RAYON_PANNEAU))
	carte.add_child(ouvrir_histoire)
	ouvrir_histoire.pressed.connect(_ouvrir_souvenirs)

func _pastille_fil(genre: String) -> PanelContainer:
	var f := Recit.fil(genre)
	var p := PanelContainer.new()
	p.name = "ApresMatchRecitFil"
	p.add_theme_stylebox_override("panel", _fond(Color(f[1], 0.15), 8, 2, -1, -1, Charte.RAYON_PETIT))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_texte(str(f[0]), 12, f[1], Charte.TITRE_EXTRA))
	return p

## Une seule ligne : la première phrase du mot.
func _premiere_phrase(corps: String) -> String:
	var tete := corps.split("\n")[0]
	var fin := tete.find(". ")
	return tete.substr(0, fin + 1) if fin > 0 else tete

func _ouvrir_souvenirs() -> void:
	if director != null and director.get("app") != null: Souvenirs.viser(director.app)
	ouvrir({"kind": "menu", "route": "Club"})
