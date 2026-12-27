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

// Keep the installer in the navigation. On phones offer a link to revisit on a Mac.
const shareMobile = document.querySelector('.share-mobile');
shareMobile.hidden = document.querySelector('.try-mobile').hidden = false;
shareMobile.onclick = async () => {
  const demo = activeDemo();
  const shareDemo = location.hash === '#tour' || location.hash.startsWith('#demo-') || demo !== '#demo-drop-stack';
  const url = location.origin + location.pathname + (shareDemo ? demo : '');
  if (navigator.share) {
    try {
      await navigator.share({ title: 'Filetile', url });
      return;
    } catch (error) {
      if (error.name === 'AbortError') return;
    }
  }
  await copySiteLink(shareMobile, url);
};

const motionObserver = new IntersectionObserver(entries => {
  for (const entry of entries) {
    entry.target.classList.toggle('running', entry.isIntersecting);
  }
});
for (const element of document.querySelectorAll('.daybreak, .button.primary')) {
  motionObserver.observe(element);
}

const screenLink = document.querySelector('.screen');
const shot = screenLink.querySelector('img');
const nightShot = screenLink.querySelector('source');
const darkURL = url => url.replace(/-(two|three|four)\.webp$/, '-dark-$1.webp');
const fullSize = url => url.replace('.webp', '-2x.webp');
const workspaceSources = url => url + '?v=studio 1152w, ' + fullSize(url) + ' 2304w';
const choices = document.querySelector('.switch');
const reel = document.querySelector('.workspace-reel');
const stage = reel.querySelector('.workspace-stage');
const motionAllowed = matchMedia('(prefers-reduced-motion: no-preference)');
let requestedLayout;
choices.hidden = false;
async function showLayout(button) {
  requestedLayout = button;
  if (button.getAttribute('aria-pressed') === 'true') return;
  const next = new Image();
  const url = button.dataset.image;
  next.sizes = shot.sizes;
  next.srcset = workspaceSources(document.documentElement.dataset.theme === 'dark' ? darkURL(url) : url);
  try {
    await next.decode();
  } catch {
    // Keep the last working screenshot if the network drops.
    return;
  }
  if (requestedLayout !== button) return;
  // Dissolve only the changing panes; keep the surrounding window steady.
  screenLink.querySelector(':scope > img')?.remove();
  if (motionAllowed.matches && shot.naturalWidth) {
    const previous = new Image();
    previous.alt = '';
    previous.src = shot.currentSrc;
    screenLink.querySelector('picture').after(previous);
    const fade = previous.animate([{ opacity: 1 }, { opacity: 0 }], 300);
    fade.onfinish = fade.oncancel = () => previous.remove();
  }
  nightShot.srcset = workspaceSources(darkURL(url));
  shot.srcset = workspaceSources(url);
  shot.src = url + '?v=studio';
  shot.alt = button.dataset.alt;
  for (const choice of choices.children) choice.setAttribute('aria-pressed', String(choice === button));
  updatePreviewLink();
}

// The extra scroll distance exists only when the whole stage fits on screen.
function followLayout() {
  const travel = reel.offsetHeight - stage.offsetHeight;
  if (travel <= 0) return;
  const progress = (stage.getBoundingClientRect().top - reel.getBoundingClientRect().top) / travel;
  const button = choices.children[progress < .3 ? 0 : progress < .7 ? 1 : 2];
  if (button !== requestedLayout) showLayout(button);
}
const reelSize = new ResizeObserver(followLayout);
const reelVisibility = new IntersectionObserver(([entry]) => {
  if (entry.isIntersecting) {
    reelSize.observe(reel);
    window.addEventListener('scroll', followLayout, { passive: true });
  } else {
    reelSize.disconnect();
    window.removeEventListener('scroll', followLayout);
  }
});
reelVisibility.observe(reel);

for (const button of choices.children) {
  button.onclick = () => {
    // Release the stage here without moving the button under the pointer.
    reelVisibility.disconnect();
    reelSize.disconnect();
    window.removeEventListener('scroll', followLayout);
    const traveled = stage.getBoundingClientRect().top - reel.getBoundingClientRect().top;
    reel.style.setProperty('--travel', Math.max(0, traveled) + 'px');
    showLayout(button);
  };
}

