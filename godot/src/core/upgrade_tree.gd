extends RefCounted
## The permanent shop, combat and the practice board share these curves.
const CAPS := {"arrow":48,"pierce":4,"power":21,"draw":16,"brick":36,"comboCap":24,"slots":3,"rerollCap":4}
const PREVIOUS_CAPS := {"arrow":24,"power":16,"draw":10,"brick":20,"comboCap":12,"slots":3,"rerollCap":4}
const TOTAL := 156
const MASTERY_GATE := 120
const MAX_RANK := 1000000000000
const BARGAIN_PRICE := 0.8
const NODES := [
	{"id":"arrow","key":"arrow","name":"箭矢伤害","short":"伤害","icon":"crosshair","step":8,"first":100,"last":355000,"col":1,"description":"提高每次命中的伤害，可叠加战斗技能加成。"},
	{"id":"pierce","key":"pierce","name":"基础穿透","short":"穿透","icon":"move-up-right","step":1,"prices":[1600,27000,112000,275000],"col":1,"description":"提升单箭穿透，密集砖阵中能击中更多目标。"},
	{"id":"power","key":"power","name":"发射速度","short":"弹速","icon":"wind","step":7,"first":75,"last":335000,"col":0,"description":"提高飞行速度，让反弹和穿透更加利落。"},
	{"id":"draw","key":"draw","name":"回弦速度","short":"回弦","icon":"timer","step":4,"first":90,"last":310000,"col":0,"description":"缩短两次发射之间的等待，基础间隔最低 0.40 秒。"},
	{"id":"brick","key":"brick","name":"碎砖收益","short":"收益","icon":"coins","step":6,"first":120,"last":380000,"col":2,"description":"增加碎砖金币，突破后下一关出现更多特殊砖。"},
	{"id":"comboCap","key":"comboCap","name":"连击加成","short":"连击","icon":"zap","step":4,"first":360,"last":325000,"col":2,"description":"同一箭连续击碎砖块时，逐块提高金币倍率。"},
	{"id":"slots","key":"slots","name":"技能槽位","short":"槽位","icon":"layers","step":1,"prices":[2400,36000,145000],"col":1,"description":"多保留一个跨关战斗技能，最多同时装备四个。"},
	{"id":"rerollCap","key":"rerollCap","name":"刷新容量","short":"刷新","icon":"refresh-cw","step":1,"prices":[950,13000,64000,170000],"col":2,"description":"提高选卡刷新上限，每升一级立即补充一次。"}
]
const MASTERY := [
	{"id":"mastery_arrow","key":"arrow","name":"伤害精通","icon":"crosshair","first":450000,"infinite":true,"step":10,"description":"持续提高基础伤害，高阶增幅逐渐放缓。"},
	{"id":"mastery_brick","key":"brick","name":"收益精通","icon":"coins","first":360000,"infinite":true,"step":10,"description":"提高所有砖块的金币收益，核心奖金独立计算。"},
	{"id":"mastery_combo","key":"comboCap","name":"连击精通","icon":"zap","first":185000,"infinite":true,"step":10,"description":"同时提高每次连击的收益和单箭倍率上限。"}
]
const MASTERY_KEYS := ["arrow","brick","comboCap"]
const PERKS := [
	{"id":"first","name":"先手","icon":"target","base":16,"stat":"首击伤害","description":"每箭首次命中普通砖，伤害提高 35%。"},
	{"id":"wind","name":"追风","icon":"wind","base":16,"stat":"弹速","description":"弹速提高 15%，适合偏爱快速反弹的打法。"},
	{"id":"gold","name":"丰收","icon":"coins","base":40,"stat":"本关核心奖金","description":"每关的核心奖金提高 35%，与连击长度无关。"},
	{"id":"swift","name":"速射","icon":"timer","base":72,"stat":"发射间隔","description":"发射间隔再缩短 10%，可突破基础间隔下限。"},
	{"id":"turn","name":"巧选","icon":"refresh-cw","base":112,"stat":"补充周期","description":"选卡刷新提前一关补充，最短每 2 关补充一次。"},
	{"id":"through","name":"连穿","icon":"move-up-right","depth":20,"stat":"后续命中伤害","description":"同一箭从第二块砖起，每次命中伤害提高 30%。"},
	{"id":"chain","name":"连胜","icon":"zap","depth":200,"stat":"三连碎砖收益","description":"单箭从第三次击碎起，每块砖的金币再增加 45%。"},
	{"id":"bloom","name":"强攻","icon":"biceps-flexed","depth":1000,"stat":"首领首击伤害","description":"每箭首次命中首领本体，伤害提高 40%。"}
]

