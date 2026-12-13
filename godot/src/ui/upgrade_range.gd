extends Button
## A practice target, deliberately detached from the live simulation. Only the
## centre column takes hits. Permanent stats include perks, never draft skills.
const Rules=preload("res://src/core/upgrade_tree.gd")
const ROWS:=["..ooooo..",".oXoooYo.","ooooooooo","oBoooooPo",".oo.o.oo.","....o...."]
const TYPES:={"o":"normal","X":"frost","Y":"lightning","B":"bomb","P":"prism"}
const ICONS:={"X":"snowflake","Y":"zap","B":"bomb","P":"git-fork"}
var v:RefCounted
var palettes:Dictionary
var frame:Dictionary
var remaining:Array=[]
var targets:Array=[]
var elapsed:=0.0
var flight:=0.0
var cooldown:=0.0
var landed:=false
var first_damage:=0.0
var subsequent_damage:=0.0
var hp:=0.0

func setup(visuals:RefCounted) -> void:
	v=visuals
	palettes=JSON.parse_string(FileAccess.get_file_as_string("res://assets/palettes.json"))
	name="Trial";tooltip_text="试射永久属性，不消耗资源，不计战斗技能"
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus"]:add_theme_stylebox_override(state,StyleBoxEmpty.new())
	pressed.connect(shoot)
	set_process(false)

func refresh(value:Dictionary) -> void:
	var changed:bool=frame.is_empty() or frame.up!=value.up or frame.mastery!=value.mastery or frame.perks!=value.perks or hp!=value.baseHp
	frame=value;hp=value.baseHp
	if changed:reset()
	queue_redraw()

func reset() -> void:
	remaining.resize(ROWS.size());remaining.fill(hp)
	targets.clear();elapsed=0;landed=false
	set_process(false);queue_redraw()

func shoot() -> void:
	if not targets.is_empty() and elapsed<cooldown:return
	targets.clear()
	for i in range(ROWS.size()-1,-1,-1):
		if remaining[i]>0:targets.append(i)
		if targets.size()>=2+frame.up.pierce:break
	if targets.is_empty():reset();return
	var damage:=Rules.arrow_damage(frame.up.arrow,frame.mastery.arrow)
	first_damage=damage*Rules.brick_hit_scale(frame.perks,true,false)
	subsequent_damage=damage*Rules.brick_hit_scale(frame.perks,false,true)
	elapsed=0;landed=false
	flight=0 if frame.reduced else 8.7/Rules.speed(frame.up.power,frame.perks)
	cooldown=maxf(flight,Rules.interval(frame.up.draw,frame.perks))
	set_process(true);advance(0)

func _process(delta:float) -> void:
	advance(delta)

func advance(delta:float) -> void:
	if targets.is_empty():return
	elapsed+=delta
	if not landed and elapsed>=flight:
		landed=true
		for i in range(targets.size()):
			var row:int=targets[i]
			remaining[row]=maxf(0,remaining[row]-(first_damage if i==0 else subsequent_damage))
	if elapsed>=3.5:reset()
	elif elapsed<=cooldown+delta:queue_redraw()

