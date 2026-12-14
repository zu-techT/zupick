/* landing page interactions */
(() => {
  const nav = document.querySelector('.nav');
  const onScroll = () => nav && nav.classList.toggle('scrolled', window.scrollY > 8);
  window.addEventListener('scroll', onScroll, { passive: true });
  onScroll();

  const menuBtn = document.querySelector('.menu-btn');
  menuBtn?.addEventListener('click', () => nav.classList.toggle('menu-open'));

  const io = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add('in');
          io.unobserve(entry.target);
        }
      });
    },
    { threshold: 0.12 },
  );
  document.querySelectorAll('.reveal').forEach((el) => io.observe(el));

  // Pricing
  const tabs = document.querySelectorAll('.platform-tabs button');
  const grid = document.querySelector('.price-grid');
  let config = null;

  const renderPlans = (platform) => {
    if (!grid || !config) return;
    const rows = config.plans.filter((p) => p.platform === platform).sort((a, b) => a.days - b.days);
    const popularDays = platform === 'rapido' ? 15 : 15;
    grid.innerHTML = rows
      .map((p) => {
        const per = p.days === 1 ? 'per day' : `≈ ₹${Math.round(p.price / p.days)} / day`;
        const badge = p.badge ? `<span class="badge">${ZP.escape(p.badge)}</span>` : '';
        return `
        <div class="price-card ${p.days === popularDays ? 'popular' : ''}">
          ${badge}
          <div class="days">${p.days} ${p.days === 1 ? 'Day' : 'Days'}</div>
          <div class="amount">₹${p.price}<small>${p.days === 1 ? '' : ''}</small></div>
          <div class="mrp">${p.mrp && p.mrp > p.price ? `MRP ₹${p.mrp}` : '&nbsp;'}</div>
          <div class="per">${per}</div>
          <a class="btn ${p.days === popularDays ? 'btn-primary' : 'btn-ghost'} btn-block" href="/login?next=${encodeURIComponent('/account')}">
            ${p.days === popularDays ? 'Get this pass' : 'Choose plan'}
          </a>
        </div>`;
      })
      .join('');
  };

  ZP.loadConfig()
    .then((cfg) => {
      config = cfg;
      const first = tabs[0]?.dataset.platform || 'rapido';
      renderPlans(first);
      const couponLine = document.querySelector('[data-coupon-note]');
      if (couponLine) couponLine.textContent = 'Use coupon ZUPICK10 for 10% off your first pass';
      const apkLink = document.querySelector('[data-apk-link]');
      if (apkLink && cfg.app?.apkUrl) apkLink.href = cfg.app.apkUrl;
      if (cfg.announcement) {
        const bar = document.querySelector('[data-announcement]');
        if (bar) {
          bar.textContent = cfg.announcement;
          bar.classList.remove('hidden');
        }
      }
    })
    .catch(() => ZP.toast('Could not load plans. Please refresh.', 'error'));

  tabs.forEach((tab) => {
    tab.addEventListener('click', () => {
      tabs.forEach((t) => t.classList.remove('active'));
      tab.classList.add('active');
      renderPlans(tab.dataset.platform);
    });
  });

  document.querySelectorAll('[data-year]').forEach((el) => {
    el.textContent = new Date().getFullYear();
  });
})();
