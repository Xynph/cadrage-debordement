extends SceneTree
## Bilan de saison (écran « La relève », fenêtres, mur des joueurs) en LETTRES du staff : aucun chiffre d'estimation
## (« 62 → 66 », « +4 », barre en points cachés), tri et filtre sur les crans de lettre gagnés (à égalité : le nom),
## fleches ▲ ▼ = d'après les lettres. Vrai écran du récap (ui/contextual/recap_saison_view.gd), 1280 × 720 et 2560 × 1440.
## Captures : CD_TRIS_BILAN_CAPTURES=<dossier> (lancement avec fenêtre).

const MainNavigation = preload("res://main_navigation.gd")
const Director = preload("res://ui/contextual/director.gd")
const Outils = preload("res://ui/contextual/recap_saison_outils.gd")
const Notation = preload("res://ui/notation_staff.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")

var failures: Array[String] = []
var checks := 0
var captures := OS.get_environment("CD_TRIS_BILAN_CAPTURES")


class FakeBridge extends RefCounted:
	var child_pid := 4242

class FakeApp extends Control:
	var model: Dictionary = {}
	var waiting := false
	var closing := false
	var last_command := ""
	var queued_action: Dictionary = {}
	var connection_error := false
	var last_error := ""
	var bridge := FakeBridge.new()
	var contextual_director: Node
	var root_content: Control
	var coach: Control
	var route := "Bureau"
	var timer := Timer.new()
	var match_screen: Control
	var confirms: Array = []
	var commands: Array = []
	func _live() -> Dictionary:
		return model.live if model.get("live") is Dictionary else {}
	func confirm(title: String, text: String, callback: Callable, _focus_cancel := false) -> void:
		confirms.append({"title":title, "text":text, "callback":callback})
	func _command(command: String, payload: Dictionary = {}, _target := "") -> bool:
		commands.append({"command":command, "payload":payload})
		return true
	func _render(_remember := true) -> void: pass
	func _navigate(_target: String, _remember := true, _keep := false) -> void: pass

## Écussons officiels du championnat (art/champ/badges) : même rendu que les clubs du mode Monde.
const BADGES := {"SCX":115, "MBR":113, "AFN":102, "HCX":111, "MDS":108, "PMT":107, "RGK":109, "KGF":106, "WTX":110, "FVT":114,
	"GCR":105, "BTB":104, "TWA":112, "NMB":103}

func club(id: int, nom: String, abbr: String, couleur: String) -> Dictionary:
	var c := {"id":id, "name":nom, "abbr":abbr, "color":couleur}
	if BADGES.has(abbr): c["slug"] = "champ-club-%d" % BADGES[abbr]
	return c

func joueur(id: String, nom: String, pos: String, age: int, extra: Dictionary = {}) -> Dictionary:
	var j := {"id":id, "name":nom, "pos":pos, "age":age}
	j.merge(extra)
	return j