func _draw() -> void:
	if frame.is_empty() or size.y<100:return
	var palette:Dictionary=palettes[frame.theme]
	draw_rect(Rect2(Vector2.ZERO,size),v.color("surface"))
	for x in range(10,int(size.x),15):
		for y in range(7,int(size.y),15):draw_circle(Vector2(x,y),.8,Color(v.color("ink"),.06))
	var center:=size.x*.5
	var start:=Vector2(center,size.y-62)
	var step:=minf(21,(start.y-44)/6)
	var dx:=minf((size.x-32)/9,step*2.45)
	var top:float=(start.y-36-step*ROWS.size())*.43
	var block:=Vector2(dx*.89,step*.85)
	for row in range(ROWS.size()):
		for x in range(9):
			var tile:String=ROWS[row][x]
			var health:float=remaining[row] if x==4 else hp
			if tile=="." or health<=0:continue
			var at:=Vector2(center+(x-4)*dx-block.x/2,top+row*step)
			_brick(Rect2(at,block),tile,health,palette)
	var aim_end:=Vector2(center,top+step*ROWS.size())
	draw_dashed_line(aim_end,start-Vector2(0,31),Color(palette.sling.range),1,3)
	draw_circle(start,21,Color(palette.sling.pad),true,-1,true)
	for i in range(32):
		var angle:=i*TAU/32
		draw_arc(start,26,angle,angle+.09,3,Color(palette.sling.range,.65),1,true)
	var ink:=Color(palette.sling.frame)
	draw_polyline(PackedVector2Array([start+Vector2(-15,-10),start+Vector2(-10,1),start+Vector2(0,7),start+Vector2(10,1),start+Vector2(15,-10)]),ink,4,true)
	draw_line(start+Vector2(0,5),start+Vector2(0,17),ink,4,true)
	draw_polyline(PackedVector2Array([start+Vector2(-15,-11),start+Vector2(0,3),start+Vector2(15,-11)]),Color(palette.sling.band),2,true)
	var tip:=start-Vector2(0,25)
	if not targets.is_empty() and not landed and flight>0:
		tip.y=lerpf(tip.y,top+(targets.back()+.4)*step,pow(elapsed/flight,1.5))
	if targets.is_empty() or not landed or elapsed>=cooldown:
		draw_line(tip,tip+Vector2(0,27),ink,2,true)
		draw_polyline(PackedVector2Array([tip+Vector2(-5,6),tip,tip+Vector2(5,6)]),ink,2,true)
	if landed:
		draw_string(v.fonts[1],start+Vector2(42,0),"−%.2f" % first_damage,HORIZONTAL_ALIGNMENT_LEFT,-1,15,v.color("accent-ink"))
	draw_string(v.fonts[1],Vector2(20,size.y-22),"第 %d 关" % frame.level,HORIZONTAL_ALIGNMENT_LEFT,-1,14,v.color("ink-2"))
	var pill:=Rect2(size.x-110,size.y-51,90,44)
	var face:Color=v.color("panel-2" if is_pressed() else "panel")
	draw_style_box(v.box(face,face,22),pill)
	var action:="试射"
	if not targets.is_empty():
		if elapsed<cooldown:action="命中 %d 块" % targets.size() if landed else "试射中"
		else:action="再射" if remaining.max()>0 else "重置"
	var icon:=action.length()==2
	if icon:draw_texture_rect(v.icon("rotate-ccw" if action=="重置" else "play",v.color("panel-accent")),Rect2(pill.position+Vector2(17,15),Vector2(14,14)),false)
	draw_string(v.fonts[1],pill.position+Vector2(11 if icon else 0,27),action,HORIZONTAL_ALIGNMENT_CENTER,90,13,v.color("on-panel"))

func _brick(rect:Rect2,tile:String,health:float,palette:Dictionary) -> void:
	var kind:String=TYPES[tile]
	var face:=Color(palette.brick[kind])
	var ink:=Color(palette.brickInk[kind])
	var edge:=Color(palette.brickEdge.get(kind,face.darkened(.12)))
	draw_style_box(v.box(face,face,3),rect)
	draw_line(Vector2(rect.position.x+1,rect.end.y-1),rect.end-Vector2(1,1),edge,1.5)
	if health<hp:
		var lost:=rect.size.x*(1-health/hp)
		draw_rect(Rect2(rect.end.x-lost,rect.position.y,lost,rect.size.y),Color(v.color("surface"),.42))
	if tile=="o":
		var font_size:=clampi(int(rect.size.y*.73),9,12)
		draw_string(v.fonts[0],Vector2(rect.position.x,rect.get_center().y+font_size*.35),str(ceili(health)),HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,font_size,ink)
	else:
		var dimensions:=Vector2.ONE*rect.size.y*.72
		draw_texture_rect(v.icon(ICONS[tile],ink),Rect2(rect.get_center()-dimensions/2,dimensions),false)
