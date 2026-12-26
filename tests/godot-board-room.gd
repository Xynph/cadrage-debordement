extends SceneTree
## Le point avec la direction (discussion 2D avec les cinq dirigeants, 07/12/2026) : chaque réponse passe par les
## commandes déjà inscrites, une réponse d'affichage seul n'envoie rien, aucune confirmation, petites fenêtres pures,
## feuille finale et grand « Continuer », aucune barre de défilement de 1280 × 720 à 2560 × 1440.
const BoardView = preload("res://ui/contextual/board_room_view.gd")
const D = preload("res://ui/contextual/board_discussion.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Charte = preload("res://ui/charte.gd")

class Host extends Control:
	var model: Dictionary = {}
	var waiting := false
	var last_error := ""
	var confirmations: Array = []
	func confirm_decision(command: String, payload: Dictionary, title: String, question: String, callback: Callable) -> void:
		confirmations.append({"command":command,"payload":payload.duplicate(true),"title":title,"question":question,"callback":callback})

## Directeur de test : la commande part (attente), puis `repondre` joue la règle du moteur sur le modèle et rend la main
## à la vue avec la scène à jour, comme le vrai directeur après la réponse du moteur.
class TestDirector extends Node:
	var app: Host
	var view: Control
	var sent: Array = []
	var closed := false
	var refuse := ""
	func command(command_name: String, payload: Dictionary = {}) -> void:
		if app.waiting: return
		sent.append([command_name,payload.duplicate(true)])
		app.waiting = true
	func close_room() -> void: closed = true
	func _refresh_controls() -> void: pass
	func scene_data() -> Dictionary:
		var scene: Dictionary = app.model.clubLife.clubMeetings.scene
		var data := scene.duplicate(true)
		data["meetingId"] = scene.id
		return data
	func repondre() -> void:
		var last: Array = sent.back()
		var p: Dictionary = last[1]
		var s: Dictionary = app.model.clubLife.clubStrategy
		var scene: Dictionary = app.model.clubLife.clubMeetings.scene
		app.waiting = false
		if refuse != "":
			app.last_error = refuse
		else:
			app.last_error = ""
			match str(last[0]):
				"club_board_priority": s.board.priority = p.key
				"club_board_objective": s.board.objectives.append({"id":"goal:2:7:"+str(p.type),"type":p.type,"target":p.target,"deadline":p.deadline,"status":"pending"})
				"club_board_project":
					for o: Dictionary in s.board.projectOptions:
						if o.id == p.kind:
							o.used = true
							s.finance.cash -= o.cost
			if str(last[0]) != "club_meeting_continue":
				scene.completed = true
				scene.ackAllowed = false
		view.update_frame(app.model,scene_data())

var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures += 1; printerr("FAIL ",message)
func _initialize() -> void: call_deferred("run")
func settle() -> void:
	for i in 5: await process_frame

const GENS := [["tres","tresorier","Hervé Castagnet",61,"prudent"],["com","commercial","Joël Trémouille",54,"jovial"],["pres","president","Bernard Lavaysse",66,"ambitieux"],["ds","director","Didier Rouquette",57,"bourru"],["form","formation","Alain Pujolas",63,"prudent"]]

func fixture(season: int = 2, seed: int = 4242) -> Dictionary:
	var people: Array = []
	for g: Array in GENS: people.append({"key":g[0],"role":g[1],"id":g[0]+"-7","name":g[2],"age":g[3],"temper":g[4]})
	var calendar: Array = []
	for w in range(1,19): calendar.append({"id":"f%d"%w,"season":season,"week":w,"home":{"id":7 if w%2==0 else 3+w},"away":{"id":3+w if w%2==0 else 7}})
	var rows: Array = []
	for i in 10: rows.append({"id":7 if i==8 else 100+i,"rank":i+1})
	return {"club":{"id":7,"name":"Club direction","color":"#1d6389"},"live":null,"meta":{"phase":"league","trust":72,"careerVariation":{"seed":seed}},
		"calendar":calendar,"leagues":[{"id":"champ","rows":rows}],
		"clubLife":{"clubMeetings":{"scene":{"id":"board:test","kind":"board","completed":false,"ackAllowed":true,"reason":"Prendre connaissance du projet du club"}},
		"clubStrategy":{"context":{"season":season,"week":1,"club":7},"available":true,
		"finance":{"cash":450000,"weeklyWages":120000,"weeklyIncome":160000,"weeklyCosts":13000,"baseForecast":700000,"remainingWeeks":28,"weeksPerSeason":29,"boardHistory":[]},
		"board":{"priority":"stabilite","organizationScore":55,"objectives":[{"id":"pres:%d:7:rank"%season,"type":"rank","target":6,"deadline":29,"status":"pending"}],
		"metrics":{"points":22,"wins":4,"rank":9,"cash":450000},"people":people,
		"projectOptions":[{"id":"video","label":"Analyse vidéo","cost":12000,"used":false},{"id":"medical","label":"Organisation médicale","cost":18000,"used":true},{"id":"logistique","label":"Logistique","cost":10000,"used":false}],
		"history":[{"season":1,"score":48}]}}}}

func btn(view: Control, nom: String) -> BaseButton:
	return view.find_child(nom,true,false) as BaseButton

func clic(view: Control, director: TestDirector, nom: String, decide: bool) -> void:
	var b := btn(view,nom)
	check(b!=null and b.is_visible_in_tree() and not b.disabled and b.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND,"clickable reply "+nom)
	if b==null: return
	var avant := director.sent.size()
	b.pressed.emit()
	await settle()
	check(director.sent.size()==avant+(1 if decide else 0),nom+(" sends exactly one command" if decide else " sends nothing"))
	if decide and director.sent.size()>avant:
		check(view.find_child("BoardReply_"+nom.trim_prefix("BoardReply_"),true,false)==null or btn(view,nom).disabled,"replies wait for the engine after "+nom)
		director.repondre()
		await settle()

func window_has(view: Control, inside: String) -> bool:
	var window := view.find_child("BoardRoomWindow",true,false)
	return window!=null and window.is_visible_in_tree() and window.find_child(inside,true,false)!=null

## Rings, means, faces open a small window ; Escape, ✕ and click beside close it ; nothing is sent.
func windows(view: Control, director: TestDirector, host: Host) -> void:
	var targets := {"BoardRoomTrust":"BoardWindowTrust","BoardRoomOrganization":"BoardWindowOrganization"}
	for key in ["cash","weeklyWages","weeklyIncome","weeklyCosts","otherInflows","baseForecast"]: targets["BoardFinance_"+key]="BoardWindowCash"
	for g: Array in GENS: targets["BoardMember_"+g[0]]="BoardMemberName"
	var closers := ["escape","cross","veil"]
	var i := 0
	for target: String in targets:
		var button := btn(view,target)
		check(button!=null and button.is_visible_in_tree() and not button.disabled and button.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND,"clickable "+target)
		if button==null: continue
		button.pressed.emit(); await settle()
		check(window_has(view,targets[target]),target+" opens its window ("+targets[target]+")")
		check(PetiteFenetre.ouverte(self)!=null,target+" window is registered for Escape")
		if target.begins_with("BoardMember_"):
			var nom: Label = view.find_child("BoardRoomWindow",true,false).find_child("BoardMemberName",true,false)
			var attendu: String = GENS.filter(func(g: Array): return "BoardMember_"+g[0]==target)[0][2]
			check(nom!=null and nom.text==attendu,target+" window shows the director's name")
			check(window_has(view,"BoardMemberTemper") and window_has(view,"BoardMemberMood"),target+" window shows temper and mood, no figure")
		var how: String = closers[i%closers.size()]; i+=1
		match how:
			"escape": check(PetiteFenetre.fermer_derniere(self),"Escape closes "+target)
			"cross": btn(view,"BoardRoomWindowClose").pressed.emit()
			"veil": btn(view,"BoardRoomWindowVeil").pressed.emit()
		await settle()
		check(view.find_child("BoardRoomWindow",true,false)==null and PetiteFenetre.ouverte(self)==null,how+" closes the window of "+target)
	check(not PetiteFenetre.fermer_derniere(self),"Escape without window is left to the pause menu")
	check(director.sent.is_empty() and host.confirmations.is_empty(),"opening windows sends nothing")

func texte(view: Control, nom: String) -> String:
	var l := view.find_child(nom,true,false)
	return str(l.text) if l is Label else ""

## Nothing scrolls, nothing is cut, every target is at least 24 px, at 1280 × 720, 1920 × 1080 and 2560 × 1440.
func layout(view: Control, moment: String) -> void:
	for size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.content_scale_size=size; root.size=size; await settle()
		var screen := Rect2(Vector2.ZERO,Vector2(size)).grow(.5)
		check(view.find_children("*","ScrollContainer",true,false).is_empty(),"no scroll in %s at %s"%[moment,size])
		for button: BaseButton in view.find_children("*","BaseButton",true,false):
			if not button.is_visible_in_tree(): continue
			var r := button.get_global_rect()
			check(r.size.x>=24.0 and r.size.y>=24.0,"target %s is at least 24 px in %s at %s"%[button.name,moment,size])
			check(screen.encloses(r),"%s stays on screen in %s at %s"%[button.name,moment,size])
		for label: Label in view.find_children("*","Label",true,false):
			if label.is_visible_in_tree() and not label.text.is_empty():
				check(screen.encloses(label.get_global_rect()),"label %s not cut in %s at %s"%[label.text,moment,size])
	root.content_scale_size=Vector2i(1920,1080); root.size=Vector2i(1920,1080); await settle()

func monter(host: Host) -> Array:
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	var director := TestDirector.new(); director.app = host; host.add_child(director)
	var view := BoardView.new(); view.director = director; director.view = view
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); host.add_child(view)
	view.update_frame(host.model,director.scene_data())
	await settle()
	return [director,view]

