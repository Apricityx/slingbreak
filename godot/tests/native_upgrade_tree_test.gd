extends SceneTree
const Sim=preload("res://src/core/simulation.gd")
const Upgrades=preload("res://src/core/upgrade_tree.gd")
const Progress=preload("res://src/core/progress.gd")
const FX=preload("res://src/ui/upgrade_tree_fx.gd")
var failures:=0
var checks:=0

func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(message)

func fresh() -> RefCounted:
	var g:=Sim.new();g.start(1234);g.phase="ready";g.state.draft=null;g.state.skills={};g.state.coins=1e9
	return g

func run() -> void:
	var g:=fresh()
	var rng_state:int=g.rng.state
	check(g.upgrade_nodes().size()==11,"eight foundation nodes and three endless nodes in live snapshot")
	check(not g.buy("arrow","mastery_arrow"),"endless purchase cannot bypass the individual mastery gate")
	check(not g.buy("draw","draw",3),"unsupported quantity rejects direct command")
	check(not g.buy("power","arrow"),"mismatched family rejects direct command")
	check(not g.buy("power","missing"),"unknown node rejects direct command")
	g.state.coins=74;check(not g.buy("power") and g.state.coins==74,"insufficient balance never partially deducts")
	g.state.coins=75;check(g.buy("power") and g.state.coins==0,"exact balance buys once")
	check(not g.buy("power") and g.state.up.power==1,"double click cannot overdraw")
	g.state.coins=1e9;g.paused=true;check(not g.buy("power"),"paused transaction rejected")
	g.paused=false;g.phase="flying";check(not g.buy("power"),"flying transaction rejected")
	g.phase="ready"
	var purchases:=1
	var spent:=75.0
	var made_progress:=true
	while made_progress:
		made_progress=false
		for node in Upgrades.NODES:
			if not Upgrades.available(g.state.up,node):continue
			var before:float=g.state.coins;var price:float=g.cost(node.key)
			check(price>0 and is_finite(price),"finite positive price: "+node.id)
			check(g.buy(node.key,node.id),"reachable purchase: "+node.id)
			check(is_equal_approx(before-g.state.coins,price),"exactly one price charged: "+node.id)
			made_progress=true;purchases+=1;spent+=price
	check(purchases==156,"all 156 ranks reachable without deadlocks")
	for key in Upgrades.CAPS:
		check(g.state.up[key]==Upgrades.CAPS[key] and not g.buy(key),"cap enforced for "+key)
	check(g.rng.state==rng_state,"buying never consumes gameplay RNG")
	check(g.upgrade_nodes().filter(func(n):return not n.infinite).all(func(n):return n.complete),"every foundation node completes")
	check(g.snapshot().masteryUnlocked,"completing all foundations unlocks the endless orbit")
	check(spent==15876154,"whole-tree cost stays within model budget")
	check(is_equal_approx(g.draw_interval(),.4) and g.penetration()==6,"bounded fire rate and penetration")
	check(g.damage()>6.78 and g.damage()<6.79 and g.speed()<34,"legendary arrow ranks retain meaningful damage and bounded speed")
	var exported:Dictionary=g.export_progress();check(Progress.valid(exported),"completed tree exports valid progress")
	var restored:=Sim.new();restored.start(9,JSON.parse_string(JSON.stringify(exported)))
	check(restored.state.up==g.state.up,"ranks survive JSON reload")
	restored.dispose();g.dispose()
	g=fresh();g.state.up=Upgrades.CAPS.duplicate();g.state.coins=1e15;g.state.level=100
	var base:float=g.base_damage();var income:float=g.reward("normal",1);var cap:float=g.combo_cap()
	var original:Dictionary=g.state.up.duplicate();rng_state=g.rng.state
	for node in Upgrades.MASTERY:
		var last_price:=0.0
		for rank_index in range(125):
			var price:float=g.mastery_cost(node.key);var coins:float=g.state.coins
			check(is_finite(price) and price>last_price,"endless prices rise without exponential overflow")
			check(g.buy(node.key,node.id),"endless ranks remain purchasable beyond 100")
			check(g.state.mastery[node.key]==rank_index+1 and is_equal_approx(coins-g.state.coins,price),"endless transaction charges exactly once")
			last_price=price
	check(g.base_damage()>base+2.62 and g.base_damage()<base+2.63,"125 endless damage ranks grow without linear runaway")
	var arrow:RefCounted=g.launch(g.origin,Vector2.UP*30)
	check(is_equal_approx(arrow.damage,g.damage()),"new arrows use the ascended damage")
	check(g.reward("normal",1)>income*1.50 and g.reward("normal",1)<income*1.52,"endless income grows with diminishing returns in real brick rewards")
	check(g.combo_cap()>cap+4.49 and g.combo_cap()<cap+4.50 and g.multiplier(10000)==g.combo_cap(),"diminishing endless cap reaches the real combo multiplier")
	check(g.combo_step()>.72 and g.combo_step()<.73 and g.cap_kills()<=26,"endless combo growth remains reachable on actual boards")
	check(g.state.up==original and g.rng.state==rng_state,"endless ranks neither rewrite legacy ranks nor consume RNG")
	check(g.penetration()==6 and is_equal_approx(g.draw_interval(),.4) and g.slots==4 and g.reroll_cap()==5,"mechanical limits remain stable after ascension")
	var saved:Dictionary=g.export_progress();check(Progress.valid(saved),"endless progress validates")
	restored=Sim.new();restored.start(47,JSON.parse_string(JSON.stringify(saved)));restored.phase="ready"
	check(restored.state.mastery==g.state.mastery and is_equal_approx(restored.base_damage(),g.base_damage()),"endless ranks and combat gains survive JSON reload")
	var price:float=restored.mastery_cost("arrow");restored.state.coins=price-1
	check(not restored.buy("arrow","mastery_arrow") and restored.state.coins==price-1,"unaffordable endless purchase is atomic")
	restored.state.coins=price;check(restored.buy("arrow","mastery_arrow") and restored.state.coins==0,"exact endless balance succeeds")
	check(not restored.buy("arrow","mastery_arrow"),"repeated endless click cannot overdraw")
	restored.state.coins=1e9;restored.paused=true;check(not restored.buy("brick","mastery_brick"),"paused endless purchase rejected")
	restored.paused=false;restored.phase="flying";check(not restored.buy("brick","mastery_brick"),"flying endless purchase rejected")
	restored.dispose()
	for invalid in [-1,1.5,INF,"3"]:
		var bad:Dictionary=saved.duplicate(true);bad.state.mastery.arrow=invalid;check(not Progress.valid(bad),"invalid endless rank rejected")
	var bad:Dictionary=saved.duplicate(true);bad.state.up.arrow=47;check(not Progress.valid(bad),"import cannot grant endless ranks before maxing that stat")
	bad=saved.duplicate(true);bad.state.mastery.power=1;check(not Progress.valid(bad),"unknown endless family rejected")
	for key in Upgrades.MASTERY_KEYS:
		g.state.coins=1e18
		g.state.mastery[key]=1000000000
		check(is_finite(g.mastery_cost(key)) and g.mastery_cost(key)<=1e15,"extreme endless costs remain finite and payable")
		check(g.buy(key,Upgrades.MASTERY.filter(func(n):return n.key==key)[0].id),"large endless ranks do not hit a gameplay cap")
	check(Progress.valid(g.export_progress()),"large endless ranks remain saveable")
	check(g.cap_kills()<=26,"extreme endless combo still gives useful per-kill gains")
	g.dispose()
	g=fresh();g.state.skills={"forge":1};g.state.up.power=2
	price=g.cost("power");var coins:float=g.state.coins
	check(g.buy("power") and g.state.up.power==4,"forge grants the second rank")
	check(g.state.skillRuntime.forge and is_equal_approx(coins-g.state.coins,price),"forge is one transaction and consumed once")
	check(g.buy("power") and g.state.up.power==5,"independent upgrades have no branch gates")
	g.state.skills={"bargain":1};g.state.up.arrow=0
	check(g.cost("arrow")==80 and g.buy("arrow"),"bargain applies 20 percent discount")
	g.state.up=Upgrades.CAPS.duplicate();g.state.skills={"bargain":1,"forge":1};g.state.skillRuntime.forge=false
	check(g.mastery_cost("arrow")==360000,"bargain discounts endless price")
	coins=g.state.coins
	check(g.buy("arrow","mastery_arrow") and g.state.mastery.arrow==2 and g.state.coins==coins-360000,"forge grants two endless ranks in one paid transaction")
	check(g.buy("arrow","mastery_arrow") and g.state.mastery.arrow==3,"endless forge consumes only one charge per level")
	g.dispose()
	g=fresh();g.state.up={"power":10000,"arrow":10000,"brick":10000,"draw":9,"comboCap":10000,"slots":3,"rerollCap":4}
	var legacy:Dictionary=g.export_progress();legacy.state.erase("upgradeVersion");legacy.state.erase("perks")
	check(Progress.valid(legacy),"legacy over-cap ranks remain importable")
	legacy.state.erase("mastery")
	restored=Sim.new();restored.start(9,legacy);restored.phase="ready"
	check(restored.state.up.power==Upgrades.CAPS.power and restored.cost("power")==0 and not restored.buy("power"),"legacy over-cap ranks become completed foundations")
	check(restored.state.up.pierce==4 and restored.penetration()==6,"old arrow penetration is retained")
	check(restored.buy("draw") and restored.state.up.draw==16,"partly bought legacy draw can still be completed")
	check(restored.state.mastery=={"arrow":0,"brick":0,"comboCap":0} and restored.buy("arrow","mastery_arrow"),"old saves without mastery gain three zero ranks")
	restored.dispose()
	legacy.state.up=Upgrades.PREVIOUS_CAPS.duplicate();legacy.state.mastery={"arrow":35,"brick":20,"comboCap":9}
	restored=Sim.new();restored.start(9,legacy)
	check(restored.state.up==Upgrades.CAPS and restored.state.mastery.arrow==105 and restored.state.mastery.brick==60 and restored.state.mastery.comboCap==27,"completed seven-stat save retains logarithmic mastery progress")
	var again:=Sim.new();again.start(12,JSON.parse_string(JSON.stringify(restored.export_progress())))
	check(again.state.up==restored.state.up and again.state.mastery==restored.state.mastery and again.state.coins==legacy.state.coins,"migration runs only once and preserves wallet")
	again.dispose();restored.dispose();g.dispose()
	_batches();_perks()
	var fx:=FX.new();root.add_child(fx);fx.set_process(false)
	for i in range(40):fx.fire(Vector2.ZERO,Color.GOLD,2);fx.connect_path(Vector2.ZERO,Vector2.ONE,Color.GOLD)
	check(fx.bursts.size()==8 and fx.paths.size()==12,"FX queues bounded under rapid purchases")
	fx.advance(1.2);check(fx.bursts.is_empty() and fx.paths.is_empty(),"FX tails expire completely")
	fx.reduced=true;fx.fire(Vector2.ZERO,Color.GOLD,2);check(fx.bursts.size()==1,"reduced motion preserves confirmation")
	fx.reset();check(fx.bursts.is_empty() and fx.clock==0,"FX reset clears transient state")
	fx.queue_free();await process_frame
	print("Upgrade tree: %d checks, %d failures; %d ranks, total cost %.0f" % [checks,failures,purchases,spent]);quit(1 if failures else 0)

