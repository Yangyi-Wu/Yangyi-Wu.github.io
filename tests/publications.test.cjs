const { test } = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const code = fs.readFileSync('assets/js/publications.js', 'utf8');

function setup(lang = 'en', path = '/publications/', sessionStorage) {
  const control = () => ({ value: '', handlers: {}, focus() { this.focused = true; }, addEventListener(event, fn) { this.handlers[event] = fn; } });
  const input = control();
  const select = control();
  select.options = ['', 'inequality', 'restructuring', 'transformation'].map(value => ({ value }));
  const reset = control();
  const list = { classList: { toggle(key, value) { list[key] = value; } } };
  const density = Object.assign(control(), {
    hidden: true, getAttribute(key) { return this[key]; }, setAttribute(key, value) { this[key] = value; }
  });
  const location = new URL(path, 'https://example.com');
  const windowHandlers = {};
  const events = [];
  const entries = [
    ['Park equity', 'inequality', '公园公平 伍杨屹'], ['Housing Shanghai', 'restructuring inequality', '住房 上海 伍杨屹'], ['Industry Wuhan', 'transformation', '产业 武汉 伍杨屹']
  ].map(([textContent, topics, keywords]) => ({ textContent, hidden: false, getAttribute: name => name === 'data-publication-themes' ? topics : textContent + ' ' + keywords }));
  const groups = [entries.slice(0, 2), entries.slice(2)].map(items => ({ hidden: false, querySelectorAll: () => items }));
  const years = ['journal-2025', 'journal-2020', 'book-2025'].map((id, index) => ({ id, hidden: false, querySelectorAll: () => [entries[index]] }));
  const yearLinks = years.slice(0, 2).map(year => ({ hidden: false, getAttribute: () => '#' + year.id }));
  const yearNav = { hidden: false, querySelectorAll: () => yearLinks };
  const empty = { hidden: true };
  const count = { textContent: '' };
  const paperLinks = Array.from({ length: 2 }, () => ({ href: 'https://example.com/publication/park' }));
  const search = { hidden: true, querySelector: selector => ({ input, select, '[data-publication-reset]': reset })[selector] };
  vm.runInNewContext(code, { URL, URLSearchParams, Event, sessionStorage,
    window: { location, addEventListener(event, fn) { windowHandlers[event] = fn; } },
    history: { state: null, replaceState(a, b, path) { location.href = new URL(path, location.origin).href; } },
    document: {
    documentElement: { lang },
    querySelector: selector => ({ '.publication-density': density, '.group-page--publications': list,
      '[data-publication-search]': search, '[data-publication-empty]': empty, '[data-publication-count]': count, '[data-publication-years]': yearNav })[selector],
    querySelectorAll: selector => ({ '.publication-group': groups, '[data-paper-link]': paperLinks, '[data-publication-year-group]': years })[selector] || [],
    getElementById: id => years.find(year => year.id === id),
    dispatchEvent(event) { events.push(event.type); }
  } });
  return { input, select, reset, density, list, entries, groups, years, yearLinks, yearNav, empty, count, search, location, windowHandlers, events, paperLinks };
}

test('compact display survives a language change without changing search or the shared URL', () => {
  const storage = { getItem(key) { return this[key]; }, setItem(key, value) { this[key] = value; } };
  const zh = setup('zh', '/zh/publications/?q=park', storage);
  assert.equal(zh.density.hidden, false);
  assert.equal(zh.density['aria-pressed'], 'false');
  zh.density.handlers.click();
  assert.equal(zh.location.search, '?q=park');
  const en = setup('en', '/publications/?q=park', storage);
  assert.equal(en.list['compact-publications'], true);
  assert.equal(en.density['aria-pressed'], 'true');
  en.density.handlers.click();
  assert.equal(en.list['compact-publications'], false);
  assert.equal(en.count.textContent, '1 publication');
});

test('compact mode is still usable when session storage is unavailable', () => {
  const state = setup();
  state.density.handlers.click();
  assert.equal(state.list['compact-publications'], true);
  state.density.handlers.click();
  assert.equal(state.density['aria-pressed'], 'false');
});

test('both paper links carry only the active filters, including on reset', () => {
  const state = setup('zh', '/zh/publications/?q=公园&theme=inequality&ref=news#paper-park');
  for (const link of state.paperLinks) {
    const url = new URL(link.href);
    assert.deepEqual(Object.fromEntries(url.searchParams), { q: '公园', theme: 'inequality' });
  }
  state.reset.handlers.click();
  assert.equal(state.location.hash, '');
  assert.ok(state.paperLinks.every(link => !new URL(link.href).search));
});

