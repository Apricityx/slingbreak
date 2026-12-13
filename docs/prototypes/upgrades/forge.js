(() => {
  'use strict';
  const F = Forge;
  const $ = id => document.getElementById(id);
  const fmt = n => n.toLocaleString('en-US');
  const extras = {
    more:'M5 12h.1 M12 12h.1 M19 12h.1',
    volume:'M3 9H7L13 4V20L7 15H3Z M16 9Q19 12 16 15 M19 6Q25 12 19 18',
    mute:'M3 9H7L13 4V20L7 15H3Z M17 10 22 15M22 10 17 15',
    help:'M12 2A10 10 0 1 0 12.01 2 M9 9C9 5 16 5 15 9C15 11 12 11 12 14 M12 17V17.2',
    fast:'M2 5 11 12 2 19Z M13 5 22 12 13 19Z',
    chevron:'M4 8 12 16 20 8', check:'M4 12 10 18 20 6'
  };
  function shape(key) {
    if (extras[key]) return `<path d="${extras[key]}"/>`;
    return window.lucide.icons[key].map(([tag,attrs]) => {
      const values = Object.keys(attrs).map(k => k+'="'+attrs[k]+'"').join(' ');
      return `<${tag} ${values}/>`;
    }).join('');
  }
  const svg = key => `<svg viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">${shape(key)}</svg>`;
  const icon = key => `<i data-symbol="${key}">${svg(key)}</i>`;
  document.querySelectorAll('[data-symbol]').forEach(el => el.innerHTML = svg(el.dataset.symbol));
  let state = F.simulate(29, 3, 2);
  const pages = [F.base, F.perks, F.endless];
  let page = 0, selected = ['arrow','first','nova'], qty = 1, sound = true;
  const current = () => F.find(selected[page]);
  const undo = [];
  let dialog = '', returnFocus, toastTimer, audio, chainSize = 3;
  const copy = obj => JSON.parse(JSON.stringify(obj));
  const remember = () => {
    undo.push({ state:copy(state), selected:selected.slice(), page, qty });
    if (undo.length > 60) undo.shift();
  };
  const samples = {};
  function play(name) {
    if (!sound) return;
    if (name === 'tap') {
      try {
        if (!audio) audio = new AudioContext();
        const o = audio.createOscillator(), g = audio.createGain(), t = audio.currentTime;
        o.connect(g); g.connect(audio.destination);
        o.frequency.setValueAtTime(880,t); o.frequency.exponentialRampToValueAtTime(570,t+.085);
        g.gain.setValueAtTime(.04,t); g.gain.exponentialRampToValueAtTime(.001,t+.09);
        o.start(); o.stop(t+.1);
      } catch (_) { /* visual feedback works without sound */ }
      return;
    }
    const clip = samples[name] || (samples[name] = new Audio('../../../godot/assets/audio/tree-' + name + '.vorbis'));
    clip.volume = .35;
    clip.currentTime = 0;
    clip.play().catch(() => {});
  }
  function toast(message) {
    clearTimeout(toastTimer);
    $('toast').textContent = message;
    $('toast').classList.add('show');
    toastTimer = setTimeout(() => $('toast').classList.remove('show'), 1750);
  }
  // Tiny straight-shot illustration. Only the middle column takes damage.
  // A shot never performs a real purchase, clears a level or pays out gold.
  const layout = ['..ooooo..','.oXoooYo.','ooooooooo','oBoooooPo','.oo.o.oo.','....o....'];
  const center = Math.floor(layout[0].length / 2);
  const range = { y:0, scale:1, step:0, top:0 };
  const brickIcons = {X:'Snowflake',Y:'Zap',B:'Bomb',P:'GitFork'};
  let remaining, rearm, reset;
  const normalHP = () => F.hp(state.level);
  // Reflow the game art to the space left by the controls, including safe areas.
  function drawBricks() {
    const demo = $('demo'), w = demo.clientWidth, h = demo.clientHeight;
    if (!w || !h) return;
    demo.setAttribute('viewBox',`0 0 ${w} ${h}`);
    const scale = Math.min(1.08,h/222);
    const y = h - 44*scale;
    const step = Math.min(26,h/11,(w-24)/15);
    const bh = step*.84, dx = Math.min((w-28)/layout[0].length,step*2.2), bw = dx*.88;
    const top = (y-34*scale-step*layout.length)*.38;
    Object.assign(range,{ y, scale, step, top });
    $('sling').setAttribute('transform',`translate(${w/2},${y}) scale(${scale})`);
    $('aim').setAttribute('d',`M${w/2} ${top+layout.length*step+2}V${y-38*scale}`);
    $('hit').setAttribute('x',w/2+52);
    $('hit').setAttribute('y',y-scale*43);
    let html = '';
    layout.forEach((row,i) => [...row].forEach((type,x) => {
      const health = x === center ? remaining[i] : normalHP();
      if (type === '.' || health <= 0) return;
      const label = brickIcons[type] ?
        `<g transform="translate(${(bw-bh*.69)/2},${bh*.155}) scale(${bh*.69/24})" fill="none" stroke="currentColor" stroke-width="2">${shape(brickIcons[type])}</g>` :
        `<text x="${bw/2}" y="${bh*.72}" font-size="${Math.max(8.5,Math.min(12,bh*.72))}" text-anchor="middle">${Math.ceil(health)}</text>`;
      const life = health / normalHP();
      html += `<g class="block ${type}" transform="translate(${w/2+(x-center)*dx-bw/2},${top+i*step})">
        <rect width="${bw}" height="${bh}" rx="2.5"/>
        <rect class="base" y="${bh-2}" width="${bw}" height="2" rx="1"/>
        ${life<1 ? `<rect class="loss" x="${bw*life}" width="${bw*(1-life)}" height="${bh}" rx="2"/>` : ''}${label}</g>`;
    }));
    $('bricks').innerHTML = html;
  }
  function resetRange() {
    clearTimeout(rearm); clearTimeout(reset);
    remaining = layout.map(normalHP);
    drawBricks();
    $('hit').textContent = '';
    $('shotText').textContent = '试射';
    $('range').disabled = false;
    $('projectile').getAnimations().forEach(a => a.cancel());
  }
  function shoot() {
    const v = F.stats(state), reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;
    clearTimeout(reset);
    const hits = [];
    for (let i = remaining.length-1; i >= 0 && hits.length < v.pierce; i--) {
      if (remaining[i] > 0) hits.push(i);
    }
    if (!hits.length) return resetRange();
    $('range').disabled = true;
    const projectile = $('projectile');
    const flight = reduced ? 0 : 8700 / v.power;
    const targetY = range.top + (hits[hits.length-1]+.41)*range.step;
    const distance = (range.y-targetY)/range.scale - 34;
    if (!reduced) projectile.animate([
      {transform:'translateY(0)',opacity:1}, {transform:'translateY(-'+distance+'px)',opacity:1}
    ],{duration:flight,easing:'ease-in',fill:'forwards'});
    rearm = setTimeout(() => {
      hits.forEach((row,i) => remaining[row] = Math.max(0,remaining[row]-(i ? v.through : v.first)));
      drawBricks();
      projectile.getAnimations().forEach(a => a.cancel());
      $('hit').textContent = '−'+v.first.toFixed(2);
      $('shotText').textContent = `命中 ${hits.length} 块`;
      play('tap');
      rearm = setTimeout(() => {
        $('range').disabled = false;
        $('shotText').textContent = remaining.some(h => h>0) ? '再射' : '重置';
      }, Math.max(0,v.draw*1000-flight));
      reset = setTimeout(resetRange,3500);
    },flight);
  }
  function renderChoices() {
    const total = F.count(state);
    const titles = ['累计强化','已解锁','累计进阶'];
    const counts = [total+' / '+F.total,F.perks.filter(n => F.unlocked(state,n)).length+' / '+F.perks.length,fmt(F.depth(state))+' 阶'];
    $('count').innerHTML = `${titles[page]} <strong>${counts[page]}</strong>`;
    $('stars').classList.toggle('endless',page===2);
    const choices = page === 0 ? ['arrow','pierce','power','draw','brick','combo','slots','reroll'].map(F.find) : pages[page];
    const stats = F.stats(state);
    $('stars').innerHTML = choices.map(n => {
      const active = n === current(), locked = !F.unlocked(state,n);
      const rank = state.ranks[n.id];
      const done = n.at ? state.equipped.includes(n.id) : !!n.cap && rank === n.cap;
      const label = locked ? '未解锁' : n.at ? (done?'已装备':'可选') : n.need ? fmt(rank)+' 阶' : 'Lv.'+rank;
      const mark = locked ? icon('LockKeyhole') : done ? icon('check') : '';
      const summary = !n.need ? '' : locked
        ? F.find(n.need).short+' '+state.ranks[n.need]+' / '+F.find(n.need).cap
        : value(n.id,stats,4);
      return `<button class="star ${active?'selected':''} ${locked?'locked':''} ${done?'done':''}" data-star="${n.id}" aria-label="${n.name}，${label}" aria-pressed="${active}">
        ${icon(n.icon)}<span>${n.need ? n.name : n.short || n.name}</span><small>${label}</small>
        ${summary ? '<b>'+summary+'</b>' : ''}${mark}</button>`;
    }).join('');
  }
  function value(id, v, precision = 2) {
    const k = v[id];
    if (['slots','reroll','pierce','gold'].includes(id)) return fmt(k);
    if (id === 'turn') return k + ' 关';
    if (id === 'special') return k + '%';
    if (id === 'draw' || id === 'swift') return k.toFixed(3).replace(/0$/, '') + ' 秒';
    if (['combo','eternal'].includes(id)) return '+' + k.toFixed(Math.max(4,precision)).replace(/0+$/,'');
    return (['cap','chain','brick','sea'].includes(id) ? '×' : '') + k.toFixed(precision);
  }
  function metric(n, before, after) {
    let digits = n.need ? 4 : 2;
    while (after && digits < 8 && value(n.id,before,digits) === value(n.id,after,digits)) digits++;
    const wide = after && value(n.id,after,digits).length+value(n.id,before,digits).length > 13;
    const next = after ? icon('ArrowRight') + '<b>'+value(n.id,after,digits)+'</b>' : '';
    return `<div class="metric${wide ? ' wide' : ''}"><span>${n.stat}</span><strong>${value(n.id,before,digits)}</strong>${next}</div>`;
  }
  function goal(label, note, now = 0, max = 0, gain = 0) {
    const segments = max <= 24 ? max : 12;
    const gauge = Array.from({length:segments}, (_,i) => {
      const mark = (i+1)*max/segments;
      return `<b class="${mark <= now ? 'lit' : mark <= now+gain ? 'next' : ''}"></b>`;
    });
    return `<div class="goal"><div class="milestone">${icon('TrendingUp')}${label}${max ? `<small>${fmt(now)} / ${fmt(max)}</small>`:''}</div>
      ${max ? '<div class="gauge">'+gauge.join('')+'</div>':''}<p class="note">${note}</p></div>`;
  }
  function requirement(n) {
    if (n.at) return n.at < F.total ? `基础强化累计 ${n.at} 级` : `无尽累计 ${fmt(n.at-F.total)} 阶`;
    return `基础强化累计 120 级，且${F.find(n.need).short}满级`;
  }
  function progress(n, q) {
    const r = state.ranks[n.id], v = F.stats(state);
    if (n.need) {
      if (!F.unlocked(state,n)) return goal('开启条件', requirement(n), Math.min(F.count(state),120),120);
      const next = F.perks.find(p => p.at > F.total + F.depth(state));
      if (next) return goal('下一特性 · '+next.name, next.info, F.depth(state), next.at-F.total, q.amount);
      return goal('下一目标', '每 100 阶记录一次进度，属性持续提高。', r, Math.ceil((r+1)/100)*100, q.amount);
    }
    if (r === n.cap) return goal('已满级', n.id==='reroll' ? `每 ${v.turn} 关补充一次刷新。` : '该项基础属性已满，继续培养其他属性。',r,r);
    const next = (Math.floor(r / n.step) + 1)*n.step;
    const at = F.stats({...state,ranks:{...state.ranks,[n.id]:next}});
    const notes = {
      arrow:'突破时额外增加 0.24 基础伤害。',
      pierce:`单箭基础穿透提升至 ${at.pierce}，上限为 6。`,
      brick:`特殊砖出现率由 ${v.special}% 提高至 ${at.special}%。`,
      combo:`单箭金币倍率上限由 ×${v.cap} 提高至 ×${at.cap}。`,
      reroll:`补充周期为每 ${at.turn} 关，当前剩余 ${state.rolls} 次刷新。`,
      slots:`可同时保留 ${at.slots} 个战斗技能。`,
      draw:'突破时基础发射间隔额外缩短 0.03 秒。',
      power:'突破时基础弹速额外提高 0.80。'
    };
    return goal((n.step > 1 ? '突破' : '解锁')+' · Lv.'+next,notes[n.id],r,next,q.amount);
  }
  function segments(values, chosen, key) {
    return '<div class="seg">' + values.map(([v,label]) =>
      `<button data-${key}="${v}" aria-pressed="${v===chosen}">${label}</button>`).join('') + '</div>';
  }
  const action = (label, command, disabled = false) => `<button class="action" data-do="${command}" ${disabled?'disabled':''}>${label}</button>`;
  function upgrades(n) {
    const q = F.quote(state,n,qty), r = state.ranks[n.id], v = F.stats(state);
    const next = q.amount ? F.stats({...state, ranks:{...state.ranks,[n.id]:r+q.amount}}) : null;
    let controls;
    if (!q.amount || !F.unlocked(state,n)) {
      const done = !q.amount;
      controls = action(done ? '查看全部属性' : '前往基础强化',done?'stats':'base');
    } else {
      const cost = icon('Coins')+'<b>'+fmt(q.cost)+'</b>';
      controls = segments([[1,'+1'],[5,'+5'],['max','最大']],qty,'qty');
      controls += action(q.ok ? `<span>${n.need?'进阶':'升级'} +${q.amount}</span>${cost}` : `还差 ${fmt(q.cost-state.coins)} 金币<small>升 ${q.amount} 级需 ${fmt(q.cost)}</small>`, 'buy',!q.ok);
    }
    $('purchase').innerHTML = controls;
    return metric(n,v,next) + progress(n,q);
  }
  function resonance(n) {
    const active = state.equipped.includes(n.id), locked = !F.unlocked(state,n);
    const before = F.stats({...state,equipped:state.equipped.filter(id => id !== n.id)});
    const after = F.stats({...state,equipped:state.equipped.concat(n.id)});
    const slots = F.slots(state), equipped = state.equipped.map(id => F.find(id).name).join('、');
    let view = active ? metric(n,after) : metric(n,before,after);
    view += locked ? goal('解锁条件',requirement(n), n.at<F.total ? F.count(state):F.depth(state),n.at<F.total ? n.at : n.at-F.total) :
      goal('特性槽', equipped ? '已装备　'+equipped : '尚未装备特性，可随时免费替换。',state.equipped.length,slots);
    $('purchase').innerHTML = locked ? action(n.at < F.total ? '前往基础强化' : '前往无尽成长',n.at<F.total?'base':'endless') :
      action(active ? '卸下特性' : state.equipped.length >= slots ? '替换特性' : '装备特性','equip');
    return view;
  }
  function renderDetail() {
    const n = current(), r = state.ranks[n.id];
    const label = page===1 ? (state.equipped.includes(n.id) ? '已装备' : F.unlocked(state,n)?'可装备':'未解锁') :
      page===2 ? fmt(r)+' 阶' : `Lv.${r} <span>/ ${n.cap}</span>`;

    $('item').textContent = n.name;
    $('levels').innerHTML = label;
    $('detail').innerHTML = `<p class="description">${n.info}</p>` + (page===1 ? resonance(n) : upgrades(n));
  }
  function renderBalance() {
    const balance = fmt(state.coins);
    const short = balance.length > 10;
    $('coins').textContent = short ? (state.coins / 1e8).toFixed(2)+' 亿' : balance;
    $('coins').parentElement.setAttribute('aria-label',balance+' 金币，模拟通关');
    $('coins').title = balance+' 金币';
  }
  function render() {
    renderBalance();
    $('level').textContent = '第 '+fmt(state.level)+' 关';
    $('undo').disabled = !undo.length;
    document.querySelectorAll('nav button').forEach((el,i) => el.setAttribute('aria-pressed',page === i));
    renderChoices();
    resetRange();
    renderDetail();
  }
  function statsSheet() {
    const v = F.stats(state);
    const active = state.equipped.map(id => F.find(id));
    const rows = F.base.concat([{id:'special',stat:'特殊砖率'},{id:'cap',stat:'连击上限'},{id:'turn',stat:'补充周期'}],active);
    return `<p>基础强化 ${F.count(state)} / ${F.total} 级　·　无尽 ${fmt(F.depth(state))} 阶</p>
      <table>${rows.map(n => `<tr><td>${n.at ? n.name+' · ' : ''}${n.stat}</td><td>${value(n.id,v, n.need ? 4 : 2)}</td></tr>`).join('')}</table>
      <p class="fine">已计入特性和无尽加成。第 ${fmt(state.level)} 关普通砖生命为 ${F.hp(state.level)}。当前刷新 ${state.rolls} / ${v.reroll}。</p>`;
  }
  function trialSheet() {
    const s = copy(state), reward = F.clear(s);
    const presets = [[1,'开局'],[29,'伤害突破'],[80,'双重特性'],[200,'无尽起步'],[1000,'千关试炼'],[10000,'万关试炼']];
    return `<h3>持有 ${fmt(state.coins)} 金币</h3>
      <p>按每箭三连结算，保留当前加点与特性。</p>
      <button class="choice" data-clear="1">通关 1 关<span>+${fmt(reward)} 金币</span></button>
      <button class="choice" data-clear="10">通关 10 关<span>只领金币</span></button>
      <button class="choice" data-clear="100">通关 100 关<span>自动购买最便宜的强化</span></button>
      <h3>切换试用进度</h3>
      <p>重新按均衡路线生成进度，最近两关的收入留给你分配。可撤销。</p>
      <div class="options">${presets.map(([l,name]) => `<button class="choice" data-preset="${l}">第 ${fmt(l)} 关<span>${name}</span></button>`).join('')}</div>
      <p class="fine">进度仅在当前页面有效，刷新后回到第 29 关。不会读取或写入正式存档。</p>`;
  }
  function curveSheet() {
    const rows = [], points = [], marks = {};
    let last = 0;
    F.simulate(10000,chainSize,0,s => {
      const l = s.level;
      if (!marks.slot && s.ranks.slots) marks.slot = l;
      if (!marks.firstEndless && F.depth(s)) marks.firstEndless = l;
      if (!marks.complete && F.count(s) === F.total) marks.complete = l;
      if (!marks.dual && F.slots(s) === 2) marks.dual = l;
      if (l <= 100 || l % 10 === 0) points.push([l,F.stats(s).arrow,F.hp(l) / 3]);
      if ([100,200,500,1000,5000,10000].includes(l)) {
        const dmg = F.stats(s).arrow;
        rows.push([fmt(l),dmg.toFixed(2),Math.ceil(F.hp(l)/dmg), F.depth(s)-last]);
      }
      if (l % 100 === 0) last = F.depth(s);
    });
    const x = l => 29+Math.log10(l)*87;
    const y = v => 137-5.9*v;
    const line = (i,color) => `<polyline fill="none" stroke="${color}" stroke-linejoin="round" stroke-width="2.3" points="${points.map(p => x(p[0]).toFixed(1)+','+y(p[i]).toFixed(1)).join(' ')}"/>`;
    return segments([[1,'单次击碎'],[3,'三连'],[12,'十二连']],chainSize,'kills') +
    `<p>第 ${marks.slot} 关获得第二个技能槽，第 ${marks.dual} 关开启第二个特性槽。预计第 ${marks.firstEndless} 关首次进阶，第 ${marks.complete} 关点满基础属性。</p>
    <svg class="chart" viewBox="0 0 410 163" role="img" aria-label="各关卡基础伤害与普通砖生命的三分之一对比">
      <g font-size="12" fill="var(--text-2)">
        ${[0,5,10,15,20].map(t => `<path d="M29 ${y(t)}H377" stroke="var(--line-2)" opacity=".75"/><text x="19" y="${y(t)+4}" text-anchor="end">${t}</text>`).join('')}
        ${[1,10,100,1000,10000].map(l => `<text x="${x(l)}" y="156" text-anchor="middle">${fmt(l)}</text>`).join('')}
      </g>${line(2,'var(--warm-ink)')}${line(1,'var(--accent-ink)')}
    </svg>
    <div class="key"><b style="color:var(--accent-ink)">━ 基础伤害</b><b style="color:var(--warm-ink)">━ 普通砖生命 ÷ 3</b></div>
    <table><thead><tr><th>关卡</th><th>伤害</th><th>击碎所需命中</th><th>近百关升阶</th></tr></thead>
    <tbody>${rows.map(row => '<tr><td>'+row.join('</td><td>')+'</td></tr>').join('')}</tbody></table>
    <p class="fine">从零开始，每关 40 块普通砖，逐关结算后买最便宜的强化。横轴为对数关卡。未计特性、技能、成就、特殊砖或变体，仅估算资源与成长，不代表实际通关速度。</p>`;
  }
  function openSheet(key) {
    if (!dialog) returnFocus = document.activeElement;
    dialog = key;
    $('shade').querySelector('.sheet').scrollTop = 0;
    $('heading').textContent = { more:'更多选项', trial:'关卡模拟', stats:'全部属性', help:'成长说明', curve:'成长曲线', replace:'替换特性' }[key];
    const sheets = {
      trial:trialSheet, stats:statsSheet, curve:curveSheet,
      more: () => `<div class="menu">
        <button id="earn">${icon('fast')}模拟通关<span>+1 关</span></button>
        <button data-open="trial">${icon('Layers')}切换进度<span>第 ${fmt(state.level)} 关 ${icon('ChevronRight')}</span></button>
        <button data-open="curve">${icon('TrendingUp')}成长曲线<span>${icon('ChevronRight')}</span></button>
        <button id="sound" role="switch" aria-checked="${sound}">${icon(sound?'volume':'mute')}音效<span>${sound?'已开启':'已关闭'}</span></button>
        <button data-open="help">${icon('help')}升级说明<span>${icon('ChevronRight')}</span></button>
      </div>`,
      help: () => `<h3>基础强化</h3><p>选中属性，先看变化再花金币。八项属性可独立升级。选择「最大」可以一次购买当前负担得起的全部等级。</p>
      <h3>试射</h3><p>点击上方的弹弓，用当前属性向上试射。中列为本关普通砖，剩余生命向上取整显示。可连续试射，停手后砖阵复原。仅演示伤害、穿透、弹速和回弦，不消耗资源，不计算反弹和特殊砖效果。</p>
      <h3>特性搭配</h3><p>累计强化 16 级和 72 级时各开放一个特性槽。选中的特性可免费替换，适合在不同关卡调整打法。</p>
      <h3>无尽成长</h3><p>累计强化 120 级后，伤害、收益、连击中任一项满级，即可开启对应的精通。无尽累计 20、200、1,000 阶各解锁一项特性。</p>
      <p>点击试射区的关卡号可切换试用进度。支持撤销最近 60 次操作。原型不会读写游戏存档。</p>
      <button class="choice" data-open="trial">切换试用进度<span>第 1 至 10,000 关 ›</span></button>`,
      replace: () => `<p>选择要卸下的特性，换上「${current().name}」。</p>` +
        state.equipped.map(id => `<button class="choice" data-replace="${id}">${F.find(id).name}<span>${F.find(id).stat}</span></button>`).join('')
    };
    $('sheetData').innerHTML = sheets[key]();
    $('shade').hidden = false;
    document.documentElement.classList.add('modal');
    $('close').focus({preventScroll:true});
  }
  function closeSheet() {
    dialog = '';
    $('shade').hidden = true;
    document.documentElement.classList.remove('modal');
    if (returnFocus && returnFocus.isConnected) returnFocus.focus({preventScroll:true});
  }
  function activate(replace) {
    const n = current(), enabled = state.equipped.includes(n.id);
    if (!enabled && !replace && state.equipped.length >= F.slots(state)) return openSheet('replace');
    remember();
    F.equip(state,n,replace);
    render();
    play(enabled ? 'tap' : 'unlock');

    toast(n.name+(enabled ? ' · 已卸下':' · 已装备'));
  }
  function buy() {
    const n = current(), r = state.ranks[n.id], q = F.quote(state,n,qty);
    if (!q.ok) return;
    const pending = F.perks.filter(p => !F.unlocked(state,p));
    const before = F.stats(state);
    remember();
    F.buy(state,n,qty);
    const rank = state.ranks[n.id], step = n.step || 100;
    const major = Math.floor(rank / step) !== Math.floor(r / step);
    const talent = pending.filter(p => F.unlocked(state,p)).map(p => p.name).join('、');
    render();

    play(major ? 'breakthrough' : 'rank-1');
    const result = rank === n.cap ? '已满级' : major && step>1 ? '突破' : '升级';
    const precision = n.need ? 6 : 2;
    toast(talent ? '解锁特性 · '+talent :
      `${n.short}${result}　${value(n.id,before,precision)} → ${value(n.id,F.stats(state),precision)}`);
  }
  function advance(amount) {
    remember();
    let gross = 0;
    for (let i=0; i<amount; i++) {
      gross += F.clear(state);
      if (amount === 100) F.spend(state);
    }
    render();
    play('unlock');
    toast(amount === 100 ? '已通关 100 关并自动强化' : '通关结算　+'+fmt(gross)+' 金币');
  }
  function preset(level) {
    remember();
    state = F.simulate(level,3,2);
    page = level >= 200 ? 2 : 0;
    selected = ['arrow','first','nova'];
    qty = 1;
    render();
    toast('已载入第 '+fmt(level)+' 关');
  }
  function toggleSound() {
    sound = !sound;
    const btn = $('sound');
    btn.setAttribute('aria-checked',sound);
    btn.innerHTML = `${icon(sound?'volume':'mute')}音效<span>${sound?'已开启':'已关闭'}</span>`;
    if (!sound) Object.values(samples).forEach(a => a.pause());
    else play('tap');
  }
  $('forge').addEventListener('click', e => {
    if (e.target === $('shade')) return closeSheet();
    const b = e.target.closest('button');
    if (!b || b.disabled) return;
    const d = b.dataset;
    if (b.id === 'close') return closeSheet();
    if (d.open) return openSheet(d.open);
    if (d.kills) {
      chainSize = Number(d.kills);
      openSheet('curve');
      return document.querySelector('[data-kills="'+chainSize+'"]').focus({preventScroll:true});
    }
    if (b.id === 'sound') return toggleSound();
    if (dialog) closeSheet();
    if (b.id === 'range') return shoot();
    if (b.id === 'theme') {
      const html = document.documentElement;
      const dark = html.dataset.theme !== 'dark';
      html.dataset.theme = dark ? 'dark' : 'light';
      b.title = dark ? '切换到浅色' : '切换到深色';
      b.setAttribute('aria-label',b.title);
      b.innerHTML = icon(dark ? 'Sun':'Moon');
      return;
    }
    if (d.preset) preset(Number(d.preset));
    else if (d.clear || b.id==='earn') advance(Number(d.clear || 1));
    else if (b.id === 'undo') {
      ({state, page, selected, qty} = undo.pop());
      render(); toast('已撤销上一步');
    } else if (d.do === 'stats') openSheet('stats');
    else if (d.do === 'equip' || d.replace) activate(d.replace);
    else if (d.do === 'buy') buy();
    else if (d.qty) {
      qty = d.qty === 'max' ? 'max':Number(d.qty);
      renderDetail(); play('tap');
    } else if (d.star || d.page || d.do) {
      if (d.star) selected[page] = d.star;
      else if (d.do === 'base') {
        selected[0] = current().need || 'arrow'; page = 0;
      } else page = d.do === 'endless' ? 2 : Number(d.page);
      qty = 1; render(); play('tap');
    }
    if (!dialog && !b.isConnected && e.detail === 0) {
      const focus = d.star ? '.star.selected' : d.qty ? '[data-qty][aria-pressed=true]' : '.action:not(:disabled)';
      (document.querySelector(focus) || document.querySelector('.star.selected')).focus({preventScroll:true});
    }
  });
  document.addEventListener('keydown',e => {
    if (!dialog) return;
    if (e.key === 'Escape') closeSheet();
    if (e.key !== 'Tab') return;
    const items = $('shade').querySelectorAll('button:not(:disabled)');
    const first = items[0], last = items[items.length-1];
    if (e.shiftKey && document.activeElement === first) { last.focus(); e.preventDefault(); }
    else if (!e.shiftKey && document.activeElement === last) { first.focus(); e.preventDefault(); }
  });
  // Keep the review frame content-sized. On a phone, subtract the safe
  // insets before choosing how tightly to space the controls.
  const root = document.documentElement;
  const player = window.self === window.top && !root.hasAttribute('data-embed');
  root.classList.toggle('player',player);
  function fit() {
    const style = getComputedStyle($('forge'));
    const height = player ? window.innerHeight : parseFloat(style.getPropertyValue('--window'));
    const inset = key => parseFloat(style.getPropertyValue(key)) || 0;
    const usable = height - inset('--top') - inset('--bottom');
    if (player) $('forge').style.setProperty('--window',height+'px');
    root.classList.toggle('compact',usable < 820);
    root.classList.toggle('short',usable < 720);
    root.classList.toggle('small',usable < 640);
  }
  fit();
  window.addEventListener('resize',fit);
  new ResizeObserver(drawBricks).observe($('demo'));
  render();
})();
