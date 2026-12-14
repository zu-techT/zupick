/* zupick shared client helpers */
const ZP = (() => {
  const API_BASE = '/api/v1';
  const TOKEN_KEY = 'zp_token';

  const getToken = () => localStorage.getItem(TOKEN_KEY) || '';
  const setToken = (token) => {
    if (token) localStorage.setItem(TOKEN_KEY, token);
    else localStorage.removeItem(TOKEN_KEY);
  };
  const logout = () => {
    setToken('');
    localStorage.removeItem('zp_user');
  };
  const getUser = () => {
    try {
      return JSON.parse(localStorage.getItem('zp_user') || 'null');
    } catch (_) {
      return null;
    }
  };
  const setUser = (user) => {
    if (user) localStorage.setItem('zp_user', JSON.stringify(user));
  };

  async function call(path, { method = 'GET', body, auth = true } = {}) {
    const headers = { Accept: 'application/json' };
    if (body !== undefined) headers['Content-Type'] = 'application/json';
    if (auth) {
      const token = getToken();
      if (token) headers.Authorization = `Bearer ${token}`;
    }
    const res = await fetch(`${API_BASE}${path}`, {
      method,
      headers,
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    let data = null;
    try {
      data = await res.json();
    } catch (_) {
      data = {};
    }
    if (!res.ok) {
      const err = new Error(data.error || 'Something went wrong');
      err.code = data.code;
      err.status = res.status;
      throw err;
    }
    return data;
  }

  const money = (n) =>
    '₹' + Number(n || 0).toLocaleString('en-IN', { maximumFractionDigits: 0 });

  const dateFmt = (value, withTime = false) => {
    if (!value) return '—';
    const d = new Date(value);
    if (Number.isNaN(d.getTime())) return '—';
    const opts = { day: '2-digit', month: 'short', year: 'numeric' };
    if (withTime) {
      opts.hour = '2-digit';
      opts.minute = '2-digit';
    }
    return d.toLocaleDateString('en-IN', opts);
  };

  const timeAgo = (value) => {
    const d = new Date(value).getTime();
    if (!d) return '';
    const diff = Math.max(0, Date.now() - d);
    const mins = Math.floor(diff / 60000);
    if (mins < 1) return 'just now';
    if (mins < 60) return `${mins}m ago`;
    const hrs = Math.floor(mins / 60);
    if (hrs < 24) return `${hrs}h ago`;
    const days = Math.floor(hrs / 24);
    return days < 30 ? `${days}d ago` : dateFmt(value);
  };

  const escape = (str) =>
    String(str ?? '').replace(/[&<>"']/g, (ch) => ({
      '&': '&amp;',
      '<': '&lt;',
      '>': '&gt;',
      '"': '&quot;',
      "'": '&#39;',
    })[ch]);

  function toast(message, type = 'ok', ms = 3800) {
    let wrap = document.querySelector('.toast-wrap');
    if (!wrap) {
      wrap = document.createElement('div');
      wrap.className = 'toast-wrap';
      document.body.appendChild(wrap);
    }
    const el = document.createElement('div');
    el.className = `toast ${type === 'error' ? 'error' : ''}`;
    el.textContent = message;
    wrap.appendChild(el);
    setTimeout(() => {
      el.style.opacity = '0';
      el.style.transform = 'translateY(8px)';
      el.style.transition = 'all .25s';
      setTimeout(() => el.remove(), 260);
    }, ms);
  }

  function requireAuth() {
    if (getToken()) return true;
    const next = encodeURIComponent(location.pathname + location.search);
    location.href = `/login?next=${next}`;
    return false;
  }

  function countdownParts(ms) {
    const total = Math.max(0, Math.floor(ms / 1000));
    return {
      days: Math.floor(total / 86400),
      hours: Math.floor((total % 86400) / 3600),
      minutes: Math.floor((total % 3600) / 60),
      seconds: total % 60,
    };
  }

  const platformMeta = {
    rapido: { name: 'Rapido', short: 'R', color: '#FFCC00', tagline: 'Bike taxi & auto' },
    uber: { name: 'Uber', short: 'U', color: '#7fb5ff', tagline: 'Cabs & moto' },
    porter: { name: 'Porter', short: 'P', color: '#FF7A45', tagline: 'Goods & parcels' },
  };

  async function loadConfig() {
    if (!window.__zpConfig) window.__zpConfig = await call('/config', { auth: false });
    return window.__zpConfig;
  }

  return {
    API_BASE, call, getToken, setToken, getUser, setUser, logout,
    money, dateFmt, timeAgo, escape, toast, requireAuth, countdownParts,
    platformMeta, loadConfig,
  };
})();

window.ZP = ZP;
