(() => {
  if (window.dash) return;

  const styles = document.createElement('style');
  styles.textContent = `
    :root {
      --font-anthropic-sans: -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif;
      --font-anthropic-serif: "New York", Georgia, serif;
      --color-fg: #1f1e1c; --color-fg-muted: #6b6862; --color-bg: #faf9f5; --color-panel: #ffffff;
      --color-border-line: #e3e0d8; --color-ok: #2e7d4f; --color-warn: #b26a00; --color-bad: #c0392b;
      --cds-font-size-caption: 12px; --cds-font-size-body: 14px; --cds-font-size-heading: 18px; --cds-font-size-title: 28px;
      --cds-font-weight-medium: 600;
      --cds-gap-xs: 4px; --cds-gap-sm: 8px; --cds-gap-md: 12px; --cds-gap-lg: 16px; --cds-gap-xl: 28px;
      --cds-pad-xs: 4px; --cds-pad-sm: 8px; --cds-pad-md: 12px; --cds-pad-lg: 16px; --cds-pad-xl: 28px;
      --cds-radius: 8px;
      --cds-chart-grid: #ecebe6; --cds-chart-axis: #c9c6bd; --cds-text-secondary: #6b6862;
      --cds-surface-popover: #ffffff; --cds-border: #e3e0d8; --cds-shadow-popover: 0 4px 16px rgba(0, 0, 0, 0.12);
      --chart-1: #3266ad;
    }
    @media (prefers-color-scheme: dark) {
      :root {
        --color-fg: #ecebe6; --color-fg-muted: #a5a29a; --color-bg: #1c1b19; --color-panel: #262522;
        --color-border-line: #3a3833; --color-ok: #5fbf85; --color-bad: #e5766a;
        --cds-chart-grid: #33312d; --cds-chart-axis: #4a4842; --cds-text-secondary: #a5a29a;
        --cds-surface-popover: #2c2b28; --cds-border: #3a3833; --chart-1: #6c9be0;
      }
    }
    body { margin: 0; padding: 28px; background: var(--color-bg); color: var(--color-fg); font-family: var(--font-anthropic-sans); font-size: var(--cds-font-size-body); }
    .dash-select { font: inherit; color: var(--color-fg); background-color: var(--color-panel); border: 1px solid var(--color-border-line); border-radius: var(--cds-radius); padding: 6px 10px; min-height: 36px; }
    .as-local-missing { padding: 16px; margin-bottom: 16px; border: 1px solid var(--color-bad); border-radius: var(--cds-radius); color: var(--color-bad); }
  `;
  document.head.appendChild(styles);

  const files = window.APP_STATS_DATA || null;
  const sources = {};
  if (files) {
    Object.entries(files).forEach(([id, text]) => { sources[id] = d3.csvParse(text); });
  }

  const calcs = {};
  const cache = {};
  const drawings = {};
  const dataListeners = [];
  const mounted = new WeakMap();
  let params = {};

  const answer = (status, rows) => ({ status, data: rows, columns: rows && rows.columns, message: '', refreshing: false, truncated: false, meta: [] });

  function data(id) {
    if (sources[id]) return answer('ok', sources[id]);
    if (!calcs[id]) return answer(files ? 'missing' : 'error', []);
    if (!(id in cache)) {
      const inputs = calcs[id].inputs.map((input) => {
        const source = data(input);
        return source.status === 'ok' ? source.data : [];
      });
      try {
        cache[id] = calcs[id].fn(...inputs);
      } catch (error) {
        console.error(`calc ${id}`, error);
        cache[id] = null;
      }
    }
    return cache[id] == null ? answer('error', null) : answer('ok', cache[id]);
  }

  function safely(name, work) {
    try { work(); } catch (error) { console.error(name, error); }
  }

  function render() {
    Object.keys(cache).forEach((id) => { delete cache[id]; });
    dataListeners.forEach((listener) => safely('onData', listener));
    document.querySelectorAll('[data-draw]').forEach((el) => {
      const drawing = drawings[el.dataset.draw];
      if (!drawing) return;
      if (typeof drawing === 'function') {
        safely(el.dataset.draw, () => drawing(el));
        return;
      }
      safely(el.dataset.draw, () => {
        if (!mounted.has(el)) mounted.set(el, drawing.mount ? drawing.mount(el) : undefined);
        if (drawing.update) drawing.update(el, mounted.get(el));
      });
    });
  }

  window.dash = {
    colors: ['var(--chart-1)', '#e07b39', '#3a9a5b', '#8a5cc2', '#c94f7c'],
    data,
    calc: (id, definition) => { calcs[id] = definition; },
    loader: () => {},
    draw: (name, drawing) => {
      if (drawing) drawings[name] = drawing;
      else render();
    },
    onData: (listener) => { dataListeners.push(listener); },
    params: () => ({ ...params }),
    setParams: (changes) => {
      Object.entries(changes).forEach(([name, value]) => {
        if (value == null) delete params[name];
        else params[name] = value;
      });
      render();
    },
    resetParams: () => { params = {}; render(); },
    refresh: () => {},
    setLink: () => {}
  };

  let resizeTimer = null;
  window.addEventListener('resize', () => {
    clearTimeout(resizeTimer);
    resizeTimer = setTimeout(render, 150);
  });

  document.addEventListener('DOMContentLoaded', () => {
    if (!files) {
      const note = document.createElement('p');
      note.className = 'as-local-missing';
      note.textContent = 'No local data yet. Run: ruby Extras/app-stats/fetch.rb';
      document.body.prepend(note);
    }
    render();
  });
})();
