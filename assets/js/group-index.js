(() => {
  const links = document.querySelectorAll('.group-page-heading nav a[href^="#"]');
  const entries = Array.from(links, link => ({
    link, target: document.getElementById(link.hash.slice(1))
  })).filter(entry => entry.target);
  if (!entries.length) return;

  const back = document.querySelector('.return-index');
  const heading = document.querySelector('.group-page-heading');
  back.addEventListener('click', () => {
    if (location.hash) history.replaceState(history.state, '', location.pathname + location.search);
    document.getElementById('main').focus({ preventScroll: true });
    window.scrollTo({ top: 0, behavior: 'instant' });
  });

  let active;
  let pending = false;
  function update() {
    pending = false;
    back.hidden = heading.getBoundingClientRect().bottom > 0;
    const visible = entries.filter(({ link, target }) => !link.hidden && target.getClientRects().length);
    // Sections in a two-column layout can share the same top edge.
    let current;
    let nearest = -Infinity;
    const end = window.scrollY + window.innerHeight >= document.documentElement.scrollHeight - 2;
    for (const entry of visible) {
      const rect = entry.target.getBoundingClientRect();
      const selected = entry.link.hash === location.hash;
      // On short pages a clicked destination cannot always reach the top.
      if (selected && end && rect.top >= 72 && rect.top < window.innerHeight) {
        current = entry;
        break;
      }
      if (rect.top > 145 && !end) break;
      if (rect.top > 145 && (window.scrollY < 1 || rect.top >= window.innerHeight)) continue;
      if (entry.target.hasAttribute('data-publication-year-group') && rect.bottom <= 72) continue;
      if (rect.top > nearest || selected) {
        current = entry;
        nearest = rect.top;
      }
    }
    if (active === current) return;
    if (active) active.link.removeAttribute('aria-current');
    if (current) current.link.setAttribute('aria-current', 'location');
    active = current;
  }
  function schedule() {
    if (!pending) requestAnimationFrame(update);
    pending = true;
  }
  for (const event of ['scroll', 'resize', 'hashchange', 'pageshow']) {
    window.addEventListener(event, schedule, { passive: true });
  }
  document.addEventListener('site:locationchange', schedule);
  if (window.ResizeObserver) new ResizeObserver(schedule).observe(document.querySelector('.group-page-body'));
  update();
})();
