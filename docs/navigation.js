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