func run() -> void:
	root.content_scale_size=Vector2i(1920,1080); root.size=Vector2i(1920,1080)
	var host := Host.new()
	host.model = fixture()
	var monte: Array = await monter(host)
	var director: TestDirector = monte[0]
	var view: Control = monte[1]
	var before := JSON.stringify(host.model)

	# Moment 1 : le président ouvre, les cinq dirigeants sont à table.
	var title: Label = view.find_child("BoardRoomTitle",true,false)
	check(title!=null and title.text=="LE POINT AVEC LA DIRECTION" and title.get_theme_color("font_color")==Charte.IVOIRE,"page title in ivory")
	for i in 5: check(view.find_child("BoardStep_%d"%i,true,false)!=null,"step pill %d is drawn"%i)
	for g: Array in GENS:
		check(view.find_child("BoardFace_"+g[0],true,false)!=null and view.find_child("BoardMood_"+g[0],true,false)!=null,"director "+g[0]+" has a face and a mood")
		check(texte(view,"BoardMemberName_"+g[0])==g[2].to_upper() or texte(view,"BoardMemberName_"+g[0])==g[2],"director "+g[0]+" shows the engine's name")
	check(texte(view,"BoardBubbleWho").contains("BERNARD LAVAYSSE"),"the president speaks first")
	var cellules := {}
	for k: String in D.SIEGES: cellules[D._cellule(view._ctx.visages[k])] = true
	check(cellules.size()==5,"five different faces at the table")
	var doublons := 0
	for c in range(1,80):
		var vis := D.visages(D.personnes({"club":{"id":c}}),str(c))
		var vus := {}
		for k: String in D.SIEGES: vus[D._cellule(vis[k])] = true
		if vus.size()!=5: doublons += 1
	check(doublons==0,"no club seats the same face twice (%d clubs with a double)"%doublons)
	check(view._ctx.visages.pres.id=="pres-7" and view._ctx.visages.ds.id=="ds-7","president and sporting director keep their organigram face")
	check(not texte(view,"BoardBubbleText").is_empty() and not texte(view,"BoardBubbleText").contains("{"),"opening line is filled")
	check(btn(view,"BoardReply_ok")!=null and btn(view,"BoardReply_haut")!=null and btn(view,"BoardReply_serre")!=null,"three answers to the president's target")
	check(view.find_child("BoardRoomClose",true,false)==null,"no Continue before the end of the talk")
	await windows(view,director,host)
	await layout(view,"opening")
	check(JSON.stringify(host.model)==before and director.sent.is_empty(),"visits, windows and layout are pure")
	for r: Dictionary in D.noeud("cap",view._ctx).reponses:
		check(not str(r.texte).contains("+") and not str(r.texte).contains("%"),"answer '"+str(r.texte)+"' shows no numeric effect")

	# Clavier : 1 choisit la première réponse (cap accepté : affichage seul).
	var key := InputEventKey.new(); key.keycode = KEY_1; key.pressed = true
	view._input(key); await settle()
	check(director.sent.is_empty() and view._noeud=="prio","key 1 answers the president, nothing is sent")
	check(view.find_child("BoardToi",true,false)!=null and not view._echos.is_empty(),"your answer and the table's reactions are shown")
	check(texte(view,"BoardBubbleWho").contains("DIDIER ROUQUETTE"),"the sporting director asks for the priority")
	await layout(view,"priority")

	# Moment 2 : la priorité part au moteur avec le vrai contexte ; aucune confirmation.
	await clic(view,director,"BoardReply_finances",true)
	check(director.sent[0]==["club_board_priority",{"context":{"season":2,"week":1,"club":7},"key":"finances"}],"priority uses real context")
	check(host.confirmations.is_empty(),"one click decides, no confirmation")
	check(view._noeud=="cash","the treasurer speaks next")
	var offre: Dictionary = view._ctx.cash
	check(offre.cible>0.0 and offre.echeance>1 and offre.echeance<=29 and offre.moins<offre.cible and offre.contre>offre.moins and offre.contre<offre.cible,"treasurer offer and counter-offer are coherent "+str(offre))

	# Désaccord : « moins » ouvre la contre-proposition du président (affichage seul), puis l'accord part au moteur.
	await clic(view,director,"BoardReply_moins",false)
	check(view._noeud=="cashNeg" and texte(view,"BoardBubbleWho").contains("BERNARD LAVAYSSE"),"the president counters")
	await layout(view,"counter-offer")
	host.last_error = ""
	director.refuse = "Décision refusée par le serveur."
	await clic(view,director,"BoardReply_ok",true)
	check(view._noeud=="cashNeg" and texte(view,"BoardRoomServerError")==director.refuse,"a refusal keeps the question and shows the engine's words")
	director.refuse = ""; host.last_error = ""
	view.update_frame(host.model,director.scene_data()); await settle()
	await clic(view,director,"BoardReply_ok",true)
	var dernier: Array = director.sent.back()
	check(dernier[0]=="club_board_objective" and dernier[1].type=="cash" and is_equal_approx(float(dernier[1].target),float(offre.contre)) and dernier[1].deadline==offre.echeance,"counter-offer is sent as the existing objective command")
	check(view._noeud=="wins","the president asks for wins")

	# Victoires : trois paliers.
	var vict: Array = view._ctx.wins.valeurs
	check(vict.size()==3 and vict[0]<vict[1] and vict[1]<vict[2],"three increasing win targets "+str(vict))
	await clic(view,director,"BoardReply_%d"%vict[1],true)
	check(director.sent.back()[1].type=="wins" and int(director.sent.back()[1].target)==vict[1],"wins target sent")
	check(view._noeud=="proj","the sporting director proposes a project")

	# Moment 3 : projet engagé (coût montré, aucun effet), projet déjà engagé absent.
	check(btn(view,"BoardReply_medical")==null and btn(view,"BoardReply_video")!=null and btn(view,"BoardReply_rien")!=null,"engaged project is not offered again")
	await layout(view,"project")
	await clic(view,director,"BoardReply_video",true)
	check(director.sent.back()==["club_board_project",{"context":{"season":2,"week":1,"club":7},"kind":"video","confirmed":true}],"project uses the existing command once")
	check(host.confirmations.is_empty(),"no confirmation window for the project")

	# Moment 4 : feuille de la saison et grand « Continuer ».
	check(view._noeud=="fin","the talk ends on the season sheet")
	var close: BaseButton = btn(view,"BoardRoomClose")
	check(close!=null and not close.disabled and close.get_global_rect().size.y>=150.0,"big Continue at the end")
	check(view.find_child("BoardSheetValidated",true,false)!=null,"sheet is validated")
	for id in ["cap","prio","cash","wins","proj"]:
		check(view.find_child("BoardCard_"+id,true,false)!=null,"sheet shows "+id)
	check(texte(view,"BoardCardValue_wins").contains(str(vict[1])),"sheet shows the chosen wins")
	await layout(view,"sheet")
	btn(view,"BoardRoomClose").pressed.emit(); await settle()
	check(director.closed,"Continue closes the completed meeting")

	# Quitté au milieu (priorité enregistrée) : on revient à la première décision qui manque, pas à la feuille.
	host.queue_free(); await settle()
	host = Host.new(); host.model = fixture()
	host.model.clubLife.clubMeetings.scene.completed = true
	host.model.clubLife.clubStrategy.context.week = 0
	monte = await monter(host); director = monte[0]; view = monte[1]
	check(view._noeud=="cash","a half-finished meeting reopens on the missing decision, got "+view._noeud)
	check(texte(view,"BoardRoomWeek")=="Présaison","week 0 reads Présaison")
	check(texte(view,"BoardSheetValue_proj")=="Organisation médicale","a paid project stays on the sheet after reopening")

	# Rendez-vous déjà décidé (reprise) : il s'ouvre sur sa feuille.
	host.queue_free(); await settle()
	host = Host.new(); host.model = fixture()
	host.model.clubLife.clubMeetings.scene.completed = true
	host.model.clubLife.clubStrategy.board.objectives.append_array([{"id":"m:cash","type":"cash","target":300000,"deadline":14,"status":"pending"},{"id":"m:wins","type":"wins","target":12,"deadline":29,"status":"pending"}])
	host.model.clubLife.clubMeetings.scene.ackAllowed = false
	monte = await monter(host); director = monte[0]; view = monte[1]
	check(view._noeud=="fin" and btn(view,"BoardRoomClose")!=null and not btn(view,"BoardRoomClose").disabled,"a decided meeting reopens on its sheet")
	var space := InputEventKey.new(); space.keycode = KEY_SPACE; space.pressed = true
	view._input(space); await settle()
	check(director.closed and director.sent.is_empty(),"Space continues a decided meeting")

	# Plus de décision possible (match en cours) : la discussion suit, « Continuer » confirme les priorités (club_meeting_ack).
	host.queue_free(); await settle()
	host = Host.new(); host.model = fixture()
	host.model.clubLife.clubStrategy.available = false
	monte = await monter(host); director = monte[0]; view = monte[1]
	var garde := 0
	while view._noeud!="fin" and garde<10:
		var reps: Array = D.noeud(view._noeud,view._ctx).reponses
		var dernier_choix: Dictionary = reps.back()
		view.choisir(reps.size()-1 if dernier_choix.get("action","")!="noeud" else 0); await settle(); garde += 1
	check(view._noeud=="fin" and director.sent.is_empty(),"without decision rights the talk still reaches the sheet, nothing sent")
	btn(view,"BoardRoomClose").pressed.emit(); await settle()
	check(director.sent==[["club_meeting_ack",{"meetingId":"board:test"}]],"Continue acknowledges the meeting with its server ID")
	check(not director.closed,"the room waits for the engine before closing")
	director.repondre(); await settle()
	check(director.closed,"the room closes once the engine completed the meeting")

	# Attente : aucune commande ne part.
	host.queue_free(); await settle()
	host = Host.new(); host.model = fixture()
	monte = await monter(host); director = monte[0]; view = monte[1]
	view.choisir(0); await settle()
	host.waiting = true; view.update_frame(host.model,director.scene_data()); await settle()
	view.choisir(0); view._continuer()
	check(director.sent.is_empty(),"waiting blocks every answer")
	host.waiting = false

	# Sans noms (projection ancienne) : la fonction seule, jamais un nom inventé.
	host.queue_free(); await settle()
	host = Host.new(); host.model = fixture()
	host.model.clubLife.clubStrategy.board.erase("people")
	monte = await monter(host); director = monte[0]; view = monte[1]
	check(texte(view,"BoardBubbleWho").contains("PRÉSIDENT") and not texte(view,"BoardBubbleWho").contains("LAVAYSSE"),"without names the role is shown")

	# Répliques variées d'une saison à l'autre, stables pour un même rendez-vous ; aucun accroc de gabarit.
	var vues := {}
	for saison in range(2,8):
		var ctx := D.contexte(fixture(saison),{"meetingId":"board:s%d"%saison,"reason":"Prendre connaissance du projet du club"})
		var cap_txt := str(D.noeud("cap",ctx).texte)
		vues[cap_txt] = true
		check(cap_txt==str(D.noeud("cap",D.contexte(fixture(saison),{"meetingId":"board:s%d"%saison,"reason":"Prendre connaissance du projet du club"})).texte),"same meeting, same line (season %d)"%saison)
		for cle in ["cap","prio","cash","cashNeg","wins","proj","fin"]:
			var n := D.noeud(cle,ctx)
			check(not str(n.texte).contains("{"),"line %s filled (season %d)"%[cle,saison])
			for r: Dictionary in n.reponses:
				check(not str(r.texte).contains("{"),"answer %s/%s filled"%[cle,r.id])
				for reac: Array in r.reactions: check(not str(reac[1]).contains("{"),"reaction %s/%s filled"%[cle,r.id])
	check(vues.size()>=2,"opening lines vary across seasons")
	host.queue_free(); await settle()
	print("BOARD_ROOM_CHECKS ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures==0 else 1)
