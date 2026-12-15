const menu = document.querySelector('.menu');
const bar = document.querySelector('nav');
const links = document.querySelector('#links');

// Browsers without scroll timelines also need to track changes to page height.
if (!CSS.supports('animation-timeline: scroll(root block)')) {
  const root = document.documentElement;
  const updateProgress = () => {
    const distance = root.scrollHeight - root.clientHeight;
    const progress = distance > 0 ? Math.max(0, Math.min(1, window.scrollY / distance)) : 0;
    bar.style.setProperty('--scroll-progress', progress);
  };
  window.addEventListener('scroll', updateProgress, { passive: true });
  window.addEventListener('resize', updateProgress);
  new ResizeObserver(updateProgress).observe(document.body);
  updateProgress();
}

const menuOpen = () => menu.getAttribute('aria-expanded') === 'true';
function toggleMenu(open) {
  menu.setAttribute('aria-expanded', String(open));
  if (open) links.querySelector('a').focus({ preventScroll: true });
}
menu.hidden = false;
menu.onclick = () => toggleMenu(!menuOpen());
document.addEventListener('click', event => {
  if (menuOpen() && (!bar.contains(event.target) || event.target.closest('a'))) toggleMenu(false);
});
document.addEventListener('keydown', event => {
  if (event.key === 'Escape' && menuOpen()) {
    toggleMenu(false);
    menu.focus();
  }
});
bar.addEventListener('focusout', event => {
  if (menuOpen() && event.relatedTarget && !bar.contains(event.relatedTarget)) toggleMenu(false);
});

async function copySiteLink(button, url) {
  const zh = document.documentElement.lang.startsWith('zh');
  try {
    await navigator.clipboard.writeText(url);
    const label = button.querySelector('span') || button;
    const original = label.dataset.original ??= label.textContent;
    label.textContent = zh ? '已复制' : 'Copied';
    clearTimeout(button.feedback);
    button.feedback = setTimeout(() => { label.textContent = original; }, 1800);
  } catch {
    window.prompt(zh ? '复制链接' : 'Copy link', url);
  }
}

(() => {
  const panel = document.querySelector('#install-help');
  const retry = panel.querySelector('a[download]');
  let opener;
  const dismiss = () => {
    if (panel.contains(document.activeElement)) opener?.focus({ preventScroll: true });
    panel.hidden = true;
  };
  panel.querySelector('.dismiss').onclick = dismiss;
  panel.querySelector('[data-copy]').onclick = event => copySiteLink(event.currentTarget, retry.href);
  for (const copy of document.querySelectorAll('.copy-mac')) {
    copy.hidden = false;
    copy.onclick = () => copySiteLink(copy, retry.href);
  }
  document.addEventListener('keydown', event => {
    if (!panel.hidden && event.key === 'Escape') dismiss();
  });
  document.addEventListener('click', event => {
    if (panel.contains(event.target)) return;
    if (!panel.hidden) dismiss();
    const link = event.target.closest('a');
    if (link?.href !== retry.href || event.ctrlKey || event.metaKey || event.altKey || event.shiftKey) return;
    // Let the browser handle the attachment directly, even without JavaScript.
    opener = link;
    panel.hidden = false;
    panel.focus({ preventScroll: true });
  });
})();

(() => {
  // Reading pages already mark their current link; home sections change as we scroll.
  let current = links.querySelector('[aria-current]');
  function positionLine() {
    links.classList.toggle('marked', !!current);
    if (!current) return;
    links.style.setProperty('--left', current.offsetLeft + 'px');
    links.style.setProperty('--width', current.offsetWidth + 'px');
  }
  function track() {
    bar.classList.toggle('scrolled', scrollY > 16);
  }
  document.addEventListener('sectionchange', event => {
    const next = [...links.children].find(link => link.hash === '#' + event.detail);
    if (next === current) return;
    current?.removeAttribute('aria-current');
    current = next;
    current?.setAttribute('aria-current', 'location');
    positionLine();
  });
  window.addEventListener('scroll', track, { passive: true });
  window.addEventListener('pageshow', track);
  new ResizeObserver(positionLine).observe(links);
})();
