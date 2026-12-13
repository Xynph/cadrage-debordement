extends RefCounted
const Knowledge = preload("res://ui/player_knowledge_text.gd")

const WATCH_FILTER := "Sous surveillance"
const SEUILS_FORME := {"Sous 65": 65.0, "Sous 85": 85.0}
const CAREER_DRAFTS := ["academy_intake_draft", "planning_scenario_drafts"]

static func watch_reason(player: Dictionary) -> String:
	var reasons := PackedStringArray()
	var charge := float(player.get("physicalLoad", 0))
	var condition := float(player.get("condition", 100))
	if charge >= 70:
		reasons.append("Charge %d %%" % floori(charge))
	if condition < 80:
		# Entier arrondi vers le bas (79,9 reste sous le seuil de 80 : « 79 % »), comme la charge.
		reasons.append("Condition %d %%" % floori(condition))
	return " · ".join(reasons)

## Raison d'indisponibilité d'un joueur du club : "blesse", "suspendu", "selection" ; vide s'il est apte
## (un joueur en reprise reste apte).
static func indisponibilite(player: Dictionary) -> String:
	var blessure: Variant = player.get("injury")
	if (blessure is int or blessure is float) and float(blessure) > 0: return "blesse"
	var suspension: Variant = player.get("suspension")
	if (suspension is int or suspension is float) and float(suspension) > 0: return "suspendu"
	var faits: Variant = player.get("playerFacts")
	if faits is Dictionary and faits.get("onInternationalDuty", false): return "selection"
	return ""

static func watch_caption(count: int) -> String:
	return "Voir %d joueur%s sous surveillance" % [count, "s" if count > 1 else ""]

# Reading state remains local. The shortlist mirrors the engine's saved watchlist.
static func defaults() -> Dictionary:
	return {"search":"","family":"Tous","position":"Tous","available":"Tous","contract":"Tous","sort":"Poste","descending":false,"scroll":0,"focus":"","caret":0,"selection_from":-1,"selection_to":-1,"followed":false,"navigation_id":""}

static func fold(text:Variant) -> String:
	var result:=str(text).to_lower()
	for pair in [["àáâäãå","a"],["èéêë","e"],["ìíîï","i"],["òóôöõ","o"],["ùúûü","u"],["ç","c"],["ñ","n"],["ÿý","y"]]:
		for letter in pair[0]:result=result.replace(letter,pair[1])
	var plain:=""
	for letter in result:
		var code:int=letter.unicode_at(0)
		if code<0x0300 or code>0x036f:plain+=letter
	return plain.replace("œ","oe").replace("æ","ae")

static func players(source:Array,state:Dictionary,season:int,market:bool=false,followed:Array=[],sort_result:bool=true) -> Array:
	var result:Array=[]
	var query:=fold(state.search).strip_edges()
	var target_id := str(state.get("navigation_id", "")) if market else ""
	for p:Dictionary in source:
		if not target_id.is_empty():
			if str(p.id) != target_id: continue
		elif not query.is_empty() and not fold(str(p.get("name",""))+" "+str(p.get("pos",""))).contains(query):continue
		if state.position!="Tous" and p.get("pos")!=state.position:continue
		if market:
			if state.get("followed",false) and str(p.id) not in followed:continue
			if state.available=="Disponibles" and not p.get("available",false):continue
		else:
			if state.family=="Avants" and float(p.get("fam",0))>3:continue
			if state.family=="Arrières" and float(p.get("fam",0))<=3:continue
			if state.family=="Blessés" and float(p.get("injury",0))<=0:continue
			if state.family=="Indisponibles" and indisponibilite(p).is_empty():continue
			if state.family=="Aptes" and not indisponibilite(p).is_empty():continue
			if state.family==WATCH_FILTER and watch_reason(p).is_empty():continue
			if state.family=="Hors groupe" and p.get("shirtNumber")!=null:continue
			# Forme (« sous 65 » / « sous 85 » du Travail du club) : joueurs disponibles seulement, comme le diagnostic du staff.
			if state.family in SEUILS_FORME and (float(p.get("injury",0))>0 or float(p.get("condition",100))>=SEUILS_FORME[state.family]):continue
			if state.available=="Disponibles" and indisponibilite(p) in ["blesse", "suspendu"]:continue
			if state.available=="Blessés" and float(p.get("injury",0))<=0:continue
			if state.contract=="Fin de saison" and (p.get("contractEnd")==null or int(p.contractEnd)>season):continue
			if state.contract=="Sans contrat" and p.get("contractEnd")!=null:continue
		result.append(p)
	if not sort_result: return result
	var key:String={"Poste":"pos","Nom":"name","Niveau":"rating","Condition":"condition","Âge":"age","Salaire":"salary","Échéance":"contractEnd"}.get(state.sort,"pos")
	result.sort_custom(func(a:Dictionary,b:Dictionary):
		var av:Variant=load("res://ui/notation_staff.gd").tri_champ(a,key,Knowledge.owned(a,not market)) if key in ["rating","potential"] else a.get(key,0);var bv:Variant=load("res://ui/notation_staff.gd").tri_champ(b,key,Knowledge.owned(b,not market)) if key in ["rating","potential"] else b.get(key,0)
		if av==null and bv==null:return str(a.id)<str(b.id)
		if av==null:return false
		if bv==null:return true
		if key in ["name","pos"]:av=fold(av);bv=fold(bv)
		if av==bv:return str(a.id)<str(b.id)
		return av>bv if state.descending else av<bv)
	return result

