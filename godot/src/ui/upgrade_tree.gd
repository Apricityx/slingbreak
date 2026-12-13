extends Control
## A single retained portrait page. The board absorbs changes in usable height
## so all three tabs share the same thumb targets and purchase bar.
const Rules=preload("res://src/core/upgrade_tree.gd")
const Practice=preload("res://src/ui/upgrade_range.gd")
const FX=preload("res://src/ui/upgrade_tree_fx.gd")
const Motion=preload("res://src/ui/motion.gd")
const TABS:=["基础强化","特性搭配","无尽成长"]
const QUANTITIES:=[1,5,-1]
const PAD:=20.0
var ui:Control
var v:RefCounted
var frame:Dictionary={}
var items:Dictionary={}
var buttons:Dictionary={}
var stages:Array[Button]=[]
var quantities:Array[Button]=[]
var choices:=["arrow","first","mastery_arrow"]
var selected:="arrow"
var shown_stage:=0
var quantity:=1
var deal:Dictionary={}
var buy:Button
var close:Button
var undo:Button
var theme_button:Button
var stats_button:Button
var practice:Practice
var effects:Control
var overlay:Control
var last_focus:Control
var top:=0.0
var tabs_y:=343.0
var footer_y:=833.0
var details_y:=628.0

func setup(owner:Control) -> void:
	ui=owner;v=ui.visuals;name="UpgradeTree"
	custom_minimum_size.y=ui.content_height-ui.content_top
	size_flags_horizontal=SIZE_EXPAND_FILL
	theme_button=_button("Theme",func():ui.action.emit("configure",{"theme":"dark" if frame.theme=="light" else "light"}))
	theme_button.tooltip_text="切换明暗主题"
	close=_button("CloseTree",ui._close)
	close.tooltip_text="返回游戏"
	practice=Practice.new();add_child(practice);practice.setup(v)
	for i in range(TABS.size()):
		var tab:=_button("Tab%d" % i,_show_stage.bind(i))
		tab.text=TABS[i];stages.append(tab)
	stats_button=_button("AllStats",_show_stats)
	stats_button.text="全部属性"
	for item in Rules.NODES+Rules.PERKS+Rules.MASTERY:
		var id:String=item.id
		var button:=_button("Node_"+id,_select.bind(id))
		button.draw.connect(_draw_item.bind(button,id))
		button.focus_entered.connect(_select.bind(id,false))
		buttons[id]=button
	undo=_button("Undo",func():ui.action.emit("undoUpgrade",{}))
	undo.text="撤销";undo.tooltip_text="撤销本次打开商店后的上一步操作"
	for i in range(QUANTITIES.size()):
		var quantity_button:=_button("Quantity%d" % i,_set_quantity.bind(QUANTITIES[i]))
		quantity_button.text=["+1","+5","最大"][i];quantities.append(quantity_button)
	buy=_button("Buy_arrow",_purchase)
	buy.draw.connect(_draw_price_icon)
	effects=FX.new();effects.name="UpgradeEffects";effects.z_index=1;add_child(effects)
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	refresh(owner.frame)
	if Rules.complete(frame.up):_show_stage(2,false)
	elif items.arrow.complete:
		for node in Rules.NODES:
			if not items[node.id].complete:_select(node.id,false);break

func _button(id:String,callback:Callable) -> Button:
	var button:Button=v.button(self,"",callback,"",44)
	button.name=id;button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled"]:button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	button.add_theme_constant_override("icon_max_width",15)
	button.expand_icon=true
	return button

func _style(button:Button,token:String,font_size:int=13,face:String="",radius:int=8) -> void:
	var color:Color=v.color(token)
	for key in ["font","font_hover","font_pressed","font_focus","font_disabled"]:
		button.add_theme_color_override(key+"_color",color)
	button.add_theme_font_size_override("font_size",font_size)
	for key in ["normal","hover","pressed","disabled"]:
		var bg:Color=v.color(face) if face!="" else Color.TRANSPARENT
		if key=="hover" or key=="pressed":
			bg=v.mix(color,bg,.09 if key=="hover" else .16) if face!="" else Color(color,.07 if key=="hover" else .13)
		button.add_theme_stylebox_override(key,v.box(bg,Color.TRANSPARENT,radius))
	if button.icon!=null:button.add_theme_color_override("icon_disabled_color",Color.WHITE)

