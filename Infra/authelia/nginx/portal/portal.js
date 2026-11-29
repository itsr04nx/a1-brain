// Rohan Run Place - Unified SSO & Homelab Portal Experience
(function () {
  'use strict';

  const BRAND_NAME = 'Rohan Run Place';

  const BASE_APPS = [
    {
      id: 'myapps',
      name: 'MyApps',
      url: 'https://myapps.rohan.run.place/',
      subdomain: 'myapps.rohan.run.place',
      category: 'Development',
      logo: '/portal/icons/myapps.svg',
      isAllowed: (u) => u.isAdmin || u.groups.includes('apps-all') || u.groups.includes('ai-dev-core') || u.groups.includes('myapps') || u.groups.includes('browser')
    },
    {
      id: 'portainer',
      name: 'Portainer CE',
      url: 'https://portainer.rohan.run.place/',
      subdomain: 'portainer.rohan.run.place',
      category: 'Infrastructure',
      logo: '/portal/icons/portainer.svg',
      isAllowed: (u) => u.isAdmin || u.groups.includes('portainer')
    },
    {
      id: 'firewall',
      name: 'Firewall & Traffic Limiter',
      url: 'https://firewall.rohan.run.place/',
      subdomain: 'firewall.rohan.run.place',
      category: 'Infrastructure',
      logo: '/portal/icons/firewall.svg',
      isAllowed: (u) => u.isAdmin || u.groups.includes('firewall')
    },
    {
      id: 'offboarding',
      name: 'User Administration',
      url: 'https://auth.rohan.run.place/admin/offboarding',
      subdomain: 'auth.rohan.run.place',
      category: 'Infrastructure',
      logo: '/portal/icons/firewall.svg',
      isAllowed: (u) => u.isAdmin
    },
    {
      id: 'metrics',
      name: 'Cluster Metrics',
      url: 'https://metrics.rohan.run.place/',
      subdomain: 'metrics.rohan.run.place',
      category: 'Infrastructure',
      logo: '/portal/icons/metrics.svg',
      isAllowed: (u) => u.isAdmin
    },
    {
      id: 'status',
      name: 'System Status',
      url: 'https://status.rohan.run.place/',
      subdomain: 'status.rohan.run.place',
      category: 'Infrastructure',
      logo: '/portal/icons/status.svg',
      isAllowed: () => true
    },
    {
      id: 'internal',
      name: 'Internal Homelab Hub',
      url: 'https://internal.rohan.run.place/',
      subdomain: 'internal.rohan.run.place',
      category: 'Infrastructure',
      logo: '/portal/icons/internal.svg',
      isAllowed: (u) => u.isAdmin || u.groups.includes('internal') || u.groups.includes('apps-all')
    },
    {
      id: 'goto',
      name: 'In-House DNS & Gotos',
      url: 'https://goto.rohan.run.place/gotos',
      subdomain: 'goto.rohan.run.place',
      category: 'Infrastructure',
      logo: '/portal/icons/goto.svg',
      isAllowed: (u) => u.isAdmin || u.groups.includes('goto') || u.groups.includes('apps-all')
    },
    {
      id: 'koel',
      name: 'Koel Music',
      url: 'https://koel.rohan.run.place/',
      subdomain: 'koel.rohan.run.place',
      category: 'Media',
      logo: '/portal/icons/koel.svg',
      isAllowed: () => true
    },
    {
      id: 'paperclip',
      name: 'Paperclip AI Orchestrator',
      url: 'https://paperclip.rohan.run.place/',
      subdomain: 'paperclip.rohan.run.place',
      category: 'AI Tools',
      logo: '/portal/icons/paperclip.svg',
      isAllowed: (u) => u.isAdmin || u.groups.includes('paperclip') || u.groups.includes('ai-dev-core') || u.groups.includes('apps-all')
    },
    {
      id: 'openhands',
      name: 'OpenHands AI (Maintenance)',
      url: 'https://openhands.rohan.run.place/',
      subdomain: 'openhands.rohan.run.place',
      category: 'AI Tools',
      logo: '/portal/icons/openhands.png',
      isAllowed: (u) => u.isAdmin || u.groups.includes('ai-dev-core') || u.groups.includes('openhands')
    },
    {
      id: 'snappymail',
      name: 'SnappyMail',
      url: 'https://mail.rohan.run.place/',
      subdomain: 'mail.rohan.run.place',
      category: 'Mail',
      logo: '/portal/icons/snappymail.svg',
      isAllowed: () => true
    },
    {
      id: 'opencode',
      name: 'OpenCode IDE',
      url: 'https://opencode.rohan.run.place/',
      subdomain: 'opencode.rohan.run.place',
      category: 'Development',
      logo: '/portal/icons/opencode.png',
      isAllowed: (u) => u.isAdmin || u.groups.includes('ai-dev-core') || u.groups.includes('opencode')
    },
    {
      id: 'lldap',
      name: 'User Directory',
      url: 'https://user.rohan.run.place/',
      subdomain: 'user.rohan.run.place',
      category: 'Identity',
      logo: '/portal/icons/lldap.svg',
      isAllowed: () => true
    },
    {
      id: 'cockpit',
      name: 'Cockpit Console',
      url: 'https://cockpit.rohan.run.place/',
      subdomain: 'cockpit.rohan.run.place',
      category: 'Infrastructure',
      logo: '/portal/icons/cockpit.svg',
      isAllowed: (u) => u.isAdmin || u.groups.includes('cockpit')
    },
    {
      id: 'mailpit',
      name: 'Mailpit Testing',
      url: 'https://mailpit.rohan.run.place/',
      subdomain: 'mailpit.rohan.run.place',
      category: 'Mail',
      logo: '/portal/icons/mailpit.svg',
      isAllowed: (u) => u.isAdmin || u.groups.includes('mailpit')
    }
  ];

  let APPS = [...BASE_APPS];

  function normalizeUrl(u) {
    if (!u) return '';
    try {
      const parsed = new URL(u);
      return (parsed.hostname + parsed.pathname).replace(/\/+$/, '').toLowerCase();
    } catch (e) {
      return u.replace(/^https?:\/\//i, '').replace(/\/+$/, '').toLowerCase();
    }
  }

  async function loadDynamicApps() {
    try {
      const res = await fetch('/portal/api/apps', { credentials: 'same-origin' });
      if (res.ok) {
        const dynamicList = await res.json();
        if (Array.isArray(dynamicList) && dynamicList.length > 0) {
          const baseUrls = new Set(BASE_APPS.map(a => normalizeUrl(a.url)));
          const baseIds = new Set(BASE_APPS.map(a => a.id.toLowerCase()));
          const ignoredKeywords = new Set([
            'auth', 'go', 'goto', 'user', 'users', 'mail', 'webmail', 'snappymail', 'lldap',
            'browser', 'myapps', 'portainer', 'firewall', 'status', 'internal', 'koel', 'paperclip', 'openhands', 'opencode', 'cockpit', 'mailpit'
          ]);

          const dynamicNewApps = [];
          for (const g of dynamicList) {
            const kw = (g.keyword || '').toLowerCase().trim();
            if (!kw || ignoredKeywords.has(kw) || baseIds.has(kw)) {
              continue;
            }
            const targetUrl = g.target_url || `https://${kw}.rohan.run.place/`;
            const norm = normalizeUrl(targetUrl);
            if (baseUrls.has(norm)) {
              continue;
            }
            if (dynamicNewApps.some(a => normalizeUrl(a.url) === norm || a.id === kw)) {
              continue;
            }

            const sub = (targetUrl.includes('//')) ? targetUrl.split('/')[2].split(':')[0] : `${kw}.rohan.run.place`;
            dynamicNewApps.push({
              id: kw,
              name: g.title || kw.toUpperCase(),
              url: targetUrl,
              subdomain: sub,
              category: g.category || 'Infrastructure',
              description: g.description || '',
              logo: `/portal/icons/${kw}.svg`,
              isAllowed: (u) => {
                if (u.isAdmin || u.groups.includes('apps-all') || u.groups.includes(kw)) return true;
                return false;
              }
            });
          }

          APPS = [...BASE_APPS, ...dynamicNewApps];
          return;
        }
      }
    } catch (e) {
      console.warn("Could not load dynamic apps from /portal/api/apps:", e);
    }
    APPS = [...BASE_APPS];
  }

  async function checkUserSession() {
    try {
      const res = await fetch('/portal-user.json', { credentials: 'same-origin' });
      if (!res.ok) return null;
      const data = await res.json();
      if (!data.user) return null;
      const groupList = (data.groups || '').split(',').map((s) => s.trim().toLowerCase());
      const isAdmin = data.user === 'admin' || groupList.includes('admins') || groupList.includes('lldap_admin');
      return {
        username: data.user,
        name: data.name || data.user,
        email: data.email || `${data.user}@rohan.run.place`,
        groups: groupList,
        isAdmin: isAdmin
      };
    } catch (e) {
      return null;
    }
  }

  // -------------------------------------------------------------------------
  // 1. ENHANCE LOGIN PAGE (Step 1)
  // -------------------------------------------------------------------------
  function enhanceLoginPage() {
    const stage = document.getElementById('first-factor-stage');
    if (!stage) return;

    const cardContainer = stage.querySelector('.mx-auto.w-full') || stage.querySelector('.mx-auto');
    if (!cardContainer) return;

    // Prepend Left Blue Hero Panel with Unsplash Backdrop
    if (!document.getElementById('salesskip-hero-panel')) {
      const heroPanel = document.createElement('div');
      heroPanel.id = 'salesskip-hero-panel';
      heroPanel.className = 'salesskip-hero-panel';
      heroPanel.innerHTML = `
        <div class="salesskip-star-icon">
          <svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
            <g stroke="#ffffff" stroke-width="7" stroke-linecap="round">
              <line x1="32" y1="10" x2="32" y2="54"/>
              <line x1="10" y1="32" x2="54" y2="32"/>
              <line x1="16.4" y1="16.4" x2="47.6" y2="47.6"/>
              <line x1="47.6" y1="16.4" x2="16.4" y2="47.6"/>
            </g>
          </svg>
        </div>

        <div class="salesskip-hero-content">
          <h1 class="salesskip-hero-title">
            Hello<br/>${BRAND_NAME}! <span class="wave-emoji">👋</span>
          </h1>
        </div>

        <div class="salesskip-hero-footer">
          © 2026 ${BRAND_NAME}. All rights reserved.
        </div>
      `;
      cardContainer.insertBefore(heroPanel, cardContainer.firstChild);
    }

    // Insert Right Panel Header above form
    const form = stage.querySelector('#form-login') || stage.querySelector('form');
    if (form && !document.getElementById('salesskip-right-header')) {
      const rightHeader = document.createElement('div');
      rightHeader.id = 'salesskip-right-header';
      rightHeader.innerHTML = `
        <div class="salesskip-right-brand">${BRAND_NAME}</div>
        <div class="salesskip-welcome-wrap">
          <h2 class="salesskip-welcome-title">Welcome Back!</h2>
        </div>
      `;
      form.parentNode.insertBefore(rightHeader, form);
    }

    // Customize Primary Button Text to "Login Now"
    const signInBtn = stage.querySelector('#sign-in-button');
    if (signInBtn) {
      if (signInBtn.childNodes && signInBtn.childNodes.length > 0) {
        for (let i = 0; i < signInBtn.childNodes.length; i++) {
          if (signInBtn.childNodes[i].nodeType === Node.TEXT_NODE) {
            signInBtn.childNodes[i].nodeValue = 'Login Now';
            break;
          }
        }
      }
    }

    // Insert "Forget password? Click here"
    if (form && !document.getElementById('salesskip-footer-links')) {
      const footerLinks = document.createElement('div');
      footerLinks.id = 'salesskip-footer-links';
      footerLinks.innerHTML = `
        <div class="salesskip-forget-wrap">
          Forget password? <span class="salesskip-click-here" id="salesskip-forget-link">Click here</span>
        </div>
      `;
      form.parentNode.appendChild(footerLinks);

      const forgetLink = document.getElementById('salesskip-forget-link');
      if (forgetLink) {
        forgetLink.addEventListener('click', (e) => {
          e.preventDefault();
          window.location.href = '/reset-password/step1';
        });
      }
    }
  }

  // -------------------------------------------------------------------------
  // 2. ENHANCE FORGOT PASSWORD PAGE (Step 1: Enter Username)
  // -------------------------------------------------------------------------
  function enhanceResetPasswordStep1() {
    const stage = document.getElementById('reset-password-step1-stage');
    if (!stage) return;

    const cardContainer = stage.querySelector('.mx-auto.w-full') || stage.querySelector('.mx-auto');
    if (!cardContainer) return;

    if (!document.getElementById('reset-hero-panel')) {
      const heroPanel = document.createElement('div');
      heroPanel.id = 'reset-hero-panel';
      heroPanel.className = 'salesskip-hero-panel reset-hero';
      heroPanel.innerHTML = `
        <div class="salesskip-star-icon">
          <svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
            <g stroke="#ffffff" stroke-width="7" stroke-linecap="round">
              <line x1="32" y1="10" x2="32" y2="54"/>
              <line x1="10" y1="32" x2="54" y2="32"/>
              <line x1="16.4" y1="16.4" x2="47.6" y2="47.6"/>
              <line x1="47.6" y1="16.4" x2="16.4" y2="47.6"/>
            </g>
          </svg>
        </div>

        <div class="salesskip-hero-content">
          <h1 class="salesskip-hero-title">
            Reset<br/>Password 🔐
          </h1>
          <p class="salesskip-hero-desc">
            Forgot your password? No problem. Enter your username or email address and we'll help you securely verify your identity.
          </p>
        </div>

        <div class="salesskip-hero-footer">
          © 2026 ${BRAND_NAME}. All rights reserved.
        </div>
      `;
      cardContainer.insertBefore(heroPanel, cardContainer.firstChild);
    }

    const form = stage.querySelector('#form-reset-password-username') || stage.querySelector('form');
    if (form && !document.getElementById('reset-step1-header')) {
      const rightHeader = document.createElement('div');
      rightHeader.id = 'reset-step1-header';
      rightHeader.innerHTML = `
        <div class="salesskip-right-brand">${BRAND_NAME}</div>
        <div class="salesskip-welcome-wrap">
          <h2 class="salesskip-welcome-title">Forgot Password?</h2>
          <p class="salesskip-welcome-sub">
            Enter your account username below to receive a secure identity verification link.
          </p>
        </div>
      `;
      form.parentNode.insertBefore(rightHeader, form);
    }

    const resetBtn = stage.querySelector('#reset-button');
    if (resetBtn) {
      for (let i = 0; i < resetBtn.childNodes.length; i++) {
        if (resetBtn.childNodes[i].nodeType === Node.TEXT_NODE) {
          resetBtn.childNodes[i].nodeValue = 'Send Reset Link';
          break;
        }
      }
    }

    const cancelBtn = stage.querySelector('#cancel-button');
    if (cancelBtn) {
      cancelBtn.addEventListener('click', (e) => {
        e.preventDefault();
        window.location.href = '/';
      });
    }
  }

  // -------------------------------------------------------------------------
  // 3. ENHANCE FORGOT PASSWORD PAGE (Step 2: Enter New Password)
  // -------------------------------------------------------------------------
  function enhanceResetPasswordStep2() {
    const stage = document.getElementById('reset-password-step2-stage');
    if (!stage) return;

    const cardContainer = stage.querySelector('.mx-auto.w-full') || stage.querySelector('.mx-auto');
    if (!cardContainer) return;

    if (!document.getElementById('reset-step2-hero-panel')) {
      const heroPanel = document.createElement('div');
      heroPanel.id = 'reset-step2-hero-panel';
      heroPanel.className = 'salesskip-hero-panel reset-hero';
      heroPanel.innerHTML = `
        <div class="salesskip-star-icon">
          <svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
            <g stroke="#ffffff" stroke-width="7" stroke-linecap="round">
              <line x1="32" y1="10" x2="32" y2="54"/>
              <line x1="10" y1="32" x2="54" y2="32"/>
              <line x1="16.4" y1="16.4" x2="47.6" y2="47.6"/>
              <line x1="47.6" y1="16.4" x2="16.4" y2="47.6"/>
            </g>
          </svg>
        </div>

        <div class="salesskip-hero-content">
          <h1 class="salesskip-hero-title">
            Set New<br/>Password 🔑
          </h1>
          <p class="salesskip-hero-desc">
            Choose a strong, unique password for your ${BRAND_NAME} account to keep your services secure.
          </p>
        </div>

        <div class="salesskip-hero-footer">
          © 2026 ${BRAND_NAME}. All rights reserved.
        </div>
      `;
      cardContainer.insertBefore(heroPanel, cardContainer.firstChild);
    }

    const form = stage.querySelector('#form-reset-password') || stage.querySelector('form');
    if (form && !document.getElementById('reset-step2-header')) {
      const rightHeader = document.createElement('div');
      rightHeader.id = 'reset-step2-header';
      rightHeader.innerHTML = `
        <div class="salesskip-right-brand">${BRAND_NAME}</div>
        <div class="salesskip-welcome-wrap">
          <h2 class="salesskip-welcome-title">Set New Password</h2>
          <p class="salesskip-welcome-sub">
            Please enter and confirm your new password below.
          </p>
        </div>
      `;
      form.parentNode.insertBefore(rightHeader, form);
    }

    const resetBtn = stage.querySelector('#reset-button');
    if (resetBtn) {
      for (let i = 0; i < resetBtn.childNodes.length; i++) {
        if (resetBtn.childNodes[i].nodeType === Node.TEXT_NODE) {
          resetBtn.childNodes[i].nodeValue = 'Update Password';
          break;
        }
      }
    }

    const cancelBtn = stage.querySelector('#cancel-button');
    if (cancelBtn) {
      cancelBtn.addEventListener('click', (e) => {
        e.preventDefault();
        window.location.href = '/';
      });
    }
  }

  // -------------------------------------------------------------------------
  // -------------------------------------------------------------------------
  // DOM TEXT REWRITER: "2FA Authenticator App" & "Passkeys"
  // -------------------------------------------------------------------------
  const UI_REPLACEMENTS = [
    [/\\bTime-based One-Time Password\\b/gi, '2FA Authenticator App'],
    [/\\bOne-Time Passwords\\b/g, '2FA Authenticator Apps'],
    [/\\bone-time passwords\\b/g, '2FA authenticator apps'],
    [/\\bOne-Time Password\\b/g, '2FA Authenticator App'],
    [/\\bone-time password\\b/g, '2FA authenticator app'],
    [/\\bWebAuthn Credentials\\b/g, 'Passkeys'],
    [/\\bwebauthn credentials\\b/g, 'passkeys'],
    [/\\bWebAuthn Credential\\b/g, 'Passkey'],
    [/\\bwebauthn credential\\b/g, 'passkey'],
    [/\\bSecurity Key - WebAuthn\\b/gi, 'Passkeys'],
    [/\\bSecurity Key\\b/g, 'Passkey'],
    [/\\bsecurity key\\b/g, 'passkey'],
    [/\\bWebAuthn\\b/g, 'Passkeys'],
    [/\\bwebauthn\\b/g, 'passkeys'],
  ];

  function rewriteUIStrings(root = document.body) {
    if (!root) return;
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, null, false);
    let node;
    while ((node = walker.nextNode())) {
      const parent = node.parentElement;
      if (parent && (parent.tagName === 'SCRIPT' || parent.tagName === 'STYLE' || parent.tagName === 'NOSCRIPT')) {
        continue;
      }
      let text = node.nodeValue;
      if (!text || !text.trim()) continue;

      let changed = false;
      for (const [pattern, replacement] of UI_REPLACEMENTS) {
        if (pattern.test(text)) {
          text = text.replace(pattern, replacement);
          changed = true;
        }
      }
      if (changed) {
        node.nodeValue = text;
      }
    }

    const elements = root.querySelectorAll ? root.querySelectorAll('[aria-label], [title], [placeholder]') : [];
    elements.forEach((el) => {
      for (const attr of ['aria-label', 'title', 'placeholder']) {
        const val = el.getAttribute(attr);
        if (val) {
          let newVal = val;
          for (const [pattern, replacement] of UI_REPLACEMENTS) {
            if (pattern.test(newVal)) {
              newVal = newVal.replace(pattern, replacement);
            }
          }
          if (newVal !== val) {
            el.setAttribute(attr, newVal);
          }
        }
      }
    });
  }

  // 4. ENHANCE SETTINGS PAGE (/settings)
  // -------------------------------------------------------------------------
  function enhanceSettingsPage() {
    function runSettingsEnhancements() {
      // 1. Top nav Back button
      const nav = document.querySelector('nav.fixed.top-0');
      if (nav && !document.getElementById('btn-settings-portal-back')) {
        const wrap = nav.querySelector('.flex.items-center') || nav;
        const backBtn = document.createElement('a');
        backBtn.id = 'btn-settings-portal-back';
        backBtn.className = 'btn-portal-back';
        backBtn.href = '/';
        backBtn.innerHTML = `
          <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
            <polyline points="15 18 9 12 15 6"></polyline>
          </svg>
          Back to Portal
        `;
        wrap.appendChild(backBtn);
      }

      // 2. Account Security & Password (/settings/security)
      const changeBtn = document.getElementById('change-password-button');
      if (changeBtn) {
        const cardContent = changeBtn.closest('.p-2.md\\:p-6') || changeBtn.closest('.p-2') || changeBtn.parentElement;
        if (cardContent) {
          if (!document.getElementById('sec-card-header')) {
            const header = document.createElement('div');
            header.id = 'sec-card-header';
            header.className = 'sec-card-header';
            header.innerHTML = `
              <div class="sec-card-badge">
                <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#2563eb" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">
                  <path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"></path>
                  <polyline points="9 12 11 14 15 10"></polyline>
                </svg>
                <span>Account Security</span>
              </div>
              <h3 class="sec-card-title">Identity & Password</h3>
              <p class="sec-card-subtitle">Manage your verified profile identity and central authentication password.</p>
            `;
            cardContent.insertBefore(header, cardContent.firstChild);
          }

          const rows = cardContent.querySelectorAll('div.border.rounded');
          rows.forEach((row) => {
            if (row.dataset.enhanced === 'true') return;
            const text = row.innerText || '';
            if (text.includes('Name:')) {
              const val = text.replace(/Name:\s*/i, '').trim();
              row.dataset.enhanced = 'true';
              row.className += ' sec-field-row';
              row.innerHTML = `
                <div class="sec-field-label">
                  <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#2563eb" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                    <path d="M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2"></path>
                    <circle cx="12" cy="7" r="4"></circle>
                  </svg>
                  <span>Full Name</span>
                </div>
                <div class="sec-field-val">${val || '—'}</div>
              `;
            } else if (text.includes('Email:')) {
              const val = text.replace(/Email:\s*/i, '').trim();
              row.dataset.enhanced = 'true';
              row.className += ' sec-field-row';
              row.innerHTML = `
                <div class="sec-field-label">
                  <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#2563eb" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                    <rect width="20" height="16" x="2" y="4" rx="2"></rect>
                    <path d="m22 7-8.97 5.7a1.94 1.94 0 0 1-2.06 0L2 7"></path>
                  </svg>
                  <span>Email Address</span>
                </div>
                <div class="sec-field-val">${val || '—'}</div>
              `;
            } else if (text.includes('Password:')) {
              row.dataset.enhanced = 'true';
              row.className += ' sec-field-row';
              row.innerHTML = `
                <div class="sec-field-label">
                  <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#2563eb" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                    <rect width="18" height="11" x="3" y="11" rx="2" ry="2"></rect>
                    <path d="M7 11V7a5 5 0 0 1 10 0v4"></path>
                  </svg>
                  <span>Password</span>
                </div>
                <div class="sec-field-val sec-dots">••••••••</div>
              `;
            }
          });
        }
      }
    }

    runSettingsEnhancements();
    rewriteUIStrings(document.body);
    const observer = new MutationObserver(() => {
      runSettingsEnhancements();
      rewriteUIStrings(document.body);
    });

    observer.observe(document.body, { childList: true, subtree: true });
  }

  // -------------------------------------------------------------------------
  // 5. APPLICATION LAUNCHER (AUTHENTICATED)
  // -------------------------------------------------------------------------
  async function renderPortal(user) {
    if (window.location.pathname.startsWith('/settings')) {
      enhanceSettingsPage();
      return;
    }

    await loadDynamicApps();
    const root = document.getElementById('root');
    if (root) {
      root.style.display = 'none';
    }

    let existing = document.getElementById('rohan-homelab-portal');
    if (existing) {
      existing.remove();
    }

    const seenUrls = new Set();
    const seenNames = new Set();
    const allowedApps = APPS.filter((app) => {
      if (!app.isAllowed(user)) return false;
      const normUrl = normalizeUrl(app.url);
      const normName = (app.name || '').toLowerCase().trim();
      const canonicalHost = normUrl.replace(/^users\.rohan\.run\.place/, 'user.rohan.run.place')
                                   .replace(/^webmail\.rohan\.run\.place/, 'mail.rohan.run.place');
      if (seenUrls.has(canonicalHost) || seenNames.has(normName)) {
        return false;
      }
      seenUrls.add(canonicalHost);
      seenNames.add(normName);
      return true;
    });

    const portal = document.createElement('div');
    portal.id = 'rohan-homelab-portal';

    const avatarLetter = (user.name || user.username || 'U')[0].toUpperCase();
    const roleBadgeClass = user.isAdmin ? 'role-admin' : 'role-user';
    const roleTitle = user.isAdmin ? 'Administrator' : 'Standard User';

    portal.innerHTML = `
      <nav class="portal-navbar">
        <div class="portal-brand">
          <div class="portal-brand-logo">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
              <path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/>
            </svg>
          </div>
          <div class="portal-brand-text">
            <h1>${BRAND_NAME} Portal</h1>
            <p><span class="status-dot-pulse"></span> SSO Active</p>
          </div>
        </div>

        <div class="portal-user-section">
          <div class="user-badge-card" title="${escapeHtml(user.email)}">
            <div class="user-avatar-bubble ${roleBadgeClass}">${avatarLetter}</div>
            <div class="user-info-text">
              <span class="user-display-name">${escapeHtml(user.name)}</span>
              <span class="user-role-label">${escapeHtml(roleTitle)}</span>
            </div>
          </div>
          <a class="btn-settings" href="/settings" title="2FA & Account Settings">
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
              <circle cx="12" cy="12" r="3"/>
              <path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 0 1 0 2.83 2 2 0 0 1-2.83 0l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 0 1-2 2 2 2 0 0 1-2-2v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 0 1-2.83 0 2 2 0 0 1 0-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 0 1-2-2 2 2 0 0 1 2-2h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 0 1 0-2.83 2 2 0 0 1 2.83 0l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 0 1 2-2 2 2 0 0 1 2 2v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 0 1 2.83 0 2 2 0 0 1 0 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9a1.65 1.65 0 0 0 1.51 1H21a2 2 0 0 1 2 2 2 2 0 0 1-2 2h-.09a1.65 1.65 0 0 0-1.51 1z"/>
            </svg>
            2FA / Settings
          </a>
          <button class="btn-signout" id="portal-logout-btn" title="Sign out of SSO">
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
              <path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/>
              <polyline points="16 17 21 12 16 7"/>
              <line x1="21" y1="12" x2="9" y2="12"/>
            </svg>
            Sign Out
          </button>
        </div>
      </nav>

      <main class="portal-content">
        <div class="portal-controls">
          <div class="portal-search-box">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
              <circle cx="11" cy="11" r="8"/><line x1="21" y1="21" x2="16.65" y2="16.65"/>
            </svg>
            <input type="text" id="portal-search-input" class="portal-search-input" placeholder="Search applications..." autocomplete="off" />
          </div>
          <div class="category-filter-group" id="portal-category-filters">
            <button class="category-filter-btn active" data-cat="all">All (${allowedApps.length})</button>
            <button class="category-filter-btn" data-cat="Infrastructure">Infrastructure</button>
            <button class="category-filter-btn" data-cat="Development">Development</button>
            <button class="category-filter-btn" data-cat="AI Tools">AI Tools</button>
            <button class="category-filter-btn" data-cat="Mail">Mail</button>
            <button class="category-filter-btn" data-cat="Media">Media</button>
            <button class="category-filter-btn" data-cat="Identity">Identity</button>
          </div>
        </div>

        <div class="portal-app-grid" id="portal-app-grid">
          ${allowedApps.map((app) => renderCardHtml(app)).join('')}
        </div>
      </main>
    `;

    document.body.appendChild(portal);
    wireWorkspaceCard();

    // Logout action
    document.getElementById('portal-logout-btn').addEventListener('click', async () => {
      try {
        await fetch('/api/logout', { method: 'POST', credentials: 'same-origin' });
      } catch (e) {}
      window.location.reload();
    });

    // Search and filter handling
    const searchInput = document.getElementById('portal-search-input');
    const filterButtons = document.querySelectorAll('.category-filter-btn');
    let activeCategory = 'all';

    function applyFilters() {
      const query = (searchInput.value || '').toLowerCase().trim();
      const cards = document.querySelectorAll('.app-card');
      let visibleCount = 0;

      cards.forEach((card) => {
        const text = (card.dataset.searchText || '').toLowerCase();
        const category = card.dataset.category;
        const matchesQuery = !query || text.includes(query);
        const matchesCategory = activeCategory === 'all' || category === activeCategory;

        if (matchesQuery && matchesCategory) {
          card.style.display = 'flex';
          visibleCount++;
        } else {
          card.style.display = 'none';
        }
      });

      let emptyEl = document.getElementById('portal-empty-message');
      if (visibleCount === 0) {
        if (!emptyEl) {
          emptyEl = document.createElement('div');
          emptyEl.id = 'portal-empty-message';
          emptyEl.className = 'portal-empty-search';
          emptyEl.innerHTML = `<h3>No applications found</h3><p>Try searching for a different keyword or select "All".</p>`;
          document.getElementById('portal-app-grid').appendChild(emptyEl);
        }
      } else if (emptyEl) {
        emptyEl.remove();
      }
    }

    searchInput.addEventListener('input', applyFilters);

    filterButtons.forEach((btn) => {
      btn.addEventListener('click', () => {
        filterButtons.forEach((b) => b.classList.remove('active'));
        btn.classList.add('active');
        activeCategory = btn.dataset.cat;
        applyFilters();
      });
    });
  }

  function renderCardHtml(app) {
    const searchText = `${app.name} ${app.category} ${app.subdomain}`;
    const body = `
        <div class="app-icon-wrapper">
          <img class="app-real-logo" src="${escapeHtml(app.logo)}" alt="${escapeHtml(app.name)} logo" loading="lazy" onerror="this.onerror=null;this.src='/portal/icons/lldap.svg';" />
        </div>
        <div class="app-meta">
          <h2 class="app-name">${escapeHtml(app.name)}</h2>
        </div>`;

    if (app.id !== 'myapps') {
      return `
      <a class="app-card" href="${escapeHtml(app.url)}" target="_blank" rel="noopener noreferrer" data-category="${escapeHtml(app.category)}" data-search-text="${escapeHtml(searchText)}" title="Open ${escapeHtml(app.name)}">
        ${body}
      </a>
    `;
    }

    return `
      <div class="app-card app-card-workspace" data-category="${escapeHtml(app.category)}" data-search-text="${escapeHtml(searchText)}">
        <a class="app-card-main" href="${escapeHtml(app.url)}" target="_blank" rel="noopener noreferrer" title="Open ${escapeHtml(app.name)}">
          ${body}
        </a>
        <div class="ws-bar">
          <span class="ws-state" data-ws-state="unknown">checking&hellip;</span>
          <div class="ws-actions">
            <button type="button" class="ws-btn" data-ws-action="pause" title="Pause the workspace (freezes it, keeps memory)">Pause</button>
            <button type="button" class="ws-btn" data-ws-action="stop" title="Stop the workspace (frees memory, keeps your files)">Stop</button>
            <button type="button" class="ws-btn ws-btn-primary" data-ws-action="restart" title="Restart the workspace (fresh desktop and Firefox)">Restart</button>
          </div>
        </div>
      </div>
    `;
  }

  // -------------------------------------------------------------------------
  // MyApps workspace controls (pause / stop / restart)
  // -------------------------------------------------------------------------
  let wsState = 'unknown';
  let wsBusy = false;

  function wsApi(path, method) {
    return fetch('/portal/api/workspace' + path, {
      method: method || 'GET',
      credentials: 'same-origin',
      headers: { Accept: 'application/json' }
    }).then(async (res) => {
      let data = null;
      try { data = await res.json(); } catch (e) {}
      if (!res.ok) {
        throw new Error((data && (data.detail || data.error)) || ('HTTP ' + res.status));
      }
      return data || {};
    });
  }

  function applyWorkspaceState(state) {
    wsState = state || 'unknown';
    const label = document.querySelector('[data-ws-state]');
    const pause = document.querySelector('.ws-btn[data-ws-action="pause"], .ws-btn[data-ws-action="resume"]');
    const stop = document.querySelector('.ws-btn[data-ws-action="stop"], .ws-btn[data-ws-action="start"]');
    const restart = document.querySelector('.ws-btn[data-ws-action="restart"]');
    const names = {
      running: ['Running', 'ok'],
      paused: ['Paused', 'warn'],
      exited: ['Stopped', 'off'],
      created: ['Stopped', 'off'],
      absent: ['Not started', 'off'],
      dead: ['Error', 'bad'],
      unknown: ['Unavailable', 'off']
    };
    const info = names[wsState] || [wsState, 'off'];
    if (label) {
      label.textContent = info[0];
      label.dataset.wsState = info[1];
    }
    if (pause) {
      const paused = wsState === 'paused';
      pause.textContent = paused ? 'Resume' : 'Pause';
      pause.dataset.wsAction = paused ? 'resume' : 'pause';
      pause.disabled = wsBusy || !(wsState === 'running' || wsState === 'paused');
    }
    if (stop) {
      const stopped = wsState !== 'running' && wsState !== 'paused';
      stop.textContent = stopped ? 'Start' : 'Stop';
      stop.dataset.wsAction = stopped ? 'start' : 'stop';
      stop.disabled = wsBusy;
    }
    if (restart) restart.disabled = wsBusy;
  }

  async function refreshWorkspaceState() {
    if (wsBusy) return;
    try {
      const data = await wsApi('');
      applyWorkspaceState(data.state);
    } catch (e) {
      applyWorkspaceState('unknown');
    }
  }

  async function runWorkspaceAction(action) {
    if (wsBusy) return;
    wsBusy = true;
    const label = document.querySelector('[data-ws-state]');
    if (label) { label.textContent = action + '\u2026'; label.dataset.wsState = 'busy'; }
    document.querySelectorAll('.ws-btn').forEach((b) => { b.disabled = true; });
    try {
      const data = await wsApi('/' + action, 'POST');
      wsState = data.state || 'running';
    } catch (e) {
      wsState = 'unknown';
      if (label) { label.textContent = 'Failed'; label.dataset.wsState = 'bad'; }
    } finally {
      wsBusy = false;
      applyWorkspaceState(wsState);
      if (wsState === 'unknown') setTimeout(refreshWorkspaceState, 3000);
    }
  }

  function wireWorkspaceCard() {
    const card = document.querySelector('.app-card-workspace');
    if (!card) return;
    card.addEventListener('click', (e) => {
      const btn = e.target.closest('.ws-btn');
      if (!btn) return;
      e.preventDefault();
      e.stopPropagation();
      runWorkspaceAction(btn.dataset.wsAction);
    });
    refreshWorkspaceState();
    setInterval(() => {
      if (!document.hidden) refreshWorkspaceState();
    }, 15000);
    document.addEventListener('visibilitychange', () => {
      if (!document.hidden) refreshWorkspaceState();
    });
  }

  function escapeHtml(str) {
    if (!str) return '';
    return String(str)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  // -------------------------------------------------------------------------
  // 6. LIFECYCLE & MUTATION OBSERVER
  // -------------------------------------------------------------------------
  function dispatchEnhancement() {
    rewriteUIStrings(document.body);
    if (document.getElementById('first-factor-stage')) {
      enhanceLoginPage();
    } else if (document.getElementById('reset-password-step1-stage')) {
      enhanceResetPasswordStep1();
    } else if (document.getElementById('reset-password-step2-stage')) {
      enhanceResetPasswordStep2();
    }
  }

  async function start() {
    if (window.location.pathname.startsWith('/settings')) {
      enhanceSettingsPage();
      return;
    }

    const user = await checkUserSession();
    if (user) {
      await renderPortal(user);
    } else {
      dispatchEnhancement();
      rewriteUIStrings(document.body);

      let isCheckingSession = false;
      const observer = new MutationObserver(async () => {
        dispatchEnhancement();

        const root = document.getElementById('root');
        if (root && root.querySelector('#authenticated-stage') && !isCheckingSession) {
          isCheckingSession = true;
          const u = await checkUserSession();
          isCheckingSession = false;
          if (u) {
            observer.disconnect();
            await renderPortal(u);
          }
        }
      });

      const root = document.getElementById('root') || document.body;
      if (root) {
        observer.observe(root, { childList: true, subtree: true });
      }
    }
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', start);
  } else {
    start();
  }
})();