static func career_identity(model: Dictionary) -> Variant:
	# La graine de création est conservée dans la sauvegarde, y compris si le manager change de club.
	var variation: Variant = model.get("meta", {}).get("careerVariation")
	return variation.get("seed") if variation is Dictionary else null

static func sync(app:Control,reset:bool=false) -> void:
	var club:Dictionary=app.model.club if app.model.get("club") is Dictionary else {}
	var key:=str(app.model.get("meta",{}).get("mode",""))+":"+str(club.get("id",""))
	if reset or app.management_ui.get("career","")!=key:
		app.management_ui={"career":key,"roster":defaults(),"market":defaults(),"compare":[],"shortlist":[],"profile_scroll":0}
		app.roster_filter="Tous";app.roster_sort="Poste";app.selected_player=""
	var squad_ids:Array=app.model.get("squad",[]).map(func(p):return str(p.id))
	var market_ids:Array=app.model.get("market",[]).map(func(p):return str(p.id))
	# Mémoire du comparateur : joueurs de l’effectif, du marché ou d’un autre club (marché entre clubs, 08/12/2026).
	var autres:Dictionary={}
	if not app.management_ui.compare.all(func(id):return id in squad_ids or id in market_ids):
		var candidats:Variant=app.model.get("clubLife",{}).get("interclubMarket",{}).get("candidates",[])
		if candidats is Array:
			for c:Variant in candidats:
				if c is Dictionary and str(c.get("id","")) in app.management_ui.compare: autres[str(c.id)]=true
	app.management_ui.compare=app.management_ui.compare.filter(func(id):return id in squad_ids or id in market_ids or autres.has(str(id))).slice(0,2)
	var career_data: Variant=app.model.get("clubLife",{}).get("managerCareer")
	if career_data is Dictionary and career_data.get("watch") is Array:
		app.management_ui.shortlist=career_data.watch.map(func(id):return str(id))
	else:
		app.management_ui.shortlist=app.management_ui.shortlist.filter(func(id):return id in market_ids)
	if app.selected_player not in squad_ids:app.selected_player=""
	for pair in [["roster","squad"],["market","market"]]:
		var positions:Array=app.model.get(pair[1],[]).map(func(p):return str(p.pos))
		if app.management_ui[pair[0]].position not in positions:app.management_ui[pair[0]].position="Tous"

