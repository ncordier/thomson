const assert = require('node:assert/strict');
const fs = require('node:fs');
const test = require('node:test');
const vm = require('node:vm');

function loadDemo(seeds = [42]) {
  const elements = new Map();
  const context2d = {
    arc() {},
    beginPath() {},
    clearRect() {},
    fill() {},
    stroke() {},
  };
  const values = {
    'n-range': '20',
    'n-val': '20',
    'init-sel': 'random',
    'seed-input': '',
    'btn-run': 'Pause',
  };
  function element(id) {
    if (!elements.has(id)) {
      const listeners = {};
      elements.set(id, {
        id,
        value: values[id] || '',
        textContent: values[id] || '',
        checked: false,
        listeners,
        addEventListener(type, handler) {
          listeners[type] = handler;
        },
        getContext() {
          return context2d;
        },
      });
    }
    return elements.get(id);
  }
  let frame = null;
  const context = vm.createContext({
    console,
    crypto: {
      getRandomValues(array) {
        array[0] = seeds.length > 1 ? seeds.shift() : seeds[0];
      },
    },
    document: { getElementById: element },
    requestAnimationFrame(callback) {
      frame = callback;
    },
  });
  vm.runInContext(fs.readFileSync('demo.js', 'utf8'), context);
  return {
    element,
    runFrame() {
      assert.equal(typeof frame, 'function');
      frame();
    },
  };
}

function stat(stats, label) {
  const match = stats.match(new RegExp(`${label} = ([^ ·]+)`));
  assert.ok(match, `missing ${label} in ${stats}`);
  return match[1];
}

test('demo runs, pauses, and resets reproducibly', () => {
  const demo = loadDemo();
  const stats = demo.element('stats');
  const initialEnergy = stat(stats.textContent, 'Ep');
  assert.equal(demo.element('seed-input').value, '42');
  assert.match(stats.textContent, /best Ep/);
  demo.runFrame();
  assert.equal(stat(stats.textContent, 'iterations'), '10');
  demo.element('btn-run').listeners.click();
  const paused = stats.textContent;
  demo.runFrame();
  assert.equal(stats.textContent, paused);
  demo.element('btn-reset').listeners.click();
  assert.equal(stat(stats.textContent, 'Ep'), initialEnergy);
  assert.equal(stat(stats.textContent, 'iterations'), '0');
  assert.equal(demo.element('seed-input').value, '42');
});

test('demo accepts a new seed and displays the best configuration', () => {
  const demo = loadDemo([42, 43]);
  const stats = demo.element('stats');
  const firstEnergy = stat(stats.textContent, 'Ep');
  demo.element('btn-seed').listeners.click();
  assert.equal(demo.element('seed-input').value, '43');
  assert.notEqual(stat(stats.textContent, 'Ep'), firstEnergy);
  demo.runFrame();
  assert.match(stats.textContent, /best Ep = .*iteration/);
  demo.element('show-best').checked = true;
  assert.doesNotThrow(() => demo.element('show-best').listeners.change());
});