func reussie() -> Dictionary:
	var noms := [["Severn Crown XV", "SCX", "#2f4d7a"], ["Meadowbridge Rovers", "MBR", "#8a5a2b"], ["Alder Fen XV", "AFN", "#71322f"],
		["Le Cap Table XV", "HCX", "#7a2f3a"], ["La Rochelle Océan XV", "MDS", "#3a4f8a"], ["Les Sables Marins XV", "PMT", "#6b3040"],
		["Rosegate Knights", "RGK", "#4a5a7a"], ["Kingsey Forge", "KGF", "#3a6a4a"], ["Westmoor Trail XV", "WTX", "#2f6a5a"],
		["Forge Valley Titans", "FVT", "#7a3a3a"], ["Greycliff Ravens", "GCR", "#3a5a4a"], ["Blackthorn Borough", "BTB", "#5a3a3a"],
		["Trentwood Archers", "TWA", "#2f5a4a"], ["Northmere Blues", "NMB", "#2f4a7a"]]
	var clubs: Array = []
	for i in noms.size(): clubs.append(club(i + 1, noms[i][0], noms[i][1], noms[i][2]))
	var nous: Dictionary = clubs[2]
	var stats := [[20,1,5,293,9,91],[18,1,7,276,15,89],[17,1,8,263,12,82],[16,0,10,169,9,73],[15,3,8,104,7,73],[15,0,11,90,11,71],
		[13,0,13,54,5,57],[11,2,13,-90,5,53],[11,0,15,-54,6,50],[10,1,15,-102,7,49],[9,4,13,-148,5,49],[10,2,14,-166,3,47],[5,0,21,-231,4,24],[4,1,21,-458,2,20]]
	var standings: Array = []
	for i in 14:
		var s: Array = stats[i]
		var zone: Variant = null
		if i < 2: zone = {"kind":"semi", "label":"Demies"}
		elif i < 6: zone = {"kind":"quarter", "label":"Quarts"}
		elif i == 13: zone = {"kind":"relegation", "label":"Relégation"}
		standings.append({"rank":i + 1, "club":clubs[i], "won":s[0], "drawn":s[1], "lost":s[2], "diff":s[3], "bonus":s[4], "points":s[5],
			"zone":zone, "champion":i == 2, "finalist":i == 0, "mine":i == 2})
	var resultats := "DNDVVVVDVVVVVDVDVDVVVDVDVV"
	var rangs := [9, 11, 9, 9, 8, 5, 4, 6, 5, 5, 5, 3, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]
	var adversaires := [13, 11, 1, 6, 9, 8, 0, 12, 5, 7, 10, 3, 4, 0, 1, 9, 6, 11, 8, 13, 12, 10, 7, 5, 3, 4]
	var rounds: Array = []
	for i in 26:
		var res := resultats[i]
		var score := [24, 18] if res == "V" else ([15, 15] if res == "N" else [16, 22])
		rounds.append({"round":i + 1, "opponent":clubs[adversaires[i]], "home":i % 2 == 0, "score":score, "result":res, "rank":rangs[i]})
	var xv_l := [[1,"Pilier gauche","Tomas HARGREAVE",0,24,7.1],[2,"Talonneur","Dewi PRICHARD",1,23,7.2],[3,"Pilier droit","Mosese TUILAGI-ROSS",3,22,7.0],
		[4,"Deuxième ligne","Jean-Baptiste OKONJO",0,25,7.2],[5,"Deuxième ligne","Fraser McKEOWN",4,24,7.1],[6,"3e ligne aile","Liam ASHCROFT",1,23,7.3],
		[7,"Troisième ligne aile","Jonathan BRENNARD",0,22,7.2],[8,"3e ligne centre","Linden NORTH",2,26,7.2],[9,"Demi de mêlée","Ruairi DONNELLY",0,24,7.3],
		[10,"Demi d’ouverture","Rhys PENDLETON",2,27,7.4],[11,"Ailier","Callum REDFERN",2,25,7.1],[12,"Centre","Shaun BOWKER",2,28,7.0],
		[13,"Centre","Kofi MENSAH-LEE",1,21,7.1],[14,"Ailier","Josh WETHERALL",5,20,7.2],[15,"Arrière","Elliot STRANGE",3,23,7.3]]
	var xv_j: Array = []
	for x: Array in xv_l:
		var ids_club := {8:"north", 10:"pendleton", 11:"redfern", 12:"bowker"}
		xv_j.append(joueur(str(ids_club.get(x[0], "xv%d" % x[0])), x[2], x[1], 26, {"numero":x[0], "poste":x[1], "matchs":x[4], "noteMatch":x[5], "club":clubs[x[3]], "mine":x[3] == 2}))
	var liste := [joueur("pendleton", "Rhys PENDLETON", "Ouvreur", 27, {"matchs":27, "moyenne":7.4, "essais":6, "points":214, "minutes":2010, "hommeDuMatch":4, "ratingStart":74, "rating":77}),
		joueur("north", "Linden NORTH", "3e ligne centre", 29, {"matchs":26, "moyenne":7.2, "essais":5, "points":25, "minutes":1930, "hommeDuMatch":3, "ratingStart":72, "rating":72}),
		joueur("redfern", "Callum REDFERN", "Ailier", 24, {"matchs":25, "moyenne":7.1, "essais":15, "points":75, "minutes":1850, "hommeDuMatch":3, "ratingStart":70, "rating":71}),
		joueur("bowker", "Shaun BOWKER", "Centre", 25, {"matchs":28, "moyenne":7.0, "essais":9, "points":45, "minutes":2100, "hommeDuMatch":2, "ratingStart":68, "rating":71}),
		joueur("fairclough", "Kyle FAIRCLOUGH", "Pilier gauche", 28, {"matchs":24, "moyenne":6.9, "essais":2, "points":10, "minutes":1500, "hommeDuMatch":1, "ratingStart":66, "rating":66}),
		joueur("treharne", "Owen TREHARNE", "2e ligne", 20, {"matchs":18, "moyenne":6.8, "essais":1, "points":5, "minutes":1100, "hommeDuMatch":1, "ratingStart":58, "rating":66}),
		joueur("collett", "Jamie COLLETT", "Demi de mêlée", 19, {"matchs":11, "moyenne":6.7, "essais":2, "points":10, "minutes":700, "hommeDuMatch":0, "ratingStart":54, "rating":61}),
		joueur("gannon", "Donal GANNON", "Demi de mêlée", 33, {"matchs":19, "moyenne":6.6, "essais":3, "points":15, "minutes":1200, "hommeDuMatch":0, "ratingStart":71, "rating":68}),
		joueur("jowett", "Brodie JOWETT", "Pilier droit", 32, {"matchs":17, "moyenne":6.5, "essais":0, "points":0, "minutes":1000, "hommeDuMatch":0, "ratingStart":70, "rating":67}),
		joueur("morcombe", "Ilan MORCOMBE", "Ailier", 18, {"matchs":3, "moyenne":5.9, "essais":1, "points":5, "minutes":150, "hommeDuMatch":0, "ratingStart":52, "rating":55})]
	var sp: Dictionary = (liste[0] as Dictionary).duplicate()
	var cash := [302, 288, 251, 236, 262, 298, 341, 372, 405, 446, 497, 612]
	var historique: Array = []
	for i in cash.size(): historique.append({"week":i * 4 + 1, "cash":cash[i] * 1000})
	return {"season":2026, "label":"2026-2027", "club":nous, "league":{"id":"eng2", "name":"Division d’accession anglaise", "rounds":26},
		"verdict":{"code":"champion", "word":"CHAMPION", "regularRank":3},
		"highlight":{"label":"Finale", "reason":"Finale", "opponent":clubs[0], "home":false, "neutral":true, "score":[24, 22], "won":true, "venue":"Crownfield Park"},
		"record":{"played":26, "won":17, "drawn":1, "lost":8, "pf":718, "pa":455, "diff":263, "points":82, "bonus":12, "tries":84,
			"home":{"won":11, "drawn":0, "lost":2}, "away":{"won":6, "drawn":1, "lost":6},
			"overall":{"played":30, "won":20, "drawn":1, "lost":9, "pf":790, "pa":496, "tries":93, "homeMatches":14}},
		"rounds":rounds, "rankBest":{"rank":2, "from":13, "to":15}, "rankWorst":{"rank":11, "round":2}, "winStreak":{"n":5, "from":9, "to":13},
		"knockouts":[{"phase":"quarter", "label":"Quart de finale", "opponent":clubs[5], "home":true, "neutral":false, "score":[31, 19], "won":true},
			{"phase":"semi", "label":"Demi-finale", "opponent":clubs[1], "home":false, "neutral":false, "score":[23, 20], "won":true},
			{"phase":"final", "label":"Finale", "opponent":clubs[0], "home":false, "neutral":true, "score":[24, 22], "won":true}],
		"standings":standings, "xv":{"players":xv_j, "mine":4},
		"players":{"seasonPlayer":sp, "list":liste, "totals":{"points":718, "tries":84}},
		"youth":{"launched":[liste[5], liste[6], liste[9]], "progressions":[liste[5], liste[6], liste[0], liste[3], liste[9], liste[7], liste[8], liste[2]]},
		"injuries":{"count":14, "weeks":61, "longest":joueur("jowett", "Brodie JOWETT", "Pilier droit", 32, {"weeks":6}),
			"mostHit":[joueur("jowett", "Brodie JOWETT", "Pilier droit", 32, {"count":3, "weeks":9}), joueur("gannon", "Donal GANNON", "Demi de mêlée", 33, {"count":2, "weeks":5})]},
		"finances":{"cashStart":302000, "cashEnd":612000, "result":310000, "revenue":4820000, "charges":4510000, "wages":2050000,
			"cashHistory":historique, "cashTarget":700000, "targetMet":false, "attendance":{"average":3850, "capacity":4200, "fill":0.92, "homeMatches":14}},
		"board":{"objectives":[{"type":"rank", "label":"Rang", "target":6, "achieved":3, "status":"met"}, {"type":"wins", "label":"Victoires", "target":15, "achieved":17, "status":"met"},
			{"type":"points", "label":"Points", "target":70, "achieved":82, "status":"met"}, {"type":"cash", "label":"Trésorerie", "target":700000, "achieved":612000, "status":"missed"}],
			"met":3, "total":4, "trustStart":68, "trustEnd":84},
		"fans":{"mood":81, "moraleStart":74, "moraleEnd":86},
		"contracts":[liste[7], liste[8], liste[4], joueur("zero", "Ewan ZEROMATCH", "Ailier", 22, {"matchs":0, "moyenne":null, "essais":0, "points":0, "minutes":0, "hommeDuMatch":0, "ratingStart":50, "rating":52})], "trophies":["Champion de Division d’accession anglaise"],
		"grades":{"res":"A", "jou":"A", "rel":"B+", "fin":"B", "sup":"A", "con":"B+", "gen":"A-"},
		"mentions":{"res":"Excellent", "jou":"Excellent", "rel":"Bien", "fin":"Assez bien", "sup":"Excellent", "con":"Bien", "gen":"Très bien"},
		"quotes":{"res":"De la 11e place au titre.", "jou":"Quatre des nôtres dans le XV.", "rel":"Trop de blessures, belle relève.",
			"fin":"Bénéfice net, objectif manqué.", "sup":"Le stade a vibré.", "con":"Trois objectifs sur quatre, c’est bien.", "gen":"Une saison historique."}}