static func remember(app:Control) -> void:
	if app.management_ui.is_empty() or not is_instance_valid(app.root_content):return
	var focus:Control=app.get_viewport().gui_get_focus_owner()
	for pair in [["roster","RosterSearch","SquadScroll"],["market","MarketSearch","MarketScroll"]]:
		var searches:Array=app.root_content.find_children(pair[1],"LineEdit",true,false)
		if searches.is_empty():continue
		var state:Dictionary=app.management_ui[pair[0]]
		var pages:Array=app.root_content.find_children("CarnetSquad" if pair[0]=="roster" else "CarnetMarket","Control",true,false)
		if focus!=null and not pages.is_empty() and pages[0].is_ancestor_of(focus):state.focus=str(focus.name)
		var search:LineEdit=searches[0]
		state.caret=search.caret_column
		state.selection_from=search.get_selection_from_column() if search.has_selection() else -1
		state.selection_to=search.get_selection_to_column() if search.has_selection() else -1
		# Seule la liste affichée compte : une liste restée dans une page cachée (autre club) ne réécrit pas l'état remis à zéro.
		var scrollers:Array=app.root_content.find_children(pair[2],"ScrollContainer",true,false).filter(func(n:Node):return n.is_visible_in_tree())
		if not scrollers.is_empty():state.scroll=scrollers[0].scroll_vertical
	var profiles:Array=app.root_content.find_children("ProfileScroll","ScrollContainer",true,false)
	if not profiles.is_empty():app.management_ui.profile_scroll=profiles[0].scroll_vertical

static func restore(app:Control,page:Control,kind:String) -> void:
	var state:Dictionary=app.management_ui[kind]
	await app.get_tree().process_frame
	if not is_instance_valid(page) or not page.is_inside_tree():return
	if not str(state.focus).is_empty():
		var controls:=page.find_children(state.focus,"Control",true,false)
		if not controls.is_empty():
			controls[0].grab_focus()
			if controls[0] is LineEdit:
				controls[0].caret_column=int(state.caret)
				if int(state.selection_from)>=0:controls[0].select(int(state.selection_from),int(state.selection_to))
	await app.get_tree().process_frame
	if not is_instance_valid(page) or not page.is_inside_tree():return
	var list:=page.find_children("SquadScroll" if kind=="roster" else "MarketScroll","ScrollContainer",true,false)
	if not list.is_empty():list[0].scroll_vertical=int(state.scroll)
	var profiles:=page.find_children("ProfileScroll","ScrollContainer",true,false)
	if not profiles.is_empty():profiles[0].scroll_vertical=int(app.management_ui.profile_scroll)

# Session history may preserve reading choices and drafts, never the worker model.
# Reconstructed nested surfaces require stable names. Structural addresses
# verify the same control before falling back to a unique explicit name.
const STAFF_CONTRACT_STATE := ["staff_contract_context", "staff_contract_drafts"]

static func reading_snapshot(app: Control) -> Dictionary:
	var result := reading_controls(app)
	result.merge({"ui":app.management_ui.duplicate(true),"table_division":app.table_division, "roster_filter":app.roster_filter, "roster_sort":app.roster_sort, "selected_player":app.selected_player, "selected_staff_club":app.selected_staff_club, "full_player":app.get_meta("immersive08_full_player", false), "calendar_table":app.get_meta("calendar_table", false)})
	for key: String in STAFF_CONTRACT_STATE + CAREER_DRAFTS: result.ui.erase(key)
	# Le brouillon peut recevoir son verdict pendant la lecture d'un autre écran.
	if app.management_ui.get("europe") is Dictionary: result.ui.europe = app.management_ui.europe
	return result

static func reading_controls(app: Control) -> Dictionary:
	var result := {"scrolls": [], "focus": {}}
	if not is_instance_valid(app.root_content): return result
	_capture_reading_controls(app.root_content, app.root_content, app.get_viewport().gui_get_focus_owner(), result)
	return result

static func _control_address(root: Node, node: Node) -> Array[int]:
	var path: Array[int] = []
	var current := node
	while current != root and current != null:
		path.push_front(current.get_index())
		current = current.get_parent()
	return path

static func _capture_reading_controls(root: Control, node: Node, focus: Control, result: Dictionary) -> void:
	if node is ScrollContainer:
		result.scrolls.append({"path":_control_address(root, node), "name":str(node.name), "x":node.scroll_horizontal, "y":node.scroll_vertical})
	if node == focus:
		result.focus = {"path":_control_address(root, node), "name":str(node.name)}
		if node is LineEdit:
			result.focus.caret = node.caret_column
			result.focus.selection_from = node.get_selection_from_column() if node.has_selection() else -1
			result.focus.selection_to = node.get_selection_to_column() if node.has_selection() else -1
	for child in node.get_children():
		# Popups are independent transactions; history never recreates them or
		# replays their signals, commands, previews or unsaved field callbacks.
		if not child is Window: _capture_reading_controls(root, child, focus, result)

