extends SceneTree
## Récap de la saison passée (ui/contextual/recap_saison_view.gd) : ouverture depuis « Continuer » à l'arrêt de fin de
## saison, navigation (Suivant, Précédent, pastilles, ← → Espace), Échap qui ne fait pas sortir, petite fenêtre au clic
## (Échap la ferme), « Nouvelle saison → » = confirmation existante de la coque, textes jamais coupés, un seul aplat
## doré par écran, aux tailles 2560 × 1440 et 1920 × 1080, pour une saison réussie et une saison ratée.
## Captures (lancement avec fenêtre) : CD_RECAP_CAPTURES=<dossier>.

const MainNavigation = preload("res://main_navigation.gd")
const Director = preload("res://ui/contextual/director.gd")
const Charte = preload("res://ui/charte.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Outils = preload("res://ui/contextual/recap_saison_outils.gd")
const Fenetres = preload("res://ui/contextual/recap_saison_fenetres.gd")
const ManetteValider = preload("res://ui/manette_valider.gd")
const TEXTE_CONFIRMATION := "Les contrats arrivés à échéance sont réglés et les mouvements de division sont appliqués. Commencer la saison suivante ?"
var failures: Array[String] = []
var checks := 0
var captures := OS.get_environment("CD_RECAP_CAPTURES")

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

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("RECAP FAIL: ", message)

func settle(n: int = 4) -> void:
	for i in n: await process_frame

# --- Données au format du contrat (temp/recap-saison-contrat.md), chiffres de la maquette ---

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
		standings.append({"rank":i + 1, "club":clubs[i], "played":26, "won":s[0], "drawn":s[1], "lost":s[2], "pf":500 + s[3] / 2, "pa":500 - s[3] / 2, "diff":s[3], "bonus":s[4], "points":s[5],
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
	liste[2].merge({"notes":[6.4, 7.8, 7.1, 5.9, 8.2, 7.0, 6.8, 7.4], "contractEnd":3})
	# Notre XV de la saison : le numéro 14 n'a aucun joueur éligible (maillot vide).
	var notre_xv: Array = []
	for x: Array in xv_l:
		if x[0] == 14: continue
		var ids_nous := {8:"north", 10:"pendleton", 11:"redfern", 12:"bowker"}
		notre_xv.append(joueur(str(ids_nous.get(x[0], "n%d" % x[0])), x[2], x[1], 26, {"numero":x[0], "matchs":x[4], "moyenne":x[5], "noteMatch":x[5], "essais":3, "points":15, "minutes":1500, "hommeDuMatch":1}))
	var disponibles: Array = []
	for i in 30: disponibles.append({"date":"2026-%02d-%02d" % [9 + i / 8, 1 + i % 8 * 3], "n":[31, 28, 25, 22, 27, 30][i % 6]})
	var decisions := {"choix":"", "blocage":"", "staffDepart":false, "delegue":true}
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
		"standings":standings, "xv":{"players":xv_j, "mine":4}, "bilanCourrier":true,
		"clubXv":{"players":notre_xv, "mini":5, "bilan":{"moyenne":7.2, "age":26.0, "essais":42, "points":210, "hommeDuMatch":14, "jeunes":0, "championnat":4}},
		"availability":{"seuil":23, "weeks":disponibles},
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
		"contracts":[liste[7].merged(decisions), liste[8].merged(decisions), liste[4].merged(decisions), joueur("zero", "Ewan ZEROMATCH", "Ailier", 22, {"matchs":0, "moyenne":null, "essais":0, "points":0, "minutes":0, "hommeDuMatch":0, "ratingStart":50, "rating":52}).merged(decisions)], "trophies":["Champion de Division d’accession anglaise"],
		"soiree":{"cap":{"annee":2029, "court":"S’installer en Division d’accession anglaise", "restantes":2, "tenu":false},
			"attend":[{"genre":"record", "texte":"Maximilien Vandenberghe tient encore le record avec 1 240 points. Il manque 118 points à Barnabé Lacassagne."},
				{"genre":"succes", "texte":"Tu as fait plus de la moitié du chemin vers « Un capitaine, trois saisons » (2 / 3 saisons avec le même capitaine)."},
				{"genre":"jeune", "texte":"La suite peut s’écrire avec Barnabé Lacassagne, 19 ans, +4 cette saison."}],
			"revelation":liste[5], "departs":[joueur("cazalis", "Yvan Cazalis", "Talonneur", 36, {"matchs":18, "moyenne":7.1, "raison":"retraite"}),
				joueur("rouvier", "Mathieu Rouvier", "Pilier gauche", 31, {"matchs":15, "moyenne":6.6, "raison":"contrat"}),
				joueur("vasseur", "Paul Vasseur", "Ailier", 24, {"matchs":9, "moyenne":6.2, "raison":"transfert", "vers":"Alder Fen XV"}),
				joueur("denis", "Hugo Denis", "Centre", 29, {"matchs":4, "moyenne":null, "raison":"contrat"})],
			"arrivees":[joueur("vidalenc", "Tom Vidalenc", "Demi d’ouverture", 25, {"matchs":22, "moyenne":7.4, "de":"Meadowbridge Rovers"}),
				joueur("ndour", "Ismaël Ndour", "Deuxième ligne", 24, {"matchs":20, "moyenne":7.0, "de":"Greycliff Ravens"})],
			"prochaine":{"label":"2027-2028", "effectif":38, "masse":8400000}},
		"grades":{"res":"A", "jou":"A", "rel":"B+", "fin":"B", "sup":"A", "con":"B+", "gen":"A-"},
		"mentions":{"res":"Excellent", "jou":"Excellent", "rel":"Bien", "fin":"Assez bien", "sup":"Excellent", "con":"Bien", "gen":"Très bien"},
		"quotes":{"res":"De la 11e place au titre.", "jou":"Quatre des nôtres dans le XV.", "rel":"Trop de blessures, belle relève.",
			"fin":"Bénéfice net, objectif manqué.", "sup":"Le stade a vibré.", "con":"Trois objectifs sur quatre, c’est bien.", "gen":"Une saison historique."}}

## Saison ratée : relégué, sans phases finales, sans joueur de la saison, sans XV de la saison, nom de club long.
func ratee() -> Dictionary:
	var r := reussie()
	var long := club(3, "Parme Émilie Athletic Rugby Football Club XV", "VMX", "#1f5e8c")
	r.club = long
	r.verdict = {"code":"relegated", "word":"RELÉGUÉ", "regularRank":13}
	r.highlight = {"label":"Journée 7", "reason":"Plus large victoire", "opponent":r.standings[13].club, "home":true, "neutral":false, "score":[41, 10], "won":true, "venue":""}
	r.record = {"played":26, "won":6, "drawn":1, "lost":19, "pf":402, "pa":688, "diff":-286, "points":31, "bonus":5, "tries":44,
		"home":{"won":5, "drawn":1, "lost":7}, "away":{"won":1, "drawn":0, "lost":12},
		"overall":{"played":28, "won":7, "drawn":1, "lost":20, "pf":430, "pa":720, "tries":47, "homeMatches":13}}
	var rangs := [7, 9, 10, 11, 12, 12, 13, 13, 12, 13, 13, 14, 14, 13, 13, 13, 12, 13, 13, 13, 14, 13, 13, 13, 13, 13]
	for i in 26:
		r.rounds[i].rank = rangs[i]
		r.rounds[i].result = "V" if i in [0, 3, 8, 16, 19, 24] else ("N" if i == 11 else "D")
		r.rounds[i].score = [24, 18] if r.rounds[i].result == "V" else ([12, 12] if r.rounds[i].result == "N" else [13, 30])
	r.rankBest = {"rank":7, "from":1, "to":1}
	r.rankWorst = {"rank":14, "round":12}
	r.winStreak = {"n":2, "from":1, "to":2}
	r.knockouts = []
	for s: Dictionary in r.standings:
		s.champion = false
		s.finalist = false
		s.mine = false
	var mien: Dictionary = r.standings[2]
	r.standings.remove_at(2)
	mien.club = long
	mien.mine = true
	mien.won = 6; mien.drawn = 1; mien.lost = 19; mien.diff = -286; mien.bonus = 5; mien.points = 31
	r.standings.insert(12, mien)
	for i in r.standings.size():
		r.standings[i].rank = i + 1
		r.standings[i].zone = {"kind":"relegation", "label":"Relégation"} if i >= 12 else ({"kind":"quarter", "label":"Quarts"} if i < 6 else null)
	var nombreux: Array = []
	for i in 22: nombreux.append(joueur("ctr%d" % i, "Prénom%d NOM%d" % [i, i], "Ailier", 20 + i % 12, {"matchs":i % 9, "moyenne":(6.0 + i * 0.1) if i % 5 != 0 else null, "choix":"", "blocage":"", "staffDepart":false, "delegue":false}))
	r.contracts = nombreux
	r.xv = null
	r.clubXv = null
	r.availability = null
	r.players.seasonPlayer = null
	r.trophies = []
	r.youth = {"launched":[], "progressions":[r.players.list[9], r.players.list[7], r.players.list[8]]}
	r.injuries = {"count":29, "weeks":97, "longest":joueur("north", "Linden NORTH", "Troisième ligne centre", 29, {"weeks":14}), "mostHit":[]}
	r.finances = {"cashStart":450000, "cashEnd":-120000, "result":-570000, "revenue":2100000, "charges":2670000, "wages":1650000,
		"cashHistory":[{"week":1, "cash":450000}, {"week":10, "cash":220000}, {"week":20, "cash":40000}, {"week":30, "cash":-120000}],
		"cashTarget":0, "targetMet":false, "attendance":{"average":1640, "capacity":4200, "fill":0.39, "homeMatches":13}}
	r.board = {"objectives":[{"type":"rank", "label":"Rang", "target":10, "achieved":13, "status":"missed"}, {"type":"cash", "label":"Trésorerie", "target":0, "achieved":-120000, "status":"missed"}],
		"met":0, "total":2, "trustStart":61, "trustEnd":38}
	r.fans = {"mood":34, "moraleStart":66, "moraleEnd":41}
	r.grades = {"res":"D", "jou":"C", "rel":"B", "fin":"C", "sup":"C-", "con":"D", "gen":"C-"}
	r.mentions = {"res":"Insuffisant", "jou":"Moyen", "rel":"Assez bien", "fin":"Moyen", "sup":"Fragile", "con":"Insuffisant", "gen":"Fragile"}
	r.quotes = {"res":"Une saison à oublier.", "jou":"Personne dans le XV.", "rel":"Un jeune a percé.", "fin":"Les comptes plongent.", "sup":"Le stade s’est vidé.", "con":"La confiance est rompue.", "gen":"Tout est à reconstruire."}
	return r

func modele(recap: Variant, medecin: String = "Médecin") -> Dictionary:
	return {"meta":{"hasCareer":true, "phase":"ended", "season":2026, "canAdvanceSeason":true}, "live":null,
		"club":{"id":3, "name":"Alder Fen XV", "color":"#71322f"}, "seasonRecap":recap,
		"staff":{"teams":[{"id":3, "members":[{"id":"st-medecin", "name":"Dr Marlowe", "role":"medical", "roleLabel":medecin},
			{"id":"st-recruteur", "name":"Ewan Castell", "role":"recruiter", "roleLabel":"Recruteur"}]}]}}

# --- Contrôles de mise en page ---

func labels(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree())

func textes_coupes(vue: Control, toile: Rect2) -> Array:
	var fautes: Array = []
	for l: Label in labels(vue):
		if l.text.strip_edges().is_empty(): continue
		var f := l.get_theme_font("font")
		var t := l.get_theme_font_size("font_size")
		var r := l.get_global_rect()
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > r.size.x + 1.5: fautes.append("trop large : " + l.text)
		elif l.autowrap_mode != TextServer.AUTOWRAP_OFF and l.get_line_count() > l.get_visible_line_count(): fautes.append("lignes cachées : " + l.text)
		if not toile.grow(1.5).encloses(r): fautes.append("hors écran : " + l.text + " " + str(r))
	# Carte de signature (visage, nom, citation) : la citation reste dans sa carte, même en petite fenêtre.
	for carte: Node in vue.find_children("RecapSignature_*", "Control", true, false):
		if not (carte as Control).is_visible_in_tree(): continue
		var cadre := (carte as Control).get_global_rect().grow(1.5)
		for l: Label in labels(carte):
			var haut_texte := l.get_line_count() * l.get_line_height()
			if not cadre.encloses(Rect2(l.get_global_rect().position, Vector2(1.0, haut_texte))): fautes.append("sort de sa carte : " + l.text)
	return fautes

## Plus petite police visible (px réels) : jamais sous 13 px à 1080p.
func police_mini(vue: Control) -> Array:
	var fautes: Array = []
	for l: Label in labels(vue):
		if l.text.strip_edges().is_empty(): continue
		var t := l.get_theme_font_size("font_size")
		# 13 px à 1080p, à l’échelle de l’écran (17 px en 2560 × 1440, comme la sonde du vrai jeu).
		if t < 13 or t * 1080.0 / maxf(1.0, float(root.size.y)) < 12.99: fautes.append("%dpx : %s" % [t, l.text])
	return fautes

## Libellés visibles contenant un entier écrit avec « .0 » (« 40.0 », « 84.0 ») ; les décimales voulues s'écrivent avec une virgule.
func entiers_decimaux(vue: Control) -> Array:
	var re := RegEx.create_from_string(r"\d\.0(?!\d)")
	var fautes: Array = []
	for l: Label in labels(vue):
		if re.search(l.text) != null: fautes.append(l.text)
	return fautes

func pluriels_faux(vue: Control) -> Array:
	var re := RegEx.create_from_string(r"(^|[^0-9,.])1 (matchs|semaines|blessures|essais|points|joueurs|jeunes|victoires|défaites|nuls)")
	var fautes: Array = []
	for l: Label in labels(vue):
		if re.search(l.text) != null: fautes.append(l.text)
	# Pluriel en minuscule collé à un mot en capitales (« VICTOIREs ») : jamais.
	var casse := RegEx.create_from_string(r"[A-ZÀ-Ý]{3,}s\b")
	for l: Label in labels(vue):
		if casse.search(l.text) != null: fautes.append(l.text)
	return fautes

## Sigles d'écussons recolorés plus larges que le rond (bords touchés) : jamais.
func sigles_debordent(vue: Control) -> Array:
	var fautes: Array = []
	for l: Label in labels(vue):
		var parent := l.get_parent() as Control
		if parent == null or parent.name != "ClubCrestRecolored": continue
		var larg := Outils.largeur_sigle(l)
		if larg > parent.size.x * 0.45: fautes.append("%s : sigle %.0f px dans un écusson de %.0f px" % [l.text, larg, parent.size.x])
	return fautes

## Contraste (rapport WCAG) entre deux couleurs.
func contraste(a: Color, b: Color) -> float:
	var la := 0.2126 * a.srgb_to_linear().r + 0.7152 * a.srgb_to_linear().g + 0.0722 * a.srgb_to_linear().b
	var lb := 0.2126 * b.srgb_to_linear().r + 0.7152 * b.srgb_to_linear().g + 0.0722 * b.srgb_to_linear().b
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

## Lettres de la grille des notes (petite fenêtre) dont l'encre se confond avec le disque : contraste sous 3.
func lettres_illisibles(fenetre: Node) -> Array:
	var fautes: Array = []
	var vues := 0
	for l: Label in labels(fenetre):
		if not (l.text.left(1) in ["A", "B", "C", "D"]) or l.text.length() > 1 and not (l.text.substr(1) in ["+", "-"]): continue
		var disque: Node = l.get_parent()
		while disque != null and not (disque is Panel): disque = disque.get_parent()
		if disque == null: continue
		var sb := (disque as Panel).get_theme_stylebox("panel")
		if not (sb is StyleBoxFlat) or (sb as StyleBoxFlat).bg_color.a < 0.5: continue
		vues += 1
		var c := contraste(l.get_theme_color("font_color"), (sb as StyleBoxFlat).bg_color)
		if c < 3.0: fautes.append("%s %.1f" % [l.text, c])
	if vues == 0: fautes.append("aucune lettre vue")
	return fautes

## Textes coupés par une ellipse : jamais dans le récap (prénom court, poste abrégé, taille commune à la place).
func ellipses(vue: Control) -> Array:
	return labels(vue).filter(func(l: Label) -> bool: return l.text.strip_edges().ends_with("…") or l.text.ends_with("...")).map(func(l: Label) -> String: return l.text)

## Nombre de matchs d'un joueur sans son périmètre (« champ. » ou « toutes compét. ») : jamais. Contextes joueur : cartes du
## XV, joueur de la saison, lignes du mur, jeunes, progressions, contrats, listes et petite fenêtre du joueur.
const CONTEXTES_JOUEUR := ["RecapXv_", "RecapJoueur", "RecapJeune", "RecapProgress", "RecapContrat", "RecapListe_", "RecapFenetre_Joueur", "RecapBlesse"]
func matchs_sans_perimetre(vue: Control) -> Array:
	var re := RegEx.create_from_string(r"(?i)(\d+\s*(m\.|matchs?)(?![a-z])|^m\.?$|^matchs?$)")
	var fautes: Array = []
	for l: Label in labels(vue):
		var n: Node = l
		var joueur := false
		while n != null and n != vue:
			for c: String in CONTEXTES_JOUEUR:
				if str(n.name).begins_with(c): joueur = true
			n = n.get_parent()
		if not joueur or re.search(l.text.strip_edges()) == null: continue
		var bas := l.text.to_lower()
		if not ("champ." in bas or "toutes compét." in bas): fautes.append(l.text)
	return fautes

## Pastilles pleines (forme de bouton) qui ne se cliquent pas : jamais (règle de Léo : sans destination, apparence neutre).
func pastilles_inertes(vue: Control) -> Array:
	var k: float = vue.o.k
	var fautes: Array = []
	for pnl: Panel in vue.find_children("*", "Panel", true, false):
		if not pnl.is_visible_in_tree(): continue
		var st := pnl.get_theme_stylebox("panel") as StyleBoxFlat
		if st == null or not st.draw_center or st.bg_color.a <= 0.02: continue
		if pnl.size.y < 30.0 * k or pnl.size.x < pnl.size.y * 1.3 or st.corner_radius_top_left < pnl.size.y * 0.5 - 1.0: continue
		var n: Node = pnl.get_parent()
		var cliquable := false
		while n != null and n != vue:
			if n is BaseButton: cliquable = true
			n = n.get_parent()
		if not cliquable:
			var txt := ""
			for l: Label in labels(pnl.get_parent()):
				if pnl.get_global_rect().grow(2).encloses(l.get_global_rect()): txt += l.text + " "
			fautes.append(txt.strip_edges() if not txt.is_empty() else str(pnl.get_path()))
	return fautes

func idx_res_page(vue: Control) -> int:
	return vue.etapes.map(func(e: Dictionary) -> String: return e.cle).find("res")

func aplats_dores(vue: Control) -> int:
	var n := 0
	for c: Control in vue.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree(): continue
		var st: StyleBox = null
		if c is Button: st = c.get_theme_stylebox("normal")
		elif c is Panel or c is PanelContainer: st = c.get_theme_stylebox("panel")
		if st is StyleBoxFlat and (st as StyleBoxFlat).draw_center and (st as StyleBoxFlat).bg_color.is_equal_approx(Charte.DORE): n += 1
	return n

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

## Rejoue la traduction de main.gd (A -> Entrée) devant la FakeApp.
class RelaisManette extends Node:
	func _input(event: InputEvent) -> void:
		if load("res://ui/manette_valider.gd").traduire(event): get_viewport().set_input_as_handled()

func bouton_manette(index: int) -> void:
	for appui in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = index
		e.pressed = appui
		Input.parse_input_event(e)
		await process_frame
	await settle(3)

## Soirée : Entrée (clavier) et A (manette) = « Continuer », un appui = une seule page, rien pendant une attente.
func soiree_valider(app: FakeApp, vue: Control) -> void:
	var relais := RelaisManette.new()
	root.add_child(relais)
	vue.aller(0)
	await settle(3)
	check(vue.cle_page() == "soiree", "Soirée valider : départ sur la Soirée")
	await touche(KEY_ENTER)
	check(vue.page == 1, "Soirée : Entrée = Continuer, une seule page (page %d)" % vue.page)
	vue.aller(0)
	await settle(3)
	await bouton_manette(JOY_BUTTON_A)
	check(vue.page == 1, "Soirée : A de la manette = Continuer, une seule page (page %d)" % vue.page)
	vue.aller(0)
	await settle(3)
	app.waiting = true
	await touche(KEY_ENTER)
	await bouton_manette(JOY_BUTTON_A)
	check(vue.page == 0, "Soirée : ni Entrée ni A pendant une attente du moteur (page %d)" % vue.page)
	app.waiting = false
	relais.queue_free()

func touche(code: Key) -> void:
	for appui in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = appui
		Input.parse_input_event(e)
		await process_frame
	await settle(2)

func cliquer(b: BaseButton) -> void:
	b.pressed.emit()
	await settle(2)

# --- Déroulé ---

func run() -> void:
	if not captures.is_empty(): DirAccess.make_dir_recursive_absolute(captures)
	var app := FakeApp.new()
	app.name = "FakeApp"
	app.theme = load("res://theme.gd").make()   # police du jeu : les sigles d'écussons se mesurent comme dans le vrai jeu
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
	for variante: String in ["reussie", "ratee"]:
		await parcours(app, director, variante)
	await recit_scenario(app, director)
	# Accords et entiers : « 1 match », « 2 matchs », légendes au singulier, flottants entiers redevenus entiers.
	check(Outils.accord(1, "match") == "1 match" and Outils.accord(0, "match") == "0 match" and Outils.accord(14.0, "match") == "14 matchs", "accord : 1 match, 14 matchs")
	check(Outils.milliers(3850) == "3 850" and Outils.milliers(-1200.0) == "−1 200" and Outils.milliers(null) == "—" and Outils.milliers("x") == "—", "milliers : nombre espacé, null sans erreur")
	check(Outils.legende(1, "BLESSURES") == "BLESSURE" and Outils.legende("1", "Hommes du match") == "Homme du match" and Outils.legende(3, "ESSAIS") == "ESSAIS", "légende au singulier pour 1")
	var norm: Variant = Outils.entiers({"a":24.0, "b":[7.0, 7.5], "c":{"d":-3.0}, "e":"x"})
	check(typeof(norm.a) == TYPE_INT and typeof(norm.b[0]) == TYPE_INT and typeof(norm.b[1]) == TYPE_FLOAT and typeof(norm.c.d) == TYPE_INT, "entiers : 24.0 redevient 24, 7.5 reste décimal")
	# Vieux moteur sans récap : la confirmation s'ouvre directement, comme avant.
	app.model = modele(null)
	app.confirms.clear()
	MainNavigation.primary_action(app)
	await settle()
	check(not director.recap_ouvert() and app.confirms.size() == 1 and app.confirms[0].text == TEXTE_CONFIRMATION, "sans seasonRecap : confirmation directe")
	await synthetique(app, director)
	app.free()
	director.free()
	print("RECAP_SAISON_CHECKS ", JSON.stringify({"checks":checks, "failures":failures}))
	quit(0 if failures.is_empty() else 1)

## Récits produits par le VRAI moteur (scripts/generer-recit-godot.cjs → tests/fixtures/godot-recit-cas.json) posés sur la
## saison réussie : clubs, journées, finale et verdict viennent du fichier, `recit` est la sortie de recit-saison.cjs.
func recit_cas(nom: String) -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string((get_script() as Script).resource_path.get_base_dir().path_join("fixtures/godot-recit-cas.json")))
	var cas: Dictionary = data[nom]
	var r := reussie()
	var clubs: Array = []
	for i in (cas.clubs as Array).size(): clubs.append(club(i + 1, cas.clubs[i][0], cas.clubs[i][1], cas.clubs[i][2]))
	var longs: bool = not nom.begins_with("reussie")
	for i in 14:
		r.standings[i].club = clubs[i]
		if longs and r.standings[i].zone is Dictionary:
			if r.standings[i].zone.kind == "semi": r.standings[i].zone = {"kind":"semi", "label":"Demi-finale directe"}
			elif r.standings[i].zone.kind == "relegation": r.standings[i].zone = {"kind":"relegation", "label":"Barrage d’accession"}
	r.club = clubs[2]
	var rounds: Array = []
	for i in (cas.rounds as Array).size():
		var x: Array = cas.rounds[i]
		rounds.append({"round":i + 1, "opponent":clubs[int(x[0])], "home":x[3], "score":x[4], "result":x[1], "rank":int(x[2])})
	r.rounds = rounds
	var h: Variant = cas.highlight
	if h is Dictionary: r.highlight = {"label":h.label, "reason":h.reason, "opponent":clubs[int(h.club)], "score":h.score, "won":h.won}
	else: r.highlight = null
	r.verdict = cas.verdict
	r["recit"] = cas.recit
	return r

## Récit réduit au verdict (aucun fait marquant) : état « vide », écrit à la main car le moteur donne toujours un début dès qu'il y a des matchs.
func recit_vide() -> Dictionary:
	var r := reussie()
	r["recit"] = {"titre":"2026-2027", "club":r.club.name, "parties":[{"cle":"verdict", "texte":"Champion.",
		"ref":{"code":"champion", "mot":"CHAMPION", "rang":3, "sur":14, "victoires":17, "nuls":1, "defaites":8}}]}
	return r

## Pastilles et tuiles du Récit : aucune ne recouvre une autre, toutes dans le panneau noir (rien « sous » les tuiles).
func recit_recouvrements(vue: Control) -> Array:
	var blocs: Array = []
	for c: Control in vue.find_children("RecapRecit*", "Button", true, false):
		if c.is_visible_in_tree() and (c.name.begins_with("RecapRecit_") or c.name.begins_with("RecapRecitChiffre_")): blocs.append(c)
	var panneau: Control = vue.find_child("RecapRecitPanneau", true, false)
	var fautes: Array = []
	for i in blocs.size():
		var a: Rect2 = (blocs[i] as Control).get_global_rect()
		if panneau != null and not panneau.get_global_rect().grow(1.0).encloses(a): fautes.append("%s hors du panneau" % blocs[i].name)
		for j in range(i + 1, blocs.size()):
			if a.grow(-1.0).intersects((blocs[j] as Control).get_global_rect().grow(-1.0)): fautes.append("%s sur %s" % [blocs[i].name, blocs[j].name])
	return fautes

## Étape « Récit » (page 2) : huit étapes quand le moteur écrit un récit, sept sans (ancienne sauvegarde) ; trois états (vide,
## normal, plein) aux trois tailles : aucun texte coupé, un seul aplat doré, chaque pastille ouvre sa petite fenêtre.
func recit_scenario(app: FakeApp, director: Node) -> void:
	app.model = modele(JSON.parse_string(JSON.stringify(reussie())))
	app.confirms.clear()
	app.commands.clear()
	await taille(app, Vector2i(2560, 1440))
	MainNavigation.primary_action(app)
	await settle()
	var vue: Control = director.view
	check(director.recap_ouvert() and vue != null, "récit : le récap s'ouvre sans récit")
	if vue == null: return
	check(vue.etapes.size() == 7 and not vue.etapes.map(func(e: Dictionary) -> String: return e.cle).has("rec"), "récit : sans recap.recit, sept étapes et pas de Récit (%d)" % vue.etapes.size())
	for etat: String in ["reussie_normal", "reussie_plein", "vide", "quatre_longs", "serie", "depart"]:
		var r := recit_vide() if etat == "vide" else recit_cas(etat)
		app.model = modele(JSON.parse_string(JSON.stringify(r)))
		vue.update_frame(app.model)
		await settle(3)
		check(vue.etapes.size() == 8 and str(vue.etapes[1].cle) == "rec" and str(vue.etapes[1].libelle) == "Récit", "récit %s : huit étapes, Récit juste après la Soirée" % etat)
		vue.aller(0)
		await settle(3)
		vue.suivant()
		await settle(3)
		check(vue.cle_page() == "rec" and vue.page == 1, "récit %s : Suivant depuis la Soirée mène au Récit" % etat)
		for res: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]:
			await taille(app, res)
			vue.aller(1)
			await settle(3)
			var toile: Control = vue.find_child("RecapToile", true, false)
			var fautes := textes_coupes(vue, toile.get_global_rect()) + police_mini(vue) + ellipses(vue) + entiers_decimaux(vue) + pastilles_inertes(vue)
			check(fautes.is_empty(), "récit %s %s : aucun texte coupé, police ≥ 13 px, pastilles cliquables %s" % [etat, res, str(fautes.slice(0, 4))])
			check(aplats_dores(vue) == 1, "récit %s %s : un seul aplat doré (%d)" % [etat, res, aplats_dores(vue)])
			var sig := sigles_debordent(vue)
			check(sig.is_empty(), "récit %s %s : sigles contenus dans les écussons %s" % [etat, res, str(sig.slice(0, 3))])
			var rec := recit_recouvrements(vue)
			check(rec.is_empty(), "récit %s %s : aucune pastille ni tuile n'en recouvre une autre, toutes dans le panneau %s" % [etat, res, str(rec.slice(0, 4))])
			await capturer("recit-%s-%dx%d" % [etat, res.x, res.y])
		await taille(app, Vector2i(1920, 1080))
		vue.aller(1)
		await settle(3)
		var zones := vue.find_children("RecapRecit_*", "Button", true, false)
		var attendu: int = (r.recit.parties as Array).size()
		check(zones.size() == attendu, "récit %s : %d pastilles de fait (%d)" % [etat, attendu, zones.size()])
		var chiffres := vue.find_children("RecapRecitChiffre_*", "Button", true, false)
		check(chiffres.size() >= 2, "récit %s : tuiles de chiffres (%d)" % [etat, chiffres.size()])
		for b: Button in zones + chiffres:
			var nom := b.name
			b.pressed.emit()
			await settle(3)
			check(vue.find_child("RecapFenetre_*", true, false) != null and vue.cle_page() == "rec", "récit %s : %s ouvre une petite fenêtre sans quitter le récap" % [etat, nom])
			if etat == "reussie_plein" and nom in ["RecapRecit_epreuve", "RecapRecit_tournant"]: await capturer("recit-clic-%s-1920x1080" % nom.substr(10))
			vue.fermer_fenetre()
			await settle(2)
		vue.aller(2)
		await settle(3)
		check(vue.cle_page() == "res", "récit %s : le Récit est suivi des Résultats" % etat)
	await taille(app, Vector2i(2560, 1440))
	director.recap_open = false
	director.sync()
	await settle()