func modele(recap: Variant) -> Dictionary:
	return {"meta":{"hasCareer":true, "phase":"ended", "season":2026, "canAdvanceSeason":true}, "live":null,
		"club":{"id":3, "name":"Alder Fen XV", "color":"#71322f"}, "seasonRecap":recap,
		"staff":{"teams":[{"id":3, "members":[{"id":"st-medecin", "name":"Dr Marlowe", "role":"medical", "roleLabel":"Médecin"},
			{"id":"st-recruteur", "name":"Ewan Castell", "role":"recruiter", "roleLabel":"Recruteur"}]}]}}

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("BILAN FAIL: ", message)

func settle(n: int = 4) -> void:
	for i in n: await process_frame

func labels(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree())

func textes(n: Node) -> Array:
	return labels(n).map(func(l: Label) -> String: return l.text)

func taille(app: FakeApp, res: Vector2i) -> void:
	root.content_scale_size = res
	root.size = res
	DisplayServer.window_set_size(res)
	app.size = Vector2(res)
	await settle(6)

func capturer(nom: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(captures.path_join(nom + ".png"))

func touche(code: Key) -> void:
	for appui in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = appui
		Input.parse_input_event(e)
		await process_frame
	await settle(2)

# --- Le jeu d'essai : un joueur au sommet de l'échelle (+11 cachés, aucun cran), des égalités de crans, une baisse ---

func ligne(id: String, nom: String, depart: int, arrivee: int, age: int = 19) -> Dictionary:
	return joueur(id, nom, "Ailier", age, {"matchs":12, "moyenne":6.6, "essais":2, "points":10, "minutes":900, "hommeDuMatch":0, "ratingStart":depart, "rating":arrivee})

func jeu() -> Array:
	return [ligne("tb-dale", "Kit DALE", 55, 56), ligne("tb-fall", "Bob FALL", 70, 64, 25), ligne("tb-topper", "Max TOPPER", 88, 99, 24),
		ligne("tb-abel", "Zed ABEL", 50, 58), ligne("tb-baker", "Tom BAKER", 62, 66), ligne("tb-carter", "Abe CARTER", 40, 44),
		ligne("tb-erin", "Ian ERIN", 45, 49)]

# Réponse du jeu : lettre de départ, lettre d'arrivée et crans, d'après le Niveau montré (jamais l'écart caché).
func lettres(j: Dictionary) -> Dictionary:
	var d := int(Notation.lettre_passee(Notation.modele, j, j.ratingStart, true).bas)
	var f := int(Notation.lettre_passee(Notation.modele, j, j.rating, true).bas)
	return {"debut":d, "fin":f, "crans":f - d}

func attendu(liste: Array, par_crans: bool) -> Array:
	var l := liste.duplicate()
	if par_crans:
		l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ca: int = lettres(a).crans
			var cb: int = lettres(b).crans
			if ca != cb: return ca > cb
			var na := Notation.cle_nom(str(a.name))
			var nb := Notation.cle_nom(str(b.name))
			if na != nb: return na < nb
			return str(a.id) < str(b.id))
	else:
		l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.rating) - int(a.ratingStart) > int(b.rating) - int(b.ratingStart))
	return l.map(func(j: Dictionary) -> String: return str(j.id))

