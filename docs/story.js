// The pointer follows the same 1160 × 640 workspace in both languages.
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
const steps = document.querySelectorAll('.instructions button');
const reduced = matchMedia('(prefers-reduced-motion: reduce)');
const duration = Number(scrubber.max);
const stops = [0, 4, 8.2];
const path = [
  [0, 405, 245], [1, 305, 308], [1.55, 305, 308], [3, 86, 95], [4, 86, 95],
  [5.4, 758, 316], [5.95, 758, 316], [7.5, 86, 97], [8.2, 86, 97],
  [9.4, 860, 82], [9.9, 860, 82], [11, 72, 131], [11.55, 72, 154],
  [12.2, 72, 154], [13.7, 788, 354], [14.5, 788, 297], [15, 788, 297]
];
let time = 0;
let playing = !reduced.matches;
let visible = false;
let frame, last, width, height;

function draw(t) {
  const index = path.findIndex(([end], i) => i && t <= end);
  const [start, x0, y0] = path[index - 1];
  const [end, x1, y1] = path[index];
  const ease = (1 - Math.cos(Math.PI * (t - start) / (end - start))) / 2;
  const x = x0 + (x1 - x0) * ease;
  const y = y0 + (y1 - y0) * ease;
  // Follow the drag on small screens, keeping both the file and its label readable.
  const scale = Math.max(width / 1160, height / 640, Math.min(1.05, width / 520 + .36));
  const dx = Math.min(0, Math.max(width - 1160 * scale, width * .42 - x * scale));
  const dy = Math.min(0, Math.max(height - 640 * scale, height * .57 - y * scale));
  camera.style.transform = `translate(${dx}px,${dy}px) scale(${scale})`;
  pointer.style.transform = `translate(${x}px,${y}px) scale(${1 / scale})`;

  const scene = t < 3 ? 'start' : t < 7.5 ? 'brief' : t < 9.4 ? 'photo' : t < 13.7 ? 'ready' : 'done';
  if (film.dataset.scene !== scene) film.dataset.scene = scene;
  const label = t >= 1.55 && t < 3 ? 'Brief.pdf' : t >= 5.95 && t < 7.5 ? 'Alpine.jpg'
    : t >= 11.55 && t < 12.2 ? '⇧' : t >= 12.2 && t < 13.7 ? '⌥  +2' : '';
  if (badge.textContent !== label) badge.textContent = label;

  let box;
  if (t >= .85 && t < 1.85) box = [244, 294, 155, 26];
  else if (t >= 2.6 && t < 3.85 || t >= 7.1 && t < 8.1) box = [10, 78, 166, t < 3 ? 31 : t < 7.5 ? 72 : 94];
  else if (t >= 5.2 && t < 6.25) box = [715, 268, 103, 109];
  else if (t >= 9.2 && t < 9.8) box = [832, 68, 90, 28];
  else if (t >= 11 && t < 13.3) box = [10, 118, 166, t < 11.55 ? 24 : 49];
  else if (t >= 13.7) box = [698, 233, 188, 58];
  const bounds = box ? `left:${box[0]}px;top:${box[1]}px;width:${box[2]}px;height:${box[3]}px` : 'display:none';
  if (mark.getAttribute('style') !== bounds) mark.setAttribute('style', bounds);

  steps.forEach((button, i) => {
    const active = String(t >= stops[i] && (i === stops.length - 1 || t < stops[i + 1]));
    if (button.getAttribute('aria-pressed') !== active) button.setAttribute('aria-pressed', active);
  });
  if (scrubber.valueAsNumber !== Math.round(t * 10) / 10) scrubber.value = t;
  const text = '0:' + String(Math.floor(t)).padStart(2, '0') + ' / 0:15';
  if (timer.value !== text) timer.value = text;
}

function tick(now) {
  if (last != null) time = Math.min(duration, time + (now - last) / 1000);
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
  playback.dataset.action = action;
  playback.setAttribute('aria-label', playback.dataset[action]);
  if (visible && playing && !document.hidden) frame = requestAnimationFrame(tick);
}

function resizeFilm() {
  width = film.clientWidth;
  height = film.clientHeight;
  draw(time);
}

function loadFilm() {
  film.style.setProperty('--sprite', 'url("' + sprite.currentSrc + '")');
  if (film.dataset.scene) return;
  film.dataset.scene = 'start';
  transport.hidden = false;
  resizeFilm();
  new ResizeObserver(resizeFilm).observe(film);
  new IntersectionObserver(([entry]) => {
    visible = entry.intersectionRatio >= .5;
    setPlayback(playing);
  }, { threshold: .5 }).observe(film);
  document.addEventListener('visibilitychange', () => setPlayback(playing));
  reduced.addEventListener('change', () => { if (reduced.matches) setPlayback(false); });
  playback.onclick = () => {
    if (time === duration) time = 0;
    setPlayback(!playing);
  };
  watchLabel.closest('a').onclick = () => {
    time = 0;
    draw(time);
    setPlayback(!reduced.matches);
  };
  scrubber.oninput = () => {
    time = Number(scrubber.value);
    setPlayback(false);
    draw(time);
  };
  steps.forEach((button, i) => {
    button.disabled = false;
    button.onclick = () => {
      time = reduced.matches ? [3.5, 7.8, duration][i] : stops[i];
      draw(time);
      if (!visible) film.scrollIntoView({ block: 'center' });
      setPlayback(!reduced.matches);
    };
  });
  setPlayback(playing);
}

sprite.addEventListener('load', loadFilm);
sprite.addEventListener('error', () => {
  film.closest('.cinema').hidden = true;
  film.closest('.sequence').style.display = 'block';
  watchLabel.textContent = document.querySelector('#demo-title').textContent;
  setPlayback(false);
});
if (sprite.complete && sprite.naturalWidth) loadFilm();