func _batches() -> void:
	var g:=fresh()
	g.state.coins=49939;g.state.up.arrow=15
	check(g.cost("arrow")==21722 and not g.buy("arrow","arrow",5) and g.state.coins==49939,"prototype checkpoint and unaffordable batch")
	check(g.buy("arrow","arrow",-1) and g.state.up.arrow==17 and g.state.coins<g.cost("arrow"),"maximum buys precisely the affordable ranks")
	check(g.undo_upgrade() and g.state.coins==49939 and g.state.up.arrow==15,"one undo restores whole batch")
	g.state.skills={"bargain":1,"forge":1};g.state.coins=1e7
	var before:float=g.state.coins
	var expected:float=g.cost("power",0)+g.cost("power",2)+g.cost("power",3)+g.cost("power",4)
	check(g.buy("power","power",5) and g.state.up.power==5 and before-g.state.coins==expected,"+5 includes only one forge rank and discounts each paid rank")
	check(g.undo_upgrade() and not g.state.skillRuntime.forge and g.state.coins==before,"undo restores forge entitlement")
	g.state.rerolls=0
	check(g.buy("rerollCap","",5) and g.state.rerolls==4 and not g.state.skillRuntime.forge,"multiple capacity ranks each grant one refresh")
	check(g.undo_upgrade() and g.reroll_cap()==1 and g.state.rerolls==0,"undo restores refresh capacity and stock")
	g.state.up=Upgrades.CAPS.duplicate();g.state.up.brick=0
	check(Upgrades.count(g.state.up)==120 and g.buy("arrow","mastery_arrow") and not g.buy("brick","mastery_brick"),"only maxed families open at the 120-rank threshold")
	check(Progress.valid(g.export_progress()),"partial mastery gate permits reload")
	g.state.up.draw-=1
	check(not Progress.valid(g.export_progress()) and not g.buy("arrow","mastery_arrow"),"119 levels cannot grant mastery")
	g.state.up=Upgrades.CAPS.duplicate();g.state.mastery.arrow=Upgrades.MAX_RANK-1;g.state.coins=1e18;g.state.skillRuntime.forge=false
	check(g.buy("arrow","mastery_arrow",-1) and g.state.mastery.arrow==Upgrades.MAX_RANK and not g.buy("arrow","mastery_arrow"),"even max + forge cannot exceed save limit")
	g.dispose()