func _place(control:Control,x:float,y:float,w:float,h:float) -> void:
	control.position=Vector2(x,y);control.size=Vector2(w,h)

func _layout() -> void:
	if frame.is_empty() or size.x<=0 or size.y<=0:return
	top=0
	var bottom:=0.0
	if OS.has_feature("mobile"):
		var safe:=DisplayServer.get_display_safe_area()
		var screen:=DisplayServer.screen_get_size()
		if safe.has_area() and screen.y>0:
			var scale_y:=size.y/screen.y
			top=clampf(safe.position.y*scale_y,0,65)
			bottom=clampf((screen.y-safe.end.y)*scale_y,0,44)
	footer_y=size.y-82-bottom
	details_y=footer_y-205
	tabs_y=details_y-285
	_place(theme_button,306,top+9,44,44)
	_place(close,352,top+9,44,44)
	_place(practice,0,top+62,size.x,tabs_y-top-62)
	for i in range(stages.size()):_place(stages[i],10+i*131,tabs_y,130,48)
	_place(stats_button,303,tabs_y+49,96,44)
	var nodes:Array=[Rules.NODES,Rules.PERKS,Rules.MASTERY][shown_stage]
	for id in buttons:
		var tab:=1 if items[id].has("stat") else 2 if items[id].infinite else 0
		buttons[id].visible=tab==shown_stage
	for i in range(nodes.size()):
		var button:Button=buttons[nodes[i].id]
		if shown_stage==2:_place(button,PAD,tabs_y+95+i*60,372,53)
		else:_place(button,PAD+i%4*95.25,tabs_y+95+i/4*91,86.25,82)
	_place(undo,328,details_y+8,72,44)
	for i in range(quantities.size()):_place(quantities[i],23+i*49,footer_y+19,49,44)
	effects.size=size
	_layout_action()
	queue_redraw()

func _layout_action() -> void:
	var split:bool=shown_stage!=1 and items[selected].available
	for b in quantities:b.visible=split
	_place(buy,185 if split else PAD,footer_y+15,207 if split else 372,52)

func _show_stage(index:int,sound:bool=true) -> void:
	if index==shown_stage:return
	shown_stage=index;selected=choices[index]
	effects.reset();_layout();_details()
	if sound:ui.action.emit("cue",{"type":"tap","ui":true})

func _select(id:String,sound:bool=true) -> void:
	if not items.has(id):return
	var index:=1 if items[id].has("stat") else 2 if items[id].infinite else 0
	choices[index]=id
	if index!=shown_stage:_show_stage(index,sound);return
	if selected==id:return
	selected=id;_details()
	if sound:ui.action.emit("cue",{"type":"tap","ui":true})

func _set_quantity(value:int) -> void:
	quantity=value;_details()

func refresh(value:Dictionary) -> void:
	var old:=items
	frame=value;items={}
	for node in value.upgradeTree:items[node.id]=node
	for definition in Rules.PERKS:
		var item:Dictionary=definition.duplicate()
		item.active=item.id in frame.perks
		item.available=Rules.unlocked(item,frame.up,frame.mastery)
		items[item.id]=item
	effects.reduced=value.reduced
	practice.refresh(frame)
	theme_button.icon=v.icon("moon" if frame.theme=="light" else "sun",v.color("ink-2"))
	close.icon=v.icon("x",v.color("ink-2"))
	for b in [close,theme_button]:
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;b.add_theme_constant_override("icon_max_width",19)
		_style(b,"ink")
	stats_button.icon=v.icon("chevron-right",v.color("accent-ink"))
	stats_button.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_style(stats_button,"accent-ink")
	undo.disabled=not frame.canUndoUpgrade or not _ready_to_buy()
	undo.icon=v.icon("undo2",v.color("text-3" if undo.disabled else "accent-ink"))
	_style(undo,"text-3" if undo.disabled else "accent-ink",12)
	undo.modulate.a=.62 if undo.disabled else 1.0
	_layout();_details()
	# Only a confirmed simulation change produces feedback.
	if old.has(selected) and shown_stage!=1:
		var item:Dictionary=items[selected]
		if item.rank>old[selected].rank:
			var hit:bool=int(item.rank)/int(item.step)>int(old[selected].rank)/int(item.step)
			effects.fire(buttons[selected].get_rect().get_center(),v.color("accent-bar"),2 if item.complete or item.infinite and hit else 1 if hit else 0)