const dialog = document.querySelector('dialog[aria-labelledby="preview-title"]');
const photo = dialog.querySelector('img');
const pan = dialog.querySelector('.pan');
const zoom = dialog.querySelector('.zoom');
function setZoom(active) {
  zoom.setAttribute('aria-pressed', String(active));
  const zh = document.documentElement.lang.startsWith('zh');
  zoom.textContent = active ? (zh ? '适合窗口' : 'Fit to window') : (zh ? '放大' : 'Zoom in');
  pan.classList.toggle('magnified', active);
  pan.scrollLeft = (pan.scrollWidth - pan.clientWidth) / 2;
  pan.scrollTop = (pan.scrollHeight - pan.clientHeight) / 2;
}
zoom.onclick = () => setZoom(!pan.classList.contains('magnified'));
photo.onclick = () => { if (!zoom.hidden) zoom.click(); };
const note = dialog.querySelector('.note');
const photoPicker = dialog.querySelector('.print-picker');
function preview(title, url, large = false) {
  dialog.querySelector('#preview-title').textContent = title;
  photo.hidden = !url;
  note.hidden = !!url;
  photoPicker.hidden = !url || large;
  photo.classList.toggle('large', large);
  if (url) {
    photo.src = url;
    photo.alt = title;
  }
  if (!dialog.open) dialog.showModal();
  zoom.hidden = !large;
  setZoom(false);
}
function updatePreviewLink() {
  const url = choices.querySelector('[aria-pressed=true]').dataset.image;
  screenLink.href = fullSize(document.documentElement.dataset.theme === 'dark' ? darkURL(url) : url);
}
document.addEventListener('themechange', updatePreviewLink);
updatePreviewLink();
screenLink.onclick = event => {
  if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
  event.preventDefault();
  preview(shot.alt, screenLink.href, true);
};
dialog.querySelector('button').onclick = () => dialog.close();
dialog.addEventListener('click', event => {
  if (event.target === dialog) dialog.close();
});
dialog.addEventListener('keydown', event => {
  if (event.code === 'Space' && event.target !== zoom && !photoPicker.contains(event.target)) {
    event.preventDefault();
    if (!event.repeat) dialog.close();
  }
});
// The prints are also the file picker for the move, crop and ZIP examples.
const samples = document.querySelector('.stories');
const examples = [...samples.querySelectorAll('article')];
const sampleFiles = [...samples.querySelectorAll('.prints button')];
const inspector = samples.querySelector('.inspector');
const notes = samples.querySelector('[data-preview="Notes.md"]');
const zhSamples = document.documentElement.lang.startsWith('zh');
const transfer = samples.querySelector('.transfer');
const move = samples.querySelector('.move-demo');
const archive = samples.querySelector('.archive-art');
const zip = samples.querySelector('.zip-demo');
const printButton = samples.querySelector('.packing button');
const heading = samples.querySelector('.archive h3');
const description = samples.querySelector('.archive p');
const initialHeading = heading.textContent;
const initialDescription = description.textContent;
const ratios = [...samples.querySelectorAll('.ratios input')];
const search = samples.querySelector('.sample-search');
const [type, period] = search.querySelectorAll('select');
const translateSample = (en, zh) => zhSamples ? zh : en;
let selectedPhoto;
let appliedNames;

function inspect(file) {
  selectedPhoto = file;
  for (const button of sampleFiles) {
    button.setAttribute('aria-pressed', String(button === file));
  }
  const name = file.dataset.preview;
  inspector.setAttribute('aria-label', translateSample('Preview photo: ', '点按预览：') + name);
  for (const img of samples.querySelectorAll('.transfer img, .landscape img, .packing img')) {
    img.src = file.querySelector('img').src;
  }
  photoPicker.querySelector('output').textContent = (sampleFiles.indexOf(file) + 1) + ' / ' + sampleFiles.length;
  for (const button of search.querySelectorAll('button')) {
    button.setAttribute('aria-pressed', String(button.dataset.photo === name));
  }
  showTransfer('undo');
  pack(false, true);
}