func _perks() -> void:
	var g:=fresh();g.variants.reset()
	check(not g.equip_perk("first") and not g.equip_perk("bad"),"unknown and locked perks rejected")
	g.state.up.arrow=16
	check(g.equip_perk("wind") and not g.equip_perk("first"),"one slot at 16 ranks")
	check(is_equal_approx(g.speed(),27.6) and g.equip_perk("first","wind") and g.speed()==24,"swap applies passives immediately")
	g.state.up=Upgrades.CAPS.duplicate()
	check(not g.equip_perk("through"),"mastery perk remains locked before milestone")
	g.state.mastery.arrow=20
	check(g.equip_perk("through"),"perks can fill both slots")
	var a:RefCounted=g.launch(g.origin,Vector2.UP*30)
	var b:RefCounted=g.make_brick({"x":250,"y":200,"hp":200})
	g.skills.projectile_hit(b,a)
	check(is_equal_approx(b.hp,200-a.damage*1.35),"first normal impact uses first-strike damage")
	g.skills.projectile_hit(b,a)
	check(is_equal_approx(b.hp,200-a.damage*(1.35+1.3)),"subsequent contacts receive only the through bonus")
	var exported:Dictionary=g.export_progress()
	var back:=Sim.new();back.start(1,JSON.parse_string(JSON.stringify(exported)))
	check(back.state.perks==g.state.perks and back.upgrade_history.is_empty(),"equipped perks persist, undo history stays local")
	back.dispose()
	for invalid in [["first","first"],["chain"],["unknown"],["first","wind","gold"],"wind"]:
		exported.state.perks=invalid;check(not Progress.valid(exported),"invalid perk loadout rejected")
	g.state.level=50;var bonus:float=g.bonus()
	check(g.equip_perk("gold","through") and g.bonus()==round(bonus*1.35),"harvest applies to the real core payout")
	check(g.equip_perk("swift","gold") and is_equal_approx(g.draw_interval(),.36),"swift reduces the capped draw interval")
	check(g.equip_perk("turn","swift") and g.reroll_interval()==2,"refresh perk changes interval")
	g.state.mastery.arrow=1000
	var reward:float=g.reward("normal",3);var second:float=g.reward("normal",2)
	check(g.equip_perk("chain","turn") and g.reward("normal",3)==round(reward*1.45) and g.reward("normal",2)==second,"chain begins with the third kill")
	check(g.equip_perk("bloom","chain"),"late boss perk can replace another perk")
	g.state.bossOverride={"level":50,"boss":"forge"};g.bosses.start(false)
	var hp:float=g.bosses.fight.hp
	g.bosses.strike(a,g.origin,1.0)
	check(is_equal_approx(hp-g.bosses.fight.hp,a.damage*1.4),"first boss strike gains 40 percent")
	g.time+=.2;hp=g.bosses.fight.hp;g.bosses.strike(a,g.origin,1.0)
	check(is_equal_approx(hp-g.bosses.fight.hp,a.damage),"later boss strikes do not repeat the bonus")
	g.dispose()