static func apply_reading(app: Control, reading: Dictionary) -> void:
	if not reading.get("ui") is Dictionary: return
	# Career data, pending contract drafts and career drafts follow the current
	# session, independent of screen history.
	var shared := {}
	for key in ["career", "shortlist", "compare", "europe"] + STAFF_CONTRACT_STATE + CAREER_DRAFTS:
		if app.management_ui.has(key): shared[key] = app.management_ui[key]
	app.management_ui = reading.ui.duplicate(true)
	if reading.ui.get("europe") is Dictionary: app.management_ui.europe = reading.ui.europe
	for key in shared: app.management_ui[key] = shared[key]
	app.table_division = str(reading.get("table_division", app.table_division))
	app.selected_player = str(reading.get("selected_player", ""))
	app.selected_staff_club = int(reading.get("selected_staff_club", -1))
	app.roster_filter = str(reading.get("roster_filter", "Tous"))
	app.roster_sort = str(reading.get("roster_sort", "Poste"))
	app.set_meta("immersive08_full_player", reading.get("full_player", false))
	app.set_meta("calendar_table", reading.get("calendar_table", false))

static func _reading_control(root: Control, address: Dictionary, type: String = "Control") -> Control:
	var node: Node = root
	for index: int in address.get("path", []):
		if index < 0 or index >= node.get_child_count():
			node = null
			break
		node = node.get_child(index)
	if node != null and node.is_class(type) and str(node.name) == str(address.get("name", "")): return node
	# Explicit names survive a layout change; generated names do not identify
	# another field safely, so never guess in that case.
	var id := str(address.get("name", ""))
	if id.is_empty() or id.begins_with("@"): return null
	var matches := root.find_children(id, type, true, false)
	return matches[0] if matches.size() == 1 else null

static func restore_reading_controls(app: Control, page: Control, reading: Dictionary) -> void:
	if not is_instance_valid(page) or page != app.root_content: return
	var focus: Control = _reading_control(page, reading.get("focus", {}))
	if focus != null and focus.is_visible_in_tree() and focus.focus_mode != Control.FOCUS_NONE and not (focus is BaseButton and focus.disabled):
		focus.grab_focus()
		if focus is LineEdit:
			focus.caret_column = int(reading.focus.get("caret", focus.caret_column))
			if int(reading.focus.get("selection_from", -1)) >= 0:
				focus.select(int(reading.focus.selection_from), int(reading.focus.selection_to))
	for address: Dictionary in reading.get("scrolls", []):
		var surface := _reading_control(page, address, "ScrollContainer") as ScrollContainer
		if surface != null:
			surface.scroll_horizontal = int(address.x)
			surface.scroll_vertical = int(address.y)

# Suspended readers keep their original tree and controls. Capture only weak
# references and reading positions; showing one never replays an action callback.
static func reader_snapshot(window: Window) -> Dictionary:
	var focus := window.gui_get_focus_owner()
	var result := {"focus":weakref(focus) if focus != null else null, "scrolls":[]}
	for surface: ScrollContainer in window.find_children("*", "ScrollContainer", true, false):
		result.scrolls.append({"control":weakref(surface), "x":surface.scroll_horizontal, "y":surface.scroll_vertical})
	return result

static func restore_reader_controls(window: Window, reading: Dictionary) -> void:
	var focus: Control = reading.focus.get_ref() as Control if reading.get("focus") != null else null
	if is_instance_valid(focus) and window.is_ancestor_of(focus) and focus.is_visible_in_tree() and focus.focus_mode != Control.FOCUS_NONE and not (focus is BaseButton and focus.disabled):
		focus.grab_focus()
	for entry: Dictionary in reading.get("scrolls", []):
		var surface := entry.control.get_ref() as ScrollContainer
		if is_instance_valid(surface) and window.is_ancestor_of(surface):
			surface.scroll_horizontal = int(entry.x)
			surface.scroll_vertical = int(entry.y)