static func find(id:String) -> Dictionary:
	for node in NODES:
		if node.id==id:return node
	for node in MASTERY:
		if node.id==id:return node
	return {}

static func perk(id:String) -> Dictionary:
	for item in PERKS:
		if item.id==id:return item
	return {}

static func count(up:Dictionary) -> int:
	var total:=0
	for key in CAPS:total+=mini(int(up.get(key,0)),CAPS[key])
	return total

static func depth(mastery:Dictionary) -> int:
	return int(mastery.get("arrow",0))+int(mastery.get("brick",0))+int(mastery.get("comboCap",0))

static func complete(up:Dictionary) -> bool:
	return count(up)==TOTAL

static func mastery_open(up:Dictionary,key:String) -> bool:
	return key in MASTERY_KEYS and int(up.get(key,0))>=CAPS[key] and count(up)>=MASTERY_GATE

static func available(up:Dictionary,node:Dictionary) -> bool:
	if node.is_empty():return false
	if node.get("infinite",false):return mastery_open(up,node.key)
	return int(up.get(node.key,0))<CAPS[node.key]

static func perk_slots(up:Dictionary) -> int:
	var n:=count(up)
	return int(n>=16)+int(n>=72)

static func unlocked(item:Dictionary,up:Dictionary,mastery:Dictionary) -> bool:
	if item.is_empty():return false
	return count(up)>=item.base if item.has("base") else depth(mastery)>=item.depth

static func arrow_damage(rank:int,mastery:int=0) -> float:
	var n:=log(1+mastery/36.0)/log(2.0)
	return 2+.72*log(1+rank/2.0)/log(2.0)+.24*(rank/8)+.92*n+.136*n*n

static func speed(rank:int,perks:Array) -> float:
	return (24+8*(1-exp(-rank/10.0))+.8*(rank/7))*(1.15 if "wind" in perks else 1.0)

static func interval(rank:int,perks:Array) -> float:
	return (100-3*rank-3*(rank/4))/100.0*(.9 if "swift" in perks else 1.0)

static func special_rate(rank:int) -> float:
	return .10+.02*(rank/6)

static func brick_value(rank:int,mastery:int=0) -> float:
	return 1+.09*rank+1.44*log(1+mastery/36.0)

static func combo_step(rank:int,mastery:int=0) -> float:
	return .25+.0125*rank+.12*log(1+mastery/36.0)

static func combo_cap(rank:int,mastery:int=0) -> float:
	return 3+rank/4+3*log(1+mastery/36.0)

static func reroll_interval(rank:int,perks:Array=[]) -> int:
	return [5,5,4,4,3][rank]-int("turn" in perks)

static func core_bonus(level:int,perks:Array) -> float:
	return round(round(240*pow(level,1.15))*(1.35 if "gold" in perks else 1.0))

static func brick_hit_scale(perks:Array,first_normal:bool,subsequent:bool) -> float:
	return (1.35 if first_normal and "first" in perks else 1.0)*(1.3 if subsequent and "through" in perks else 1.0)

static func boss_hit_scale(perks:Array,first:bool) -> float:
	return 1.4 if first and "bloom" in perks else 1.0