func _ready_to_buy() -> bool:
	return frame.phase=="ready" and not frame.paused

func _purchase() -> void:
	var item:Dictionary=items[selected]
	if shown_stage!=1 and item.complete:_show_stats();return
	if not item.available:
		if shown_stage==2:
			_select(item.key);return
		_show_stage(2 if item.has("depth") else 0);return
	if shown_stage==1:
		if not item.active and frame.perks.size()>=Rules.perk_slots(frame.up):_show_replacements()
		else:ui.action.emit("perk",{"id":selected})
	else:ui.action.emit("buy",{"key":item.key,"node":selected,"quantity":quantity})

func _details() -> void:
	var item:Dictionary=items[selected]
	for i in range(stages.size()):
		_style(stages[i],"accent-ink-strong" if shown_stage==i else "text-2",15)
		stages[i].add_theme_font_override("font",v.fonts[int(shown_stage==i)])
	for id in buttons:
		var button:Button=buttons[id]
		button.tooltip_text=items[id].name+" · "+_status(items[id])
		button.queue_redraw()
	for i in range(quantities.size()):
		var chosen:bool=quantity==QUANTITIES[i]
		_style(quantities[i],"on-accent" if chosen else "on-panel",13,"on-panel" if chosen else "",6)
	var perk:=shown_stage==1
	buy.name="Equip_"+selected if perk else "Buy_"+item.key
	buy.disabled=false;buy.icon=null;buy.tooltip_text=""
	deal={}
	if not perk:
		deal=Rules.quote(item,item.rank,frame.coins,quantity,frame.priceScale,frame.forgeReady)
		var rank:int=frame.up[item.key]
		var mastery:int=frame.mastery.get(item.key,0)
		deal.after=Rules.metrics(item.key,rank if item.infinite else rank+deal.gain,mastery+deal.gain if item.infinite else mastery,frame.perks)
	if not perk and item.complete:buy.text="查看全部属性"
	elif not item.available:buy.text="前往无尽成长" if item.has("depth") else "前往基础强化"
	elif not _ready_to_buy():buy.disabled=true;buy.text="暂停中" if frame.paused else "本箭结束后可升级"
	elif perk:
		buy.text="卸下特性" if item.active else "替换特性" if frame.perks.size()>=Rules.perk_slots(frame.up) else "装备特性"
	elif not deal.affordable:
		buy.disabled=true
		buy.text="还差 %s 金币\n升 %d 级需 %s" % [_money(deal.cost-frame.coins),deal.gain,_money(deal.cost)]
	else:
		var label:String="锻造" if deal.forge else "进阶" if item.infinite else "升级"
		buy.text="%s +%d      %s" % [label,deal.gain,_money(deal.cost)]
		buy.tooltip_text="本次花费 %d 金币" % deal.cost
	_style(buy,"on-panel-2" if buy.disabled else "on-accent",13 if buy.disabled or buy.text.length()>19 else 16,"panel-2" if buy.disabled else "accent",10)
	_layout_action();queue_redraw()

