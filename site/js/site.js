/* opi static site — navigation, reveal, pet-form dialog. No framework. */
(() => {
  'use strict';

  const opiAtlas = [205, 209, 209, 213, 214, 159, 138, 138, 192, 215, 204, 206, 139, 221, 220, 223];
  const doc = document.documentElement;
  const scriptBase = document.currentScript?.src || location.href;
  const isZh = doc.lang.toLowerCase().startsWith('zh');
  doc.classList.add('js');

  const $ = (sel, root = document) => root.querySelector(sel);
  const $$ = (sel, root = document) => [...root.querySelectorAll(sel)];
  const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  // Synchronous WebP probe; older browsers fall back to the original GIFs.
  const webpSupported = (() => {
    try {
      const probe = document.createElement('canvas');
      probe.width = 1;
      probe.height = 1;
      return probe.toDataURL('image/webp').startsWith('data:image/webp');
    } catch (_) {
      return false;
    }
  })();
  window.__opiWebp = webpSupported;
  if (!webpSupported) {
    $$('img[src$=".webp"]').forEach((img) => { img.src = img.src.replace(/\.webp$/, '.gif'); });
    $$('[data-anim$=".webp"]').forEach((el) => { el.dataset.anim = el.dataset.anim.replace(/\.webp$/, '.gif'); });
  }

  const year = $('#year');
  if (year) {
    const currentYear = new Date().getFullYear();
    year.textContent = currentYear > 2026 ? `2026-${currentYear}` : '2026';
  }

  const header = $('.site-header');
  const progress = $('.scroll-progress span');
  const toTop = $('.back-to-top');
  const menuToggle = $('#menu-toggle');
  const siteNav = $('#site-nav');
  const sections = $$('main section[id]');
  const navLinks = $$('.site-nav a[href^="#"]');
  const dots = $$('.section-dots a');
  let offsets = [];
  let activeId = '';
  let pageMax = 1;
  let viewportH = window.innerHeight;

  const measure = () => {
    offsets = sections.map((section) => ({
      id: section.id,
      top: section.offsetTop,
      height: section.offsetHeight,
    }));
    viewportH = window.innerHeight;
    pageMax = Math.max(1, doc.scrollHeight - viewportH);
  };

  const setActive = (id) => {
    if (!id || id === activeId) return;
    activeId = id;
    navLinks.forEach((link) => {
      if (link.hash === `#${id}`) link.setAttribute('aria-current', 'location');
      else link.removeAttribute('aria-current');
    });
    dots.forEach((dot) => {
      if (dot.dataset.for === id) dot.setAttribute('aria-current', 'true');
      else dot.removeAttribute('aria-current');
    });
  };

  let scheduled = false;
  const update = () => {
    scheduled = false;
    const y = window.scrollY;
    if (progress) progress.style.transform = `scaleX(${Math.min(1, y / pageMax)})`;
    if (header) header.classList.toggle('is-scrolled', y > 12);
    if (toTop) toTop.classList.toggle('is-visible', y > viewportH * 0.8);

    if (!offsets.length) measure();
    const probe = y + viewportH * 0.38;
    let current = offsets[0] && offsets[0].id;
    for (const item of offsets) {
      if (item.top <= probe) current = item.id;
    }
    setActive(current);
  };

  const requestUpdate = () => {
    if (scheduled) return;
    scheduled = true;
    window.requestAnimationFrame(update);
  };

  // Mobile menu: same nav in the header, shown below 960px.
  if (menuToggle && siteNav) {
    const setMenu = (open) => {
      siteNav.classList.toggle('is-open', open);
      menuToggle.setAttribute('aria-expanded', String(open));
      menuToggle.setAttribute('aria-label', menuToggle.dataset[open ? 'labelClose' : 'labelOpen'] || (open ? '关闭菜单' : '打开菜单'));
    };
    menuToggle.addEventListener('click', () => {
      setMenu(!siteNav.classList.contains('is-open'));
    });
    siteNav.addEventListener('click', (event) => {
      if (event.target.closest('a')) setMenu(false);
    });
    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape' && siteNav.classList.contains('is-open')) {
        setMenu(false);
        menuToggle.focus();
      }
    });
    window.matchMedia('(min-width: 961px)').addEventListener('change', (event) => {
      if (event.matches) setMenu(false);
    });
  }

  toTop?.addEventListener('click', () => {
    window.scrollTo({ top: 0, behavior: reduceMotion ? 'auto' : 'smooth' });
  });

  window.addEventListener('scroll', requestUpdate, { passive: true });
  window.addEventListener('resize', () => { measure(); requestUpdate(); }, { passive: true });
  window.addEventListener('load', () => { measure(); requestUpdate(); }, { once: true });
  measure();
  update();

  // Reveal on entry — one observer for all sections and cards.
  const revealTargets = $$('.reveal');
  if ('IntersectionObserver' in window && !reduceMotion) {
    const revealObserver = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (!entry.isIntersecting) return;
        entry.target.classList.add('is-visible');
        revealObserver.unobserve(entry.target);
      });
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.08 });
    revealTargets.forEach((el) => revealObserver.observe(el));
  } else {
    revealTargets.forEach((el) => el.classList.add('is-visible'));
  }

  // Reduced motion: use the static PNG in place of the GIF.
  if (reduceMotion) {
    $$('img[data-still]').forEach((img) => { img.src = img.dataset.still; });
  }

  // Keep the twelve form cards on static PNGs until their section is near; then play the WebP animation.
  const formCards = $$('.form-card');
  const setFormAnimation = (on) => {
    formCards.forEach((card) => {
      const img = card.querySelector('img');
      if (!img) return;
      const src = on ? card.dataset.anim : img.dataset.still;
      if (src && img.getAttribute('src') !== src) img.src = src;
    });
  };
  if (!reduceMotion) {
    setFormAnimation(false);
    const formsSection = $('#forms');
    if (formsSection && 'IntersectionObserver' in window) {
      const formObserver = new IntersectionObserver((entries) => {
        setFormAnimation(entries.some((entry) => entry.isIntersecting));
      }, { rootMargin: '300px 0px' });
      formObserver.observe(formsSection);
    } else {
      setFormAnimation(true);
    }
  }

  // Donation QR: enlarge in place instead of opening a new tab.
  const qrDialog = $('#qr-dialog');
  const qrImage = $('#qr-image');
  const qrTitle = $('#qr-title');
  let qrPreviousFocus = null;
  const closeQr = () => {
    if (!qrDialog || !qrDialog.hasAttribute('open')) return;
    if (typeof qrDialog.close === 'function') qrDialog.close();
    else qrDialog.removeAttribute('open');
    document.body.classList.remove('form-modal-open');
    qrPreviousFocus?.focus?.({ preventScroll: true });
  };
  if (qrDialog) {
    $$('.qr-open').forEach((button) => {
      button.addEventListener('click', () => {
        const src = button.dataset.qrSrc;
        if (!src || !qrImage) return;
        qrPreviousFocus = button;
        qrImage.src = src;
        const qrFallback = isZh ? '收款二维码' : 'Donation QR code';
        qrImage.alt = button.dataset.qrLabel || qrFallback;
        if (qrTitle) qrTitle.textContent = button.dataset.qrLabel || qrFallback;
        if (typeof qrDialog.showModal === 'function') qrDialog.showModal();
        else qrDialog.setAttribute('open', '');
        document.body.classList.add('form-modal-open');
        $('.qr-close', qrDialog)?.focus?.({ preventScroll: true });
      });
    });
    $('.qr-close', qrDialog)?.addEventListener('click', closeQr);
    qrDialog.addEventListener('click', (event) => {
      if (event.target === qrDialog) closeQr();
    });
    qrDialog.addEventListener('cancel', (event) => {
      event.preventDefault();
      closeQr();
    });
  }

  // Pet-form dialog. A non-modal dialog plus our own backdrop keeps opening well under 50 ms.
  const dialog = $('#form-dialog');
  const dialogBackdrop = $('#form-backdrop');
  const dialogImage = $('#dialog-image');
  const dialogName = $('#dialog-name');
  const dialogNote = $('#dialog-note');
  let dialogPreviousFocus = null;
  const closeDialog = () => {
    if (!dialog || !dialog.hasAttribute('open')) return;
    if (typeof dialog.close === 'function') dialog.close();
    else dialog.removeAttribute('open');
    if (dialogBackdrop) dialogBackdrop.hidden = true;
    document.body.classList.remove('form-modal-open');
    dialog.removeAttribute('aria-modal');
    dialogPreviousFocus?.focus?.({ preventScroll: true });
  };

  const openDialog = (card) => {
    if (dialog.hasAttribute('open')) return;
    const shown = card.querySelector('img');
    // Use the already-decoded card frame when possible: swapping in the
    // animation URL here forces a fresh decode and pushed the open past 50 ms.
    const loaded = shown?.currentSrc || shown?.getAttribute('src') || '';
    const anim = card.dataset.anim;
    const still = shown?.dataset.still;
    const next = loaded || (reduceMotion && still ? still : (anim || still || ''));
    if (dialogImage && next && dialogImage.getAttribute('src') !== next) dialogImage.src = next;
    if (dialogName) dialogName.textContent = card.dataset.name || '';
    if (dialogNote) dialogNote.textContent = card.dataset.note || '';
    dialogPreviousFocus = card;
    if (dialogBackdrop) dialogBackdrop.hidden = false;
    document.body.classList.add('form-modal-open');
    dialog.setAttribute('aria-modal', 'true');
    if (typeof dialog.show === 'function') dialog.show();
    else dialog.setAttribute('open', '');
    $('.dialog-close', dialog)?.focus?.({ preventScroll: true });
  };

  if (dialog) {
    $$('.form-card').forEach((card) => {
      card.addEventListener('click', () => openDialog(card));
    });
    $('.dialog-close', dialog)?.addEventListener('click', closeDialog);
    dialogBackdrop?.addEventListener('click', closeDialog);
    dialog.addEventListener('click', (event) => {
      if (event.target === dialog) closeDialog();
    });
    dialog.addEventListener('keydown', (event) => {
      if (event.key === 'Escape') {
        event.preventDefault();
        closeDialog();
        return;
      }
      if (event.key !== 'Tab') return;
      const focusable = $$('button, [href], input, select, textarea, [tabindex]:not([tabindex="-1"])', dialog)
        .filter((el) => !el.disabled && el.offsetParent !== null);
      if (!focusable.length) return;
      const first = focusable[0];
      const last = focusable[focusable.length - 1];
      if (event.shiftKey && document.activeElement === first) {
        event.preventDefault();
        last.focus();
      } else if (!event.shiftKey && document.activeElement === last) {
        event.preventDefault();
        first.focus();
      }
    });
  }

  // History scroller defaults to the LATEST release (top). Only materialise the
  // offscreen history when the board is near; never jump to the oldest entry.
  const releaseScroll = $('.release-scroll');
  if (releaseScroll) {
    const showLatest = () => {
      releaseScroll.style.contentVisibility = 'visible';
      window.requestAnimationFrame(() => { releaseScroll.scrollTop = 0; });
    };
    const releasesSection = $('#releases');
    if (location.hash === '#releases') {
      showLatest();
    } else if (releasesSection && 'IntersectionObserver' in window) {
      const releaseObserver = new IntersectionObserver((entries) => {
        if (!entries.some((entry) => entry.isIntersecting)) return;
        releaseObserver.disconnect();
        showLatest();
      }, { rootMargin: '500px 0px' });
      releaseObserver.observe(releasesSection);
    } else {
      showLatest();
    }
  }

  // Keep the active dot honest when arriving with a hash (e.g. /#download).
  if (location.hash) {
    let target = null;
    try { target = document.querySelector(location.hash); } catch (_) { target = null; }
    if (target && target.id) setActive(target.id);
  }

  // Collapse long history sections to the latest three entries.
  const moreLabels = isZh ? ['显示全部', '收起'] : ['Show all', 'Show less'];
  const setupCollapse = (root, selector, extras) => {
    if (!root) return;
    const items = $$(selector, root);
    if (items.length <= 3) return;
    root.classList.add('is-collapsed');
    extras.forEach((el) => { el.hidden = true; });
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'btn btn-ghost show-more';
    btn.setAttribute('aria-expanded', 'false');
    btn.textContent = moreLabels[0];
    btn.addEventListener('click', () => {
      const open = !root.classList.toggle('is-collapsed');
      extras.forEach((el) => { el.hidden = !open; });
      btn.textContent = moreLabels[open ? 1 : 0];
      btn.setAttribute('aria-expanded', String(open));
    });
    root.insertAdjacentElement('afterend', btn);
  };
  setupCollapse($('.timeline'), '.timeline-item', []);
  setupCollapse($('.release-latest'), 'a', [$('.release-scroll')].filter(Boolean));

  // Mark the primary download for the system in use; purely additive, no layout shift.
  const detectOS = () => {
    const ua = navigator.userAgent || '';
    const platform = String(navigator.userAgentData?.platform || navigator.platform || '').toLowerCase();
    if (/openharmony|harmonyos/i.test(ua)) return 'harmony';
    if (/android/i.test(ua)) return 'android';
    if (/iphone|ipad|ipod/i.test(ua)) return 'ios';
    if (/win/i.test(platform)) return 'windows';
    // iPadOS 13+ 默认桌面 UA 是 Macintosh：带触摸点按 iOS 处理。
    if (/mac/i.test(platform)) return navigator.maxTouchPoints > 1 ? 'ios' : 'macos';
    if (/linux/i.test(platform)) return 'linux';
    return '';
  };
  const currentOS = detectOS();
  const currentCard = currentOS && (
    document.querySelector(`.download-card[data-os="${currentOS}"]`) ||
    document.querySelector(`.os-cta[data-os="${currentOS}"]`)?.closest('.download-card')
  );
  if (currentCard) {
    currentCard.classList.add('is-current-os');
    const badge = document.createElement('span');
    badge.className = 'os-current';
    badge.textContent = isZh ? '当前系统' : 'Current OS';
    currentCard.append(badge);
  }
  if (currentOS) $$('.os-cta').forEach((el) => {
    if (el.dataset.os === currentOS) el.classList.add('is-os-match');
  });

  // Big top download button + in-app browser hint. Mobile browsers / WeChat-WebView often block APK links.
  const inAppBrowser = () => {
    const ua = navigator.userAgent || '';
    if (/MicroMessenger/i.test(ua)) return isZh ? '微信' : 'WeChat';
    if (/\bQQ\//i.test(ua)) return 'QQ';
    if (/Weibo/i.test(ua)) return isZh ? '微博' : 'Weibo';
    if (/DingTalk/i.test(ua)) return isZh ? '钉钉' : 'DingTalk';
    if (/AlipayClient/i.test(ua)) return isZh ? '支付宝' : 'Alipay';
    if (/aweme|BytedanceWebview|Douyin/i.test(ua)) return isZh ? '抖音' : 'Douyin';
    if (/baiduboxapp/i.test(ua)) return isZh ? '百度 App' : 'Baidu app';
    return '';
  };
  const downloadShell = $('#download .shell');
  const downloadHead = downloadShell?.querySelector('.section-head');
  if (downloadShell && downloadHead) {
    let anchor = downloadHead;
    const inApp = inAppBrowser();
    if (inApp) {
      const note = document.createElement('div');
      note.className = 'download-inapp';
      note.setAttribute('role', 'note');
      const title = document.createElement('strong');
      title.textContent = isZh
        ? `当前在${inApp}内置浏览器中打开，可能拦截安装包下载`
        : `You are in the ${inApp} in-app browser, which may block downloads`;
      const text = document.createElement('p');
      text.textContent = isZh
        ? '请点右上角「…」选择「在浏览器打开」，或复制本页链接到系统浏览器；下方也有百度网盘镜像。'
        : 'Tap “…” at the top right and choose “Open in browser”, or copy this page link to your system browser; a Baidu Netdisk mirror is below too.';
      const copy = document.createElement('button');
      copy.type = 'button';
      copy.className = 'btn btn-ghost';
      copy.textContent = isZh ? '复制本页链接' : 'Copy page link';
      copy.addEventListener('click', async () => {
        try {
          await navigator.clipboard.writeText(location.href);
          copy.textContent = isZh ? '已复制，去浏览器粘贴打开' : 'Copied — paste it in your browser';
        } catch (_) {
          window.prompt(isZh ? '复制本页链接' : 'Copy page link', location.href);
        }
      });
      note.append(title, text, copy);
      anchor.insertAdjacentElement('afterend', note);
      anchor = note;
    }
    const normalCta = currentOS && $(`.download-grid .download-card .os-cta[data-os="${currentOS}"]`);
    const platformCard = currentOS && $(`a.download-card[data-os="${currentOS}"]`);
    if (currentOS && (normalCta || platformCard)) {
      const quick = normalCta ? normalCta.cloneNode(true) : document.createElement('a');
      if (normalCta) {
        quick.insertBefore(document.createTextNode(isZh ? '下载 ' : 'Download '), quick.firstChild);
      } else {
        quick.href = platformCard.getAttribute('href');
        quick.setAttribute('download', '');
        const name = platformCard.querySelector('.os-name')?.textContent.trim() || currentOS;
        const size = platformCard.querySelector('.pkg-size')?.cloneNode(true);
        quick.append(`${isZh ? '下载' : 'Download'} ${name} `);
        if (size) quick.append(size);
      }
      quick.className = 'btn btn-primary download-quick-btn';
      const panel = document.createElement('div');
      panel.className = 'download-quick';
      const copy = document.createElement('div');
      copy.className = 'download-quick-copy';
      const title = document.createElement('strong');
      title.textContent = isZh ? '下载小欧 · 当前系统' : 'Download Opi · this device';
      const hint = document.createElement('span');
      hint.textContent = isZh
        ? '已匹配当前设备；浏览器提示「不安全 / 可能有害」时选择「仍要下载 / 允许」。'
        : 'Matched to this device; if the browser warns about the file, choose “Download anyway” or “Keep”.';
      copy.append(title, hint);
      panel.append(copy, quick);
      anchor.insertAdjacentElement('afterend', panel);
    }
  }

  // three.js is decorative; load it after first paint, and never with reduced motion or Save-Data.
  const hasHardwareWebGL = () => {
    try {
      const probe = document.createElement('canvas');
      const gl = probe.getContext('webgl2') || probe.getContext('webgl');
      if (!gl) return false;
      const info = gl.getExtension('WEBGL_debug_renderer_info');
      const name = info ? String(gl.getParameter(info.UNMASKED_RENDERER_WEBGL)) : '';
      gl.getExtension('WEBGL_lose_context')?.loseContext();
      return !/swiftshader|llvmpipe|software/i.test(name);
    } catch (_) {
      return false;
    }
  };
  const canUse3d = () => !reduceMotion && !navigator.connection?.saveData
    && !window.matchMedia('(max-width: 720px)').matches
    && (navigator.hardwareConcurrency || 8) >= 4
    && (navigator.deviceMemory || 8) > 2
    && hasHardwareWebGL();
  const startPet3d = () => {
    // Phones get the lightweight CSS pet; 3D stays on larger screens and always yields to interaction.
    const hero = $('#hero');
    if (!hero || !canUse3d()) return;
    const rect = hero.getBoundingClientRect();
    if (rect.bottom <= 0 || rect.top >= viewportH) return;
    import(new URL('pet3d.js', scriptBase).href).catch(() => { /* static pet stays */ });
  };
  if ('requestIdleCallback' in window) window.requestIdleCallback(startPet3d, { timeout: 1800 });
  else window.setTimeout(startPet3d, 900);

  // The 3D keycap loader fades as soon as the page is usable; never blocks content.
  const markReady = () => doc.classList.add('is-ready');
  if (document.readyState === 'complete') markReady();
  else window.addEventListener('load', markReady, { once: true });
  window.setTimeout(markReady, 2500);
})();

// 下载页大小（2026-11-01）：从 version.json 读 size，静态页不再手抄体积。
(() => {
  const script = [...document.scripts].find((s) => s.src.endsWith('site.js'));
  if (!script) return;
  const url = new URL('../version.json', script.src);
  const fmt = (bytes) => (bytes / 1_000_000 >= 10 ? `${Math.round(bytes / 1_000_000)} MB` : `${(bytes / 1_000_000).toFixed(1)} MB`);
  fetch(url, { cache: 'no-store' })
    .then((r) => (r.ok ? r.json() : null))
    .then((v) => {
      if (!v) return;
      document.querySelectorAll('[data-size]').forEach((el) => {
        const [pkg, kind] = el.dataset.size.split('.');
        const size = v.packages?.[pkg]?.[kind]?.size ?? v.components?.[pkg]?.[kind]?.size;
        if (size) el.textContent = fmt(size);
      });
      document.querySelectorAll('[data-component]').forEach((el) => {
        const size = v.components?.[el.dataset.component]?.size;
        if (size) el.textContent = fmt(size);
      });

    })
    .catch(() => {});
})();
