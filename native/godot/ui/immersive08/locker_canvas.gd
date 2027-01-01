extends RefCounted
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const BanqueImages = preload("res://ui/banque_images.gd")
const Link = preload("res://ui/entity_link.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const KEY = "immersive08_locker_tab"
const LOCKER_ART = "res://art/immersive08/lockerroom.png"

static func build(app: Control, canvas: Control) -> void:
	canvas.name = "ImmersiveLockerRoom"
	var data: Dictionary = app.model.get("clubLife",{}).get("relationships",{})
	var tab := str(app.management_ui.get(KEY,"week"))
	if tab not in ["people","history"]:
		# « Le tableau du groupe » (choix A de Léo, 08/12/2026) : sa propre tête, sans le bandeau des autres onglets.
		load("res://ui/immersive08/locker_semaine.gd").build(app,canvas,data,func(): _tabs(app,canvas,"week",true))
		load("res://ui/discussion_joueur.gd").reprendre(app,canvas)
		return
	_hero(app,canvas,data)
	_tabs(app,canvas,tab)
	if tab == "people":
		# « La carte des liens » (choix C de Léo, 07/12/2026) : à voir, réseau du groupe, joueur et duo choisis.
		load("res://ui/immersive08/locker_liens.gd").build(app,canvas)
		load("res://ui/discussion_joueur.gd").reprendre(app,canvas)
	else: _history(app,canvas,data)

static func _hero(app: Control, canvas: Control, data: Dictionary) -> void:
	var hero := D.panel(canvas,Rect2(0,0,2248,227),"","","","LockerHero")
	# La photo suit les coins arrondis du bandeau.
	hero.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var art := _art(app.model)
	var photo := D.photo(hero,art,Rect2(986,1,1261,225))
	var identite := G.identity(app.model.get("club", {}))
	var RI = preload("res://ui/contextual/rooms/room_identity.gd")
	BanqueImages.recolorer(photo, art, RI.primary(identite), RI.secondary(identite))
	U.art_fade(hero,Rect2(986,1,1261,225))
	D.text(hero,26,80,"LE VESTIAIRE",64,C.IVORY,700,900).add_theme_font_override("font",Charte.TITRE_FICHE)
	D.text(hero,26,130,G.club_name(app.model.club)+"  ·  "+str(app.model.meta.get("roundLabel","La semaine du groupe")),26,C.IVORY,600,1225)
	var stage := "DÉCISIONS OUVERTES" if data.get("available",false) else "DÉCISIONS INDISPONIBLES"
	D.chip(hero,Rect2(26,146,263,29),stage,C.MINT if data.get("available",false) else C.AMBER)

	# Rôles confiés et promesses de temps de jeu : le même compte que dans les deux autres onglets.
	var open: int = load("res://ui/immersive08/locker_semaine.gd").promesses_en_cours(data)
	var leader := P.player(app.model,str(data.get("leaderId","")))
	# Confiance des joueurs envers le manager (moteur, 21/11/2026) : celle du conseil reste dans Club › Direction.
	var tensions: Dictionary = data.get("tensions",{}) if data.get("tensions") is Dictionary else {}
	var niveau := int(tensions.get("level",0))
	var Panneaux = load("res://ui/immersive08/panneaux_effectif.gd")
	var metrics := [
		["Moral du groupe","heart",_score(data.get("morale")),Charte.MORAL],
		["Confiance des joueurs","shield",_score(data.get("playerTrust")),Charte.CONFIANCE],
		["Tensions","warning","%s · %d" % [Panneaux.NIVEAUX[clampi(niveau,0,3)],tensions.get("players",[]).size()],Panneaux._couleur_niveau(niveau) if niveau > 0 else C.MUTED],
		["Engagements en cours","calendar",G.n(open),C.MINT],
		["Relais pressenti","star",leader.get("name","À déterminer"),C.IVORY]
	]
	var cartes: Array = []
	for i in metrics.size():
		var item: Array = metrics[i]
		var card := D.panel(canvas,Rect2(i*452,243,440,121),item[0],item[1],"","LockerMetric"+str(i))
		D.text(card,22,105,item[2],34 if i in [2,4] else 47,item[3],700,400)
		cartes.append(card)
	# Survol : mini-courbes des relevés hebdomadaires du groupe (moral, confiance des joueurs).
	var Courbe = preload("res://ui/mini_courbe_survol.gd")
	Courbe.lier(app, cartes[0], "morale", "Moral du vestiaire")
	Courbe.lier(app, cartes[1], "confiance", "Confiance des joueurs")
	R.cliquable(cartes[2],func(): Panneaux.fenetre_tensions(canvas,app),"LockerTensionsOuvrir","Tensions")
	# Relais : toute la tuile ouvre la fiche (clic) et montre la carte joueur (survol).
	if not leader.is_empty(): _lien_joueur(app,cartes[4],Rect2(0,0,440,121),str(leader.get("id","")),"LockerLeaderLink")

static func _score(value: Variant) -> String:
	return "%s / 100" % G.n(value) if value != null else "—"

## Vestiaire de la banque d'images selon le dernier résultat du club (victoire, défaite ; sinon avant-match),
## puis l'ancienne illustration en repli.
static func _art(model: Dictionary = {}) -> String:
	var id := BanqueImages.choisir("vestiaire", {"phase": "post", "resultat": dernier_resultat(model)})
	if id.is_empty() or dernier_resultat(model) in ["", "nul"]: id = BanqueImages.choisir("vestiaire", {"phase": "pre"})
	if not id.is_empty() and BanqueImages.texture(id) != null: return id
	return "lockerroom" if ResourceLoader.exists(LOCKER_ART) else "tactics-briefing"

## Dernier résultat du club au classement (`form`, du plus ancien au plus récent ; lettres V/N/D ou W/D/L).
static func dernier_resultat(model: Dictionary) -> String:
	if model.is_empty() or not model.get("club") is Dictionary: return ""
	for row: Variant in P.standings(model):
		if not row is Dictionary or row.get("id") != model.club.get("id"): continue
		var form: Array = row.get("form", []) if row.get("form") is Array else []
		if form.is_empty(): return ""
		var anglais := "W" in form or "L" in form
		var x := str(form[-1])
		if x in ["V", "W"]: return "victoire"
		if x == "L" or (x == "D" and not anglais): return "defaite"
		return "nul"
	return ""

## Zone transparente sur le portrait ou le nom d'un joueur de l'effectif : clic = fiche, survol = carte joueur.
static func _lien_joueur(app: Control, parent: Control, zone: Rect2, id: String, nom_noeud: String) -> void:
	if id.is_empty() or P.player(app.model,id).is_empty() or not Link.available(app,"player",id): return
	var bouton := Link.styled_button(parent,zone,"",18,C.IVORY,nom_noeud)
	Link.bind(bouton,app,{"kind":"player","id":id},_name(app.model,id))
	CarteSurvol.lier_info(app,bouton,id,"squad",Callable(),true)

static func _name(model: Dictionary, id: Variant) -> String:
	if id == null: return "Aucun relais disponible"
	return str(P.player(model,str(id)).get("name","Joueur parti du club"))

## Onglets du Vestiaire ; en haut à droite sur « Cette semaine », sous les tuiles sur les deux autres.
static func _tabs(app: Control, canvas: Control, selected: String, en_tete: bool = false) -> void:
	var tabs := [["week","Cette semaine"],["people","Entretiens et duos"],["history","Engagements et historique"]]
	var places := [Rect2(1296,12,250,48), Rect2(1556,12,290,48), Rect2(1856,12,392,48)]
	for i in tabs.size():
		var key: String = tabs[i][0]
		var id := "LockerTab_"+key
		U.tab(canvas,places[i] if en_tete else Rect2(i*344,380,334,45),tabs[i][1],selected == key,func(): U.select(app,KEY,key,id),id)

static func _history(app: Control, canvas: Control, data: Dictionary) -> void:
	# « Carnet du coach » (choix B de Léo, 07/12/2026) : compteurs, parole tenue, engagements et journal.
	load("res://ui/immersive08/locker_carnet.gd").build(app,canvas,data)