function openPhoto(file) {
  if (selectedPhoto !== file) inspect(file);
  preview(file.dataset.preview, file.querySelector('img').src);
}
function nextPhoto(step, current = selectedPhoto) {
  return sampleFiles[(sampleFiles.indexOf(current) + step + sampleFiles.length) % sampleFiles.length];
}
function adjacentPhoto(event, current) {
  const step = { ArrowLeft: -1, ArrowUp: -1, ArrowRight: 1, ArrowDown: 1 }[event.key];
  if (!step || event.altKey || event.ctrlKey || event.metaKey) return;
  event.preventDefault();
  return nextPhoto(step, current);
}
for (const file of sampleFiles) {
  file.disabled = false;
  file.onclick = () => openPhoto(file);
  file.onkeydown = event => {
    const next = adjacentPhoto(event, file);
    if (next) {
      inspect(next);
      next.focus({ preventScroll: true });
    }
  };
}
notes.disabled = inspector.disabled = false;
notes.onclick = () => preview(notes.dataset.preview, null);
inspector.onclick = () => openPhoto(selectedPhoto);
const [previousPrint, nextPrint] = photoPicker.querySelectorAll('button');
previousPrint.onclick = () => openPhoto(nextPhoto(-1));
nextPrint.onclick = () => openPhoto(nextPhoto(1));
dialog.addEventListener('keydown', event => {
  if (photoPicker.hidden) return;
  const next = adjacentPhoto(event);
  if (next) openPhoto(next);
});

const pattern = document.querySelector('.pattern');
const prefix = pattern.querySelector('input');
const digits = pattern.querySelector('select');
const names = [...samples.querySelectorAll('.rename strong')];
const applyNames = samples.querySelector('[data-apply]');
const undoNames = samples.querySelector('.rename [data-undo]');
const renameStatus = samples.querySelector('.rename-status');
function proposedNames() {
  const base = prefix.value.trim();
  return names.map((_, i) => {
    const counter = String(i + 1).padStart(Number(digits.value), '0');
    return (base ? base + '_' : '') + counter + '.jpg';
  });
}
function showNames() {
  const proposed = proposedNames();
  const applied = appliedNames && proposed.every((name, i) => name === appliedNames[i]);
  names.forEach((name, i) => { name.textContent = proposed[i]; });
  applyNames.disabled = !!applied;
  undoNames.disabled = !appliedNames;
  renameStatus.textContent = applied ? translateSample('Names applied to all three copies.', '三张副本已改名。')
    : appliedNames ? translateSample('Preview only. Apply to update the copies.', '仅预览，确认后才会更改副本名称。') : '';
}
function setNames(next) {
  appliedNames = next;
  showNames();
  updateCover();
}
prefix.disabled = digits.disabled = applyNames.parentElement.hidden = false;
prefix.addEventListener('input', showNames);
digits.addEventListener('change', showNames);
applyNames.onclick = () => setNames(proposedNames());
undoNames.onclick = () => setNames(null);
for (const input of ratios) input.onchange = updateCover;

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

const catalog = document.querySelector('.catalog');
const allTools = document.querySelector('.all-tools');
const moreLabel = allTools.textContent;
allTools.hidden = false;
allTools.onclick = () => {
  const expanded = catalog.classList.toggle('expanded');
  allTools.textContent = expanded ? allTools.dataset.less : moreLabel;
  allTools.setAttribute('aria-expanded', String(expanded));
  if (!expanded) filters.scrollIntoView({ block: 'start' });
};

// Closing a long answer above the new one can pull its question behind the nav.
for (const item of document.querySelectorAll('.faq details')) {
  const summary = item.querySelector('summary');
  function keepQuestionVisible() {
    if (item.open) summary.scrollIntoView({ block: 'nearest', behavior: 'instant' });
  }
  summary.addEventListener('click', () => {
    if (item.open) return;
    requestAnimationFrame(keepQuestionVisible);
    item.addEventListener('transitionend', keepQuestionVisible, { once: true });
  });
}

// Use matching sections and relative offsets: translations have different heights.
const homeSections = [...document.querySelectorAll('#features, main > section, #footer')];
const homeLanguage = document.querySelector('.language');
const homeKey = 'filetile.return';
const activeDemo = () => '#demo-' + document.querySelector('#demo-library [aria-current]').value;
function readingSection() {
  return homeSections.findLast(el => el.getBoundingClientRect().top <= 110);
}
function sectionHash(section) {
  if (section?.id === 'try') {
    // Two examples share a row on desktop. Prefer the one being used.
    const row = examples.findLast(item => item.getBoundingClientRect().top <= innerHeight * .38);
    if (!row) return '#try';
    const current = samples.querySelector('article:focus-within') || examples.find(item => '#' + item.id === location.hash);
    if (current && current.offsetTop === row.offsetTop) return '#' + current.id;
    return '#' + (examples.find(item => item.offsetTop === row.offsetTop) || row).id;
  }
  return section?.id === 'tour' ? activeDemo() : section ? '#' + section.id : '';
}