## Saison sans données de supporters, de vestiaire ni de tribunes (champs présents mais nuls, comme le moteur les écrit
## quand l'humeur ou l'historique du vestiaire manque) et sans XV : aucune erreur, six écrans, jamais deux blocs l'un
## sur l'autre (la liste des contrats avait été dessinée par-dessus le conseil).
func synthetique(app: FakeApp, director: Node) -> void:
	var recap := reussie()
	recap.fans = {"mood":null, "moraleStart":null, "moraleEnd":null}
	recap.finances.attendance = {"average":null, "capacity":4200, "fill":null, "homeMatches":0}
	recap.xv = null
	recap.clubXv = null
	recap.availability = null
	app.model = modele(JSON.parse_string(JSON.stringify(recap)))
	app.confirms.clear()
	app.commands.clear()
	await taille(app, Vector2i(2560, 1440))
	MainNavigation.primary_action(app)
	await settle()
	var vue: Control = director.view
	check(director.recap_ouvert() and vue != null, "synthétique : le récap s'ouvre")
	if vue == null: return
	check(vue.etapes.size() == 6, "synthétique : 6 écrans, XV sauté sans XV de la saison (%d)" % vue.etapes.size())
	for res: Vector2i in [Vector2i(2560, 1440), Vector2i(1280, 720)]:
		await taille(app, res)
		for i in vue.etapes.size():
			vue.aller(i)
			await settle(3)
			var cle: String = vue.cle_page()
			var toile: Control = vue.find_child("RecapToile", true, false)
			check(toile.find_children("RecapPage_*", "Control", true, false).size() == 1, "synthétique %s écran %d : une seule page dessinée" % [res, i + 1])
			if cle == "soiree":
				soiree_controles(vue, toile, "synthétique %s" % res)
				await capturer("recap-synthetique-%d-%s-%dx%d" % [i + 1, cle, res.x, res.y])
				continue
			var fautes := textes_coupes(vue, toile.get_global_rect()) + police_mini(vue) + ellipses(vue)
			check(fautes.is_empty(), "synthétique %s écran %d : aucun texte coupé %s" % [res, i + 1, str(fautes.slice(0, 4))])
			check(aplats_dores(vue) == 1, "synthétique %s écran %d : un seul aplat doré" % [res, i + 1])
			if cle == "con":
				var contrats := vue.find_children("RecapContrat_*", "Control", true, false).filter(func(c: Control) -> bool: return c.is_visible_in_tree() and not c.name.begins_with("RecapContratNom"))
				var autres: Array = []
				for motif: String in ["RecapObjectif_*", "RecapGroupe_*", "RecapNote_sup", "RecapSignature_sup"]:
					autres.append_array(vue.find_children(motif, "Control", true, false).filter(func(c: Control) -> bool: return c.is_visible_in_tree()))
				check(not contrats.is_empty() and not autres.is_empty(), "synthétique %s : contrats et objectifs dessinés (%d, %d)" % [res, contrats.size(), autres.size()])
				var chevauche: Array = []
				for c: Control in contrats:
					for a: Control in autres:
						if c.get_global_rect().intersects(a.get_global_rect()): chevauche.append("%s sur %s" % [c.name, a.name])
				check(chevauche.is_empty(), "synthétique %s : la liste des contrats ne recouvre aucun autre bloc %s" % [res, str(chevauche.slice(0, 3))])
				var titres := labels(vue).filter(func(l: Label) -> bool: return l.text == "SUPPORTERS ET VESTIAIRE")
				for t: Label in titres:
					for c: Control in contrats: check(not t.get_global_rect().intersects(c.get_global_rect()), "synthétique %s : contrats et titre « supporters » séparés" % res)
				check(vue.find_child("RecapGroupe_Supporters", true, false) == null and vue.find_child("RecapGroupe_Vestiaire", true, false) == null, "synthétique %s : pas de barre sans chiffre" % res)
			await capturer("recap-synthetique-%d-%s-%dx%d" % [i + 1, cle, res.x, res.y])
	await soiree_valider(app, vue)
	await touche(KEY_ESCAPE)

