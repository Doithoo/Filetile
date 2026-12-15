// Apply the saved choice in the head, before drawing the page.
(() => {
  const key = 'filetile.appearance';
  const sheet = document.getElementById('dark-style');
  const system = matchMedia(sheet.media);
  const root = document.documentElement;
  let mode = 'auto';
  let picker;

  function apply(value) {
    mode = value === 'light' || value === 'dark' ? value : 'auto';
    const media = mode === 'auto' ? system.media : mode === 'dark' ? 'all' : 'not all';
    if (sheet.media !== media) sheet.media = media;
    for (const source of document.querySelectorAll('picture source[data-dark]')) {
      if (source.media !== media) source.media = media;
    }
    const theme = mode === 'auto' ? (system.matches ? 'dark' : 'light') : mode;
    if (root.dataset.theme !== theme) {
      root.dataset.theme = theme;
      document.dispatchEvent(new Event('themechange'));
    }
    if (picker) picker.querySelector('input[value="' + mode + '"]').checked = true;
  }

  function restore() {
    let saved = mode;
    try { saved = localStorage.getItem(key); } catch { /* Storage may be disabled. */ }
    apply(saved);
  }
  restore();
  system.addEventListener('change', () => { if (mode === 'auto') apply(mode); });
  window.addEventListener('storage', event => {
    if (event.key === key || event.key === null) restore();
  });
  window.addEventListener('pageshow', event => { if (event.persisted) restore(); });

  document.addEventListener('DOMContentLoaded', () => {
    picker = document.querySelector('.appearance');
    apply(mode);
    if (!picker) return;
    picker.hidden = false;
    let finish;
    picker.addEventListener('change', event => {
      root.classList.add('theming');
      clearTimeout(finish);
      finish = setTimeout(() => root.classList.remove('theming'), 320);
      apply(event.target.value);
      try {
        if (mode === 'auto') localStorage.removeItem(key);
        else localStorage.setItem(key, mode);
      } catch { /* The choice still works on this page if storage is disabled. */ }
    });
  });
})();