func ids(vue: Node, motif: String) -> Array:
	return vue.find_children(motif, "Button", true, false).map(func(n: Node) -> String: return str(n.name).get_slice("_", 1)).filter(func(id: String) -> bool: return id.begins_with("tb-"))

## Chiffres d'estimation visibles dans un bloc : « 62 → 66 », « +4 », « −3 », ou la valeur cachée elle-même, seule.
func chiffres_caches(zone: Node, j: Dictionary) -> Array:
	var re_fleche := RegEx.create_from_string(r"\d\s*→\s*\d")
	var re_signe := RegEx.create_from_string(r"^\s*[▲▼]?\s*[+−\-]\s*\d+\s*$")
	var fautes: Array = []
	for t: String in textes(zone):
		if re_fleche.search(t) != null or re_signe.search(t) != null or t.strip_edges() in [str(int(j.ratingStart)), str(int(j.rating))]: fautes.append(t)
	return fautes

func meme_ensemble(a: Array, b: Array) -> bool:
	var x := a.duplicate()
	var y := b.duplicate()
	x.sort()
	y.sort()
	return x == y

## Noms rangés du plus haut au plus bas : la lettre d'arrivée ne remonte jamais d'une ligne à la suivante.
func fins_decroissantes(liste: Array, essai: Array) -> bool:
	var precedente := 999
	for id: String in liste:
		var j: Dictionary = essai.filter(func(x: Dictionary) -> bool: return x.id == id)[0]
		var fin := int(lettres(j).fin)
		if fin > precedente: return false
		precedente = fin
	return true