## Soirée de fin de saison (page 1) : fenêtre entière dans l'écran, aucun texte coupé, texte affiché ≥ 11 px, un seul
## aplat doré (« Continuer »), une seule note par ligne de joueur, aucune bulle de survol.
func soiree_controles(vue: Control, soiree: Control, ou: String) -> void:
	var carte: Control = soiree.find_child("RecapPage_soiree", true, false)
	check(carte != null and Rect2(Vector2.ZERO, soiree.size).encloses(carte.get_global_rect()), ou + " soirée : fenêtre entière dans l'écran")
	var echelle: float = carte.scale.x if carte != null else 1.0
	var coupes: Array = []
	var petits: Array = []
	var bulles: Array = []
	for n: Node in soiree.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		var f: Font = l.get_theme_font("font")
		var t := l.get_theme_font_size("font_size")
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			if l.get_line_count() > l.get_visible_line_count() or l.get_line_count() > 3: coupes.append(l.text)
		elif f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > l.size.x + 1.5: coupes.append(l.text)
		# Initiales de repli d'un portrait sans photo (G.portrait, 12 px fixes, commun à tout le récap) : exemptées.
		if float(t) * echelle < 10.95 and not (l.text.length() <= 2 and not l.get_parent() is Container): petits.append("%s (%.1f px)" % [l.text, float(t) * echelle])
	for n: Node in soiree.find_children("*", "Control", true, false):
		if (n as Control).tooltip_text != "": bulles.append(n.name)
	check(coupes.is_empty(), ou + " soirée : aucun texte coupé " + str(coupes.slice(0, 4)))
	check(petits.is_empty(), ou + " soirée : texte affiché ≥ 11 px " + str(petits.slice(0, 4)))
	check(bulles.is_empty(), ou + " soirée : aucune bulle de survol " + str(bulles.slice(0, 4)))
	check(aplats_dores(vue) == 1, ou + " soirée : un seul aplat doré (%d)" % aplats_dores(vue))
	for nom: String in ["RecapSoireeMeilleur", "RecapSoireeRevelation"]:
		var c: Node = soiree.find_child(nom, true, false)
		if c != null: check(c.find_children("RecapSoireeNote", "", true, false).size() == 1, ou + " " + nom + " : une seule note")
	check(soiree.find_children("RecapSoireeNous", "", true, false).size() == 1, ou + " soirée : notre ligne repérée dans le classement")

