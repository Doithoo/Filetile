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

const screenLink = document.querySelector('.screen');
const shot = screenLink.querySelector('img');
const nightShot = screenLink.querySelector('source');
const dark = matchMedia('(prefers-color-scheme: dark)');
const darkURL = url => url.replace(/-(two|three|four)\.webp$/, '-dark-$1.webp');
const choices = document.querySelector('.switch');
let pending;
choices.hidden = false;
for (const button of choices.children) {
  button.onclick = async () => {
    pending = button;
    const next = new Image();
    const url = button.dataset.image;
    next.src = dark.matches ? darkURL(url) : url;
    try {
      await next.decode();
    } catch {
      // Keep the last working screenshot if the network drops.
      return;
    }
    if (pending !== button) return;
    nightShot.srcset = darkURL(url);
    screenLink.href = shot.src = url;
    shot.alt = button.dataset.alt;
    for (const choice of choices.children) choice.setAttribute('aria-pressed', String(choice === button));
  };
}

const dialog = document.querySelector('dialog');
const photo = dialog.querySelector('img');
const note = dialog.querySelector('.note');
function preview(title, url, large = false) {
  dialog.querySelector('#preview-title').textContent = title;
  photo.hidden = !url;
  note.hidden = !!url;
  photo.classList.toggle('large', large);
  if (url) {
    photo.src = url;
    photo.alt = title;
  }
  dialog.showModal();
  dialog.scrollLeft = 0;
}
screenLink.onclick = event => {
  if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
  event.preventDefault();
  preview(shot.alt, shot.currentSrc, true);
};
dialog.querySelector('button').onclick = () => dialog.close();
dialog.addEventListener('click', event => {
  if (event.target === dialog) dialog.close();
});
dialog.addEventListener('keydown', event => {
  if (event.code === 'Space') {
    event.preventDefault();
    if (!event.repeat) dialog.close();
  }
});
document.querySelector('.hint').hidden = false;
for (const file of document.querySelectorAll('[data-preview]')) {
  file.hidden = false;
  file.onclick = () => preview(file.dataset.preview, file.querySelector('img')?.src);
}

const pattern = document.querySelector('.pattern');
const prefix = pattern.querySelector('input');
const digits = pattern.querySelector('select');
const names = document.querySelectorAll('.rename strong');
function showNames() {
  const base = prefix.value.trim();
  names.forEach((name, index) => {
    const counter = String(index + 1).padStart(Number(digits.value), '0');
    name.textContent = (base ? base + '_' : '') + counter + '.jpg';
  });
}
pattern.hidden = false;
prefix.addEventListener('input', showNames);
digits.addEventListener('change', showNames);
showNames();

const filters = document.querySelector('.filters');
const groups = document.querySelectorAll('[data-group]');
filters.hidden = false;
for (const filter of filters.children) {
  filter.onclick = () => {
    const category = filter.dataset.filter;
    for (const button of filters.children) {
      button.setAttribute('aria-pressed', String(button === filter));
    }
    for (const group of groups) {
      group.hidden = category !== 'all' && category !== group.dataset.group;
    }
  };
}

// The full, accessible feature list lives in the catalog below the tour.
const ribbon = document.querySelector('.ribbon');
const toggle = ribbon.querySelector('button');
const rows = [document.createElement('div'), document.createElement('div')];
document.querySelectorAll('.catalog [data-example]').forEach((feature, index) => {
  const chip = document.createElement('span');
  chip.append(feature.querySelector('svg').cloneNode(true), feature.dataset.example);
  rows[index % 2].append(chip);
});
for (const row of rows) {
  const track = document.createElement('div');
  track.className = 'track';
  // Three identical sets keep even the widest view filled while one set slides past.
  track.append(row, row.cloneNode(true), row.cloneNode(true));
  ribbon.querySelector('.tracks').append(track);
}
const pauseLabel = toggle.getAttribute('aria-label');
toggle.onclick = () => {
  const paused = ribbon.classList.toggle('paused');
  toggle.setAttribute('aria-label', paused ? toggle.dataset.resume : pauseLabel);
};
ribbon.hidden = false;
new IntersectionObserver(([entry]) => {
  ribbon.classList.toggle('running', entry.isIntersecting);
}).observe(ribbon);