## Calque de courbes (une paire de points par joueur, dans l'ordre donné) : chaque courbe monte de ses crans de lettre
## gagnés (descend de ceux perdus, à plat sans cran), tous au même pas, et les points de départ sont à la hauteur de
## leur lettre de départ sur l'échelle commune.
func courbes_fideles(vue: Control, ordre: Array, essai: Array, tag: String) -> void:
	var trace: Variant = vue.find_child("RecapCourbes", true, false)
	check(trace != null and trace.points.size() == 2 * ordre.size(), "%s : une courbe par joueur (%d points pour %d joueurs)" % [tag, trace.points.size() if trace != null else -1, ordre.size()])
	if trace == null or trace.points.size() != 2 * ordre.size(): return
	var pas := 0.0
	for i in ordre.size():
		var lt := lettres(essai.filter(func(x: Dictionary) -> bool: return x.id == ordre[i])[0])
		if int(lt.crans) != 0 and pas == 0.0: pas = float((trace.points[2 * i][0] as Vector2).y - (trace.points[2 * i + 1][0] as Vector2).y) / float(lt.crans)
	check(pas > 0.0, "%s : l'échelle des courbes a un pas (%.1f)" % [tag, pas])
	if pas <= 0.0: return
	var tolerance := pas * 0.05 + 1.0
	var premier := lettres(essai.filter(func(x: Dictionary) -> bool: return x.id == ordre[0])[0])
	var y0 := float((trace.points[0][0] as Vector2).y)
	for i in ordre.size():
		var lt := lettres(essai.filter(func(x: Dictionary) -> bool: return x.id == ordre[i])[0])
		var depart := (trace.points[2 * i][0] as Vector2).y
		var arrivee := (trace.points[2 * i + 1][0] as Vector2).y
		check(absf((depart - arrivee) - int(lt.crans) * pas) <= tolerance, "%s : %s la courbe monte de %d cran(s) (%.1f px pour un pas de %.1f)" % [tag, ordre[i], int(lt.crans), depart - arrivee, pas])
		check(absf((y0 - depart) - (int(lt.debut) - int(premier.debut)) * pas) <= tolerance, "%s : %s la courbe part de sa lettre de départ %s" % [tag, ordre[i], Notation.texte_lettre(int(lt.debut))])

