const outline = document.querySelector('#outline');
const toggle = document.querySelector('.outline-toggle');
const search = outline.querySelector('input');
const topics = outline.querySelector('.topics');
const empty = outline.querySelector('[role=status]');
const language = document.querySelector('.language');
const compact = matchMedia('(max-width: 800px)');
const entries = Array.from(topics.querySelectorAll('a'), link => {
  const section = document.getElementById(link.hash.slice(1));
  return { link, section, text: section.textContent.toLowerCase() };
});

function setOpen(open) {
  toggle.setAttribute('aria-expanded', String(open));
  if (open && !search.value) revealCurrent();
}

function setLayout() {
  toggle.hidden = !compact.matches;
  setOpen(false);
}
setLayout();
compact.addEventListener('change', setLayout);
toggle.onclick = () => setOpen(toggle.getAttribute('aria-expanded') !== 'true');
document.addEventListener('click', event => {
  if (!event.target.closest('aside') || event.target.closest('a')) setOpen(false);
});
outline.addEventListener('focusout', event => {
  if (event.relatedTarget && !event.relatedTarget.closest('aside')) setOpen(false);
});

// Search the full text, but filter just the index so deep links keep working.
function filterTopics() {
  const words = search.value.trim().toLowerCase().split(/\s+/);
  for (const { link, text } of entries) {
    link.hidden = !words.every(word => text.includes(word));
  }
  for (const group of topics.querySelectorAll('h3')) {
    let item = group.nextElementSibling;
    while (item?.hidden && item.matches('a')) item = item.nextElementSibling;
    group.hidden = !item?.matches('a');
  }
  empty.hidden = !!topics.querySelector('a:not([hidden])');
  topics.scrollTop = 0;
}

search.parentElement.hidden = false;
search.addEventListener('input', filterTopics);
document.addEventListener('keydown', event => {
  if (event.isComposing || event.metaKey || event.ctrlKey || event.altKey) return;
  if (event.key === '/' && event.target !== search) {
    event.preventDefault();
    setOpen(true);
    search.focus();
  } else if (event.key === 'Enter' && event.target === search) {
    topics.querySelector('a:not([hidden])')?.click();
  } else if (event.key === 'Escape' && event.target.closest('aside')) {
    if (search.value) {
      search.value = '';
      filterTopics();
    } else {
      setOpen(false);
      if (compact.matches) toggle.focus();
      else search.blur();
    }
  }
});

// Keep the index and translation link aligned with the section being read.
let current;
function revealCurrent() {
  if (!current || !topics.clientHeight) return;
  if (!search.value && !topics.contains(document.activeElement)) {
    const y = current.link.getBoundingClientRect().top - topics.getBoundingClientRect().top;
    if (y < 0 || y + current.link.offsetHeight > topics.clientHeight) {
      topics.scrollTop += y - topics.clientHeight / 2;
    }
  }
}

function trackSection() {
  const top = compact.matches ? 136 : 96;
  const atEnd = window.scrollY + innerHeight >= document.documentElement.scrollHeight - 2;
  let entry = entries.findLast(e => e.section.offsetTop <= scrollY + top) || entries[0];
  if (atEnd) {
    // Several short releases can fit in the last viewport. Respect explicit jumps.
    const target = entries.find(e => e.link.hash === location.hash);
    entry = target && target.section.offsetTop >= scrollY ? target : entries.at(-1);
  }
  const hash = window.scrollY > 0 ? entry.link.hash : '';
  if (language.hash !== hash) language.hash = hash;
  if (entry === current) return;
  current?.link.removeAttribute('aria-current');
  current = entry;
  current.link.setAttribute('aria-current', 'location');
  revealCurrent();
}

window.addEventListener('hashchange', trackSection);
window.addEventListener('scroll', trackSection, { passive: true });
window.addEventListener('resize', trackSection);
window.addEventListener('pageshow', trackSection);
trackSection();
