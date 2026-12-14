(() => {
  if (!ZP.requireAuth()) return;

  const orderId = new URLSearchParams(location.search).get('order');
  const $ = (id) => document.getElementById(id);
  let order = null;
  let checkout = null;
  let config = null;
  let pollTimer = null;
  let tickTimer = null;

  const show = (id) => {
    ['state-loading', 'state-error', 'state-pay', 'state-review', 'state-success'].forEach((s) =>
      $(s).classList.toggle('hidden', s !== id),
    );
  };

  const platformMeta = (id) =>
    ZP.platformMeta[id] || { name: id, short: id[0]?.toUpperCase() || '?', color: '#888', tagline: '' };

  const formatLeft = (ms) => {
    const p = ZP.countdownParts(ms);
    if (p.days > 0) return `${p.days}d ${p.hours}h left`;
    if (p.hours > 0) return `${p.hours}h ${p.minutes}m left`;
    return `${p.minutes}m ${p.seconds}s left`;
  };

  async function load() {
    if (!orderId) return show('state-error');
    show('state-loading');
    try {
      [config] = await Promise.all([ZP.loadConfig(), null]);
      const data = await ZP.call(`/orders/${orderId}`);
      order = data.order;
      checkout = data.checkout;
      if (order.status === 'paid') return renderSuccess();
      if (order.status === 'pending_review') return renderReview();
      if (order.status === 'rejected') return renderRejected();
      renderPay();
      startPolling();
    } catch (err) {
      $('error-text').textContent = err.message || 'This order link is invalid.';
      show('state-error');
    }
  }

  function renderSummary() {
    const meta = platformMeta(order.platform);
    $('summary-platform').innerHTML = `
      <span class="platform-logo" style="background:${meta.color}">${meta.short}</span>
      <span><b style="display:block;font-size:15px">${meta.name} · ${order.days} day${order.days > 1 ? 's' : ''}</b>
      <small class="muted">${order.planCode.toUpperCase()} pass${order.couponCode ? ` · coupon ${ZP.escape(order.couponCode)}` : ''}</small></span>`;
    $('sum-base').textContent = ZP.money(order.amount);
    $('sum-discount').textContent = order.discount ? `− ${ZP.money(order.discount)}` : '—';
    $('sum-method').textContent = order.method === 'razorpay' ? 'Razorpay' : 'UPI / QR';
    $('sum-total').textContent = ZP.money(order.total);
    $('order-id-label').textContent = order.id.slice(0, 8).toUpperCase();
  }

  function renderPay() {
    show('state-pay');
    renderSummary();
    $('pay-title').textContent = `Pay ${ZP.money(order.total)}`;
    $('pay-sub').textContent = `${platformMeta(order.platform).name} ${order.days} day pass · order ${order.id.slice(0, 8).toUpperCase()}`;

    // UPI QR
    const upiText = $('upi-id-text');
    const upiId = (checkout.upiIntent.match(/[?&]pa=([^&]+)/) || [])[1];
    upiText.textContent = upiId ? decodeURIComponent(upiId) : 'UPI';
    $('open-upi').href = checkout.upiIntent;

    const renderQr = () => {
      const box = $('qr-box');
      try {
        if (typeof qrcode !== 'function') throw new Error('qr lib missing');
        const qr = qrcode(0, 'M');
        qr.addData(checkout.upiIntent);
        qr.make();
        box.innerHTML = qr.createSvgTag({ cellSize: 5, margin: 2, scalable: true });
      } catch (_) {
        box.innerHTML = '<div style="color:#111;font-size:12px;padding:20px;text-align:center">Use the UPI ID below in any UPI app</div>';
      }
    };
    if (document.readyState === 'complete') renderQr();
    else window.addEventListener('load', renderQr);

    // Razorpay
    if (checkout.razorpayKeyId && checkout.razorpayOrderId) {
      $('razorpay-wrap').classList.remove('hidden');
    }
    if ((config?.payments?.mode || 'mock') === 'mock') {
      $('mock-wrap').classList.remove('hidden');
    }
    if (order.total === 0) {
      $('method-wrap').classList.add('hidden');
      $('pay-sub').textContent = 'This order is fully discounted. Use the demo button below to activate your free pass.';
      $('mock-wrap').classList.remove('hidden');
    }
  }

  function renderReview() {
    show('state-review');
    $('review-utr').textContent = order.utr || '—';
  }

  function renderRejected() {
    show('state-error');
    $('error-text').textContent = 'This payment was not completed or could not be verified. Please create a new order from your account.';
  }

  function renderSuccess() {
    show('state-success');
    clearInterval(pollTimer);
    $('success-sub').textContent = `${platformMeta(order.platform).name} ${order.days}-day pass activated. Open zupick and switch on Auto Accept.`;
    const refreshLeft = async () => {
      try {
        const me = await ZP.call('/me');
        const sub = me.subscriptions.find((s) => s.platform === order.platform);
        if (sub?.active) $('success-timer').textContent = formatLeft(sub.msLeft);
      } catch (_) {}
    };
    refreshLeft();
    clearInterval(tickTimer);
    tickTimer = setInterval(refreshLeft, 30000);
  }

  function startPolling() {
    clearInterval(pollTimer);
    pollTimer = setInterval(async () => {
      try {
        const data = await ZP.call(`/orders/${orderId}`);
        order = data.order;
        if (order.status === 'paid') return renderSuccess();
        if (order.status === 'pending_review') return renderReview();
        if (order.status === 'rejected') return renderRejected();
      } catch (_) {}
    }, 8000);
  }

  $('copy-upi').addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText($('upi-id-text').textContent);
      ZP.toast('UPI ID copied');
    } catch (_) {
      ZP.toast('Copy failed — long press the UPI ID', 'error');
    }
  });

  $('submit-utr').addEventListener('click', async () => {
    const utr = $('utr').value.trim();
    if (!/^[A-Za-z0-9]{6,24}$/.test(utr)) return ZP.toast('Enter a valid UTR / reference number', 'error');
    const btn = $('submit-utr');
    btn.disabled = true;
    try {
      await ZP.call(`/orders/${orderId}/utr`, { method: 'POST', body: { utr } });
      order.utr = utr.toUpperCase();
      order.status = 'pending_review';
      renderReview();
      ZP.toast('UTR submitted. Verification in progress.');
    } catch (err) {
      ZP.toast(err.message, 'error');
    } finally {
      btn.disabled = false;
    }
  });

  $('mock-pay').addEventListener('click', async () => {
    const btn = $('mock-pay');
    btn.disabled = true;
    btn.textContent = 'Activating…';
    try {
      await ZP.call(`/orders/${orderId}/mock-pay`, { method: 'POST' });
      order.status = 'paid';
      renderSuccess();
      ZP.toast('Demo payment successful');
    } catch (err) {
      ZP.toast(err.message, 'error');
      btn.disabled = false;
      btn.textContent = 'Simulate successful payment';
    }
  });

  $('pay-razorpay').addEventListener('click', async () => {
    if (typeof Razorpay !== 'function') {
      return ZP.toast('Payment SDK did not load. Check your internet and retry.', 'error');
    }
    const user = ZP.getUser() || {};
    const rzp = new Razorpay({
      key: checkout.razorpayKeyId,
      amount: order.total * 100,
      currency: 'INR',
      order_id: checkout.razorpayOrderId,
      name: 'zupick',
      description: `${platformMeta(order.platform).name} ${order.days} day pass`,
      prefill: { name: user.name, email: user.email, contact: user.phone },
      theme: { color: '#19e07a' },
      handler: async (resp) => {
        try {
          await ZP.call(`/orders/${orderId}/verify`, {
            method: 'POST',
            body: {
              razorpay_payment_id: resp.razorpay_payment_id,
              razorpay_signature: resp.razorpay_signature,
            },
          });
          order.status = 'paid';
          renderSuccess();
        } catch (err) {
          ZP.toast(err.message, 'error');
        }
      },
      modal: {
        ondismiss: () => ZP.toast('Payment window closed', 'error'),
      },
    });
    rzp.open();
  });

  $('refresh-review').addEventListener('click', async () => {
    try {
      const data = await ZP.call(`/orders/${orderId}`);
      order = data.order;
      if (order.status === 'paid') return renderSuccess();
      if (order.status === 'pending_review') return ZP.toast('Still verifying — give us a few minutes.');
      if (order.status === 'rejected') return renderRejected();
      renderPay();
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  });

  load();
})();
