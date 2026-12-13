// Standalone design sandbox. The only input from a battle is its clear number
// and a fixed grouping of 40 normal bricks into shots, as in upgrade_economy_model.gd.
const Forge = (() => {
  const base = [
    { id: 'arrow', name: '箭矢伤害', short: '伤害', icon: 'Crosshair', stat: '基础伤害',
      cap: 48, first: 100, last: 355000, step: 8, info: '提高每次命中的伤害，可叠加战斗技能加成。' },
    { id: 'pierce', name: '基础穿透', short: '穿透', icon: 'MoveUpRight', stat: '基础穿透',
      prices: [1600, 27000, 112000, 275000], info: '提升单箭穿透，密集砖阵中能击中更多目标。' },
    { id: 'brick', name: '碎砖收益', short: '收益', icon: 'Coins', stat: '碎砖收益',
      cap: 36, first: 120, last: 380000, step: 6, info: '增加碎砖金币，突破后下一关出现更多特殊砖。' },
    { id: 'combo', name: '连击加成', short: '连击', icon: 'Zap', stat: '每连击增幅',
      cap: 24, first: 360, last: 325000, step: 4, info: '同一箭连续击碎砖块时，逐块提高金币倍率。' },
    { id: 'reroll', name: '刷新容量', short: '刷新', icon: 'RefreshCw', stat: '刷新容量',
      prices: [950, 13000, 64000, 170000], info: '提高选卡刷新上限，每升一级立即补充一次。' },
    { id: 'slots', name: '技能槽位', short: '槽位', icon: 'Layers', stat: '技能槽位',
      prices: [2400, 36000, 145000], info: '多保留一个跨关战斗技能，最多同时装备四个。' },
    { id: 'draw', name: '回弦速度', short: '回弦', icon: 'Timer', stat: '发射间隔',
      cap: 16, first: 90, last: 310000, step: 4, info: '缩短两次发射之间的等待，基础间隔最低 0.40 秒。' },
    { id: 'power', name: '发射速度', short: '弹速', icon: 'Wind', stat: '弹速',
      cap: 21, first: 75, last: 335000, step: 7, info: '提高飞行速度，让反弹和穿透更加利落。' }
  ];
  for (const n of base) {
    if (n.prices) n.cap = n.prices.length;
    if (!n.step) n.step = 1;
  }
  const total = base.reduce((a, n) => a + n.cap, 0);
  const endless = [
    { id: 'nova', name: '伤害精通', short: '伤害', icon: 'Crosshair', need: 'arrow', first: 450000, stat: '基础伤害',
      info: '持续提高基础伤害，高阶增幅逐渐放缓。' },
    { id: 'sea', name: '收益精通', short: '收益', icon: 'Coins', need: 'brick', first: 360000, stat: '碎砖收益',
      info: '提高所有砖块的金币收益，核心奖金独立计算。' },
    { id: 'eternal', name: '连击精通', short: '连击', icon: 'Zap', need: 'combo', first: 185000, stat: '每连击增幅',
      info: '同时提高每次连击的收益和单箭倍率上限。' }
  ];
  const perks = [
    { id: 'first', name: '先手', icon: 'Target', at: 16, info: '每箭首次命中普通砖，伤害提高 35%。', stat:'首击伤害' },
    { id: 'wind', name: '追风', icon: 'Wind', at: 16, info: '弹速提高 15%，适合偏爱快速反弹的打法。', stat:'弹速' },
    { id: 'gold', name: '丰收', icon: 'Coins', at: 40, info: '每关的核心奖金提高 35%，与连击长度无关。', stat:'本关核心奖金' },
    { id: 'swift', name: '速射', icon: 'Timer', at: 72, info: '发射间隔再缩短 10%，可突破基础间隔下限。', stat:'发射间隔' },
    { id: 'turn', name: '巧选', icon: 'RefreshCw', at: 112, info: '选卡刷新提前一关补充，最短每 2 关补充一次。', stat:'补充周期' },
    { id: 'through', name: '连穿', icon: 'MoveUpRight', at: total + 20, info: '同一箭从第二块砖起，每次命中伤害提高 30%。', stat:'后续命中伤害' },
    { id: 'chain', name: '连胜', icon: 'Zap', at: total + 200, info: '单箭从第三次击碎起，每块砖的金币再增加 45%。', stat:'三连碎砖收益' },
    { id: 'bloom', name: '强攻', icon: 'BicepsFlexed', at: total + 1000, info: '每箭首次命中首领本体，伤害提高 40%。', stat:'首领首击伤害' }
  ];
  const nodes = base.concat(endless);
  const all = nodes.concat(perks);
  const find = id => all.find(n => n.id === id);
  const initial = () => ({
    level: 0, coins: 0, ranks: Object.fromEntries(nodes.map(n => [n.id, 0])),
    equipped: [], rolls: 1, lastRoll: 0
  });
  const sum = (s, list) => list.reduce((v, n) => v + s.ranks[n.id], 0);
  const count = s => sum(s, base);
  const depth = s => sum(s, endless);
  const slots = s => Number(count(s) >= 16) + Number(count(s) >= 72);
  function unlocked(s, n) {
    if (n.at) return n.at < total ? count(s) >= n.at : depth(s) >= n.at - total;
    return !n.need || (count(s) >= 120 && s.ranks[n.need] === find(n.need).cap);
  }
  function price(n, r) {
    if (r >= n.cap) return Infinity;
    if (n.need) return Math.ceil(n.first * Math.pow(1 + r / 36, 1.15));
    if (n.prices) return n.prices[r];
    return Math.round(n.first + (n.last - n.first) * Math.pow(r / (n.cap - 1), 2.45));
  }
  function quote(s, n, qty) {
    const start = s.ranks[n.id];
    const limit = Math.min((n.cap || Infinity) - start, qty === 'max' ? Infinity : qty);
    let cost = 0, amount = 0;
    while (amount < limit) {
      const next = price(n, start + amount);
      if (qty === 'max' && amount && cost + next > s.coins) break;
      cost += next;
      amount++;
    }
    return { cost, amount, ok: amount > 0 && cost <= s.coins && unlocked(s, n) };
  }
  function buy(s, n, qty) {
    const q = quote(s, n, qty);
    if (!q.ok) return false;
    s.coins -= q.cost;
    s.ranks[n.id] += q.amount;
    if (n.id === 'reroll') s.rolls += q.amount;
    return true;
  }
  function equip(s, perk, replace) {
    if (!perks.includes(perk) || !unlocked(s, perk)) return false;
    const active = s.equipped.indexOf(perk.id);
    if (active !== -1) s.equipped.splice(active, 1);
    else if (s.equipped.length < slots(s)) s.equipped.push(perk.id);
    else if (s.equipped.includes(replace)) s.equipped[s.equipped.indexOf(replace)] = perk.id;
    else return false;
    return true;
  }

  // Fixed-size mechanics stop at their caps. Infinite damage tracks the
  // quadratic in log2(level) used by Godot, both income boosts are logarithmic.
  function stats(s) {
    const r = s.ranks, on = id => s.equipped.includes(id);
    const nova = Math.log2(1 + r.nova / 36), chain = Math.log1p(r.eternal / 36);
    const damage = 2 + .72 * Math.log2(1 + r.arrow / 2) + .24 * Math.floor(r.arrow / 8)
      + .92 * nova + .136 * nova * nova;
    const power = 24 + 8 * (1 - Math.exp(-r.power / 10)) + .8 * Math.floor(r.power / 7);
    const draw = 1 - .03 * r.draw - .03 * Math.floor(r.draw / 4);
    const step = .25 + .0125 * r.combo + .12 * chain;
    const cap = 3 + Math.floor(r.combo / 4) + 3 * chain;
    const brick = 1 + .09 * r.brick + 1.44 * Math.log1p(r.sea / 36);
    const interval = [5,5,4,4,3][r.reroll] - Number(on('turn'));
    const bonus = Math.round(Math.round(240 * Math.pow(s.level, 1.15)) * (on('gold') ? 1.35 : 1));
    return {
      arrow: damage, nova: damage, pierce: 2 + r.pierce, brick, sea: brick, combo: step, eternal: step,
      cap, special: 10 + 2 * Math.floor(r.brick / 6), slots: 1 + r.slots, reroll: 1 + r.reroll,
      draw: draw * (on('swift') ? .9 : 1), power: power * (on('wind') ? 1.15 : 1),
      first: damage * (on('first') ? 1.35 : 1), through: damage * (on('through') ? 1.3 : 1),
      bloom: damage * (on('bloom') ? 1.4 : 1), gold: bonus, turn: interval,
      chain: (1 + step * 2) * (on('chain') ? 1.45 : 1), wind: power * (on('wind') ? 1.15 : 1),
      swift: draw * (on('swift') ? .9 : 1)
    };
  }
  function hp(level) {
    const l = Math.log2(Math.max(1, level));
    return Math.floor(3 + .8 * l + .2 * l * l);
  }
  function income(s, kills, v = stats(s)) {
    let amount = v.gold;
    const unit = 3 * Math.pow(s.level, 1.1) * v.brick;
    // k-th kills occur once per complete shot plus a possible partial shot.
    for (let k = 0; k < kills; k++) {
      const hits = Math.floor(40 / kills) + Number(k < 40 % kills);
      const reward = Math.round(unit * Math.min(v.cap, 1 + k * v.combo));
      amount += hits * Math.round(reward * (k >= 2 && s.equipped.includes('chain') ? 1.45 : 1));
    }
    return amount;
  }
  function clear(s, kills = 3) {
    s.level++;
    const v = stats(s);
    if (s.level - s.lastRoll >= v.turn) {
      s.rolls = Math.min(v.reroll, s.rolls + 1);
      s.lastRoll = s.level;
    }
    const earned = income(s, kills, v);
    s.coins += earned;
    return earned;
  }
  // Assign gold to the cheapest available rank, keeping perks a manual choice.
  function spend(s) {
    while (true) {
      let best, low = Infinity;
      for (const n of nodes) {
        const cost = price(n, s.ranks[n.id]);
        if (cost < low && cost <= s.coins && unlocked(s, n)) {
          low = cost;
          best = n;
        }
      }
      if (!best) break;
      buy(s, best, 1);
    }
  }
  function simulate(level, kills = 3, unspent = 0, observe) {
    const s = initial();
    for (let i = 1; i <= level; i++) {
      clear(s, kills);
      if (i <= level - unspent) spend(s);
      if (observe) observe(s);
    }
    return s;
  }
  return { base, endless, perks, nodes, total, find, initial, count, depth, slots, unlocked,
    price, quote, buy, equip, stats, hp, income, clear, spend, simulate };
})();
if (typeof module !== 'undefined') module.exports = Forge;
