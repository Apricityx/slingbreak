const test = require('node:test');
const assert = require('node:assert/strict');
const F = require('./economy');

test('The trial begins with one affordable damage breakthrough and no free credits', () => {
  const s = F.simulate(29,3,2), node = F.find('arrow');
  assert.equal(s.coins,49939);
  assert.equal(s.ranks.arrow,15);
  const before = F.stats(s).arrow;
  assert.equal(F.buy(s,node,5),false);
  assert.equal(s.coins,49939);
  assert.deepEqual(F.quote(s,node,1),{amount:1,cost:21722,ok:true});
  assert.ok(F.buy(s,node,1));
  assert.equal(s.coins,28217);
  assert.ok(F.stats(s).arrow - before > .24);
});

test('Maximum upgrades match individual purchases and stop at caps', () => {
  for (const n of F.base) {
    const s = F.initial(), single = F.initial();
    single.coins = s.coins = 20000000;
    assert.equal(F.buy(s,n,'max'),true);
    for (let i=0; i<n.cap; i++) assert.ok(F.buy(single,n,1));
    assert.deepEqual(s,single);
    assert.equal(F.buy(s,n,1),false);
    assert.equal(s.rolls,F.stats(s).reroll);
  }
  const s = F.simulate(29,3,2), q = F.quote(s,F.base[0],'max');
  assert.ok(q.cost <= s.coins && q.cost + F.price(F.base[0],s.ranks.arrow+q.amount) > s.coins);
});

test('Endless upgrades require both the total and the matching attribute', () => {
  const s = F.initial();
  s.coins = 30000000;
  F.buy(s,F.find('arrow'),'max');
  assert.equal(F.buy(s,F.find('nova'),1),false);
  for (const key of ['brick','draw','power']) F.buy(s,F.find(key),'max');
  const count = F.count(s);
  assert.ok(count >= 120 && count < F.total);
  assert.ok(F.buy(s,F.find('nova'),5));
  assert.equal(F.count(s),count);
  assert.equal(F.depth(s),5);
  assert.equal(F.buy(s,F.find('eternal'),1),false);
});

test('Feature slots are gated, swappable, and have measurable effects', () => {
  const s = F.initial(), a = F.find('first'), b = F.find('wind');
  assert.equal(F.equip(s,a),false);
  s.ranks.arrow=16;
  assert.ok(F.equip(s,a));
  assert.equal(F.stats(s).first,F.stats(s).arrow*1.35);
  assert.equal(F.equip(s,b),false);
  assert.ok(F.equip(s,b,'first'));
  assert.equal(F.stats(s).first,F.stats(s).arrow);
  assert.ok(F.stats(s).power>24);
  const late = F.simulate(2000);
  assert.equal(F.slots(late),2);
  for (const n of F.perks) {
    const v = F.stats(late)[n.id], income = F.income(late,3);
    assert.ok(F.equip(late,n));
    assert.notEqual(F.stats(late)[n.id],v);
    if (['chain','gold'].includes(n.id)) assert.ok(F.income(late,3)>income);
    assert.ok(F.equip(late,n));
    assert.equal(F.stats(late)[n.id],v);
  }
});

test('Baseline rates and late endurance for three shot distributions', () => {
  for (const [kills,completion] of [[1,204],[3,181],[12,132]]) {
    let complete, slot, firstEndless, last100;
    const s = F.simulate(10000,kills,0,s => {
      if (!slot && s.ranks.slots) slot=s.level;
      if (!complete && F.count(s)===F.total) complete=s.level;
      if (!firstEndless && F.depth(s)>0) firstEndless=s.level;
      if (s.level===9900) last100=F.depth(s);
      assert.ok(s.coins>=0 && Number.isSafeInteger(s.coins));
    });
    assert.equal(complete,completion);
    if (kills===3) assert.deepEqual([slot,firstEndless,F.depth(s)-last100],[9,143,124]);
    assert.equal(Math.ceil(F.hp(s.level)/F.stats(s).arrow),3);
    assert.ok(F.depth(s)>1000);
    assert.equal(F.stats(s).slots,4);
    assert.equal(F.stats(s).pierce,6);
  }
});
