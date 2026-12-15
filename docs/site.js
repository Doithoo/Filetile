// Reveal the original, fully laid out heading. Measuring glyph edges keeps
// proportional type, kerning and line breaks intact without rewriting text.
function introduceHeadline() {
  const heading = document.querySelector('.hero h1');
  const start = heading?.getAnimations().find(a => a.animationName === 'headline-ready');
  if (!start) return; // Reduced motion, or the title is already visible.
  start.cancel();
  if (location.hash || document.hidden) return;

  const motion = matchMedia('(prefers-reduced-motion: no-preference)');
  const box = heading.getBoundingClientRect();
  const em = parseFloat(getComputedStyle(heading).fontSize);
  const range = document.createRange();
  const frames = [];
  const interval = heading.matches(':lang(zh)') ? 86 : 40;
  let time = 0;
  const text = document.createTreeWalker(heading, NodeFilter.SHOW_TEXT);
  while (text.nextNode()) {
    const node = text.currentNode;
    if (frames.length) time += 140;
    let index = 0;
    for (const character of node.data) {
      range.setStart(node, index);
      index += character.length;
      if (!character.trim()) continue;
      range.setEnd(node, index);
      const rect = range.getBoundingClientRect();
      // Tight tracking crowds the period; the full-width comma has extra space.
      const inset = character === '，' ? -.15 : character === '.' ? .07 : 0;
      const x = Math.ceil(rect.right - box.left + inset * em);
      const y = Math.max(0, rect.top - box.top);
      const bottom = rect.bottom - box.top;
      // Keep previous lines visible when the blue phrase wraps below the first.
      frames.push({
        clipPath: `polygon(0 0, 100% 0, 100% ${y}px, ${x}px ${y}px, ${x}px ${bottom}px, 0 ${bottom}px)`,
        offset: time, easing: 'steps(1, end)'
      });
      time += interval;
    }
  }
  if (!frames.length) return;
  for (const frame of frames) frame.offset /= time;
  frames.push({ offset: 1, clipPath: 'none' });
  const reveal = heading.animate(frames, time);
  const finish = () => reveal.cancel();
  window.addEventListener('resize', finish, { once: true });
  motion.addEventListener('change', finish, { once: true });
  reveal.onfinish = reveal.oncancel = () => {
    window.removeEventListener('resize', finish);
    motion.removeEventListener('change', finish);
  };
}

introduceHeadline();

const backdrop = document.querySelector('.daybreak');
if (backdrop) {
  new IntersectionObserver(([entry]) => {
    backdrop.classList.toggle('running', entry.isIntersecting);
  }).observe(backdrop);
}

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
