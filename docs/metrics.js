// Only fixed event names leave the page. No cookies, URL parameters or visitor IDs.
(() => {
  if (location.origin !== 'https://doithoo.github.io' || !location.pathname.startsWith('/Filetile/')) return;
  const endpoint = 'https://filetile-counts.pages.dev/';
  const toggle = document.querySelector('#site-counts');
  const key = 'filetile.siteCountsDisabled';
  const blocked = navigator.globalPrivacyControl === true || navigator.doNotTrack === '1';
  const zh = document.documentElement.lang.startsWith('zh');
  function enabled() {
    try { return !blocked && localStorage.getItem(key) !== '1'; }
    catch { return false; }
  }
  function update() {
    toggle.setAttribute('aria-checked', String(enabled()));
    toggle.textContent = zh ? '网站统计：' + (enabled() ? '开' : '关')
                            : 'Site counts: ' + (enabled() ? 'on' : 'off');
    toggle.disabled = blocked;
    toggle.hidden = false;
  }
  toggle.onclick = () => {
    try { localStorage.setItem(key, enabled() ? '1' : '0'); }
    catch { toggle.disabled = true; }
    update();
  };
  window.addEventListener('storage', update);
  update();

  const count = event => {
    if (!enabled()) return;
    fetch(endpoint + event, {method:'POST', credentials:'omit', referrerPolicy:'no-referrer',
      redirect:'error', keepalive:true}).catch(() => {});
  };
  function source() {
    if (!document.referrer) return 'direct';
    const host = new URL(document.referrer).hostname;
    if (host === location.hostname) return 'internal';
    if (/(^|\.)github\.com$/.test(host)) return 'github';
    if (/(^|\.)(chatgpt\.com|claude\.ai|perplexity\.ai|gemini\.google\.com|deepseek\.com)$/.test(host)) return 'ai';
    if (/(^|\.)(google\.[a-z.]+|bing\.com|duckduckgo\.com|baidu\.com|search\.yahoo\.com)$/.test(host)) return 'search';
    if (/(^|\.)(x\.com|t\.co|reddit\.com|news\.ycombinator\.com|v2ex\.com|zhihu\.com)$/.test(host)) return 'social';
    return 'other';
  }
  const page = document.body.classList.contains('guide') ? 'guide'
             : document.body.classList.contains('changelog') ? 'changelog' : 'home';
  function view() {
    count(page + (zh ? '-zh' : '-en'));
    count('from-' + source());
  }
  if (document.prerendering) document.addEventListener('prerenderingchange', view, {once:true});
  else view();
  document.addEventListener('demoselect', e => {
    if (/^[a-z-]{1,24}$/.test(e.detail)) count('demo-' + e.detail);
  });
  document.addEventListener('click', e => {
    const link = e.target.closest('a');
    if (!link) return;
    if (link.href === document.querySelector('#install-help a[download]')?.href) count('download');
    else if (link.id === 'write-review') count('review');
    else if (link.closest('.review-links')) count(link.matches(':first-child') ? 'issue' : 'suggestion');
    else if (link.hash === '#feedback') count('feedback');
  }, true);
})();