func parcours(app: FakeApp, director: Node, variante: String) -> void:
	var recap := reussie() if variante == "reussie" else ratee()
	# Le vrai jeu transmet le model par JSON : tous les nombres y arrivent en flottants (24 devient 24.0).
	app.model = modele(JSON.parse_string(JSON.stringify(recap)), "Medico" if variante == "ratee" else "Médecin")
	app.confirms.clear()
	app.commands.clear()
	await taille(app, Vector2i(2560, 1440))
	# 1. « Continuer » à l'arrêt de fin de saison ouvre le récap (et pas la confirmation).
	MainNavigation.primary_action(app)
	await settle()
	check(director.recap_ouvert(), variante + " : Continuer ouvre le récap")
	check(app.confirms.is_empty(), variante + " : pas de confirmation avant le récap")
	check(director.active_meeting(), variante + " : la coque est bloquée (navigation, raccourcis)")
	check(not app.root_content.visible, variante + " : la coque est cachée")
	var vue: Control = director.view
	check(vue != null and vue.name == "ContextualRecapSaison", variante + " : vue du récap")
	if vue == null: return
	var nb := 7 if variante == "reussie" else 6
	check(vue.etapes.size() == nb, variante + " : %d écrans (XV sauté sans XV de la saison)" % nb)
	check(vue.find_child("RecapPrecedent", true, false) == null and vue.find_child("RecapSuivant", true, false) != null, variante + " : la soirée n'a que son « Continuer »")
	var verdict: Label = vue.find_child("RecapSoireeVerdict", true, false)
	check(verdict != null and verdict.text == recap.verdict.word.substr(0, 1) + recap.verdict.word.substr(1).to_lower(), variante + " : verdict de la soirée lu dans le moteur")
	# 2. Les écrans, aux deux tailles : textes entiers, un seul aplat doré, captures.
	for res: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await taille(app, res)
		for i in vue.etapes.size():
			vue.aller(i)
			await settle(3)
			var toile: Control = vue.find_child("RecapToile", true, false)
			if vue.cle_page() == "soiree":
				soiree_controles(vue, toile, "%s %s" % [variante, res])
				await capturer("recap-%s-1-soiree-%dx%d" % [variante, res.x, res.y])
				continue
			var fautes := textes_coupes(vue, toile.get_global_rect())
			check(fautes.is_empty(), "%s %s écran %d : aucun texte coupé %s" % [variante, res, i + 1, str(fautes.slice(0, 4))])
			check(aplats_dores(vue) == 1, "%s %s écran %d : un seul aplat doré (%d)" % [variante, res, i + 1, aplats_dores(vue)])
			var decimaux := entiers_decimaux(vue)
			check(decimaux.is_empty(), "%s %s écran %d : aucun entier écrit « .0 » %s" % [variante, res, i + 1, str(decimaux.slice(0, 6))])
			var petites := police_mini(vue)
			check(petites.is_empty(), "%s %s écran %d : aucune police sous 13 px %s" % [variante, res, i + 1, str(petites.slice(0, 4))])
			var pluriels := pluriels_faux(vue)
			check(pluriels.is_empty(), "%s %s écran %d : « 1 » reste au singulier %s" % [variante, res, i + 1, str(pluriels.slice(0, 4))])
			var elli := ellipses(vue)
			check(elli.is_empty(), "%s %s écran %d : aucun texte coupé par « … » %s" % [variante, res, i + 1, str(elli.slice(0, 4))])
			var sans_p := matchs_sans_perimetre(vue)
			check(sans_p.is_empty(), "%s %s écran %d : matchs d'un joueur toujours avec leur périmètre %s" % [variante, res, i + 1, str(sans_p.slice(0, 4))])
			var inertes := pastilles_inertes(vue)
			check(inertes.is_empty(), "%s %s écran %d : aucune pastille pleine sans clic %s" % [variante, res, i + 1, str(inertes.slice(0, 4))])
			var sig := sigles_debordent(vue)
			check(sig.is_empty(), "%s %s écran %d : sigles contenus dans les écussons %s" % [variante, res, i + 1, str(sig.slice(0, 3))])
			var suivant: Button = vue.find_child("RecapSuivant", true, false)
			check(Rect2(Vector2.ZERO, Vector2(res)).encloses(suivant.get_global_rect()), "%s %s écran %d : Suivant visible" % [variante, res, i + 1])
			await capturer("recap-%s-%d-%s-%dx%d" % [variante, i + 1, vue.cle_page(), res.x, res.y])
	# 2b. Écran XV : notre XV, maillot vide au numéro sans joueur, XV du championnat laissé au courrier.
	var idx_xv: int = vue.etapes.map(func(e: Dictionary) -> String: return e.cle).find("xv")
	if idx_xv >= 0:
		vue.aller(idx_xv)
		await settle(3)
		check(vue.find_children("RecapXv_*", "", true, false).size() == 14, "%s : 14 maillots occupés (%d)" % [variante, vue.find_children("RecapXv_*", "", true, false).size()])
		check(vue.find_child("RecapXvVide_14", true, false) != null and vue.find_child("RecapXv_14", true, false) == null, variante + " : numéro 14 sans joueur = maillot vide")
		check(labels(vue.find_child("RecapXvCompte", true, false)).any(func(l: Label) -> bool: return l.text == "14 / 15"), variante + " : compte « 14 / 15 »")
		check(vue.find_child("RecapXvChampionnat", true, false) == null, variante + " : pas de XV du championnat ici quand le courrier est parti")
	# 2c. Troisième passage : onglet nommé comme l'écran, adversaire en clair, périmètre des tribunes, un seul libellé par poste.
	if idx_xv >= 0: check(str(vue.etapes[idx_xv].libelle) == "XV de la saison", variante + " : onglet « XV de la saison » (un seul nom)")
	for res: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await taille(app, res)
		vue.aller(0)
		await settle(3)
		var idx_fin: int = vue.etapes.map(func(e: Dictionary) -> String: return e.cle).find("fin")
		vue.aller(idx_fin)
		await settle(3)
		var trib: Node = vue.find_child("RecapTribunes", true, false)
		var n_perim := labels(trib).filter(func(l: Label) -> bool: return l.text.to_lower() == "toutes compét.").size()
		check(n_perim >= 2, "%s %s : tribunes, périmètre « toutes compét. » sous la moyenne et les matchs à domicile (%d)" % [variante, res, n_perim])
	# Axe de trésorerie : au moins trois graduations, une seule unité.
	var Fin = load("res://ui/contextual/recap_saison_ecran_finances.gd")
	for plage: Array in [[3100000.0, 4400000.0], [-120000.0, 450000.0], [0.0, 900000.0], [3950000.0, 4050000.0], [300000.0, 612000.0], [2500000.0, 4200000.0]]:
		var pas: float = Fin._pas_graduations(plage[0], plage[1])
		var n_grad := int(floorf(plage[1] / pas) - ceilf(plage[0] / pas)) + 1
		check(n_grad >= 3, "%s : axe de trésorerie %s, au moins 3 graduations (%d, pas %s)" % [variante, str(plage), n_grad, str(pas)])
		var grand: bool = Fin._en_millions(plage[0], plage[1])
		var vus := {}
		for k in n_grad:
			var gv: float = (ceilf(plage[0] / pas) + k) * pas
			vus[Fin._graduation(gv, grand, pas)] = true
		check(vus.size() == n_grad, "%s : axe de trésorerie %s, graduations toutes différentes %s" % [variante, str(plage), str(vus.keys())])
	# 2d. Contrôles ciblés des défauts vus sur le vrai jeu, aux deux tailles.
	for res: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await taille(app, res)
		var kk: float = res.y / 1440.0
		# XV : une seule taille de police pour les quinze noms ; fenêtre d'un joueur, matchs avec leur périmètre.
		if idx_xv >= 0:
			vue.aller(idx_xv)
			await settle(3)
			var t_noms := {}
			for z: Node in vue.find_children("RecapXvNom_*", "", true, false):
				for l: Label in labels(z): t_noms[l.get_theme_font_size("font_size")] = true
			check(t_noms.size() == 1, "%s %s : XV, une seule taille pour les noms %s" % [variante, res, str(t_noms.keys())])
			await cliquer(vue.find_child("RecapXv_8", true, false))
			var lf: Array = labels(vue.find_child("RecapFenetre_Joueur", true, false)).map(func(l: Label) -> String: return l.text)
			check("M. TOUTES COMPÉT." in lf and "26" in lf, "%s %s : fenêtre du joueur du XV, matchs toutes compétitions %s" % [variante, res, str(lf)])
			await touche(KEY_ESCAPE)
		# Rôle du staff toujours en français (« Medico » des données → « Médecin »).
		var idx_rel2: int = vue.etapes.map(func(e: Dictionary) -> String: return e.cle).find("rel")
		vue.aller(idx_rel2)
		await settle(3)
		var sig_rel: Array = labels(vue.find_child("RecapSignature_rel", true, false)).map(func(l: Label) -> String: return l.text)
		check("Médecin" in sig_rel and not "Medico" in sig_rel, "%s %s : rôle du staff en français %s" % [variante, res, str(sig_rel)])
		# Relève sans jeune lancé : la moitié gauche est remplie (progresseurs ou infirmerie en grand), jamais vide.
		if recap.youth.launched.is_empty():
			var rempli := not vue.find_children("RecapProgresseur_*", "", true, false).is_empty() or vue.find_child("RecapReleveVide", true, false) != null
			check(rempli, "%s %s : relève sans jeune, moitié gauche remplie" % [variante, res])
		# Série : affichée seulement à partir de 3 victoires, au-dessus de la frise (jamais sur les écussons ni les numéros).
		vue.aller(idx_res_page(vue))
		await settle(3)
		var serie: Control = vue.find_child("RecapSerie", true, false)
		var nv := int(recap.winStreak.n) if recap.winStreak is Dictionary else 0
		check((serie != null) == (nv >= 3), "%s %s : série affichée seulement dès 3 victoires (%d)" % [variante, res, nv])
		if serie != null:
			var j1: Control = vue.find_child("RecapJournee_%d" % int(recap.winStreak.from), true, false)
			var j2: Control = vue.find_child("RecapJournee_%d" % int(recap.winStreak.to), true, false)
			var rs := serie.get_global_rect()
			check(rs.end.y <= j1.get_global_rect().position.y, "%s %s : série au-dessus de la frise" % [variante, res])
			check(rs.get_center().x >= j1.get_global_rect().position.x - rs.size.x and rs.get_center().x <= j2.get_global_rect().end.x + rs.size.x, "%s %s : série alignée sur ses journées" % [variante, res])
	# 2c. Écran 1, bandeau du bas : points et essais sur la même base (toutes compétitions), dite en toutes lettres.
	await taille(app, Vector2i(2560, 1440))
	vue.aller(0)
	await settle(3)
	# 3. Navigation : Suivant, pastilles, touches.
	vue.aller(0)
	await settle()
	await cliquer(vue.find_child("RecapSuivant", true, false))
	check(vue.page == 1, variante + " : Suivant avance")
	await touche(KEY_RIGHT)
	check(vue.page == 2, variante + " : → avance")
	await touche(KEY_LEFT)
	check(vue.page == 1, variante + " : ← recule")
	await cliquer(vue.find_child("RecapPrecedent", true, false))
	check(vue.page == 0, variante + " : Précédent recule jusqu'à la soirée")
	await cliquer(vue.find_child("RecapSuivant", true, false))
	check(vue.page == 1, variante + " : « Continuer » de la soirée mène à la page suivante")
	await cliquer(vue.find_child("RecapPoint_4", true, false))
	check(vue.page == 3, variante + " : pastille 4")
	await touche(KEY_SPACE)
	check(vue.page == 4, variante + " : Espace avance")
	# 4. Échap ne fait pas sortir.
	await touche(KEY_ESCAPE)
	check(director.recap_ouvert() and vue.page == 4, variante + " : Échap ne quitte pas la scène")
	# 5. Petite fenêtre au clic (classement, joueur), Échap la ferme, la scène reste.
	vue.aller(1)
	await settle()
	await cliquer(vue.find_child("RecapClassement_1", true, false))
	check(PetiteFenetre.ouverte(self) != null and vue.find_child("RecapFenetre_Club", true, false) != null, variante + " : clic sur une ligne = petite fenêtre du club")
	await capturer("recap-%s-fenetre-club-1920x1080" % variante)
	await touche(KEY_ESCAPE)
	await settle()
	check(PetiteFenetre.ouverte(self) == null and director.recap_ouvert() and vue.page == 1, variante + " : Échap ferme la petite fenêtre, la scène reste")
	await touche(KEY_RIGHT)
	var page_joueur: int = vue.etapes.map(func(e: Dictionary) -> String: return e.cle).find("jou")
	vue.aller(page_joueur)
	await settle()
	var ligne: Button = vue.find_child("RecapJoueur_redfern", true, false)
	check(ligne != null, variante + " : ligne du joueur cliquable")
	if ligne != null:
		await cliquer(ligne)
		var nom_scene: Array = labels(vue.find_child("RecapJoueurSaisonNom", true, false)).map(func(l: Label) -> String: return l.text)
		check("REDFERN" in nom_scene and vue.find_child("RecapFenetre_Joueur", true, false) == null, variante + " : clic sur une ligne = le joueur prend la scène, sans fenêtre " + str(nom_scene))
		if variante == "reussie": check(vue.find_children("RecapBarre_*", "", true, false).size() == 8, variante + " : une barre par match")
		var fautes_scene := textes_coupes(vue, vue.find_child("RecapToile", true, false).get_global_rect()) + police_mini(vue)
		check(fautes_scene.is_empty(), variante + " : scène du joueur propre " + str(fautes_scene.slice(0, 3)))
		await capturer("recap-%s-joueur-en-scene-1920x1080" % variante)
		await cliquer(vue.find_child("RecapJoueurSuiv", true, false))
		var nom_suivant: Array = labels(vue.find_child("RecapJoueurSaisonNom", true, false)).map(func(l: Label) -> String: return l.text)
		check(not "REDFERN" in nom_suivant, variante + " : › passe au voisin " + str(nom_suivant))
		if variante == "reussie":
			await cliquer(vue.find_child("RecapRetourSaison", true, false))
			var nom_retour: Array = labels(vue.find_child("RecapJoueurSaisonNom", true, false)).map(func(l: Label) -> String: return l.text)
			check("PENDLETON" in nom_retour, variante + " : « Joueur de la saison » revient " + str(nom_retour))
	await cliquer(vue.find_child("RecapNote_jou", true, false))
	check(vue.find_child("RecapFenetre_Note_jou", true, false) != null, variante + " : clic sur la note-lettre = petite fenêtre")
	await touche(KEY_ESCAPE)
	check(PetiteFenetre.ouverte(self) == null, variante + " : Échap referme la note")
	await cliquer(vue.find_child("RecapNote_jou", true, false))
	var illisibles := lettres_illisibles(vue.find_child("RecapFenetre_Note_jou", true, false))
	check(illisibles.is_empty(), variante + " : lettres non obtenues lisibles dans la fenêtre de note " + str(illisibles))
	await touche(KEY_ESCAPE)
	# 5b. Un clic sur un nom (ou une ligne) ouvre toujours la petite fenêtre du joueur : jamais la fiche plein écran, jamais d'erreur.
	var cibles: Array = []
	if variante == "reussie":
		cibles = [["jou", "RecapJoueurSaisonNom"], ["jou", "RecapJoueurSaisonPortrait"], ["xv", "RecapXvNom_8"], ["xv", "RecapXv_8"], ["con", "RecapContratNom_zero"], ["con", "RecapContrat_zero"]]
	else:
		cibles = [["jou", "RecapJoueurSaisonNom"], ["con", "RecapContratNom_ctr0"], ["con", "RecapContrat_ctr3"]]
	for res: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(app, res)
		for cible: Array in cibles:
			var idx: int = vue.etapes.map(func(e: Dictionary) -> String: return e.cle).find(cible[0])
			if idx < 0: continue
			vue.aller(idx)
			await settle(3)
			var bouton: BaseButton = vue.find_child(cible[1], true, false)
			check(bouton != null, "%s : %s existe" % [variante, cible[1]])
			if bouton == null: continue
			await cliquer(bouton)
			check(vue.find_child("RecapFenetre_Joueur", true, false) != null, "%s %s : %s ouvre la petite fenêtre du joueur" % [variante, res, cible[1]])
			check(vue.find_child("RecapFicheJoueur", true, false) == null, "%s %s : %s n'ouvre jamais la fiche plein écran" % [variante, res, cible[1]])
			var fautes_fenetre := textes_coupes(vue, vue.find_child("RecapToile", true, false).get_global_rect()) + police_mini(vue)
			check(fautes_fenetre.is_empty(), "%s %s : petite fenêtre propre %s" % [variante, res, str(fautes_fenetre.slice(0, 3))])
			if cible[1] in ["RecapContratNom_zero", "RecapContratNom_ctr0", "RecapJoueurSaisonNom"]: await capturer("recap-%s-fenetre-joueur-nom-%dx%d" % [variante, res.x, res.y])
			await touche(KEY_ESCAPE)
			check(director.recap_ouvert(), variante + " : la scène reste après la petite fenêtre")
	# 5c. Petite fenêtre d'une journée : sigle contenu dans le rond ; petite fenêtre d'un joueur stable : pas de « note 0 ».
	await taille(app, Vector2i(1920, 1080))
	var idx_res: int = vue.etapes.map(func(e: Dictionary) -> String: return e.cle).find("res")
	vue.aller(idx_res)
	await settle(3)
	var jr: BaseButton = vue.find_child("RecapJournee_1", true, false)
	check(jr != null, variante + " : journée 1 cliquable")
	if jr != null:
		await cliquer(jr)
		await settle(3)
		var sj := sigles_debordent(vue)
		check(vue.find_child("RecapFenetre_Match", true, false) != null and sj.is_empty(), variante + " : sigles de la fenêtre d'une journée contenus " + str(sj))
		if variante == "ratee": await capturer("recap-ratee-fenetre-journee-1920x1080")
		await touche(KEY_ESCAPE)
	var stable := joueur("stable", "Alan STABLE", "Ailier", 24, {"matchs":12, "moyenne":6.8, "ratingStart":76, "rating":76})
	Fenetres.joueur(vue, stable)
	await settle(3)
	var re_note := RegEx.create_from_string(r"(?i)note\s*[+−-]?0(?!\d)")
	var notes_zero: Array = labels(vue).filter(func(l: Label) -> bool: return re_note.search(l.text) != null).map(func(l: Label) -> String: return l.text)
	var a_stable := labels(vue).any(func(l: Label) -> bool: return l.text.to_lower().contains("stable"))
	check(notes_zero.is_empty() and a_stable, variante + " : joueur sans progression = « stable », jamais « note 0 » " + str(notes_zero))
	await touche(KEY_ESCAPE)
	# 5d. Relève : « La plus longue » toujours là, au plus 6 progressions + « +N » (liste complète), jamais de bande vide.
	for res: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await taille(app, res)
		var idx_rel: int = vue.etapes.map(func(e: Dictionary) -> String: return e.cle).find("rel")
		vue.aller(idx_rel)
		await settle(3)
		var nb_prog := vue.find_children("RecapProgression_*", "", true, false).size()
		var nb_total: int = recap.youth.progressions.size()
		check(nb_prog == mini(6, nb_total), "%s %s : %d progressions visibles sur %d (6 au plus)" % [variante, res, nb_prog, nb_total])
		check((vue.find_child("RecapProgressionsPlus", true, false) != null) == (nb_total > 6), variante + " : « +N » présent seulement au-delà de 6 progressions")
		check(vue.find_child("RecapBlessureLongue", true, false) != null, "%s %s : « la plus longue » toujours affichée" % [variante, res])
		if not recap.injuries.mostHit.is_empty():
			check(vue.find_child("RecapBlessePlus_" + str(recap.injuries.mostHit[0].id), true, false) != null, "%s %s : joueurs les plus touchés affichés" % [variante, res])
		var toile_rel: Rect2 = (vue.find_child("RecapToile", true, false) as Control).get_global_rect()
		var bas_max := 0.0
		var bas_vue := 0.0
		for c: Control in vue.find_children("Recap*", "Control", true, false):
			if not c.is_visible_in_tree() or c.name.begins_with("RecapPoint") or c.name in ["RecapToile", "RecapPrecedent", "RecapSuivant"]: continue
			var rc := c.get_global_rect()
			if rc.position.x > toile_rel.position.x + toile_rel.size.x * 0.4 and rc.position.y > toile_rel.position.y + toile_rel.size.y * 0.2 and rc.end.y < toile_rel.end.y: bas_max = maxf(bas_max, rc.end.y)
		var pied := (vue.find_child("RecapSuivant", true, false) as Control).get_global_rect().position.y
		bas_vue = pied - bas_max
		check(pied - bas_max >= 30.0 * toile_rel.size.y / 1440.0, "%s %s : la dernière carte de la relève ne touche pas le pied (%.0f px)" % [variante, res, pied - bas_max])
		check(bas_vue <= (pied - toile_rel.position.y) * 0.15, "%s %s : pas de bande vide en bas de la relève (%.0f px sur %.0f)" % [variante, res, bas_vue, toile_rel.size.y])
		var fr := textes_coupes(vue, toile_rel) + police_mini(vue)
		check(fr.is_empty(), "%s %s : relève propre %s" % [variante, res, str(fr.slice(0, 3))])
		if nb_total > 6 and res.x == 1920:
			await cliquer(vue.find_child("RecapProgressionsPlus", true, false))
			check(vue.find_child("RecapFenetre_Progressions", true, false) != null and vue.find_children("RecapListe_*", "", true, false).size() == nb_total, variante + " : « +N » ouvre les %d progressions" % nb_total)
			await touche(KEY_ESCAPE)
	# Contrats nombreux : « +N » ouvre la liste complète.
	if variante == "ratee":
		await taille(app, Vector2i(1920, 1080))
		vue.aller(vue.etapes.map(func(e: Dictionary) -> String: return e.cle).find("con"))
		await settle(3)
		var plus: BaseButton = vue.find_child("RecapContratsPlus", true, false)
		check(plus != null, "ratee : « +N autres » présent pour 22 contrats")
		if plus != null:
			await cliquer(plus)
			await settle(3)
			check(vue.find_child("RecapContrat_ctr0", true, false) == null and not vue.find_children("RecapContrat_ctr*", "", true, false).is_empty(), "ratee : « +N autres » passe aux contrats suivants")
		await cliquer(vue.find_child("RecapContratsListe", true, false))
		check(vue.find_child("RecapFenetre_Contrats", true, false) != null, "ratee : le compte ouvre la liste des contrats")
		check(vue.find_children("RecapListe_*", "", true, false).size() == 22, "ratee : les 22 joueurs sont dans la liste (%d)" % vue.find_children("RecapListe_*", "", true, false).size())
		var fl := textes_coupes(vue, vue.find_child("RecapToile", true, false).get_global_rect()) + police_mini(vue)
		check(fl.is_empty(), "ratee : liste des contrats propre " + str(fl.slice(0, 3)))
		await capturer("recap-ratee-liste-contrats-1920x1080")
		await touche(KEY_ESCAPE)
	else:
		# Un clic choisit et transmet la décision, sans bouton Confirmer.
		vue.aller(vue.etapes.map(func(e: Dictionary) -> String: return e.cle).find("con"))
		await settle(3)
		app.commands.clear()
		await cliquer(vue.find_child("RecapChoix_zero_prolonger", true, false))
		await settle(3)
		check(app.commands.size() == 1 and app.commands[0].command == "recap_contract" and app.commands[0].payload == {"playerId":"zero", "choice":"prolonger"}, "reussie : « Prolonger » part en un clic %s" % str(app.commands))
		app.commands.clear()
	await taille(app, Vector2i(2560, 1440))
	# 6. « Nouvelle saison » se maintient (choix 54 de Léo, 07/12/2026 ; remplace l'ancienne étape « clic puis boîte
	#    Confirmer ») : un clic ou un appui court sur Espace ne fait rien, aucune boîte ; maintenu, next_season part une fois.
	vue.aller(vue.etapes.size() - 1)
	await settle()
	var dernier: Button = vue.find_child("RecapSuivant", true, false)
	var libelles := labels(dernier).map(func(l: Label) -> String: return l.text)
	check("Nouvelle saison" in libelles, variante + " : dernier bouton « Nouvelle saison »")
	check(vue.find_child("RecapAnneauMaintien", true, false) != null, variante + " : anneau or du maintien")
	await cliquer(dernier)
	await touche(KEY_SPACE)
	dernier.button_down.emit()
	await create_timer(0.3).timeout
	dernier.button_up.emit()
	await create_timer(0.5).timeout
	check(app.commands.is_empty() and app.confirms.is_empty() and director.recap_ouvert(), variante + " : clic, Espace court ou appui de 0,3 s ne passent pas la saison (%d)" % app.commands.size())
	app.waiting = true
	dernier.button_down.emit()
	await create_timer(1.3).timeout
	dernier.button_up.emit()
	app.waiting = false
	await settle()
	check(app.commands.is_empty(), variante + " : rien pendant une réponse du moteur")
	if variante == "ratee":
		# Commande refusée : le récap reste et le bouton se remaintient.
		dernier.button_down.emit()
		await create_timer(1.3).timeout
		dernier.button_up.emit()
		check(app.commands.size() == 1, variante + " : premier maintien envoyé")
		director.sync("next_season", false)
		await settle()
		check(director.recap_ouvert() and not director.passage_en_cours(), variante + " : refus du moteur, récap gardé")
		app.commands.clear()
		vue = director.view
		dernier = vue.find_child("RecapSuivant", true, false)
	dernier.button_down.emit()
	await create_timer(0.6).timeout
	check(app.commands.is_empty(), variante + " : rien avant la fin du maintien")
	await capturer("recap-%s-maintien-2560x1440" % variante)
	await create_timer(0.7).timeout
	dernier.button_down.emit()
	await create_timer(1.3).timeout
	dernier.button_up.emit()
	director.nouvelle_saison()
	check(app.commands.size() == 1 and app.commands[0] == {"command":"next_season", "payload":{"confirmed":true}}, variante + " : maintenu, next_season confirmée envoyée une seule fois (%d)" % app.commands.size())
	check(app.confirms.is_empty(), variante + " : aucune boîte « Confirmer »")
	# 7. Réponse du moteur : l'écran de passage « Saison 2027-2028 » remplace le récap.
	apres(app, variante)
	director.sync("next_season", true)
	await settle()
	check(director.kind == "passage" and director.active_meeting() and not director.recap_ouvert(), variante + " : écran de passage ouvert")
	director.nouvelle_saison()
	check(app.commands.size() == 1, variante + " : jamais deux passages")
	await passage(app, director, variante)
	# 8. Passer : la coque revient, sans commande.
	await touche(KEY_SPACE)
	check(not director.active() and not director.active_meeting() and app.root_content.visible and app.commands.size() == 1, variante + " : Espace passe l'écran, la coque revient")