let lastSection;
function syncLocation() {
  const section = readingSection();
  const hash = sectionHash(section) || '';
  if (homeLanguage.hash !== hash) homeLanguage.hash = hash;
  if (lastSection === section) return;
  lastSection = section;
  const id = section?.id;
  document.dispatchEvent(new CustomEvent('sectionchange', { detail: id }));
}
window.addEventListener('scroll', syncLocation, { passive: true });
window.addEventListener('pageshow', syncLocation);
new ResizeObserver(syncLocation).observe(document.querySelector('main'));

document.addEventListener('click', event => {
  const link = event.target.closest('a');
  if (!link || link.origin !== location.origin || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
  const translate = link === homeLanguage;
  if (!translate && !/\/(guide|changelog)\/$/.test(link.pathname)) return;
  const section = readingSection();
  if (translate) link.hash = sectionHash(section);
  const state = {
    at: Date.now(), section: section?.id,
    offset: section ? (80 - section.getBoundingClientRect().top) / section.offsetHeight : 0,
    demo: activeDemo(), cover: selectedPhoto.dataset.preview,
    sample: {
      ratio: ratios.find(input => input.checked).value, prefix: prefix.value, digits: digits.value,
      names: appliedNames, type: type.value, period: period.value, transfer: transfer.dataset.result,
      packed: archive.classList.contains('included'), canUndo: !zip.querySelector('[data-undo]').disabled
    },
    speed: document.querySelector('.demo-options select').value,
    elapsed: document.querySelector('.transport input').valueAsNumber,
    paused: document.querySelector('[data-play]').dataset.action !== 'pause',
    filter: filters.querySelector('[aria-pressed=true]').dataset.filter,
    faq: [...document.querySelectorAll('.faq details')].findIndex(el => el.open),
    layout: reel.style.getPropertyValue('--travel') ? [...choices.children].indexOf(requestedLayout) : -1,
    expanded: document.querySelector('.catalog').classList.contains('expanded')
  };
  history.replaceState({ ...history.state, home: state }, '');
  try { sessionStorage.setItem(homeKey, JSON.stringify(state)); } catch { /* Fragment links still work. */ }
});

function restoreHome() {
  let state = history.state?.home;
  try {
    const from = document.referrer && new URL(document.referrer);
    if (!state && from?.origin === location.origin &&
        (from.pathname === homeLanguage.pathname || (/\/(guide|changelog)\/$/.test(from.pathname) && !location.hash))) {
      state = JSON.parse(sessionStorage.getItem(homeKey));
    }
    sessionStorage.removeItem(homeKey);
  } catch { /* Private browsing */ }
  if (!state || Date.now() - state.at > 30 * 60 * 1000) return;
  const section = homeSections.find(el => el.id === state.section);
  selectedPhoto = sampleFiles.find(file => file.dataset.preview === state.cover);
  if (state.layout >= 0) choices.children[state.layout]?.click();
  [...filters.children].find(el => el.dataset.filter === state.filter)?.click();
  const question = document.querySelectorAll('.faq details')[state.faq];
  if (question) question.open = true;
  if (state.expanded) document.querySelector('.all-tools')?.click();
  window.addEventListener('pageshow', () => {
    if (section && !history.state?.home) {
      scrollBy({ top: section.getBoundingClientRect().top - 80 + state.offset * section.offsetHeight, behavior: 'instant' });
    }
  }, { once: true });
  return state;
}
const homeState = restoreHome();

// The six examples use only bundled samples. No file picker or file reads.
function setupSmartFolder() {
  const files = [['Brief.pdf', 1], ['Invoice.pdf', 5], ['Notes.pdf', 16],
    ['Alpine.jpg', 2], ['Bay.jpg', 9], ['Dunes.jpg', 20]];
  type.disabled = period.disabled = false;
  function matchFiles() {
    const hits = files.filter(([name, age]) => name.endsWith(type.value.toLowerCase()) && age <= Number(period.value));
    search.querySelector('.query').textContent = zhSamples ? hits.length + ' 个匹配项' : hits.length + (hits.length === 1 ? ' match' : ' matches');
    search.querySelector('ul').replaceChildren(...hits.map(([name, age]) => {
      const li = document.createElement('li');
      const match = sampleFiles.find(file => file.dataset.preview === name);
      const date = document.createElement('span');
      date.textContent = zhSamples ? age + ' 天前' : age + (age === 1 ? ' day ago' : ' days ago');
      if (match) {
        const button = document.createElement('button');
        button.dataset.photo = name;
        button.setAttribute('aria-pressed', String(match === selectedPhoto));
        button.append(match.querySelector('img').cloneNode(), name, date);
        button.onclick = () => { if (match !== selectedPhoto) inspect(match); };
        li.append(button);
      } else {
        li.classList.add('pdf');
        li.append(name, date);
      }
      return li;
    }));
  }
  search.onchange = matchFiles;
  return matchFiles;
}
const refreshMatches = setupSmartFolder();

function showTransfer(action) {
  const name = selectedPhoto.dataset.preview;
  transfer.dataset.result = action;
  move.querySelector('output').textContent = action === 'copy'
    ? (zhSamples ? `两个文件夹里都有 ${name}。` : `Both folders contain ${name}.`)
    : action === 'move' ? (zhSamples ? `${name} 只在右边的文件夹里。` : `${name} is in the right folder only.`) : '';
  move.querySelector('[data-undo]').disabled = action === 'undo';
}

function coverName() {
  return appliedNames?.[sampleFiles.indexOf(selectedPhoto)] ?? selectedPhoto.dataset.preview;
}

// Prints stay original. Only the selected copy takes the crop into the ZIP.
function updateCover() {
  const ratio = ratios.find(input => input.checked).value;
  samples.dataset.ratio = ratio;
  const i = sampleFiles.indexOf(selectedPhoto);
  names.forEach((name, index) => name.parentElement.classList.toggle('cover', index === i));
  const name = coverName();
  const label = selectedPhoto.dataset.preview + ' · ' + ratio;
  samples.querySelector('.landscape').setAttribute('aria-label', translateSample('Crop preview: ', '裁剪预览：') + label);
  printButton.querySelector('span').textContent = name;
  printButton.setAttribute('aria-label', translateSample('Add to archive: ', '添加到压缩包：') + name + ' · ' + ratio);
  showArchive(name);
}

function showArchive(filename) {
  const included = archive.classList.contains('included');
  const output = zip.querySelector('output');
  output.textContent = 'Atlas.zip · Brief.pdf';
  heading.textContent = included ? translateSample('The cover is in.', '封面也装进去了。') : initialHeading;
  description.textContent = included ? translateSample(
    'Your cover is in Atlas.zip alongside the brief. Remove it to try another photo. The original stays put.',
    '封面已和项目说明一起放进 Atlas.zip。想换一张？直接移除，原图还在。'
  ) : initialDescription;
  if (included) {
    const name = document.createElement('strong');
    name.textContent = filename;
    output.append(' + ', name, ' · ' + samples.dataset.ratio);
  }
}

function pack(included, reset = false) {
  printButton.draggable = !included;
  printButton.disabled = included;
  zip.querySelector('[data-undo]').disabled = reset;
  zip.querySelector('[data-add]').textContent = included ? translateSample('Remove photo', '移除照片') : translateSample('Add photo', '添加照片');
  archive.classList.toggle('included', included);
  updateCover();
}

move.hidden = zip.hidden = false;
for (const button of move.querySelectorAll('button')) {
  button.onclick = () => showTransfer(button.dataset.action || 'undo');
}
printButton.onclick = () => pack(true);
zip.querySelector('[data-add]').onclick = () => pack(!archive.classList.contains('included'));
zip.querySelector('[data-undo]').onclick = () => pack(!archive.classList.contains('included'), true);

// Only the on-page print can be dropped here, never a file from the computer.
const sampleType = 'application/x-filetile-sample';
printButton.ondragstart = event => event.dataTransfer.setData(sampleType, coverName());
archive.ondragover = event => {
  if (!event.dataTransfer.types.includes(sampleType)) return;
  event.preventDefault();
  archive.classList.add('over');
};
archive.ondragleave = printButton.ondragend = () => archive.classList.remove('over');
archive.ondrop = event => {
  event.preventDefault();
  archive.classList.remove('over');
  if (event.dataTransfer.getData(sampleType) === coverName()) pack(true);
};
function restoreSamples(file, state = {}) {
  type.value = state.type ?? 'JPG';
  period.value = state.period ?? '30';
  refreshMatches();
  prefix.value = state.prefix ?? prefix.defaultValue;
  digits.value = state.digits ?? '2';
  const ratio = ratios.find(input => input.value === state.ratio) ?? ratios.find(input => input.defaultChecked);
  ratio.checked = true;
  appliedNames = state.names;
  showNames();
  inspect(file);
  if (state.transfer) showTransfer(state.transfer);
  if (state.packed || state.canUndo) pack(state.packed, !state.canUndo);
}
restoreSamples(selectedPhoto ?? sampleFiles[0], homeState?.sample);
zip.querySelector('.restart').onclick = () => {
  restoreSamples(sampleFiles[0]);
  inspector.focus({ preventScroll: true });
  samples.scrollIntoView({ block: 'start' });
};

// Drafts are editable on GitHub. Neither selecting a star nor opening a
// draft counts as a review; only the submitted issue is used for ratings.
{
  const zh = document.documentElement.lang.startsWith('zh');
  const card = document.querySelector('.review-card');
  const stars = card.querySelector('.stars');
  const labels = zh ? ['可选评分','很不满意','不太满意','一般','满意','非常满意']
                    : ['Optional rating','Very dissatisfied','Dissatisfied','Neutral','Satisfied','Very satisfied'];
  let rating = 0;
  const draft = (link, body) => {
    const url = new URL(link.href);
    url.searchParams.set('body', body);
    link.href = url.href;
  };
  const paint = n => [...stars.children].forEach((button, i) => {
    button.classList.toggle('lit', i < n);
    button.setAttribute('aria-pressed', rating === i + 1);
  });
  function select(n) {
    rating = n;
    paint(n);
    card.querySelector('small').textContent = (n ? n + '/5 · ' : '') + labels[n];
    const questions = zh
      ? '最近一次用 Filetile 做了什么？\n\n\n哪一步让你想继续用，或换回访达？\n\n\n你最常用哪种视图？还希望增加什么视图，方便完成什么任务？（选填）\n\n\n- [ ] 同意官网引用以上评价并链接到本条公开反馈。'
      : 'What did you last use Filetile for?\n\n\nWhat made you keep using it or go back to Finder?\n\n\nWhich view do you use most? What other view would help you, and with what task? (Optional)\n\n\n- [ ] Filetile may quote this review on its website and link to this public issue.';
    draft(card.querySelector('#write-review'), (n ? 'Rating: ' + n + '/5\n\n' : '') + questions);
  }
  for (let n = 1; n <= 5; n++) {
    const button = document.createElement('button');
    button.type = 'button';
    button.ariaLabel = n + '/5 · ' + labels[n];
    button.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="m12 2 3.1 6.4 7 .9-5.1 5 1.3 7-6.3-3.4-6.3 3.4 1.3-7-5.1-5 7-.9Z"/></svg>';
    button.onmouseenter = () => paint(n);
    button.onclick = () => select(rating === n ? 0 : n);
    stars.append(button);
  }
  stars.onmouseleave = () => paint(rating);
  select(0);
  card.querySelector('fieldset').hidden = false;
  const [bug, feature] = card.querySelectorAll('.review-links a');
  draft(bug, zh ? '发生了什么？\n\n复现步骤：\n\n预期结果：\n\nFiletile 和 macOS 版本：\n\n请先移除截图和描述中的私人信息。' : 'What happened?\n\nSteps to reproduce:\n\nExpected result:\n\nFiletile and macOS versions:\n\nRemove private details from descriptions and screenshots.');
  draft(feature, zh ? '你想完成什么任务？\n\n现在怎样操作？\n\n希望怎样改进？' : 'What are you trying to do?\n\nHow do you do it today?\n\nWhat would help?');
}
