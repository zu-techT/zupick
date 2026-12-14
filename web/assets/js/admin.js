(() => {
  const ADMIN_KEY = 'zp_admin_token';
  const $ = (id) => document.getElementById(id);
  const state = { view: 'dashboard', orderStatus: '', userId: null, threads: [] };

  const adminToken = () => localStorage.getItem(ADMIN_KEY) || '';
  const setAdminToken = (t) => (t ? localStorage.setItem(ADMIN_KEY, t) : localStorage.removeItem(ADMIN_KEY));

  async function adminCall(path, { method = 'GET', body } = {}) {
    const headers = { Accept: 'application/json' };
    if (body !== undefined) headers['Content-Type'] = 'application/json';
    headers.Authorization = `Bearer ${adminToken()}`;
    const res = await fetch(`/api/v1/admin${path}`, {
      method,
      headers,
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const data = await res.json().catch(() => ({}));
    if (res.status === 401) {
      setAdminToken('');
      showLogin();
      throw new Error('Session expired. Login again.');
    }
    if (!res.ok) throw new Error(data.error || 'Request failed');
    return data;
  }

  function showLogin() {
    $('login-view').classList.remove('hidden');
    $('admin-view').classList.add('hidden');
    $('logout-btn').classList.add('hidden');
    $('admin-mail').textContent = '';
    document.querySelectorAll('.view').forEach((v) => v.classList.add('hidden'));
  }

  function showApp() {
    $('login-view').classList.add('hidden');
    $('admin-view').classList.remove('hidden');
    $('logout-btn').classList.remove('hidden');
    switchView(state.view);
    loadDashboard();
  }

  const views = ['dashboard', 'orders', 'users', 'plans', 'coupons', 'support', 'settings'];

  function switchView(view) {
    state.view = view;
    views.forEach((v) => $(`view-${v}`)?.classList.toggle('hidden', v !== view));
    document.querySelectorAll('.side a[data-view]').forEach((a) => a.classList.toggle('active', a.dataset.view === view));
    const loaders = {
      dashboard: loadDashboard,
      orders: loadOrders,
      users: loadUsers,
      plans: loadPlans,
      coupons: loadCoupons,
      support: loadThreads,
      settings: loadSettings,
    };
    loaders[view]?.();
  }

  // ---------------- login ----------------
  $('login-form').addEventListener('submit', async (e) => {
    e.preventDefault();
    $('login-error').classList.add('hidden');
    $('login-btn').disabled = true;
    try {
      const res = await fetch('/api/v1/admin/login', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: $('admin-email').value.trim(), password: $('admin-pass').value }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || 'Login failed');
      setAdminToken(data.token);
      $('admin-mail').textContent = data.email;
      showApp();
    } catch (err) {
      $('login-error').textContent = err.message;
      $('login-error').classList.remove('hidden');
    } finally {
      $('login-btn').disabled = false;
    }
  });

  $('logout-btn').addEventListener('click', () => {
    setAdminToken('');
    showLogin();
  });

  document.querySelectorAll('.side a[data-view]').forEach((link) =>
    link.addEventListener('click', (e) => {
      e.preventDefault();
      switchView(link.dataset.view);
    }),
  );

  document.querySelectorAll('[data-refresh]').forEach((b) => b.addEventListener('click', () => switchView(state.view)));

  // ---------------- dashboard ----------------
  async function loadDashboard() {
    if (state.view !== 'dashboard') return;
    try {
      const [stats, orders] = await Promise.all([adminCall('/stats'), adminCall('/orders?limit=8')]);
      $('s-today').textContent = ZP.money(stats.revenue.today);
      $('s-month').textContent = ZP.money(stats.revenue.month);
      $('s-passes').textContent = stats.subscriptions.active_passes;
      $('s-active-users').textContent = `${stats.subscriptions.active_users} users`;
      $('s-review').textContent = stats.orders.review;
      $('s-users').textContent = stats.users.total;
      $('s-new').textContent = stats.users.week;
      $('s-blocked').textContent = stats.users.blocked;
      $('s-paid-orders').textContent = stats.orders.paid;
      $('s-refs').textContent = `${stats.referrals.credited}/${stats.referrals.total}`;
      $('s-total-revenue').textContent = `Total ${ZP.money(stats.revenue.total)}`;
      if (stats.orders.review > 0) {
        $('badge-review').textContent = stats.orders.review;
        $('badge-review').classList.remove('hidden');
      } else {
        $('badge-review').classList.add('hidden');
      }
      const max = Math.max(1, ...stats.series.map((s) => s.revenue));
      $('chart').innerHTML = stats.series
        .map(
          (s) => `<div class="bar" style="height:${Math.max(4, (s.revenue / max) * 140)}%" title="${s.day}: ${ZP.money(s.revenue)}">
            <span>${s.day.split(' ')[0]}</span></div>`,
        )
        .join('');
      renderOrderRows(orders.orders, 'dash-orders', false);
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  }

  // ---------------- orders ----------------
  function statusBadge(status) {
    const map = { paid: 'green', pending_review: 'gold', pending: 'gold', rejected: 'red' };
    return `<span class="badge ${map[status] || ''}">${status.replace('_', ' ')}</span>`;
  }

  function renderOrderRows(orders, targetId, withActions) {
    const body = $(targetId);
    if (!orders.length) {
      body.innerHTML = `<tr><td colspan="${withActions ? 10 : 6}"><div class="empty">No orders here.</div></td></tr>`;
      return;
    }
    body.innerHTML = orders
      .map((o) => {
        const meta = ZP.platformMeta[o.platform] || { name: o.platform };
        if (!withActions) {
          return `<tr><td class="mono">${o.id.slice(0, 8).toUpperCase()}</td><td>${ZP.escape(o.user_name || '')}<div class="small muted">${ZP.escape(o.user_phone || '')}</div></td>
            <td>${meta.name}</td><td>${ZP.money(o.total)}</td><td>${statusBadge(o.status)}</td><td class="small muted">${ZP.dateFmt(o.created_at, true)}</td></tr>`;
        }
        return `<tr>
          <td class="mono">${o.id.slice(0, 8).toUpperCase()}</td>
          <td>${ZP.escape(o.user_name)}<div class="small muted">${ZP.escape(o.user_phone)}</div></td>
          <td>${meta.name}</td>
          <td>${o.days}d</td>
          <td>${ZP.money(o.total)}</td>
          <td class="small">${o.method}</td>
          <td class="mono">${ZP.escape(o.utr || o.razorpay_payment_id || '—')}</td>
          <td>${statusBadge(o.status)}</td>
          <td class="small muted">${ZP.dateFmt(o.created_at, true)}</td>
          <td>
            ${
              o.status === 'paid'
                ? '—'
                : `<div class="row" style="gap:6px">
                    <button class="btn btn-primary btn-sm" data-approve="${o.id}">Approve</button>
                    <button class="btn btn-danger btn-sm" data-reject="${o.id}">Reject</button>
                  </div>`
            }
          </td>
        </tr>`;
      })
      .join('');
  }

  async function loadOrders() {
    try {
      const data = await adminCall(`/orders?limit=100${state.orderStatus ? `&status=${state.orderStatus}` : ''}`);
      renderOrderRows(data.orders, 'orders-body', true);
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  }

  document.querySelectorAll('#order-filters .chip').forEach((chip) =>
    chip.addEventListener('click', () => {
      document.querySelectorAll('#order-filters .chip').forEach((c) => c.classList.remove('active'));
      chip.classList.add('active');
      state.orderStatus = chip.dataset.status;
      loadOrders();
    }),
  );

  $('orders-body').addEventListener('click', async (e) => {
    const approveId = e.target.closest('[data-approve]')?.dataset.approve;
    const rejectId = e.target.closest('[data-reject]')?.dataset.reject;
    try {
      if (approveId) {
        if (!confirm('Approve this payment and activate the pass?')) return;
        await adminCall(`/orders/${approveId}/approve`, { method: 'POST' });
        ZP.toast('Pass activated');
        loadOrders();
      }
      if (rejectId) {
        const note = prompt('Reason for rejection (shown to user):', 'Payment not received');
        if (note === null) return;
        await adminCall(`/orders/${rejectId}/reject`, { method: 'POST', body: { note } });
        ZP.toast('Order rejected');
        loadOrders();
      }
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  });

  // ---------------- users ----------------
  async function loadUsers(query = '') {
    try {
      const data = await adminCall(`/users?limit=60${query ? `&q=${encodeURIComponent(query)}` : ''}`);
      const body = $('users-body');
      if (!data.users.length) {
        body.innerHTML = '<tr><td colspan="7"><div class="empty">No users found.</div></td></tr>';
        return;
      }
      body.innerHTML = data.users
        .map(
          (u) => `<tr>
            <td><b>${ZP.escape(u.name)}</b>${u.blocked ? ' <span class="badge red">blocked</span>' : ''}<div class="small muted">${ZP.escape(u.email || '')}</div></td>
            <td class="mono">${ZP.escape(u.phone)}</td>
            <td>${u.activePasses}</td>
            <td>${ZP.money(u.spent)}</td>
            <td class="mono">${ZP.escape(u.referralCode)}</td>
            <td class="small muted">${ZP.dateFmt(u.createdAt)}</td>
            <td><div class="row" style="gap:6px">
              <button class="btn btn-ghost btn-sm" data-grant="${u.id}">Grant</button>
              <button class="btn ${u.blocked ? 'btn-ghost' : 'btn-danger'} btn-sm" data-block="${u.id}" data-blocked="${u.blocked}">${u.blocked ? 'Unblock' : 'Block'}</button>
            </div></td>
          </tr>`,
        )
        .join('');
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  }

  $('user-search-btn').addEventListener('click', () => loadUsers($('user-search').value.trim()));
  $('user-search').addEventListener('keydown', (e) => {
    if (e.key === 'Enter') loadUsers($('user-search').value.trim());
  });

  $('users-body').addEventListener('click', async (e) => {
    const grantId = e.target.closest('[data-grant]')?.dataset.grant;
    const blockBtn = e.target.closest('[data-block]');
    try {
      if (grantId) {
        const platform = (prompt('Platform? (rapido / uber / porter)', 'rapido') || '').trim();
        if (!['rapido', 'uber', 'porter'].includes(platform)) return;
        const days = Number(prompt('How many days?', '1'));
        if (!days || days < 1) return;
        await adminCall(`/users/${grantId}/grant`, { method: 'POST', body: { platform, days } });
        ZP.toast(`Granted ${days} day ${platform} pass`);
        loadUsers($('user-search').value.trim());
      }
      if (blockBtn) {
        const blocked = blockBtn.dataset.blocked !== 'true';
        await adminCall(`/users/${blockBtn.dataset.block}`, { method: 'PATCH', body: { blocked } });
        ZP.toast(blocked ? 'User blocked' : 'User unblocked');
        loadUsers($('user-search').value.trim());
      }
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  });

  // ---------------- plans ----------------
  async function loadPlans() {
    try {
      const data = await adminCall('/plans');
      $('plans-body').innerHTML = data.plans
        .map(
          (p) => `<tr>
            <td class="mono">${p.code}</td><td>${p.platform}</td><td>${p.days}</td>
            <td><input class="input" data-plan-field="label" data-id="${p.id}" value="${ZP.escape(p.label)}" style="padding:7px 9px;min-width:130px" /></td>
            <td><input class="input" type="number" data-plan-field="price" data-id="${p.id}" value="${p.price}" style="padding:7px 9px;width:90px" /></td>
            <td><input class="input" type="number" data-plan-field="mrp" data-id="${p.id}" value="${p.mrp || 0}" style="padding:7px 9px;width:90px" /></td>
            <td><input class="input" data-plan-field="badge" data-id="${p.id}" value="${ZP.escape(p.badge || '')}" style="padding:7px 9px;width:110px" /></td>
            <td><input type="checkbox" data-plan-field="active" data-id="${p.id}" ${p.active ? 'checked' : ''} /></td>
            <td><button class="btn btn-ghost btn-sm" data-save-plan="${p.id}">Save</button></td>
          </tr>`,
        )
        .join('');
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  }

  $('plans-body').addEventListener('click', async (e) => {
    const id = e.target.closest('[data-save-plan]')?.dataset.savePlan;
    if (!id) return;
    const body = {};
    document.querySelectorAll(`[data-id="${id}"]`).forEach((el) => {
      const key = el.dataset.planField;
      if (!key) return;
      body[key] = el.type === 'checkbox' ? el.checked : el.type === 'number' ? Number(el.value) : el.value;
    });
    try {
      await adminCall(`/plans/${id}`, { method: 'PATCH', body });
      ZP.toast('Plan updated');
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  });

  $('add-plan-btn').addEventListener('click', async () => {
    const platform = (prompt('Platform (rapido / uber / porter)', 'rapido') || '').trim();
    if (!['rapido', 'uber', 'porter'].includes(platform)) return;
    const code = (prompt('Unique plan code', `${platform.slice(0, 2)}_45d`) || '').trim();
    const days = Number(prompt('Days', '45'));
    const price = Number(prompt('Price ₹', '399'));
    if (!code || !days || !price) return;
    try {
      await adminCall('/plans', {
        method: 'POST',
        body: { platform, code, days, price, label: `${days} Day Pass`, mrp: price, sort: 9, active: true },
      });
      ZP.toast('Plan created');
      loadPlans();
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  });

  // ---------------- coupons ----------------
  async function loadCoupons() {
    try {
      const data = await adminCall('/coupons');
      $('coupons-body').innerHTML = data.coupons
        .map(
          (c) => `<tr>
            <td class="mono">${c.code}</td><td>${c.kind}</td><td>${c.kind === 'percent' ? `${c.value}%` : ZP.money(c.value)}</td>
            <td>${c.uses}${c.max_uses ? ` / ${c.max_uses}` : ''}</td>
            <td class="small muted">${c.expires_at ? ZP.dateFmt(c.expires_at) : 'Never'}</td>
            <td><span class="badge ${c.active ? 'green' : 'red'}">${c.active ? 'active' : 'off'}</span></td>
            <td><button class="btn btn-ghost btn-sm" data-toggle-coupon="${c.id}" data-active="${c.active}">${c.active ? 'Disable' : 'Enable'}</button></td>
          </tr>`,
        )
        .join('') || '<tr><td colspan="7"><div class="empty">No coupons yet.</div></td></tr>';
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  }

  $('coupon-form').addEventListener('submit', async (e) => {
    e.preventDefault();
    try {
      await adminCall('/coupons', {
        method: 'POST',
        body: {
          code: $('c-code').value.trim().toUpperCase(),
          kind: $('c-kind').value,
          value: Number($('c-value').value),
          max_uses: Number($('c-max').value) || 0,
          expiresAt: $('c-expiry').value ? new Date($('c-expiry').value + 'T23:59:59').toISOString() : null,
          active: true,
        },
      });
      ZP.toast('Coupon saved');
      $('c-code').value = '';
      $('c-value').value = '';
      loadCoupons();
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  });

  $('coupons-body').addEventListener('click', async (e) => {
    const btn = e.target.closest('[data-toggle-coupon]');
    if (!btn) return;
    try {
      await adminCall(`/coupons/${btn.dataset.toggleCoupon}`, {
        method: 'PATCH',
        body: { active: btn.dataset.active !== 'true' },
      });
      loadCoupons();
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  });

  // ---------------- support ----------------
  async function loadThreads() {
    try {
      const data = await adminCall('/support');
      state.threads = data.threads;
      $('thread-list').innerHTML =
        data.threads
          .map(
            (t) => `<div class="thread" data-thread="${t.user_id}" style="padding:13px 15px;border-bottom:1px solid rgba(255,255,255,.06);cursor:pointer">
              <div class="row between"><b style="font-size:13px">${ZP.escape(t.name)}</b><span class="small muted">${ZP.timeAgo(t.last_at)}</span></div>
              <div class="small muted" style="margin-top:3px">${ZP.escape(t.last_message || '').slice(0, 70)}</div>
            </div>`,
          )
          .join('') || '<div class="empty">No support messages yet.</div>';
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  }

  $('thread-list').addEventListener('click', (e) => {
    const el = e.target.closest('[data-thread]');
    if (!el) return;
    document.querySelectorAll('.thread').forEach((t) => (t.style.background = ''));
    el.style.background = 'rgba(25,224,122,.08)';
    openThread(el.dataset.thread);
  });

  async function openThread(userId) {
    state.userId = userId;
    const thread = state.threads.find((t) => t.user_id === userId);
    try {
      const data = await adminCall(`/support/${userId}`);
      $('thread-head').innerHTML = `<b>${ZP.escape(thread?.name || 'User')}</b><span class="small muted">${ZP.escape(thread?.phone || '')}</span>`;
      $('chat-box').innerHTML =
        data.messages
          .map(
            (m) => `<div class="msg ${m.role === 'user' ? 'user' : m.role === 'admin' ? 'admin' : 'bot'}">
              ${ZP.escape(m.body)}<time>${ZP.dateFmt(m.created_at, true)}</time></div>`,
          )
          .join('') || '<div class="muted small">No messages.</div>';
      $('chat-box').scrollTop = $('chat-box').scrollHeight;
      $('reply-input').disabled = false;
      $('reply-btn').disabled = false;
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  }

  async function sendReply() {
    const body = $('reply-input').value.trim();
    if (!body || !state.userId) return;
    try {
      await adminCall(`/support/${state.userId}/reply`, { method: 'POST', body: { body } });
      $('reply-input').value = '';
      openThread(state.userId);
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  }
  $('reply-btn').addEventListener('click', sendReply);
  $('reply-input').addEventListener('keydown', (e) => {
    if (e.key === 'Enter') sendReply();
  });
  $('support-refresh').addEventListener('click', loadThreads);
  $('settings-refresh').addEventListener('click', loadSettings);

  // ---------------- settings ----------------
  async function loadSettings() {
    try {
      const data = await adminCall('/settings');
      const s = data.settings || {};
      $('set-upi-id').value = s.upi?.id || '';
      $('set-upi-name').value = s.upi?.name || '';
      $('set-app-version').value = s.app?.version || '';
      $('set-app-apk').value = s.app?.apkUrl || '';
      $('set-app-whatsnew').value = s.app?.whatsNew || '';
      $('set-app-force').checked = Boolean(s.app?.forceUpdate);
      $('set-sup-telegram').value = s.support?.telegram || '';
      $('set-sup-email').value = s.support?.email || '';
      $('set-sup-whatsapp').value = s.support?.whatsapp || '';
      $('set-announcement').value = s.announcement || '';
      $('set-referral').value = s.referralBonus ?? 25;
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  }

  document.querySelectorAll('[data-save-key]').forEach((btn) =>
    btn.addEventListener('click', async () => {
      const key = btn.dataset.saveKey;
      let value;
      if (key === 'upi') value = { id: $('set-upi-id').value.trim(), name: $('set-upi-name').value.trim() };
      if (key === 'app') {
        value = {
          version: $('set-app-version').value.trim(),
          apkUrl: $('set-app-apk').value.trim(),
          whatsNew: $('set-app-whatsnew').value.trim(),
          forceUpdate: $('set-app-force').checked,
        };
      }
      if (key === 'support') {
        value = {
          telegram: $('set-sup-telegram').value.trim(),
          email: $('set-sup-email').value.trim(),
          whatsapp: $('set-sup-whatsapp').value.trim(),
        };
      }
      if (key === 'misc') {
        await Promise.all([
          adminCall('/settings', { method: 'PUT', body: { key: 'announcement', value: $('set-announcement').value.trim() || null } }),
          adminCall('/settings', { method: 'PUT', body: { key: 'referralBonus', value: Number($('set-referral').value) || 25 } }),
        ]);
        ZP.toast('Settings saved');
        return;
      }
      try {
        await adminCall('/settings', { method: 'PUT', body: { key, value } });
        ZP.toast('Settings saved');
      } catch (err) {
        ZP.toast(err.message, 'error');
      }
    }),
  );

  // boot
  if (adminToken()) {
    $('admin-mail').textContent = '';
    showApp();
  } else {
    showLogin();
  }
})();
