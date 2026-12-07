'use strict';
process.env.CD_MODES_HERITES='1'; // Anciens modes de carrière (non-Monde) : test à migrer vers le mode Monde.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),{spawnSync}=require('node:child_process');
const godot=process.env.CD_GODOT_EXE||process.env.CD_GODOT_EXECUTABLE;
if(!godot){console.log('SKIP native-relationships-ui.cjs : SDK Godot absent (CD_GODOT_EXE ou CD_GODOT_EXECUTABLE) ; réception native non exécutée.');process.exit(0);}
const root=fs.mkdtempSync(path.join(require('node:os').tmpdir(),'native-relationships-ui-')),script=path.join(root,'relations.gd');
const flow=path.resolve(__dirname,'helpers/contextual_flow.gd').replace(/\\/g,'/');
fs.writeFileSync(script,`extends SceneTree
const ContextualFlow = preload("${flow}")
var app: Control
var failures: Array[String] = []
var checks := 0
func _initialize() -> void: call_deferred("run")
func check(value: bool, text: String) -> void:
 checks += 1
 if not value: failures.append(text); printerr("FAIL: ", text)
func named(node: Node, id: String) -> Node:
 if str(node.name) == id: return node
 for child in node.get_children():
  var result := named(child, id)
  if result != null: return result
 return null
func wait_model() -> void:
 var until := Time.get_ticks_msec() + 30000
 while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
 check(not app.waiting and not app.model.is_empty(), "Réponse du vrai worker")
 for i in 4: await process_frame
func command(id: String, payload: Dictionary = {}) -> void:
 app._command(id, payload)
 await wait_model()
 check(app.bridge.last_response_ok, id + " : " + app.last_error)
func press(id: String) -> void:
 var b: Button = named(app, id)
 check(b != null and not b.disabled, "Contrôle disponible " + id)
 if b == null or b.disabled: return
 b.grab_focus()
 await process_frame
 check(b.has_focus(), "Focus clavier " + id)
 b.pressed.emit()
 await wait_model()
 check(app.bridge.last_response_ok, "Décision réelle " + id + " : " + app.last_error)
func render(route: String) -> void:
 app._navigate(route)
 for i in 5: await process_frame
func capture(id: String) -> void:
 if DisplayServer.get_name() == "headless": return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(OS.get_environment("CD_RELATIONS_CAPTURES").path_join(id + ".png")) == OK, "Capture " + id)
func run() -> void:
 app = load("res://main.tscn").instantiate()
 root.add_child(app)
 await wait_model()
 app.timer.stop()
 await command("new_career", {"mode":"common", "club":29})
 # Une carrière neuve ouvre d'abord son rendez-vous de direction : tant qu'il n'est pas traité, le moteur refuse les décisions.
 await ContextualFlow.settle_club_meetings(app, self, check)
 if not failures.is_empty():
  print("RELATIONS UI : démarrage refusé ; contrôles de vues non exécutés")
  app.bridge.stop()
  quit(1)
  return
 for resolution in [Vector2i(1280,720), Vector2i(1600,900), Vector2i(1920,1080)]:
  root.size = resolution
  if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(resolution)
  for route in ["Vestiaire", "Rivalités"]:
   await render(route)
   var page: Control = named(app, "CarnetRelations" if route == "Vestiaire" else "CarnetMonde")
   # À partir de 1920 x 1080, le Vestiaire est la scène dédiée « ImmersiveLockerRoom » (locker_canvas.gd).
   if page == null and route == "Vestiaire": page = named(app, "ImmersiveLockerRoom")
   check(page != null, "Vue composée " + route)
   if page != null:
    check(page.get_global_rect().end.x <= app.size.x + 1 and page.get_global_rect().end.y <= app.size.y + 1, "Bornes " + route + " " + str(resolution))
    # Plancher proportionnel : 28 px (peau compacte) ou 36 px de référence à 2560 de large, réduit avec la scène dédiée.
    var minimum_height: float = minf(26.0, 36.0 * app.size.x / 2560.0)
    for b in page.find_children("*", "Button", true, false):
     # Seuil proportionnel plafonné à 26 px (et non 40) : la peau compacte impose 28 px (game_skin.gd) et les pages dédiées sont des
     # canevas mis à l'échelle (206 x 39,75 à 1920 ; 137 x 26,5 à 1280), jamais plus petits que ce plancher.
     if not b.disabled: check(b.focus_mode == Control.FOCUS_ALL and b.size.y >= minimum_height, "Action clavier et taille " + b.name + " · focus " + str(b.focus_mode) + " · taille " + str(b.size) + " · " + str(resolution))
   await capture(route + "-" + str(resolution.x))
 # Les actions interactives ci-dessous vivent dans la page compacte (la scène dédiée 1920 x 1080 n'a pas ces contrôles nommés).
 root.size = Vector2i(1280,720)
 await render("Vestiaire")
 var id: String = str(app.model.clubLife.relationships.event.playerId)
 var before: int = int(app.model.clubLife.relationships.players.filter(func(p): return p.id == id)[0].score)
 await press("LockerDecision_ecouter")
 check(app.model.clubLife.relationships.event == null, "Événement soldé dans le vrai état")
 check(int(app.model.clubLife.relationships.players.filter(func(p): return p.id == id)[0].score) == mini(95, before + 4), "Satisfaction réellement modifiée")
 # Choisir un joueur : « +N » ouvre la petite fenêtre du groupe, un portrait choisit et la referme.
 var second: String = str(app.model.clubLife.relationships.players[1].id)
 var tous: Button = named(app, "RelationshipAllPortraits")
 if tous != null: tous.pressed.emit()
 for i in 3: await process_frame
 var fenetre: Node = named(app, "RelationshipPortraitsWindow")
 var portrait: Button = named(fenetre if fenetre != null else app, "RelationshipPortrait_" + second)
 check(portrait != null, "Portrait du joueur dans la rangée ou la petite fenêtre")
 if portrait != null: portrait.pressed.emit()
 for i in 5: await process_frame
 check(str(app.management_ui.relationships.playerId) == second, "Portrait choisi")
 # Discussion (lot 3) : la carte « Discuter » (ou « Le recevoir » si le joueur a demandé à te voir) ouvre le panneau de droite,
 # le même écran que l'entretien ; un clic sur une phrase la dit (vrai moteur).
 var discuter: Button = named(app, "DiscussionOuvrir")
 if discuter == null: discuter = named(app, "ConversationOuvrir")
 check(discuter != null, "Carte Discuter")
 if discuter != null: discuter.pressed.emit()
 for i in 3: await wait_model()
 for i in 3: await process_frame
 var phrases: Array = app.find_children("ConversationPhrase_*", "Button", true, false)
 check(phrases.size() == 3, "Trois phrases selon la situation")
 if not phrases.is_empty(): await press(str(phrases[0].name))
 for i in 5: await process_frame
 check(str(app.management_ui.relationships.playerId) == second, "Joueur sélectionné conservé après décision")
 check(not bool(app.model.clubLife.relationships.players[1].conversationAvailable), "Discussion de la semaine faite dans le vrai état")
 check(named(app, "ConversationBulleLui2") != null, "Réponse du joueur dans le fil")
 # Fin de la conversation (scène obligatoire : on ne sort qu'une fois finie), puis « Fermer ».
 for i in 6:
  if named(app, "ConversationFermer") != null: break
  var libres: Array = app.find_children("ConversationPhrase_*", "Button", true, false).filter(func(b: Button): return not b.disabled)
  if libres.is_empty(): break
  await press(str(libres[0].name))
  for k in 5: await process_frame
 check(named(app, "ConversationFermer") != null, "Conversation finie : bouton Fermer")
 if named(app, "ConversationFermer") != null: named(app, "ConversationFermer").pressed.emit()
 for i in 3: await process_frame
 await press("Promise_rotation")
 check(app.model.clubLife.relationships.players[1].promise.target == "rotation", "Promesse réelle du joueur sélectionné")
 await press("DuoAction_duo")
 check(app.model.clubLife.relationships.pairs.size() == 1, "Duo réel")
 await command("auto_lineup")
 # Calendrier quotidien : coup d'envoi le jour du match seulement, causerie d'avant-match, puis clôture de la semaine.
 if not await ContextualFlow.prepare_match_day(app, self, check):
  app.bridge.stop()
  quit(1)
  return
 var previous_week: int = int(app.model.meta.week)
 await command("begin_match")
 await ContextualFlow.skip_talk(app, self, "pre", check)
 await command("delegate")
 await command("finish_round")
 await ContextualFlow.finish_match_week(app, self, check, previous_week)
 await render("Rivalités")
 check(app.model.clubLife.clubWorld.events.size() == 15, "Quinze résultats réellement observés")
 for resolution in [Vector2i(1280,720), Vector2i(1600,900), Vector2i(1920,1080)]:
  root.size = resolution
  if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(resolution)
  await render("Rivalités")
  await capture("Rivalités-resultats-" + str(resolution.x))
 print("RELATIONS UI : ", checks, " contrôles ; ", failures.size(), " échec(s)")
 app.bridge.stop()
 quit(0 if failures.is_empty() else 1)
`);
const result=spawnSync(godot,[...(process.env.CD_RELATIONS_GRAPHICS==='1'?[]:['--headless']),'--max-fps','120','--path','native/godot','--script',script],{cwd:path.resolve(__dirname,'..'),env:{...process.env,CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_SELF_TEST:'0',CD_GODOT_DATA_DIR:path.join(root,'profile'),CD_RELATIONS_CAPTURES:root},encoding:'utf8',windowsHide:true,timeout:180000});
const output=(result.stdout||'')+(result.stderr||'');fs.writeFileSync(path.join(root,'godot.log'),output);console.log(output.trim());console.log('Preuves UI : '+root);
if(result.error)throw result.error;assert.equal(result.status,0,output);assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error|ERROR:/);
