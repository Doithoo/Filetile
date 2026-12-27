(() => {
  const tour = document.querySelector('#tour');
  const film = document.querySelector('.film');
  const watchLabel = document.querySelector('[data-watch]');
  watchLabel.textContent = watchLabel.dataset.watch;
  const camera = film.querySelector('.camera');
  const sprite = film.querySelector('img');
  const pointer = film.querySelector('.pointer');
  const badge = pointer.querySelector('span');
  const mark = film.querySelector('.mark');
  const transport = document.querySelector('.transport');
  const playback = transport.querySelector('button');
  const scrubber = transport.querySelector('input');
  const timer = transport.querySelector('output');
  const list = tour.querySelector('.instructions ol');
  const steps = [...list.querySelectorAll('button')];
  // Keep the player and title steady when descriptions wrap to different heights.
  const descriptions = steps.map(step => step.nextElementSibling);
  let activeStep = 0;
  let slack = [];
  const measureSteps = new ResizeObserver(() => {
    const heights = descriptions.map(p => p.getBoundingClientRect().height);
    const tallest = Math.max(...heights);
    slack = heights.map(height => (tallest - height) + 'px');
    list.style.paddingBottom = slack[activeStep];
  });
  descriptions.forEach(p => measureSteps.observe(p));
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  const duration = Number(scrubber.max);
  const library = tour.querySelector('#demo-library');
  const earlier = library.previousElementSibling;
  const later = library.nextElementSibling;
  const topics = [...library.querySelectorAll('button[value]')];
  let current = topics[0];
  let tabStop = current;
  topics.forEach(button => { button.tabIndex = button === current ? 0 : -1; });
  const advance = transport.querySelector('.advance');
  const frames = camera.querySelector('.frames');
  const clip = camera.querySelector('.clip');
  const status = tour.querySelector('.tour-status');
  const zh = document.documentElement.lang.startsWith('zh');
  const cinema = tour.querySelector('.cinema');
  const options = cinema.querySelector('.demo-options');
  const speed = options.querySelector('select');
  const expand = options.querySelector('.expand-demo');
  const expandLabel = expand.getAttribute('aria-label');
  const nextDemo = cinema.querySelector('.next-demo');
  const viewer = document.createElement('dialog');
  viewer.className = 'player';
  viewer.setAttribute('aria-labelledby', 'demo-title');
  options.hidden = false;
  expand.onclick = () => {
    if (viewer.open) return viewer.close();
    // Move the live player, so seeking and playback survive entering/exiting.
    cinema.parentElement.style.setProperty('--reserved', cinema.offsetHeight + 'px');
    cinema.before(viewer);
    viewer.append(cinema);
    viewer.showModal();
    expand.setAttribute('aria-label', expand.dataset.close);
    expand.focus({ preventScroll: true });
  };
  viewer.onclose = () => {
    viewer.replaceWith(cinema);
    cinema.parentElement.style.removeProperty('--reserved');
    expand.setAttribute('aria-label', expandLabel);
    expand.focus({ preventScroll: true });
  };
  options.querySelector('.share-demo').onclick = event => {
    copySiteLink(event.currentTarget, new URL('#demo-' + topic, location.href).href);
  };
  let outgoing;
  function fadeFrame() {
    const previous = outgoing;
    outgoing = null;
    if (!previous) return;
    if (reduced.matches) return previous.remove();
    const fade = previous.animate([{ opacity: 1 }, { opacity: 0 }], 280);
    fade.onfinish = fade.oncancel = () => previous.remove();
  }
  const timelines = demoTimelines(zh);
  const title = tour.querySelector('h2');
  const intro = tour.querySelector('header p');
  const guide = tour.querySelector('.guide-link');
  const stack = {
    title: title.textContent, intro: intro.cloneNode(true),
    steps: steps.map(step => [step.lastChild.data, step.nextElementSibling.textContent]),
    href: guide.getAttribute('href')
  };
  let topic = 'drop-stack';
  let ready = false;
  let generation = 0;
  const stops = () => topic === 'drop-stack' ? [0, 4, 8.2] : [0, 5, 10];
  const path = [
    [0, 405, 245], [1, 305, 274], [1.55, 305, 274], [3, 86, 95], [4, 86, 95],
    [5.4, 760, 284], [5.95, 760, 284], [7.5, 86, 97], [8.2, 86, 97],
    [9.4, 889, 85], [9.9, 889, 85], [11, 72, 131], [11.55, 72, 154],
    [12.2, 72, 154], [13.7, 788, 354], [14.5, 766, 230], [15, 766, 230]
  ];
  let time = 0;
  let displayedTime;
  let playing = !reduced.matches;
  let visible = false;
  let frame, last, width, height;

  function drawStack(t) {
    const index = path.findIndex(([end], i) => i && t <= end);
    const [start, x0, y0] = path[index - 1];
    const [end, x1, y1] = path[index];
    const ease = (1 - Math.cos(Math.PI * (t - start) / (end - start))) / 2;
    const x = x0 + (x1 - x0) * ease;
    const y = y0 + (y1 - y0) * ease;
    position(x, y, 640);
    const scene = t < 3 ? 'start' : t < 7.5 ? 'brief' : t < 9.4 ? 'photo' : t < 13.7 ? 'ready' : 'done';
    if (film.dataset.scene !== scene) film.dataset.scene = scene;
    const label = t >= 1.55 && t < 3 ? 'Brief.pdf' : t >= 5.95 && t < 7.5 ? 'Alpine.jpg'
      : t >= 11.55 && t < 12.2 ? '⇧' : t >= 12.2 && t < 13.7 ? '⌥  +2' : '';
    if (badge.textContent !== label) badge.textContent = label;

    let box;
    if (t >= .85 && t < 1.85) box = [244, 261, 155, 26];
    else if (t >= 2.6 && t < 3.85 || t >= 7.1 && t < 8.1) box = [10, 78, 166, t < 3 ? 31 : t < 7.5 ? 72 : 94];
    else if (t >= 5.2 && t < 6.25) box = [715, 235, 103, 109];
    else if (t >= 9.2 && t < 9.8) box = [848, 70, 90, 28];
    else if (t >= 11 && t < 13.3) box = [10, 118, 166, t < 11.55 ? 24 : 49];
    else if (t >= 13.7) box = [699, 200, 188, 58];
    highlight(box);
  }

  function position(x, y, canvasHeight, zoom, bounds) {
    // Follow the drag on small screens, keeping both the file and its label readable.
    const scale = zoom ?? Math.max(width / 1160, height / canvasHeight, Math.min(1.05, width / 520 + .36));
    // A centered sheet only pans along axes where it exceeds the viewport.
    function offset(size, canvas, span, target) {
      const center = (size - canvas * scale) / 2;
      const limit = Math.max(0, (span * scale - size) / 2);
      return Math.min(center + limit, Math.max(center - limit, target));
    }
    const dx = offset(width, 1160, bounds?.[0] ?? 1160, width * .47 - x * scale);
    const dy = offset(height, canvasHeight, bounds?.[1] ?? canvasHeight, height * .57 - y * scale);
    camera.style.transform = `translate(${dx}px,${dy}px) scale(${scale})`;
    pointer.style.transform = `translate(${x}px,${y}px) scale(${1 / scale})`;
  }

  function highlight(box) {
    const bounds = box ? `left:${box[0]}px;top:${box[1]}px;width:${box[2]}px;height:${box[3]}px` : 'display:none';
    if (mark.getAttribute('style') !== bounds) mark.setAttribute('style', bounds);
  }

  // Sheet sizes include a little space around the window. Missing entries
  // are full workspace frames.
  const sheets = {
    toolbar: [[920, 680], [920, 680]],
    preview: [null, [840, 564]],
    'smart-folders': Array(3).fill([600, 590]),
    tags: Array(3).fill([400, 288]),
    cleanup: [[600, 182], [680, 590]],
    projects: [[560, 680], [560, 680]],
    rename: [null, [690, 620], [690, 620]],
    images: Array(3).fill([900, 680]),
    archives: [null, null, [570, 420]],
    sync: [[680, 590], ...Array(3).fill([900, 654])],
    servers: Array(3).fill([520, 400]),
    encrypt: Array(3).fill([500, 350]),
    vault: Array(3).fill([470, 400])
  };

  // Interpolate pointer motion while the underlying screenshot stays sharp.
  function drawClip(t) {
    const cues = timelines[topic];
    const i = cues.findLastIndex(cue => cue[0] <= t);
    const [start, index, x, y, w, h, hint = ''] = cues[i];
    const [end, , nx, ny] = cues[i + 1] ?? [duration + 1, index, x, y];
    const travel = Math.min(1.3, (end - start) * .7);
    const progress = Math.max(0, 1 - (end - t) / travel);
    const ease = (1 - Math.cos(Math.PI * progress)) / 2;
    const px = x + (nx - x) * ease;
    const py = y + (ny - y) * ease;
    const bounds = sheets[topic]?.[index];
    let zoom = Math.max(width / 1160, Math.min(viewer.open ? 1.3 : 1.05, width / 520 + .32));
    if (topic === 'panes') zoom = Math.min(width / 1160, height / 680);
    if (bounds) zoom = Math.max(.84, Math.min(1.2, width / bounds[0], height / bounds[1]));
    position(px, py, 680, zoom, bounds);
    const offset = -680 * index + 'px';
    if (clip.firstElementChild.style.top !== offset) clip.firstElementChild.style.top = offset;
    if (badge.textContent !== hint) badge.textContent = hint;
    highlight(w && progress < .55 ? [x - w / 2, y - h / 2, w, h] : null);
  }

  function draw(t) {
    if (!ready) return;
    if (topic === 'drop-stack') drawStack(t);
    else drawClip(t);
    const step = stops().findLastIndex(start => t >= start);
    if (activeStep !== step) {
      steps[activeStep].setAttribute('aria-pressed', 'false');
      steps[step].setAttribute('aria-pressed', 'true');
      activeStep = step;
      list.style.paddingBottom = slack[step] ?? '';
    }
    const tenths = Math.round(t * 10);
    if (tenths !== displayedTime) {
      displayedTime = tenths;
      scrubber.value = tenths / 10;
      scrubber.style.setProperty('--played', tenths * 10 / duration + '%');
    }
    const text = '0:' + String(Math.floor(t)).padStart(2, '0') + ' / 0:15';
    if (timer.value !== text) timer.value = text;
  }

  function tick(now) {
    if (last != null) time = Math.min(duration, time + (now - last) * Number(speed.value) / 1000);
    last = now;
    draw(time);
    if (time === duration) setPlayback(false);
    else frame = requestAnimationFrame(tick);
  }

  function setPlayback(next) {
    playing = next;
    cancelAnimationFrame(frame);
    last = null;
    const action = time === duration ? 'replay' : playing ? 'pause' : 'play';
    nextDemo.hidden = action !== 'replay';
    playback.dataset.action = action;
    playback.setAttribute('aria-label', playback.dataset[action]);
    if (ready && visible && playing && !document.hidden) frame = requestAnimationFrame(tick);
  }

  function resizeFilm() {
    width = film.clientWidth;
    height = film.clientHeight;
    draw(time);
  }

  function showText() {
    const template = tour.querySelector('template[data-topic="' + topic + '"]')?.content;
    title.textContent = template?.querySelector('h2').textContent ?? stack.title;
    intro.replaceChildren(...(template?.querySelector('p') ?? stack.intro).cloneNode(true).childNodes);
    const labels = template?.querySelectorAll('dt');
    steps.forEach((step, i) => {
      step.lastChild.data = labels?.[i].textContent ?? stack.steps[i][0];
      step.nextElementSibling.textContent = labels?.[i].nextElementSibling.textContent ?? stack.steps[i][1];
      step.setAttribute('aria-pressed', String(i === 0));
    });
    activeStep = 0;
    list.style.paddingBottom = slack[0] ?? '';
    const link = template?.querySelector('a');
    guide.href = link?.getAttribute('href') ?? stack.href;
  }

  function setReady(value, busy = !value) {
    ready = value;
    tour.setAttribute('aria-busy', String(busy));
    playback.disabled = scrubber.disabled = !value;
    steps.forEach(step => { step.disabled = !value; });
    setPlayback(playing);
  }

  function loaded() {
    film.dataset.scene = topic === 'drop-stack' ? 'start' : topic;
    status.hidden = true;
    film.hidden = false;
    setReady(true);
    resizeFilm();
    fadeFrame();
  }

  function failed() {
    outgoing?.remove();
    outgoing = null;
    status.hidden = false;
    film.hidden = true;
    list.style.paddingBottom = '';
    playing = false;
    setReady(false, false);
  }

  async function loadClip() {
    const request = generation;
    const next = new Image();
    next.alt = '';
    const dark = document.documentElement.dataset.theme === 'dark';
    const file = (zh ? 'zh-Hans' : 'en') + (dark ? '-dark-' : '-') + topic + '.webp';
    next.src = new URL('demos/' + file, sprite.src);
    try {
      await next.decode();
    } catch {
      if (request === generation) failed();
      return;
    }
    if (request !== generation) return;
    clip.replaceChildren(next);
    loaded();
  }

  function loadStack() {
    if (topic !== 'drop-stack') return;
    if (!sprite.naturalWidth) return failed();
    film.style.setProperty('--sprite', 'url("' + sprite.currentSrc + '")');
    loaded();
  }

  function choose(option, reset = true) {
    outgoing?.remove();
    outgoing = null;
    if (ready && visible && !reduced.matches) {
      outgoing = film.cloneNode(true);
      outgoing.classList.add('outgoing');
      film.after(outgoing);
    }
    generation++;
    current.removeAttribute('aria-current');
    current = option;
    current.setAttribute('aria-current', 'true');
    topic = current.value;
    options.querySelector('.topic-name').textContent = option.textContent;
    const index = topics.indexOf(current);
    const next = topics[(index + 1) % topics.length];
    options.querySelector('.counter').textContent = String(index + 1).padStart(2, '0') + ' / ' + topics.length;
    nextDemo.textContent = (zh ? '下一段：' : 'Up next: ') + next.textContent + ' ›';
    advance.title = advance.getAttribute('aria-label') + ': ' + next.textContent;
    advance.onclick = () => select(next);
    if (reset) {
      time = 0;
      playing = !reduced.matches;
      showText();
      revealTopic(current);
    }
    film.hidden = false;
    status.hidden = true;
    frames.hidden = topic !== 'drop-stack';
    clip.hidden = !frames.hidden;
    film.dataset.scene = 'loading';
    transport.hidden = false;
    setReady(false);
    if (topic === 'drop-stack') {
      if (sprite.complete) loadStack();
    } else {
      loadClip();
    }
  }

  function select(option) {
    document.dispatchEvent(new CustomEvent('demoselect', { detail: option.value }));
    history.replaceState(null, '', '#demo-' + option.value);
    choose(option);
    syncLocation();
  }

  function topicForHash(hash) {
    // Keep existing bookmarks useful after retiring the old navigation demo.
    if (hash === '#demo-browse') {
      hash = '#demo-search';
      if (location.hash === '#demo-browse') {
        history.replaceState(history.state, '', hash);
        document.getElementById('demo-search').scrollIntoView();
      }
    }
    return topics.find(option => '#demo-' + option.value === hash);
  }

  function fromLocation() {
    const link = topicForHash(location.hash);
    if (link) choose(link);
    else if (location.hash === '#tour') choose(topics[0]);
  }

  // Only scroll the chapter strip. Following a link or advancing the player
  // should never pull the rest of the page toward the selected button.
  function scrollChapters(left, animate = true) {
    const nearby = Math.abs(left - library.scrollLeft) <= library.clientWidth + 1;
    library.scrollTo({ left, behavior: animate && nearby && !reduced.matches ? 'smooth' : 'instant' });
  }
  function revealTopic(button, animate = visible) {
    const left = button.offsetLeft;
    const end = left + button.offsetWidth - library.clientWidth;
    if (left < library.scrollLeft - 1) scrollChapters(left, animate);
    else if (end > library.scrollLeft + 1) scrollChapters(end, animate);
    updateChapters();
  }
  function updateChapters() {
    const { scrollLeft, scrollWidth, clientWidth } = library;
    earlier.disabled = scrollLeft <= 1;
    later.disabled = scrollLeft + clientWidth >= scrollWidth - 1;
    // Keep a single Tab stop, even when browsing away from the playing demo.
    const size = scrollWidth / topics.length;
    const first = Math.round(scrollLeft / size);
    const last = first + Math.round(clientWidth / size) - 1;
    const target = library.contains(document.activeElement) ? document.activeElement : current;
    const index = Math.max(first, Math.min(last, topics.indexOf(target)));
    if (topics[index] !== tabStop) {
      tabStop.tabIndex = -1;
      tabStop = topics[index];
      tabStop.tabIndex = 0;
    }
  }
  earlier.onclick = () => scrollChapters(library.scrollLeft - library.clientWidth);
  later.onclick = () => scrollChapters(library.scrollLeft + library.clientWidth);
  library.addEventListener('scroll', updateChapters, { passive: true });
  library.onkeydown = event => {
    const index = topics.indexOf(event.target);
    const next = { Home: 0, End: topics.length - 1, ArrowLeft: index - 1, ArrowRight: index + 1 }[event.key];
    if (next === undefined || event.altKey || event.metaKey || event.ctrlKey) return;
    event.preventDefault();
    const button = topics[next];
    if (!button) return;
    button.focus({ preventScroll: true });
    revealTopic(button, false);
  };
  library.onclick = event => {
    const button = event.target.closest('button');
    if (button && (button !== current || film.hidden)) select(button);
  };
  nextDemo.onclick = () => { advance.focus({ preventScroll: true }); advance.click(); };
  playback.onclick = () => {
    if (time === duration) {
      time = 0;
      draw(time);
    }
    if (!playing && !visible && !viewer.open) film.scrollIntoView({ block: 'center' });
    setPlayback(!playing);
  };
  scrubber.oninput = () => {
    time = Number(scrubber.value);
    setPlayback(false);
    draw(time);
  };
  steps.forEach((button, i) => {
    button.onclick = () => {
      time = reduced.matches
        ? (topic === 'drop-stack' ? [3.5, 7.8, duration] : [3.5, 8.6, duration])[i]
        : stops()[i];
      draw(time);
      if (!visible) film.scrollIntoView({ block: 'center' });
      setPlayback(!reduced.matches);
    };
  });

  new ResizeObserver(resizeFilm).observe(film);
  new IntersectionObserver(([entry]) => {
    visible = entry.intersectionRatio >= .5;
    setPlayback(playing);
  }, { threshold: .5 }).observe(film);
  document.addEventListener('visibilitychange', () => setPlayback(playing));
  reduced.addEventListener('change', () => { if (reduced.matches) setPlayback(false); });
  document.addEventListener('themechange', () => {
    if (topic !== 'drop-stack') choose(current, false);
  });
  sprite.addEventListener('load', loadStack);
  sprite.addEventListener('error', () => { if (topic === 'drop-stack') failed(); });
  library.parentElement.hidden = false;
  new ResizeObserver(() => revealTopic(current, false)).observe(library);
  document.querySelectorAll('.demo-link').forEach(link => { link.hidden = false; });
  // A second visit to the same anchor won't emit hashchange.
  document.querySelectorAll('.demo-link, a[href="#tour"]').forEach(link => {
    link.addEventListener('click', event => {
      if (link.hash === location.hash && !event.metaKey && !event.ctrlKey && !event.shiftKey) fromLocation();
    });
  });
  window.addEventListener('hashchange', fromLocation);
  choose(topicForHash(homeState?.demo || location.hash) ?? topics[0]);
  if (homeState?.demo) {
    if (['.75', '1', '1.5'].includes(homeState.speed)) speed.value = homeState.speed;
    if (homeState.elapsed >= 0 && homeState.elapsed <= duration) time = homeState.elapsed;
    draw(time);
    setPlayback(!homeState.paused && !reduced.matches && time < duration);
  }
})();
