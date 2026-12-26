(() => {
  const triggers = document.querySelectorAll('[data-figure-open]');
  const viewer = document.querySelector('[data-figure-viewer]');
  if (!triggers.length || !viewer || typeof viewer.showModal !== 'function') return;

  const image = viewer.querySelector('[data-figure-full]');
  const stage = viewer.querySelector('[data-figure-stage]');
  const status = viewer.querySelector('[data-figure-status]');
  const zoomIn = viewer.querySelector('[data-figure-in]');
  const zoomOut = viewer.querySelector('[data-figure-out]');
  const fit = viewer.querySelector('[data-figure-fit]');
  let opener;
  let scale = 1;

  let pinch;
  let fitWidth;
  function render() {
    image.style.width = Math.round(fitWidth * scale) + 'px';
    zoomOut.disabled = scale <= 1;
    zoomIn.disabled = scale >= 4;
    fit.disabled = scale === 1;
  }
  const resize = () => {
    if (image.hidden || !image.naturalWidth || !viewer.open) return;
    const inset = window.matchMedia('(max-width: 767px)').matches ? 0 : 24;
    const height = parseFloat(getComputedStyle(stage).maxHeight) || stage.clientHeight;
    fitWidth = Math.min(image.naturalWidth, viewer.clientWidth - inset,
      (height - inset) * image.naturalWidth / image.naturalHeight);
    render();
  };

  // Anchor the zoom to the fingers or the center of the visible figure.
  function zoom(value, point, previous = point) {
    const before = image.getBoundingClientRect();
    if (!before.width || !before.height) return;
    const x = (previous.x - before.left) / before.width;
    const y = (previous.y - before.top) / before.height;
    scale = Math.min(4, Math.max(1, value));
    render();
    const after = image.getBoundingClientRect();
    stage.scrollLeft += after.left + x * after.width - point.x;
    stage.scrollTop += after.top + y * after.height - point.y;
  }
  function step(delta) {
    const rect = stage.getBoundingClientRect();
    zoom(scale + delta, { x: rect.left + rect.width / 2, y: rect.top + rect.height / 2 });
  }
  function gesture([a, b]) {
    return {
      x: (a.clientX + b.clientX) / 2, y: (a.clientY + b.clientY) / 2,
      distance: Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY)
    };
  }
  stage.addEventListener('touchstart', event => {
    pinch = !image.hidden && event.touches.length === 2 ? gesture(event.touches) : null;
    if (pinch) event.preventDefault();
  }, { passive: false });
  stage.addEventListener('touchmove', event => {
    if (!pinch || event.touches.length !== 2) return;
    event.preventDefault();
    const next = gesture(event.touches);
    if (pinch.distance) zoom(scale * next.distance / pinch.distance, next, pinch);
    pinch = next;
  }, { passive: false });
  for (const type of ['touchend', 'touchcancel']) {
    stage.addEventListener(type, () => { pinch = null; });
  }

  const openFigure = (event) => {
    if (event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    if (viewer.open) return;
    opener = event.currentTarget;
    scale = 1;
    image.hidden = true;
    zoomIn.disabled = zoomOut.disabled = fit.disabled = true;
    status.textContent = status.dataset.loading;
    status.hidden = false;
    image.alt = opener.dataset.figureAlt || opener.closest('figure').querySelector('img').alt;
    image.src = opener.href;
    viewer.showModal();
    document.documentElement.classList.add('figure-viewer-open');
    stage.scrollTo(0, 0);
  };

  triggers.forEach((trigger) => {
    trigger.setAttribute('aria-haspopup', 'dialog');
    trigger.addEventListener('click', openFigure);
  });

  image.addEventListener('load', () => {
    status.hidden = true;
    image.hidden = false;
    resize();
  });
  image.addEventListener('error', () => {
    image.hidden = true;
    status.textContent = status.dataset.error;
    status.hidden = false;
  });

  zoomIn.addEventListener('click', () => step(.5));
  zoomOut.addEventListener('click', () => step(-.5));
  fit.addEventListener('click', () => {
    scale = 1;
    resize();
    stage.scrollTo(0, 0);
  });
  viewer.addEventListener('click', (event) => {
    if (event.target !== viewer) return;
    const bounds = viewer.getBoundingClientRect();
    if (event.clientX < bounds.left || event.clientX > bounds.right || event.clientY < bounds.top || event.clientY > bounds.bottom) viewer.close();
  });
  viewer.addEventListener('close', () => {
    document.documentElement.classList.remove('figure-viewer-open');
    pinch = null;
    image.removeAttribute('src');
    opener.focus({ preventScroll: true });
  });
  window.addEventListener('resize', resize);
})();