func page(vue: Control, cle: String) -> void:
	vue.aller(vue.etapes.map(func(e: Dictionary) -> String: return e.cle).find(cle))
	await settle(3)

func run() -> void:
	if not captures.is_empty(): DirAccess.make_dir_recursive_absolute(captures)
	Notation.modele = {}
	var app := FakeApp.new()
	app.name = "FakeApp"
	app.theme = load("res://theme.gd").make()
	app.root_content = Control.new()
	app.coach = Control.new()
	app.add_child(app.root_content)
	app.add_child(app.coach)
	app.add_child(app.timer)
	root.add_child(app)
	var director: Node = Director.new()
	director.setup(app)
	app.contextual_director = director
	root.add_child(director)
	var essai := jeu()
	var l_topper := lettres(essai[2])
	check(int(l_topper.crans) == 0 and int(essai[2].rating) - int(essai[2].ratingStart) >= 10, "jeu d'essai : le plus gros écart caché ne gagne aucun cran de lettre")
	check(attendu(essai, true) != attendu(essai, false), "jeu d'essai : l'ordre par crans diffère de l'ordre par valeur cachée")
	check(int(lettres(essai[3]).crans) > int(lettres(essai[4]).crans) and int(lettres(essai[4]).crans) > 0, "jeu d'essai : trois paliers de crans")
	for variante: String in ["lances", "progresseurs", "baisse"]:
		var recap := reussie()
		# « baisse » : trois lignes seulement (pas de « +N autres »), dont une baisse de lettre visible.
		var propres: Array = essai if variante != "baisse" else [essai[1], essai[3], essai[4]]
		recap.youth = {"launched":[essai[2], essai[3], essai[4]] if variante == "lances" else [], "progressions":propres}
		app.model = modele(JSON.parse_string(JSON.stringify(recap)))
		app.confirms.clear()
		app.commands.clear()
		for res: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
			await taille(app, res)
			if not director.recap_ouvert():
				MainNavigation.primary_action(app)
				await settle()
			var vue: Control = director.view
			check(vue != null and vue.name == "ContextualRecapSaison", "%s %s : vue du récap" % [variante, res])
			if vue == null: return
			await page(vue, "rel")
			var tag := "%s %s" % [variante, res]
			# Moitié droite : toutes les lignes du moteur, rangées d'après les crans de lettre (puis le nom), 6 au plus.
			var tout := attendu(propres, true)
			var droite := ids(vue, "RecapProgression_*")
			check(droite == tout.slice(0, 6), "%s : progressions rangées par crans de lettre, puis le nom %s (attendu %s)" % [tag, str(droite), str(tout.slice(0, 6))])
			check(droite != attendu(propres, false).slice(0, 6) or propres.size() < 4, "%s : l'ordre n'est pas celui de la valeur cachée" % tag)
			var plus: Node = vue.find_child("RecapProgressionsPlus", true, false)
			check((plus != null) == (propres.size() > 6), "%s : « +N autres » seulement au-delà de 6 lignes" % tag)
			# Moitié gauche : les jeunes lancés (rangés par crans) ou les seuls progresseurs qui ont gagné au moins un cran.
			var gauche_lances := ids(vue, "RecapJeune_*")
			var gauche_prog := ids(vue, "RecapProgresseur_*")
			# Écran des choix du 08/12 : une courbe par joueur (8 au plus), nom au bout de la courbe du plus haut au plus bas
			# (lettre d'arrivée décroissante) ; les joueurs retenus sont toujours ceux qui ont gagné le plus de crans.
			var courbes: Array = []
			if variante == "lances":
				courbes = [essai[2].id, essai[3].id, essai[4].id]
				check(meme_ensemble(gauche_lances, courbes) and fins_decroissantes(gauche_lances, essai) and gauche_prog.is_empty(), "%s : jeunes lancés en courbes, noms du plus haut au plus bas %s" % [tag, str(gauche_lances)])
			else:
				var hausses: Array = propres.filter(func(j: Dictionary) -> bool: return int(lettres(j).crans) > 0)
				courbes = attendu(hausses, true).slice(0, 8)
				check(meme_ensemble(gauche_prog, courbes) and fins_decroissantes(gauche_prog, essai) and gauche_lances.is_empty(), "%s : progresseurs = crans gagnés, noms du plus haut au plus bas %s (attendu %s)" % [tag, str(gauche_prog), str(courbes)])
				check(not "tb-topper" in gauche_prog and not "tb-fall" in gauche_prog and gauche_lances.is_empty(), "%s : ni le plus gros écart caché (0 cran) ni la baisse" % tag)
			courbes_fideles(vue, courbes, essai, tag)
			# Chaque ligne : lettre de départ, lettre d'arrivée, fleche d'après les crans, aucun chiffre d'estimation.
			var zones: Array = []
			for n: Node in vue.find_children("RecapProgression_*", "Button", true, false) + vue.find_children("RecapJeune_*", "Button", true, false) + vue.find_children("RecapProgresseur_*", "Button", true, false): zones.append(n)
			for z: Node in zones:
				var id := str(z.name).get_slice("_", 1)
				if not id.begins_with("tb-"): continue
				var j: Dictionary = essai.filter(func(x: Dictionary) -> bool: return x.id == id)[0]
				var lt := lettres(j)
				var tz := textes(z)
				var fleche := Notation.sens(float(lt.crans))
				# Moitié droite : lettres et flèche écrites ; moitié gauche : la courbe les porte (courbes_fideles).
				var en_courbe := not str(z.name).begins_with("RecapProgression_")
				check(en_courbe or (Notation.texte_lettre(int(lt.debut)) in tz and Notation.texte_lettre(int(lt.fin)) in tz), "%s : %s lettres %s → %s dans %s" % [tag, id, Notation.texte_lettre(int(lt.debut)), Notation.texte_lettre(int(lt.fin)), str(tz)])
				check(en_courbe or fleche in tz or fleche == "=", "%s : %s fleche %s d'après les crans %d dans %s" % [tag, id, fleche, int(lt.crans), str(tz)])
				if fleche != "▲": check(not "▲" in tz, "%s : %s pas de ▲ sans cran gagné" % [tag, id])
				if fleche != "▼": check(not "▼" in tz, "%s : %s pas de ▼ sans cran perdu" % [tag, id])
				check(chiffres_caches(z, j).is_empty(), "%s : %s aucun chiffre d'estimation %s" % [tag, id, str(chiffres_caches(z, j))])
			# Toute la page : ni « → » entre deux chiffres, ni « +N » d'estimation, ni échelle graduée en points cachés.
			var re_fleche := RegEx.create_from_string(r"\d\s*→\s*\d")
			var re_signe := RegEx.create_from_string(r"^\s*[▲▼]?\s*[+−\-]\s*\d+\s*$")
			var fautes: Array = textes(vue).filter(func(t: String) -> bool: return re_fleche.search(t) != null or re_signe.search(t) != null)
			check(fautes.is_empty(), "%s : aucun chiffre d'estimation sur la page %s" % [tag, str(fautes)])
			var echelle: Array = textes(vue).filter(func(t: String) -> bool: return t in ["Début", "Reprise"])
			check(echelle.is_empty(), "%s : plus de légende de barre en points cachés %s" % [tag, str(echelle)])
			await capturer("bilan-%s-%dx%d" % [variante, res.x, res.y])
		# Petite fenêtre d'un joueur : « lettre → lettre » et « Note ▲ » / « Note stable », jamais de chiffres.
		var res_f := Vector2i(2560, 1440)
		await taille(app, res_f)
		var vue2: Control = director.view
		await page(vue2, "rel")
		for id: String in (["tb-fall", "tb-abel"] if variante == "baisse" else ["tb-abel", "tb-topper"]):
			var b: Button = vue2.find_child("RecapProgression_" + id, true, false)
			if b == null: check(false, "%s : ligne %s introuvable" % [variante, id]); continue
			b.pressed.emit()
			await settle(3)
			var fen: Node = vue2.find_child("RecapFenetre_Joueur", true, false)
			check(fen != null, "%s : fenêtre de %s" % [variante, id])
			if fen != null:
				var j2: Dictionary = essai.filter(func(x: Dictionary) -> bool: return x.id == id)[0]
				var lt2 := lettres(j2)
				var tf := textes(fen).map(func(t: String) -> String: return t.to_upper())
				var voulu_txt := "%s → %s" % [Notation.texte_lettre(int(lt2.debut)), Notation.texte_lettre(int(lt2.fin))]
				check(voulu_txt.to_upper() in tf, "%s : fenêtre de %s montre « %s » %s" % [variante, id, voulu_txt, str(tf)])
				var fleche2 := Notation.sens(float(lt2.crans))
				check(("Note stable" if fleche2 == "=" else "Note " + fleche2).to_upper() in tf, "%s : fenêtre de %s, fleche %s d'après les lettres %s" % [variante, id, fleche2, str(tf)])
				check(chiffres_caches(fen, j2).is_empty(), "%s : fenêtre de %s sans chiffre d'estimation %s" % [variante, id, str(chiffres_caches(fen, j2))])
			await touche(KEY_ESCAPE)
		# Mur des joueurs : fleche d'après les lettres (jamais « ▲ +3 »).
		await page(vue2, "jou")
		var recap_j: Dictionary = recap_joueurs()
		for j3: Dictionary in recap_j.list:
			if not (j3.has("ratingStart") and j3.has("rating")): continue
			var ligne_j: Node = vue2.find_child("RecapJoueur_" + str(j3.id), true, false)
			if ligne_j == null: continue
			var tl := textes(ligne_j)
			var f3 := Notation.sens(float(lettres(j3).crans))
			check(f3 in tl if f3 != "=" else not ("▲" in tl or "▼" in tl), "joueurs %s : fleche %s d'après les lettres %s" % [str(j3.id), f3, str(tl)])
			var fautes_j: Array = tl.filter(func(t: String) -> bool: return RegEx.create_from_string(r"^\s*[▲▼]?\s*[+−\-]\s*\d+\s*$").search(t) != null)
			check(fautes_j.is_empty(), "joueurs %s : aucun « +N » d'estimation %s" % [str(j3.id), str(fautes_j)])
		await capturer("bilan-joueurs-%s" % variante)
		# Referme le récap pour que la variante suivante reconstruise ses écrans.
		app.model.meta.canAdvanceSeason = false
		app.model.seasonRecap = null
		director.sync()
		await settle(3)
	app.free()
	director.free()
	print("TRIS_BILAN_CHECKS ", JSON.stringify({"checks":checks, "failures":failures}))
	quit(0 if failures.is_empty() else 1)

func recap_joueurs() -> Dictionary:
	return reussie().players
