extends SceneTree
## Real pointer routing on the production phone canvas and persistent shop state.
const Rules=preload("res://src/core/upgrade_tree.gd")
var failures:=0
var app:Node
var checks:=0

func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(message)

func click(control:Control) -> void:
	var point:Vector2=control.get_global_transform()*(control.size/2)
	var motion:=InputEventMouseMotion.new();motion.position=point;root.push_input(motion)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new();event.position=point;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed;root.push_input(event)
	await process_frame

func capture(title:String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../agent-tmp/godot/checks/shop-"+title+".png")

func touch(control:Control) -> void:
	# Input.parse_input_event takes window pixels, including the letterbox.
	var point:=root.get_final_transform()*control.get_global_transform_with_canvas()*(control.size*.5)
	for pressed in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.position=point;event.pressed=pressed;event.index=0
		Input.parse_input_event(event)
		await process_frame
	await process_frame

func portrait_touch(tree:Control,g:RefCounted) -> void:
	g.state.skills={};g.state.up.power=0;g.state.coins=10000
	app.session.command("configure",{"theme":"light","performanceMode":true})
	var original:=root.size
	for dimensions in [Vector2i(320,568),Vector2i(390,844),Vector2i(430,932)]:
		root.size=dimensions
		for i in range(7):await process_frame
		await touch(tree.buttons.power)
		check(tree.selected=="power","touch selects the correct stat at "+str(dimensions))
		var rank:int=g.state.up.power
		var balance:float=g.state.coins
		var price:float=g.cost("power")
		var shots:int=g.shots
		await touch(tree.practice)
		check(tree.practice.remaining.back()<g.base_hp() and not app.arena.dragging and g.shots==shots and g.state.coins==balance,"touch stays on practice board at "+str(dimensions))
		await touch(tree.buy)
		check(g.state.up.power==rank+1 and g.state.coins==balance-price,"touch buys one rank at "+str(dimensions))
		await touch(tree.buttons.arrow)
	root.size=original

func run() -> void:
	app=load("res://scenes/main.tscn").instantiate();app.set_meta("test_mode",true);root.add_child(app)
	await process_frame
	var ui:Control=app.interface;var g:RefCounted=app.session.runtime
	g.state.draft=null;g.state.skillChosenLevel=1;g.state.skills={};g.phase="ready";g.state.level=29
	ui._close_all()
	for mode in ["light","dark"]:
		for reduced in [false,true]:
			g.state.up={"arrow":15,"pierce":1,"power":7,"draw":5,"brick":11,"comboCap":8,"slots":1,"rerollCap":2}
			g.state.coins=49939;g.state.perks=[]
			app.session.command("configure",{"theme":mode,"performanceMode":reduced})
			await click(ui.hud_nodes.market);await create_timer(.85).timeout;await process_frame
			var tree:Control=ui.modal_content.find_child("UpgradeTree",true,false)
			check(tree!=null and tree.buttons.size()==19,"production shop contains all three pages")
			check(not app.arena.is_processing_unhandled_input(),"shop owns unhandled keyboard and touch input")
			check(ui.panel.size==Vector2(412,915) and ui.panel.position.length()<.1,"shop fills the phone canvas %s" % ui.panel.get_rect())
			check(tree.buy.size.y>=48 and tree.buy.get_rect().end.y<=915 and tree.practice.size.y>200,"purchase and practice fit on one page")
			check(tree.selected=="arrow" and tree.deal.cost==21722,"default arrow selection uses the prototype quote")
			await capture(mode+("-reduced" if reduced else ""))
			var before:Dictionary=g.export_progress().state
			var rng_state:int=g.rng.state
			await click(tree.practice);tree.practice.advance(.5)
			check(tree.practice.remaining.back()<g.base_hp() and g.export_progress().state==before and rng_state==g.rng.state,"trial does not spend, advance RNG or touch the current board")
			await click(tree.buttons.power)
			check(tree.selected=="power" and tree.buy.name=="Buy_power" and g.state.coins==49939,"node selects without spending")
			var price:float=g.cost("power")
			await click(tree.buy)
			check(g.state.up.power==8 and g.state.coins==49939-price,"real click buys exactly one rank")
			check(tree.effects.bursts.size()>0 and tree.selected=="power" and not tree.undo.disabled,"confirmation retains selection and enables undo")
			await click(tree.undo)
			check(g.state.coins==49939 and g.state.up.power==7 and tree.undo.disabled,"undo returns the precise balance")
			await click(tree.buttons.arrow);await click(tree.quantities[1])
			check(tree.buy.disabled and tree.deal.gain==5,"insufficient +5 is disabled")
			await click(tree.quantities[2]);await click(tree.buy)
			check(g.state.up.arrow==17 and g.state.coins<g.cost("arrow"),"maximum buys only affordable ranks")
			await click(tree.undo)
			var baseline:float=tree.buy.position.y
			await click(tree.stages[1])
			check(tree.shown_stage==1 and tree.buttons.first.visible and not tree.buttons.arrow.visible,"perks share the same space")
			await click(tree.buy)
			check(g.state.perks==["first"] and tree.buy.text=="卸下特性","first perk takes an unlocked slot")
			await click(tree.buttons.wind);await click(tree.buy)
			check(tree.overlay!=null and g.state.perks==["first"],"replacement waits for explicit choice")
			if tree.overlay!=null:await click(tree.overlay.find_child("Replace_first",true,false))
			check(g.state.perks==["wind"] and tree.overlay==null,"replacement updates production loadout")
			await click(tree.stats_button);await process_frame
			check(tree.overlay!=null,"all stats opens")
			await click(tree.overlay.find_child("Dismiss",true,false))
			check(tree.overlay==null and tree.buy.position.y==baseline,"closing details preserves purchase location")
			await click(tree.stages[2])
			tree.buttons.mastery_brick.grab_focus();await process_frame
			check(tree.selected=="mastery_brick" and tree.buy.text=="前往基础强化","keyboard selection shows the mastery gate")
			g.state.coins+=1;app.session.command("snapshot")
			check(tree.shown_stage==2 and tree.selected=="mastery_brick" and tree.buy.position.y==baseline,"wallet updates retain page and selection")
			await click(tree.buy)
			check(tree.shown_stage==0 and tree.selected=="brick","locked mastery leads directly to its foundation")
			await click(tree.theme_button)
			check(tree.selected=="brick" and ui.modal_content.get_node("UpgradeTree")==tree and g.theme!=mode,"theme change keeps selected stat and page")
			await click(tree.close)
			check(app.arena.is_processing_unhandled_input(),"return restores battlefield input")
			check(ui.modal_kind=="" and g.upgrade_history.is_empty() and not g.undo_upgrade(),"returning to play retires shop receipts")
			await create_timer(.3).timeout
	g.state.up=Rules.CAPS.duplicate();g.state.coins=2000000
	app.session.command("snapshot");ui._shop();await create_timer(.65).timeout
	var tree:Control=ui.modal_content.find_child("UpgradeTree",true,false)
	check(tree.shown_stage==2 and not tree.buy.disabled,"completed save opens directly on mastery")
	await click(tree.buttons.mastery_arrow);await click(tree.buy)
	check(g.state.mastery.arrow==1 and tree.items.mastery_arrow.rank==1 and tree.shown_stage==2,"mastery purchase retains selection")
	g.state.mastery={"arrow":10000,"brick":10000,"comboCap":10000};g.state.skills={"forge":1,"bargain":1};g.state.skillRuntime.forge=false;g.state.coins=1e14
	app.session.command("snapshot");await process_frame
	for id in ["mastery_brick","mastery_combo","mastery_arrow"]:
		await click(tree.buttons[id])
		check(tree.buy.text.contains("+2") and tree.buy.get_rect().end.x<=392,"late-game forge purchase fits the available width")
		var item:Dictionary=tree.items[id]
		check(item.before[0][1]!=item.after[0][1],"marginal gains remain readable")
	var before:int=g.state.mastery.arrow;var coins:float=g.state.coins;var price:float=g.mastery_cost("arrow")
	await click(tree.buy)
	check(g.state.mastery.arrow==before+2 and g.state.coins==coins-price,"late-game click matches forge preview and discounted price")
	await capture("endless")
	g.state.mastery={"arrow":0,"brick":0,"comboCap":0};g.state.up.rerollCap=2;g.state.rerolls=0
	app.session.command("snapshot");await click(tree.stages[0]);await click(tree.buttons.rerollCap);await click(tree.buy)
	check(g.state.rerolls==1 and tree.items.rerollCap.before[1][1]=="每 4 关","capacity purchase gives a charge and displays the refill interval")
	await click(tree.buy)
	check(g.state.rerolls==2 and tree.items.rerollCap.before[1][1]=="每 3 关","final capacity rank improves the actual refill interval")
	await capture("refresh")
	if DisplayServer.get_name()!="headless":await portrait_touch(tree,g)
	app.audio.shutdown();app.queue_free();await process_frame
	print("Upgrade GUI: %d checks, %d failures" % [checks,failures]);quit(1 if failures else 0)