test('reading a filtered result returns to that entry in the active language; direct visits stay unfiltered', () => {
  for (const lang of ['zh', 'en']) {
    const list = 'https://example.com' + (lang === 'zh' ? '/zh' : '') + '/publications/';
    const links = Array.from({ length: 2 }, () => ({
      href: list, dataset: { paperId: 'paper-park' }, label: { textContent: 'All' }, querySelector() { return this.label; }
    }));
    function visit(search) {
      vm.runInNewContext(code, { URL, URLSearchParams, window: { location: { search } },
        document: { documentElement: { lang }, querySelectorAll: s => s === '[data-paper-id]' ? links : [] } });
    }
    visit('?ref=home');
    assert.ok(links.every(link => link.href === list && link.label.textContent === 'All'));
    visit('?q=park&theme=inequality&return=https://other.example');
    for (const link of links) {
      assert.equal(link.href, list + '?q=park&theme=inequality#paper-park');
      assert.equal(link.label.textContent, lang === 'zh' ? '返回检索结果' : 'Back to results');
    }
  }
});

test('shows all publications initially and exposes controls', () => {
  const state = setup();
  assert.equal(state.search.hidden, false);
  assert.equal(state.count.textContent, '3 publications');
  assert.ok(state.entries.every(entry => !entry.hidden));
});
test('combines theme and case-insensitive text, including multi-theme papers', () => {
  const state = setup('zh');
  state.select.value = 'inequality';
  state.select.handlers.change();
  assert.equal(state.count.textContent, '2 项成果');
  assert.equal(state.groups[1].hidden, true);
  state.input.value = ' SHANGHAI ';
  state.input.handlers.input();
  assert.equal(state.count.textContent, '1 项成果');
  assert.equal(state.entries[1].hidden, false);
});
test('empty state and reset restore all categories', () => {
  const state = setup();
  state.input.value = 'unmatched';
  state.input.handlers.input();
  assert.equal(state.empty.hidden, false);
  assert.ok(state.groups.every(group => group.hidden));
  state.input.value = '';
  state.input.handlers.input();
  assert.equal(state.empty.hidden, true);
  assert.ok(state.groups.every(group => !group.hidden));
});
test('unrelated pages require no publication controls', () => {
  assert.doesNotThrow(() => vm.runInNewContext(code, { document: { querySelector: () => null, querySelectorAll: () => [] } }));
});
test('year navigation targets only visible journal years and restores after clearing search', () => {
  const state = setup();
  state.input.value = 'housing';
  state.input.handlers.input();
  assert.deepEqual(state.years.map(year => year.hidden), [true, false, true]);
  assert.deepEqual(state.yearLinks.map(link => link.hidden), [true, false]);
  assert.equal(state.yearNav.hidden, false);
  state.input.value = '';
  state.input.handlers.input();
  assert.ok(state.years.every(year => !year.hidden));
  assert.ok(state.yearLinks.every(link => !link.hidden));
});
test('a non-journal match does not expose an empty journal year with the same date', () => {
  const state = setup();
  state.select.value = 'transformation';
  state.select.handlers.change();
  assert.equal(state.count.textContent, '1 publication');
  assert.equal(state.years[2].hidden, false);
  assert.equal(state.yearNav.hidden, true);
  assert.ok(state.yearLinks.every(link => link.hidden));
  state.select.value = '';
  state.select.handlers.change();
  assert.equal(state.yearNav.hidden, false);
});

test('Chinese terms, PI name and full-width English are searchable in either language', () => {
  for (const lang of ['zh', 'en']) {
    const state = setup(lang);
    for (const [query, count] of [['公园', 1], ['住房 上海', 1], ['武汉', 1], ['伍杨屹', 3], ['ＰＡＲＫ', 1]]) {
      state.input.value = query;
      state.input.handlers.input();
      assert.equal(state.entries.filter(entry => !entry.hidden).length, count, query);
    }
  }
});

test('restores shared filter URLs and keeps unrelated params and year anchors', () => {
  const state = setup('en', '/publications/?q=住房&theme=inequality&ref=news#journal-2020');
  assert.equal(state.entries.filter(entry => !entry.hidden).length, 1);
  assert.equal(state.input.value, '住房');
  state.input.value = '公园';
  state.input.handlers.input();
  assert.equal(state.location.searchParams.get('q'), '公园');
  assert.equal(state.location.searchParams.get('theme'), 'inequality');
  assert.equal(state.location.searchParams.get('ref'), 'news');
  assert.equal(state.location.hash, '#journal-2020');
  assert.equal(state.events.at(-1), 'site:locationchange');
});

test('clear filters restores results, clears only filter params and focuses search', () => {
  const state = setup('zh', '/zh/publications/?q=公园&theme=inequality&ref=1');
  assert.equal(state.reset.disabled, false);
  state.reset.handlers.click();
  assert.equal(state.count.textContent, '3 项成果');
  assert.equal(state.location.search, '?ref=1');
  assert.equal(state.reset.disabled, true);
  assert.equal(state.input.focused, true);
});

test('history and page restoration reflect the URL; unknown themes cannot hide everything', () => {
  const state = setup('en', '/publications/?theme=invalid');
  assert.equal(state.select.value, '');
  assert.equal(state.count.textContent, '3 publications');
  state.location.search = '?q=武汉';
  state.windowHandlers.popstate();
  assert.equal(state.entries[2].hidden, false);
  assert.equal(state.count.textContent, '1 publication');
  state.location.search = '';
  state.windowHandlers.pageshow();
  assert.equal(state.count.textContent, '3 publications');
});
