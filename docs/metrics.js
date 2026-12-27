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
    let host;
    try { host = new URL(document.referrer).hostname; } catch { return 'other'; }
    if (host === location.hostname) return 'internal';
    if (/(^|\.)github\.com$/.test(host)) return 'github';
    if (/(^|\.)(chatgpt\.com|claude\.ai|perplexity\.ai|gemini\.google\.com|deepseek\.com)$/.test(host)) return 'ai';
    if (/(^|\.)(google\.[a-z.]+|bing\.com|duckduckgo\.com|baidu\.com|search\.yahoo\.com)$/.test(host)) return 'search';
    if (/(^|\.)(x\.com|t\.co|reddit\.com|news\.ycombinator\.com|v2ex\.com|zhihu\.com)$/.test(host)) return 'social';
    return 'other';
  }
  const page = document.body.classList.contains('guide') ? 'guide'
             : document.body.classList.contains('changelog') ? 'changelog' : 'home';
  // BEGIN visitorCounter
  // The browser keeps a UTC date, a coarse channel and a converted flag.
  // No persistent identifier, complete URL or free-form campaign value is sent.
  function visitorCounter(storageKey, endpoint, enabled, source) {
    const campaigns = new Set(['github', 'search', 'social', 'ai', 'newsletter', 'reddit',
      'x', 'v2ex', 'producthunt', 'bilibili', 'xiaohongshu', 'zhihu', 'wechat', 'community']);
    const valid = new Set([...campaigns, 'direct', 'internal', 'other']);
    return (converted = false) => {
      if (!enabled()) return;
      const day = new Date().toISOString().slice(0,10);
      const send = event => fetch(endpoint + 'v2-' + event, {
        method: 'POST', credentials: 'omit', referrerPolicy: 'no-referrer',
        keepalive: true, redirect: 'error',
      }).catch(() => {});
      try {
        const [saved, channel, clicked] = (localStorage.getItem(storageKey) || '').split('|');
        const fresh = saved !== day || !valid.has(channel);
        const campaign = new URLSearchParams(location.search).get('utm_source')?.toLowerCase();
        const first = fresh ? (campaigns.has(campaign) ? campaign : source()) : channel;
        if (!valid.has(first)) return;
        if (fresh || (converted && clicked !== '1')) {
          localStorage.setItem(storageKey, [day, first, converted ? 1 : 0].join('|'));
          if (fresh) send('visit-' + first);
          if (converted) send('convert-' + first);
        }
      } catch { /* Storage unavailable. Never fall back to fingerprinting. */ }
    };
  }
  // END visitorCounter
  const visit = visitorCounter('filetile.dayChannel',
    'https://products-insights.pages.dev/count/filetile/', enabled, source);
  function view() {
    visit();
    count(page + (zh ? '-zh' : '-en'));
    count('from-' + source());
  }
  if (document.prerendering) document.addEventListener('prerenderingchange', view, {once:true});
  else view();
  document.addEventListener('demoselect', e => {
    if (/^[a-z-]{1,24}$/.test(e.detail)) count('demo-' + e.detail);
  });
  document.addEventListener('auxclick', e => {
    if (e.button !== 1) return;
    const link = e.target.closest('a');
    if (link && link.href === document.querySelector('#install-help a[download]')?.href) {
      visit(true); count('download');
    }
  }, true);
  document.addEventListener('click', e => {
    const link = e.target.closest('a');
    if (!link) return;
    if (link.href === document.querySelector('#install-help a[download]')?.href) { visit(true); count('download'); }
    else if (link.id === 'write-review') count('review');
    else if (link.closest('.review-links')) count(link.matches(':first-child') ? 'issue' : 'suggestion');
    else if (link.hash === '#feedback') count('feedback');
  }, true);
})();