func _draw_price_icon() -> void:
	if buy.disabled or deal.is_empty() or not quantities[0].visible:return
	var font:Font=v.fonts[1]
	var px:=buy.get_theme_font_size("font_size")
	var left:float=font.get_string_size(buy.text.get_slice("      ",0),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var right:float=font.get_string_size(_money(deal.cost),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	_icon(buy,"coins",(buy.size.x+left-right)*.5-7,19,14,"on-accent")

func _money(value:float) -> String:
	if value>=1e8:return ui.pages.fmt(value)
	var digits:=str(ceili(value))
	var i:=digits.length()-3
	while i>0:
		digits=digits.insert(i,",");i-=3
	return digits

func _status(item:Dictionary) -> String:
	if item.has("stat"):return "已装备" if item.active else "可选" if item.available else "未解锁"
	if item.infinite:return _money(item.rank)+" 阶" if item.available else "未解锁"
	return "已满级" if item.complete else "Lv.%d" % item.rank

func _text(canvas:Control,x:float,y:float,width:float,value:String,px:int,token:String="ink",bold:bool=false,align:int=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font:Font=v.fonts[int(bold)]
	while px>10 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:px-=1
	canvas.draw_string(font,Vector2(x,y),value,align,width,px,v.color(token))

func _icon(canvas:Control,id:String,x:float,y:float,dimension:float,token:String) -> void:
	canvas.draw_texture_rect(v.icon(id,v.color(token)),Rect2(x,y,dimension,dimension),false)

func _draw_item(button:Button,id:String) -> void:
	var item:Dictionary=items[id]
	var active:=selected==id
	var locked:bool=not item.available and not item.get("complete",false)
	var bg:Color=v.color("accent-soft" if active else "surface-2" if locked else "surface")
	var ink:="accent-ink-strong" if active else "text-3" if locked else "ink"
	var edge:Color=v.color("accent-ink" if active else "accent-line" if button.is_hovered() or item.get("active",false) else "line-2")
	if button.is_pressed():bg=v.color("accent-soft-2")
	var style:StyleBoxFlat=v.box(bg,edge,10)
	if active:style.set_border_width_all(2)
	button.draw_style_box(style,Rect2(Vector2.ZERO,button.size))
	var icon_ink:="ink-2" if ink=="ink" else ink
	if item.get("infinite",false):
		_icon(button,item.icon,14,16,20,icon_ink)
		_text(button,43,32,62,item.name,14,ink,true)
		_text(button,110,32,95,_status(item),12,"text-2")
		if locked:
			_text(button,207,32,126,"%s %d / %d" % [items[item.key].short,frame.up[item.key],Rules.CAPS[item.key]],13,ink,false,HORIZONTAL_ALIGNMENT_RIGHT)
			_icon(button,"lock-keyhole",343,19,14,"text-3")
		else:_text(button,205,32,151,item.before[0][1],14,ink,true,HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var w:=button.size.x
	_icon(button,item.icon,w/2-11,10,22,icon_ink)
	if locked:_icon(button,"lock-keyhole",w-21,8,13,"text-3")
	if item.get("active",false):button.draw_circle(Vector2(w-13,13),4,v.color("accent-ink"),true,-1,true)
	_text(button,0,51,w,item.get("short",item.name),14,ink,true,HORIZONTAL_ALIGNMENT_CENTER)
	_text(button,0,68,w,_status(item),12,"accent-ink" if active or item.get("active",false) else "text-2",false,HORIZONTAL_ALIGNMENT_CENTER)

func _draw() -> void:
	if frame.is_empty() or size.x<=0:return
	draw_rect(Rect2(Vector2.ZERO,size),v.color("bg"))
	draw_style_box(v.box(v.color("accent"),Color.TRANSPARENT,8),Rect2(PAD,top+16,30,30))
	_icon(self,"move-up-right",24,top+20,22,"on-accent")
	_text(self,58,top+39,114,"永久升级",20,"ink",true)
	var wallet:=_money(frame.coins)
	var width:=clampf(v.fonts[1].get_string_size(wallet,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+42,71,128)
	draw_style_box(v.box(v.color("bg"),v.color("line-2"),8),Rect2(303-width,top+14,width,34))
	_icon(self,"wallet",313-width,top+23,16,"text-2")
	_text(self,335-width,top+37,width-41,wallet,15,"ink",true,HORIZONTAL_ALIGNMENT_RIGHT)
	for y in [top+61,tabs_y,tabs_y+49]:draw_line(Vector2(0,y),Vector2(size.x,y),v.color("line"),1)
	var x:=stages[shown_stage].get_rect().get_center().x
	draw_line(Vector2(x-36,tabs_y+48),Vector2(x+36,tabs_y+48),v.color("accent-ink"),3)
	var summary:="%d / %d" % [Rules.count(frame.up),Rules.TOTAL]
	if shown_stage==1:summary="%d / 8" % Rules.PERKS.filter(func(p):return items[p.id].available).size()
	if shown_stage==2:summary=_money(Rules.depth(frame.mastery))+" 阶"
	_text(self,PAD,tabs_y+78,60,["累计强化","已解锁","累计进阶"][shown_stage],13,"text-2")
	_text(self,82 if shown_stage!=1 else 70,tabs_y+78,186,summary,13,"ink",true)
	draw_rect(Rect2(0,details_y,size.x,205),v.color("surface"))
	draw_line(Vector2(0,details_y),Vector2(size.x,details_y),v.color("line"),1)
	_draw_details(items[selected])
	draw_rect(Rect2(0,footer_y,size.x,size.y-footer_y),v.color("panel"))
	if quantities[0].visible:draw_style_box(v.box(Color(v.color("on-panel"),.10),Color.TRANSPARENT,10),Rect2(PAD,footer_y+16,153,50))

func _draw_details(item:Dictionary) -> void:
	var y:=details_y
	var title_width:float=v.fonts[1].get_string_size(item.name,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	_text(self,PAD,y+39,180,item.name,21,"ink",true)
	var rank_label:=_status(item)
	if shown_stage==0:rank_label="Lv.%d / %d" % [item.rank,item.maxRank]
	if shown_stage==2:rank_label=_money(item.rank)+" 阶"
	_text(self,PAD+title_width+10,y+37,260-title_width,rank_label,14,"accent-ink",true)
	_text(self,PAD,y+67,372,item.description,13,"text-2")
	var stat:String
	var before:String
	var after:=""
	if shown_stage==1:
		stat=item.stat
		before=Rules.perk_metric(selected,frame.up,frame.mastery,frame.perks,frame.level)
		if not item.active:after=Rules.perk_metric(selected,frame.up,frame.mastery,frame.perks+[selected],frame.level)
	else:
		stat=item.before[0][0];before=item.before[0][1]
		if not item.complete:after=deal.after[0][1]
	_text(self,PAD,y+106,96,stat,14,"text-2")
	var font:Font=v.fonts[1]
	var px:=25
	while px>10 and font.get_string_size(before+after,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>232:px-=1
	var right:=392.0
	if after!="":
		_text(self,123,y+110,269,after,px,"accent-ink",true,HORIZONTAL_ALIGNMENT_RIGHT)
		right-=font.get_string_size(after,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+34
		_icon(self,"arrow-right",right+7,y+92,20,"text-2")
	_text(self,117,y+110,right-117,before,px,"ink",true,HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_progress(item)

func _draw_progress(item:Dictionary) -> void:
	var y:=details_y
	var title:String
	var note:String
	var current:int
	var goal:int
	if shown_stage==1:
		if item.available:
			title="特性槽";current=frame.perks.size();goal=Rules.perk_slots(frame.up)
			note="已装备　"+"、".join(frame.perks.map(func(id):return items[id].name)) if current else "尚未装备特性，可随时免费替换。"
		else:
			title="解锁条件"
			current=Rules.count(frame.up) if item.has("base") else Rules.depth(frame.mastery)
			goal=item.get("base",item.get("depth",0))
			note="基础强化累计 %d 级" % goal if item.has("base") else "无尽累计 %d 阶" % goal
	elif shown_stage==2:
		if not item.available and not item.complete:
			title="开启条件";goal=Rules.MASTERY_GATE;current=mini(goal,Rules.count(frame.up))
			note="基础强化累计 %d 级，且%s满级。" % [goal,items[item.key].short]
		else:
			title="下一目标";current=item.rank;goal=(current/100+1)*100
			note="每 100 阶记录一次进度，属性持续提高。"
			for perk in Rules.PERKS:
				if perk.has("depth") and not items[perk.id].available:
					title="下一特性 · "+perk.name;current=Rules.depth(frame.mastery);goal=perk.depth;note=perk.description;break
	else:
		current=item.rank;goal=mini(item.maxRank,(current/int(item.step)+1)*item.step)
		title=("突破" if item.step>1 else "解锁")+" · Lv.%d" % goal
		if item.complete:
			title="已满级";note="该项基础属性已满，可继续培养其他属性。"
		else:
			match item.key:
				"arrow":note="突破时额外增加 0.24 基础伤害。"
				"pierce":note="单箭基础穿透提升至 %d，上限为 6。" % (2+goal)
				"power":note="突破时基础弹速额外提高 0.80。"
				"draw":note="突破时基础发射间隔额外缩短 0.03 秒。"
				"brick":note="特殊砖出现率由 %s 提高至 %.0f%%。" % [item.before[1][1],Rules.special_rate(goal)*100]
				"comboCap":note="单箭金币倍率上限由 %s 提高至 ×%s。" % [item.before[1][1],String.num(Rules.combo_cap(goal),2)]
				"slots":note="可同时保留 %d 个战斗技能。" % (goal+1)
				"rerollCap":note="升级后%s补充 1 次，当前剩余 %d 次刷新。" % [deal.after[1][1],frame.rerolls]
	_icon(self,"trending-up",PAD,y+129,16,"accent-ink")
	_text(self,42,y+143,178,title,13,"ink-2",true)
	_text(self,221,y+143,171,"%s / %s" % [_money(current),_money(goal)],12,"text-3",false,HORIZONTAL_ALIGNMENT_RIGHT)
	var segments:=mini(16,goal)
	var w:float=375.0/segments
	for i in range(segments):
		var filled:=float(current)*segments/goal>=i+1
		var pending:bool=not filled and shown_stage==0 and float(current+deal.gain)*segments/goal>=i+1
		var face:Color=v.color("accent-bar" if filled else "surface-3")
		draw_style_box(v.box(face,v.color("accent-ink") if pending else face,2),Rect2(PAD+i*w,y+155,w-3,6))
	_text(self,PAD,y+182,372,note,13,"text-2")

func _sheet(title:String,height:int) -> VBoxContainer:
	last_focus=get_viewport().gui_get_focus_owner()
	for child in get_children():Motion.focus_gate(child,true)
	overlay=Control.new();overlay.name="ShopSheet";overlay.z_index=3;add_child(overlay)
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var veil:Button=v.button(overlay,"",dismiss_sheet)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT);veil.focus_mode=FOCUS_NONE
	for state in ["normal","hover","pressed"]:veil.add_theme_stylebox_override(state,v.box(v.color("scrim"),Color.TRANSPARENT,0))
	var surface:=Panel.new();overlay.add_child(surface)
	surface.add_theme_stylebox_override("panel",v.box(v.color("surface"),v.color("line"),15))
	_place(surface,0,footer_y+82-height,412,height+size.y-footer_y-65)
	var box:VBoxContainer=v.column(v.margin(surface,22,15,22,20),8)
	var head:HBoxContainer=v.row(box)
	v.text(head,title,20,"ink",true).size_flags_horizontal=SIZE_EXPAND_FILL
	var done:Button=v.button(head,"",dismiss_sheet,"x",44)
	done.name="Dismiss";done.custom_minimum_size.x=44;done.grab_focus()
	return box

func dismiss_sheet() -> bool:
	if overlay==null:return false
	remove_child(overlay);overlay.queue_free();overlay=null
	for child in get_children():Motion.focus_gate(child,false)
	if is_instance_valid(last_focus) and last_focus.is_visible_in_tree():last_focus.grab_focus()
	return true

func _show_replacements() -> void:
	var box:=_sheet("替换特性",246)
	v.text(box,"选择要卸下的特性，换上「%s」。" % items[selected].name,14,"text-2")
	for id in frame.perks:
		var perk:Dictionary=items[id]
		var button:Button=v.button(box,perk.name+"   ·   "+perk.stat,_replace.bind(id),perk.icon,52)
		button.name="Replace_"+id;button.add_theme_font_size_override("font_size",15)

func _replace(id:String) -> void:
	dismiss_sheet()
	ui.action.emit("perk",{"id":selected,"replace":id})

func _show_stats() -> void:
	var box:=_sheet("全部属性",606)
	v.text(box,"永久强化和特性生效后的数值，未计入战斗技能。",13,"text-2")
	for node in Rules.NODES:
		var row:HBoxContainer=v.row(box,8)
		row.custom_minimum_size.y=34
		v.image(row,node.icon,v.color("ink-2"),Vector2(18,18))
		v.text(row,node.name,14,"ink",true).size_flags_horizontal=SIZE_EXPAND_FILL
		var metrics:Array=items[node.id].before
		var detail:String=metrics[0][1]
		if metrics.size()>1:detail+="  ·  "+metrics[1][0]+" "+metrics[1][1]
		v.text(row,detail,13,"accent-ink",true)
	v.rule(box)
	var names:Array=frame.perks.map(func(id):return items[id].name)
	v.text(box,"已装备　"+("、".join(names) if not names.is_empty() else "暂无特性"),14,"ink",true)
	v.text(box,"累计强化 16、72 级各开放一个特性槽，可免费更换。\n累计强化 120 级并点满对应属性，开启该项精通。\n试射只演示普通砖直线命中，不影响当前对局。\n离开商店后，本次强化将无法撤销。",13,"text-2",false,true).add_theme_constant_override("line_spacing",5)
