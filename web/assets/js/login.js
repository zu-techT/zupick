(() => {
  const params = new URLSearchParams(location.search);
  const next = params.get('next') || '/account';
  const prefillPhone = params.get('phone') || '';
  let mode = params.get('mode') === 'register' ? 'register' : 'login';

  const $ = (id) => document.getElementById(id);
  const form = $('auth-form');
  const errorBox = $('auth-error');
  const submitBtn = $('auth-submit');
  const tabs = document.querySelectorAll('.tabs button');

  const showError = (msg) => {
    errorBox.textContent = msg;
    errorBox.classList.toggle('hidden', !msg);
  };

  function setMode(nextMode) {
    mode = nextMode;
    tabs.forEach((t) => t.classList.toggle('active', t.dataset.mode === mode));
    document.querySelectorAll('[data-only]').forEach((el) => {
      el.classList.toggle('hidden', el.dataset.only !== mode);
    });
    $('auth-title').textContent = mode === 'login' ? 'Welcome back, Captain' : 'Create your zupick account';
    $('auth-sub').textContent =
      mode === 'login'
        ? 'Login to manage your pass, history and earnings.'
        : 'Sign up in 30 seconds. No OTP needed.';
    submitBtn.textContent = mode === 'login' ? 'Login' : 'Create account';
    $('switch-text').textContent = mode === 'login' ? 'New to zupick?' : 'Already have an account?';
    $('switch-mode').textContent = mode === 'login' ? 'Create an account' : 'Login instead';
    const pass = $('password');
    pass.autocomplete = mode === 'login' ? 'current-password' : 'new-password';
    if (mode === 'login') $('phone').value = $('phone').value || prefillPhone;
    showError('');
  }

  tabs.forEach((tab) => tab.addEventListener('click', () => setMode(tab.dataset.mode)));
  $('switch-mode').addEventListener('click', (e) => {
    e.preventDefault();
    setMode(mode === 'login' ? 'register' : 'login');
  });

  if (prefillPhone) $('phone').value = prefillPhone;
  const ref = params.get('ref');
  if (ref) {
    $('referral').value = ref.toUpperCase();
    setMode('register');
  } else {
    setMode(mode);
  }
  if (params.get('mode') === 'register') setMode('register');

  $('toggle-pass').addEventListener('click', () => {
    const input = $('password');
    const show = input.type === 'password';
    input.type = show ? 'text' : 'password';
    $('toggle-pass').textContent = show ? 'Hide' : 'Show';
  });

  $('phone').addEventListener('input', (e) => {
    e.target.value = e.target.value.replace(/\D/g, '').slice(0, 10);
  });

  form.addEventListener('submit', async (e) => {
    e.preventDefault();
    showError('');
    const phone = $('phone').value.trim();
    const password = $('password').value;
    if (phone.length !== 10) return showError('Enter a valid 10 digit mobile number.');
    if (password.length < 6) return showError('Password must be at least 6 characters.');

    submitBtn.disabled = true;
    submitBtn.textContent = mode === 'login' ? 'Logging in…' : 'Creating account…';
    try {
      let data;
      if (mode === 'login') {
        data = await ZP.call('/auth/login', {
          method: 'POST',
          auth: false,
          body: { identifier: phone, password },
        });
      } else {
        const name = $('name').value.trim();
        if (name.length < 2) throw new Error('Please enter your full name.');
        data = await ZP.call('/auth/register', {
          method: 'POST',
          auth: false,
          body: {
            name,
            email: $('email').value.trim(),
            phone,
            password,
            language: navigator.language?.startsWith('hi') ? 'hi' : 'en',
            referralCode: $('referral').value.trim().toUpperCase(),
          },
        });
      }
      ZP.setToken(data.token);
      ZP.setUser(data.user);
      ZP.toast(mode === 'login' ? 'Welcome back!' : 'Account created. Choose your pass.');
      location.href = next;
    } catch (err) {
      showError(err.message);
    } finally {
      submitBtn.disabled = false;
      submitBtn.textContent = mode === 'login' ? 'Login' : 'Create account';
    }
  });

  // password reset
  $('forgot-link').addEventListener('click', (e) => {
    e.preventDefault();
    $('forgot-box').classList.toggle('hidden');
    $('forgot-phone').value = $('phone').value;
  });
  $('forgot-close').addEventListener('click', () => $('forgot-box').classList.add('hidden'));

  $('otp-send').addEventListener('click', async () => {
    const phone = $('forgot-phone').value.trim();
    if (phone.length !== 10) return ZP.toast('Enter your registered mobile number', 'error');
    try {
      const data = await ZP.call('/auth/forgot', {
        method: 'POST',
        auth: false,
        body: { phone },
      });
      $('otp-fields').classList.remove('hidden');
      if (data.devCode) {
        $('forgot-otp').value = data.devCode;
        ZP.toast(`Demo OTP: ${data.devCode}`, 'ok', 8000);
      } else {
        ZP.toast('OTP sent to your mobile');
      }
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  });

  $('otp-verify').addEventListener('click', async () => {
    const phone = $('forgot-phone').value.trim();
    const code = $('forgot-otp').value.trim();
    const password = $('forgot-pass').value;
    if (password.length < 6) return ZP.toast('Password must be at least 6 characters', 'error');
    try {
      await ZP.call('/auth/reset', {
        method: 'POST',
        auth: false,
        body: { phone, code, password },
      });
      ZP.toast('Password updated. Please login.');
      $('forgot-box').classList.add('hidden');
      setMode('login');
    } catch (err) {
      ZP.toast(err.message, 'error');
    }
  });

})();
