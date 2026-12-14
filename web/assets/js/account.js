(() => {
  if (!ZP.requireAuth()) return;

  const $ = (id) => document.getElementById(id);
  const state = {
    config: null,
    me: null,
    earnings: null,
    orders: [],
    platform: 'rapido',
    planCode: null,
    coupon: null,
    discount: 0,
    tick: null,
  };

  const statusBadge = (status) => {
    const map = {
      paid: ['green', 'Paid'],
      pending: ['gold', 'Pending'],
      pending_review: ['gold', 'Verifying'],
      rejected: ['red', 'Rejected'],
    };
    const [cls, label] = map[status] || ['', status];
    return `<span class="badge ${cls}">${label}</span>`;
  };

  const fmtLeft = (ms) => {
    const p = ZP.countdownParts(ms);
    return { ...p, expired: ms <= 0 };
  };

  function renderHeader() {
    const user = state.me.user;
    $('hello').textContent = `Hi, ${user.name.split(' ')[0]}`;
    $('avatar').textContent = (user.name || 'Z')[0].toUpperCase();
    $('phone-line').textContent = `+91 ${user.phone.replace(/(\d{4})(\d{4})/, '$1 •••• ')}`;
    const active = state.me.subscriptions.filter((s) => s.active).length;
    $('active-count').textContent = `${active} pass${active === 1 ? '' : 'es'} active`;
    $('stat-passes').textContent = active;
    $('stat-earn').textContent = ZP.money(state.earnings?.totalEarned || 0);
    $('stat-code').textContent = user.referralCode;
    $('ref-big').textContent = user.referralCode;
    $('stat-refs').textContent = `${state.earnings?.referralCount || 0} friends joined`;
    const spent = state.orders
      .filter((o) => o.status === 'paid')
      .reduce((sum, o) => sum + Number(o.total), 0);
    $('stat-spent').textContent = ZP.money(spent);
    $('prof-name').value = user.name || '';
    $('prof-email').value = user.email || '';
    $('prof-language').value = user.language || 'en';
  }

  function passCard(sub) {
    const meta = ZP.platformMeta[sub.platform];
    const active = sub.active && new Date(sub.endsAt).getTime() > Date.now();
    const ends = sub.endsAt ? new Date(sub.endsAt).getTime() : 0;
    const t = fmtLeft(ends - Date.now());
    return `
      <div class="pass ${active ? 'active' : ''}" data-pass="${sub.platform}">
        <div class="top">
          <span class="platform-logo" style="background:${meta.color};width:36px;height:36px;flex:0 0 36px;font-size:12px">${meta.short}</span>
          <div style="flex:1"><b style="font-size:14px">${meta.name}</b><div class="small muted">${active ? 'Pass active' : 'No active pass'}</div></div>
          <span class="badge ${active ? 'green' : 'red'}">${active ? 'ACTIVE' : 'EXPIRED'}</span>
        </div>
        ${
          active
            ? `<div class="timer" data-timer="${sub.platform}">
                 <div class="time-cell"><b data-cell="days">${t.days}</b><span>Days</span></div>
                 <div class="time-cell"><b data-cell="hours">${t.hours}</b><span>Hours</span></div>
                 <div class="time-cell"><b data-cell="minutes">${t.minutes}</b><span>Mins</span></div>
                 <div class="time-cell"><b data-cell="seconds">${t.seconds}</b><span>Secs</span></div>
               </div>
               <div class="hint" style="margin-top:10px">Expires ${ZP.dateFmt(sub.endsAt, true)}</div>`
            : `<a class="btn btn-ghost btn-sm btn-block" href="#buy" data-buy-platform="${sub.platform}" style="margin-top:4px">Buy pass</a>`
        }
      </div>`;
  }

  function renderPasses() {
    $('passes').innerHTML = state.me.subscriptions.map(passCard).join('');
    document.querySelectorAll('[data-buy-platform]').forEach((el) =>
      el.addEventListener('click', () => {
        state.platform = el.dataset.buyPlatform;
        document.querySelector('#buy')?.scrollIntoView({ behavior: 'smooth' });
        renderBuy();
      }),
    );
    clearInterval(state.tick);
    state.tick = setInterval(tickTimers, 1000);
  }

  function tickTimers() {
    state.me.subscriptions.forEach((sub) => {
      const wrap = document.querySelector(`[data-timer="${sub.platform}"]`);
      if (!wrap) return;
      const t = fmtLeft(new Date(sub.endsAt).getTime() - Date.now());
      const cell = (name) => wrap.querySelector(`[data-cell="${name}"]`);
      if (cell('days')) cell('days').textContent = t.days;
      if (cell('hours')) cell('hours').textContent = String(t.hours).padStart(2, '0');
      if (cell('minutes')) cell('minutes').textContent = String(t.minutes).padStart(2, '0');
      if (cell('seconds')) cell('seconds').textContent = String(t.seconds).padStart(2, '0');
      if (t.expired) renderPasses();
    });
  }

  function plansFor(platform) {
    return (state.config?.plans || [])
      .filter((p) => p.platform === platform)
      .sort((a, b) => a.days - b.days);
  }

  function selectedPlan() {
    return plansFor(state.platform).find((p) => p.code === state.planCode) || plansFor(state.platform)[0];
  }

  function renderBuy() {
    $('buy-platforms').innerHTML = Object.entries(ZP.platformMeta)
      .map(
        ([id, meta]) => `<button class="chip ${state.platform === id ? 'active' : ''}" data-buy-p="${id}">
          <span style="display:inline-block;width:8px;height:8px;border-radius:2px;background:${meta.color};margin-right:6px"></span>${meta.name}
        </button>`,
      )
      .join('');
    document.querySelectorAll('[data-buy-p]').forEach((btn) =>
      btn.addEventListener('click', () => {
        state.platform = btn.dataset.buyP;
        state.planCode = null;
        state.coupon = null;
        state.discount = 0;
        $('coupon').value = '';
        $('coupon-hint').textContent = 'Try ZUPICK10 for 10% off';
        renderBuy();
      }),
    );

    const plans = plansFor(state.platform);
    if (!plans.length) {
      $('buy-plans').innerHTML = '<div class="muted small">Plans loading…</div>';
      return;
    }
    if (!plans.some((p) => p.code === state.planCode)) {
      state.planCode = (plans.find((p) => p.days === 15) || plans[0]).code;
    }
    $('buy-plans').innerHTML = plans
      .map(
        (p) => `
        <div class="plan-option ${p.code === state.planCode ? 'active' : ''}" data-plan="${p.code}">
          ${p.badge ? `<span class="tag">${ZP.escape(p.badge)}</span>` : ''}
          <div class="d">${p.days} ${p.days === 1 ? 'day' : 'days'}</div>
          <div class="p">₹${p.price}</div>
          <div class="m">${p.mrp > p.price ? `<s>₹${p.mrp}</s>` : '&nbsp;'}</div>
        </div>`,
      )
      .join('');
    document.querySelectorAll('[data-plan]').forEach((el) =>
      el.addEventListener('click', () => {
        state.planCode = el.dataset.plan;
        state.discount = 0;
        state.coupon = null;
        $('coupon-hint').textContent = 'Coupon removed';
        renderBuy();
      }),
    );
    updateTotal();
  }

  function updateTotal() {
    const plan = selectedPlan();
    if (!plan) return;
    const total = Math.max(0, plan.price - state.discount);
    $('buy-total').textContent = ZP.money(total);
    if (state.coupon) {
      $('buy-total').innerHTML = `<span class="muted small" style="text-decoration:line-through;margin-right:8px">${ZP.money(plan.price)}</span>${ZP.money(total)}`;
    }
  }

  function renderReferrals() {
    const e = state.earnings;
    if (!e) return;
    if (!e.referrals?.length) {
      $('ref-list').innerHTML = '<div class="muted small">No referrals yet. Share your code to start earning.</div>';
      return;
    }
    $('ref-list').innerHTML = e.referrals
      .map(
        (r) => `<div class="row between" style="font-size:12.5px;padding:6px 0;border-bottom:1px solid rgba(255,255,255,.05)">
          <span><b>${ZP.escape(r.name)}</b><br /><span class="muted">${r.phone}</span></span>
          <span class="badge ${r.status === 'credited' ? 'green' : 'gold'}">${r.status === 'credited' ? `+${ZP.money(r.bonus)}` : 'Pending'}</span>
        </div>`,
      )
      .join('');
  }

  function renderOrders() {
    if (!state.orders.length) {
      $('orders-body').innerHTML = '<tr><td colspan="7"><div class="empty">No orders yet. Buy your first pass above.</div></td></tr>';
      return;
    }
    $('orders-body').innerHTML = state.orders
      .map((o) => {
        const meta = ZP.platformMeta[o.platform] || { name: o.platform };
        let action = '';
        if (o.status === 'pending') action = `<a class="btn btn-ghost btn-sm" href="/checkout?order=${o.id}">Pay now</a>`;
        if (o.status === 'pending_review') action = `<a class="btn btn-ghost btn-sm" href="/checkout?order=${o.id}">Check</a>`;
        return `<tr>
          <td class="mono">${o.id.slice(0, 8).toUpperCase()}</td>
          <td>${meta.name}</td>
          <td>${o.days} day${o.days > 1 ? 's' : ''}</td>
          <td>${ZP.money(o.total)}${o.discount ? `<div class="small muted"><s>${ZP.money(o.amount)}</s></div>` : ''}</td>
          <td>${statusBadge(o.status)}</td>
          <td class="small muted">${ZP.dateFmt(o.created_at, true)}</td>
          <td>${action}</td>
        </tr>`;
      })
      .join('');
  }

  async function load() {
    try {
      const [config, me, orders, earnings] = await Promise.all([
        ZP.loadConfig(),
        ZP.call('/me'),
        ZP.call('/orders'),
        ZP.call('/earnings'),
      ]);
      state.config = config;
      state.me = me;
      state.earnings = earnings;
      state.orders = orders.orders;
      $('loading').classList.add('hidden');
      $('account').classList.remove('hidden');
      renderHeader();
      renderPasses();
      renderBuy();
      renderReferrals();
      renderOrders();
    } catch (err) {
      if (err.status === 401) {
        ZP.logout();
        return ZP.requireAuth();
      }
      $('loading').textContent = err.message;
      ZP.toast(err.message, 'error');
    }
  }

  $('apply-coupon').addEventListener('click', async () => {
    const code = $('coupon').value.trim().toUpperCase();
    const plan = selectedPlan();
    if (!code) return ZP.toast('Enter a coupon code', 'error');
    if (!plan) return;
    try {
      const data = await ZP.call('/coupons/validate', {
        method: 'POST',
        auth: false,
        body: { code, planCode: plan.code },
      });
      state.coupon = code;
      state.discount = data.discount;
      $('coupon-hint').innerHTML = `<span style="color:var(--green)">${code} applied — you save ${ZP.money(data.discount)}</span>`;
      updateTotal();
      ZP.toast(`Coupon applied: −${ZP.money(data.discount)}`);
    } catch (err) {
      state.coupon = null;
      state.discount = 0;
      $('coupon-hint').textContent = err.message;
      ZP.toast(err.message, 'error');
      updateTotal();
    }
  });

  $('buy-now').addEventListener('click', async () => {
    const plan = selectedPlan();
    if (!plan) return;
    const btn = $('buy-now');
    btn.disabled = true;
    btn.textContent = 'Creating order…';
    try {
      const method = state.config?.payments?.razorpayKeyId ? 'razorpay' : 'upi';
      const data = await ZP.call('/orders', {
        method: 'POST',
        body: { platform: state.platform, planCode: plan.code, method, couponCode: state.coupon || '' },
      });
      location.href = data.checkout?.url || `/checkout?order=${data.order.id}`;
    } catch (err) {
      ZP.toast(err.message, 'error');
      btn.disabled = false;
      btn.textContent = 'Pay & activate';
    }
  });

  $('copy-ref').addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(state.me.user.referralCode);
      ZP.toast('Referral code copied');
    } catch (_) {
      ZP.toast('Copy failed', 'error');
    }
  });

  $('share-ref').addEventListener('click', async () => {
    const code = state.me.user.referralCode;
    const text = `Bhai, zupick try kar — Rapido/Uber/Porter ke rides auto-accept ho jaate hain. Mera code ${code} use karna.`;
    const url = `${location.origin}/login?ref=${code}&mode=register`;
    if (navigator.share) {
      try {
        await navigator.share({ title: 'Join zupick', text, url });
        return;
      } catch (_) {}
    }
    try {
      await navigator.clipboard.writeText(`${text} ${url}`);
      ZP.toast('Invite copied — paste it in WhatsApp');
    } catch (_) {
      ZP.toast('Could not share. Code: ' + code, 'error');
    }
  });

  $('save-profile').addEventListener('click', async () => {
    const name = $('prof-name').value.trim();
    if (name.length < 2) return ZP.toast('Name is too short', 'error');
    try {
      const data = await ZP.call('/me', {
        method: 'PATCH',
        body: { name, email: $('prof-email').value.trim(), language: $('prof-language').value },
      });
      ZP.setUser(data.user);
      state.me.user = data.user;
      renderHeader();
      ZP.toast('Profile updated');
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  });

  const logout = () => {
    ZP.logout();
    location.href = '/';
  };
  $('nav-logout').addEventListener('click', (e) => {
    e.preventDefault();
    logout();
  });

  load();
})();