static func chain_scale(perks:Array,kills:int) -> float:
	return 1.45 if kills>=3 and "chain" in perks else 1.0

static func price(node:Dictionary,rank:int,scale:float=1.0) -> float:
	if node.is_empty() or rank<0:return 0
	var raw:float
	if node.get("infinite",false):
		if rank>=MAX_RANK:return 0
		raw=ceil(minf(1e15,node.first*pow(1+rank/36.0,1.15)))
	elif rank>=CAPS[node.key]:return 0
	elif node.has("prices"):raw=node.prices[rank]
	else:raw=round(node.first+(node.last-node.first)*pow(float(rank)/(CAPS[node.key]-1),2.45))
	return maxf(1,ceil(raw*scale))

static func base_cost(key:String,rank:int) -> float:
	return price(find(key),rank) if CAPS.has(key) else 0.0

static func mastery_cost(key:String,rank:int) -> float:
	for node in MASTERY:
		if node.key==key:return price(node,rank)
	return 0

## A batch is one atomic purchase. Forge skips the free rank's price, once.
## Bound work for developer wallets and imports up to 10^18 coins.
const MAX_BATCH := 10000
static func quote(node:Dictionary,rank:int,coins:float,quantity:int,scale:float,forge:bool) -> Dictionary:
	var limit:int=MAX_RANK if node.get("infinite",false) else CAPS[node.key]
	var bonus:bool=forge and node.key not in ["slots","rerollCap"] and rank+1<limit
	var amount:=0
	var cost:=0.0
	var target:=mini(limit-rank,MAX_BATCH if quantity==-1 else quantity)
	while amount<target:
		var next:=price(node,rank+amount,scale)
		if quantity==-1 and amount>0 and cost+next>coins:break
		cost+=next
		amount+=2 if amount==0 and bonus else 1
	return {"gain":amount,"cost":cost,"forge":bonus,"affordable":amount>0 and cost<=coins}

static func metrics(key:String,rank:int,mastery:int=0,perks:Array=[]) -> Array:
	var digits:=2 if mastery==0 else 4 if mastery<1000 or (key!="comboCap" and mastery<10000) else 6 if mastery<100000 else 9 if mastery<100000000 else 13
	match key:
		"power":return [["弹速","%.2f" % speed(rank,perks)]]
		"arrow":return [["基础伤害",String.num(arrow_damage(rank,mastery),digits)]]
		"pierce":return [["基础穿透",str(2+rank)]]
		"brick":return [["碎砖收益","×"+String.num(brick_value(rank,mastery),digits)],["特殊砖率","%.0f%%" % (100*special_rate(rank))]]
		"draw":return [["发射间隔",String.num(interval(rank,perks),3)+" 秒"]]
		"comboCap":return [["每连击增幅","+"+String.num(combo_step(rank,mastery),maxi(4,digits))],["倍率上限","×"+String.num(combo_cap(rank,mastery),digits)]]
		"slots":return [["技能槽",str(1+rank)]]
		"rerollCap":return [["刷新容量",str(1+rank)],["补充周期","每 %d 关" % reroll_interval(rank,perks)]]
	return []

static func perk_metric(id:String,up:Dictionary,mastery:Dictionary,perks:Array,level:int) -> String:
	var damage:=arrow_damage(up.arrow,mastery.arrow)
	match id:
		"wind":return "%.2f" % speed(up.power,perks)
		"gold":return str(int(core_bonus(level,perks)))
		"swift":return String.num(interval(up.draw,perks),3)+" 秒"
		"turn":return "每 %d 关" % reroll_interval(up.rerollCap,perks)
		"chain":return "×"+String.num((1+2*combo_step(up.comboCap,mastery.comboCap))*chain_scale(perks,3),3)
		"bloom":return "%.2f" % (damage*boss_hit_scale(perks,true))
	return "%.2f" % (damage*brick_hit_scale(perks,id=="first",id=="through"))