## Modèle reçu après next_season : contrats prolongés ou partis (nouvel effectif), championnats de la nouvelle saison et
## classement archivé de la saison finie, objectif du président et confiance.
func apres(app: FakeApp, variante: String) -> void:
	var recap: Dictionary = app.model.seasonRecap
	var contrats: Array = recap.contracts
	var squad: Array = []
	# Saison réussie : un contrat échu sur deux prolongé ; saison ratée : tous partis (cas courant du moteur).
	for i in contrats.size():
		if i % 2 == 0 and variante == "reussie": squad.append({"id":str(contrats[i].id), "name":str(contrats[i].name), "pos":"x", "age":30, "contractEnd":2028.0})
	squad.append({"id":"pendleton", "name":"Rhys PENDLETON", "contractEnd":2029.0})
	var ancien := {"eng1":[], "eng2":[], "eng3":[], "fr1":[], "fr2":[]}
	for i in 14: ancien.eng2.append(float(i + 1))
	for i in 12: ancien.eng1.append(float(101 + i))
	for i in 12: ancien.eng3.append(float(201 + i))
	for i in 4: ancien.fr1.append(float(301 + i))
	for i in 4: ancien.fr2.append(float(401 + i))
	var ligue := "eng2"
	var nouveau := {"eng1":[], "eng2":[], "eng3":[], "fr1":[301, 302, 303, 401], "fr2":[304, 402, 403, 404]}
	# Sens donné par le moteur : frontière haute (`movement`), barrages japonais (`japan`) ; la moitié du classement
	# ne compte plus (Ashcombe, 12e sur 12 d'eng1, et Meadowbridge, 1er d'eng3, sont placés à contre-sens exprès).
	var archive := {"season":2026.0, "standings":ancien, "japan":{"pairs":[{"upperId":304.0, "lowerId":401.0}], "outcomes":[{"promoted":true}]}}
	if variante == "reussie":
		nouveau.eng1 = [1, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111]
		nouveau.eng3 = [14, 202, 203, 204, 205, 206, 207, 208, 209, 210, 211, 212]
		for i in range(2, 14): nouveau.eng2.append(i)
		nouveau.eng2.append_array([112, 201])
		archive["movement"] = {"promoted":[1.0, 112.0], "relegated":[14.0, 201.0]}
	else:
		# Relégués avec quatre autres clubs ; cinq montent d'eng3 : dix mouvements dans notre nouveau championnat.
		nouveau.eng1 = ancien.eng1.map(func(v: float) -> int: return int(v))
		nouveau.eng2 = [1, 2, 4, 5, 6, 7, 8, 9, 201, 202, 203, 204, 205]
		nouveau.eng3 = [3, 10, 11, 12, 13, 14, 206, 207, 208, 209, 210, 211, 212]
		archive["nationale"] = {"movement":{"topBoundary":{"promoted":[], "relegated":[]},
			"nationaleBoundary":{"promoted":[201.0, 202.0, 203.0, 204.0, 205.0], "relegated":[3.0, 10.0, 11.0, 12.0, 13.0, 14.0]}}}
		ligue = "eng3"
	var noms := {1:"Severn Crown XV", 3:"Alder Fen XV", 14:"Northmere Blues", 112:"Ashcombe Wharf", 201:"Meadowbridge Rovers",
		205:"Parme Émilie Athletic Rugby Football Club XV"}
	var leagues: Array = []
	for lid: String in nouveau:
		var rows: Array = []
		for id: int in nouveau[lid]: rows.append({"id":float(id), "name":noms.get(id, "Club %d" % id), "abbr":"C%d" % (id % 100), "color":"#3a5a7a"})
		leagues.append({"id":lid, "name":{"eng1":"Première division anglaise", "eng2":"Division d’accession anglaise", "eng3":"Troisième division anglaise"}.get(lid, lid), "rows":rows})
	leagues.append({"id":"champions", "name":"Coupe continentale Élite", "rows":[{"id":1.0, "name":"Severn Crown XV"}]})
	app.model = {"meta":{"hasCareer":true, "phase":"league", "season":2027.0, "seasonLabel":"2027-2028", "canAdvanceSeason":false,
			"leagueId":ligue, "trust":(84.0 if variante == "reussie" else 39.0), "calendarToday":"2027-07-01"},
		"live":null, "club":app.model.club, "seasonRecap":null, "squad":squad, "leagues":leagues,
		"archives":{"seasons":[{"season":2025.0, "standings":{}}, archive]},
		"clubLife":{"capPresident":{"annee":2030, "court":"En haut de tableau", "restantes":3, "auteur":"Barnabé Vandenberghe-Lacassagne",
			"phrase":"Je tourne la page des trois dernières saisons. D’ici 2030, il faut ne plus trembler pour notre place en Division d’accession anglaise."},
			"clubStrategy":{"board":{"objectives":[{"type":"cash", "target":0}, {"type":"rank", "target":(8.0 if variante == "reussie" else 1.0)}]}}},
		"staff":app.model.staff}

