// Use the same CHROME89_PUPPETEER installation as bench/chrome89.mjs.
const test = require('node:test');
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const path = require('node:path');

const driver = process.env.CHROME89_PUPPETEER;
test('Portrait upgrade controls stay in reach across tabs and safe areas', {
  skip: !driver && 'Set CHROME89_PUPPETEER to the Puppeteer 6 installation'
}, async t => {
  const browser = await require(driver).launch({
    executablePath: process.env.CHROME_BIN || undefined,
    args: ['--no-sandbox', '--disable-dev-shm-usage', '--disable-gpu']
  });
  t.after(() => browser.close());
  const errors = [];
  const page = await browser.newPage();
  page.on('pageerror', e => errors.push(String(e)));
  const url = pathToFileURL(path.join(__dirname, 'index.html')).href;
  for (const [width,height,top = 0,bottom = 0] of [
    [320,568], [360,640], [375,667], [375,812,44,34], [390,844,47,34],
    [412,915], [430,932,59,34]
  ]) {
    await page.setViewport({ width,height,isMobile:true,hasTouch:true });
    await page.goto(url);
    const issues = await page.evaluate(([top,bottom]) => {
      const el = selector => document.querySelector(selector);
      const box = selector => el(selector).getBoundingClientRect();
      const click = selector => el(selector).click();
      el('#forge').style.setProperty('--top',top+'px');
      el('#forge').style.setProperty('--bottom',bottom+'px');
      window.dispatchEvent(new Event('resize'));
      const tabY = box('nav').top;
      const failures = [];
      for (const level of [29,10000]) {
        if (level !== 29) {
          click('.trial');
          click('[data-preset="10000"]');
        }
        for (const tab of [0,1,2]) {
          click('[data-page="'+tab+'"]');
          const stars = [...document.querySelectorAll('[data-star]')];
          if (tab < 2 && new Set(stars.map(s => s.offsetTop)).size !== 2) failures.push('grid');
          for (const star of stars) {
            const key = star.dataset.star;
            click('[data-star="'+key+'"]');
            if (Math.abs(box('nav').top-tabY)>1) failures.push(key+' moved tabs');
            if (box('.action').bottom > innerHeight-bottom || box('h1').top < top ||
                box('.detail').bottom > box('footer').top+1) failures.push(key+' safe area');
            for (const selector of ['.star.selected','.action','[data-qty]']) {
              if (!el(selector)) continue;
              const r = box(selector);
              if (r.width<43.9 || r.height<43.9) failures.push(key+' small '+selector);
            }
            for (const selector of ['header','.metric','footer','.action','#stars']) {
              if (el(selector).scrollWidth>el(selector).clientWidth+1) failures.push(key+' overflow '+selector);
            }
            if (document.scrollingElement.scrollHeight>innerHeight+1) failures.push(key+' scroll');
          }
        }
      }
      return failures;
    }, [top,bottom]);
    assert.deepEqual(issues,[],width+' × '+height+' '+issues.join(', '));
  }
  assert.deepEqual(errors,[]);
});