func passage(app: FakeApp, director: Node, variante: String) -> void:
	var P = load("res://ui/contextual/passage_saison_view.gd")
	var nb_contrats: int = (app.model.squad as Array).size() - 1
	var attendus := {"reussie":4, "ratee":22}
	var liste: Array = P.contrats(app.model, director.passage_avant)
	check(liste.size() == attendus[variante], variante + " : tous les contrats arrivés à échéance (%d)" % liste.size())
	check(liste.filter(func(e: Dictionary) -> bool: return e.statut == "prolonge").size() == nb_contrats, variante + " : prolongés = encore dans l'effectif avec un contrat plus long")
	var mv: Dictionary = P.mouvements(app.model, director.passage_avant)
	var sens := {}
	for e: Dictionary in mv.get("lignes", []): sens[str(e.club.name)] = str(e.genre) + ":" + str(e.sens)
	if variante == "reussie":
		check(mv.propre.statut == "maintien" and (mv.lignes as Array).size() == 4, variante + " : maintien, 2 départs et 2 arrivées " + str(mv.get("lignes", []).size()))
		check(sens.get("Severn Crown XV") == "part:haut" and sens.get("Northmere Blues") == "part:bas", variante + " : départs, sens du moteur " + str(sens))
		check(sens.get("Ashcombe Wharf") == "arrive:haut" and sens.get("Meadowbridge Rovers") == "arrive:bas", variante + " : arrivées, sens du moteur et pas la moitié du classement " + str(sens))
		check(mv.autres.haut == 1 and mv.autres.bas == 1, variante + " : autres championnats ↑1 ↓1 (barrage japonais)")
		check(P.objectif(app.model) == "TOP 8", variante + " : objectif du président « TOP 8 »")
	else:
		check(mv.propre.statut == "descend", variante + " : notre club descend (nationaleBoundary)")
		check((mv.lignes as Array).size() == 10 and (mv.lignes as Array).filter(func(e: Dictionary) -> bool: return e.genre == "part" and e.sens == "haut").size() == 5, variante + " : les dix mouvements, cinq montées " + str(sens))
		check(P.objectif(app.model) == "TITRE", variante + " : objectif « TITRE »")
	check(P.date_longue("2027-07-01") == "1ER JUILLET 2027" and P.date_longue("") == "", "date du jour en toutes lettres")
	for res: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await taille(app, res)
		var vue: Control = director.view
		var toile: Control = vue.find_child("PassageToile", true, false)
		check(toile != null, "%s %s : toile du passage" % [variante, res])
		if toile == null: continue
		var t := labels(vue).map(func(l: Label) -> String: return l.text)
		check("SAISON " in t and "2027-2028" in t, "%s %s : titre « SAISON 2027-2028 »" % [variante, res])
		check(t.count("PROLONGÉ") + t.count("PARTI") == (4 if variante == "reussie" else 7), "%s %s : statuts des contrats (%d)" % [variante, res, t.count("PROLONGÉ") + t.count("PARTI")])
		if variante == "reussie": check("FINS DE CONTRAT" in t and not "+1 autre" in t, "%s %s : fins de contrat" % [variante, res])
		else:
			check("DÉPARTS" in t and t.count("PROLONGÉ") == 0 and "+15 autres" in t, "%s %s : que des départs : carte « DÉPARTS », « +15 autres »" % [variante, res])
			# Dix mouvements : 3 par colonne et « +2 autres » de chaque côté, aucun mouvement compté nulle part ailleurs.
			check(t.count("+2 autres") == 2 and vue.find_child("PassageMouvementsPlus_part", true, false) != null, "%s %s : mouvements au-delà de la carte annoncés" % [variante, res])
			check("DESCENDU" in t, "%s %s : notre club descendu" % [variante, res])
		check(("MAINTIEN" if variante == "reussie" else "DESCENDU") in t, "%s %s : statut de notre club" % [variante, res])
		check(vue.find_child("PassageContratsAucun", true, false) == null, "%s %s : pas de phrase « aucun contrat » quand la carte a des joueurs" % [variante, res])
		if variante == "reussie": check(t.count("ARRIVÉES") == 1 and t.count("DÉPARTS") == 1, "%s %s : colonnes départs et arrivées" % [variante, res])
		check(("TOP 8" if variante == "reussie" else "TITRE") in t and ("CONFIANCE %d / 100" % (84 if variante == "reussie" else 39)) in t, "%s %s : objectif et confiance" % [variante, res])
		var phrase: Label = vue.find_child("PassageCap", true, false)
		var saison_l: Control = vue.find_child("PassageSaison", true, false)
		check(phrase != null and phrase.text.begins_with("« ") and phrase.get_global_rect().end.x <= toile.get_global_rect().end.x and phrase.get_global_rect().get_center().y > saison_l.get_global_rect().get_center().y, "%s %s : phrase du président" % [variante, res])
		check("1ER JUILLET 2027" in t, "%s %s : date du jour" % [variante, res])
		var fl := textes_coupes(vue, toile.get_global_rect()) + police_mini(vue) + ellipses(vue)
		check(fl.is_empty(), "%s %s : passage sans texte coupé %s" % [variante, res, str(fl.slice(0, 4))])
		for nom: String in ["PassageContrats", "PassageDivision", "PassageObjectif", "PassagePasser"]:
			var c: Control = vue.find_child(nom, true, false)
			check(c != null and toile.get_global_rect().grow(1.0).encloses(c.get_global_rect()), "%s %s : %s dans l'écran" % [variante, res, nom])
		await capturer("passage-%s-%dx%d" % [variante, res.x, res.y])
	await taille(app, Vector2i(2560, 1440))
	if variante == "ratee":
		# « +N autres » se clique : la suite des contrats, puis celle des mouvements.
		var avant_clic := labels(director.view).map(func(l: Label) -> String: return l.text)
		await cliquer(director.view.find_child("PassageContratsPlus", true, false))
		await cliquer(director.view.find_child("PassageMouvementsPlus_part", true, false))
		var apres_clic := labels(director.view).map(func(l: Label) -> String: return l.text)
		check(avant_clic != apres_clic and director.kind == "passage", variante + " : « +N autres » montre la suite")
