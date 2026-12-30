/* opi 9:16 promo — deterministic timeline renderer. window.render(t) draws t ∈ [0, 15]. */
(() => {
  const T = 15;

  const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
  const mix = (a, b, p) => a + (b - a) * p;
  const E = {
    outCubic: x => 1 - Math.pow(1 - clamp(x), 3),
    outQuart: x => 1 - Math.pow(1 - clamp(x), 4),
    outBack: x => {
      x = clamp(x);
      const c1 = 1.70158, c3 = c1 + 1;
      return 1 + c3 * Math.pow(x - 1, 3) + c1 * Math.pow(x - 1, 2);
    },
  };
  const $ = s => document.querySelector(s);
  const $$ = s => [...document.querySelectorAll(s)];

  function fadeUp(el, lt, start, dur = 0.55, dist = 36, fn = E.outCubic, sFrom = 1) {
    const x = clamp((lt - start) / dur);
    const p = fn(x);
    el.style.opacity = String(clamp((lt - start) / Math.min(dur, 0.2)));
    el.style.transform = `translate3d(0,${((1 - p) * dist).toFixed(2)}px,0) scale(${mix(sFrom, 1, p).toFixed(4)})`;
  }

  /* ---------- pet (same artwork as docs/opi-pet.svg) ---------- */
  function petSVG(pre) {
    return `<svg class="pet-svg" viewBox="0 0 240 250" aria-hidden="true">
      <defs>
        <linearGradient id="${pre}-plate" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#F4F7F6"/>
        </linearGradient>
        <linearGradient id="${pre}-skirt" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stop-color="#E9F3F1"/><stop offset="1" stop-color="#D8E9E6"/>
        </linearGradient>
      </defs>
      <ellipse cx="120" cy="206" rx="72" ry="8" fill="#22272E" opacity="0.08"/>
      <g class="pet-ripple" stroke="#2E8B80" fill="none" stroke-linecap="round">
        <path d="M74 214 Q120 228 166 214" stroke-width="4" opacity="0.5"/>
        <path d="M92 226 Q120 236 148 226" stroke-width="4" opacity="0.28"/>
      </g>
      <g class="pet-body">
        <g class="pet-antenna">
          <path d="M120 50 L120 28" stroke="#2E8B80" stroke-width="5" stroke-linecap="round"/>
          <path d="M103 20 L137 20" stroke="#D9553F" stroke-width="7" stroke-linecap="round"/>
        </g>
        <g stroke-linecap="round" fill="none">
          <path d="M62 118 L36 128" stroke="#2E8B80" stroke-width="17"/>
          <path d="M62 118 L36 128" stroke="url(#${pre}-plate)" stroke-width="7"/>
          <path d="M178 118 L204 128" stroke="#2E8B80" stroke-width="17"/>
          <path d="M178 118 L204 128" stroke="url(#${pre}-plate)" stroke-width="7"/>
        </g>
        <path d="M54 140 L44 184 Q42 202 62 202 L178 202 Q198 202 196 184 L186 140 Z"
              fill="url(#${pre}-skirt)" stroke="#2E8B80" stroke-width="5" stroke-linejoin="round"/>
        <text x="120" y="187" text-anchor="middle" fill="#1E6B63"
              font-family="'DejaVu Sans Mono', monospace" font-size="21" font-weight="700" letter-spacing="4.5">OPI</text>
        <rect x="52" y="46" width="136" height="104" rx="20"
              fill="url(#${pre}-plate)" stroke="#2E8B80" stroke-width="5"/>
        <ellipse cx="77" cy="117.5" rx="11" ry="5.5" fill="#F5A6B4" opacity="0.38"/>
        <ellipse cx="163" cy="117.5" rx="11" ry="5.5" fill="#F5A6B4" opacity="0.38"/>
        <g class="pet-eyes">
          <circle cx="93" cy="95" r="11" fill="#1E6B63"/>
          <circle cx="147" cy="95" r="11" fill="#1E6B63"/>
          <circle cx="89.2" cy="91.2" r="3.6" fill="#FFFFFF"/>
          <circle cx="143.2" cy="91.2" r="3.6" fill="#FFFFFF"/>
        </g>
        <ellipse cx="120" cy="128" rx="12" ry="10" fill="none" stroke="#1E6B63" stroke-width="5"/>
      </g>
    </svg>`;
  }

  function initPet(selector, pre) {
    $(selector).insertAdjacentHTML('afterbegin', petSVG(pre));
  }

  function renderPet(root, t, offset = 0) {
    const body = root.querySelector('.pet-body');
    const antenna = root.querySelector('.pet-antenna');
    const eyes = root.querySelector('.pet-eyes');
    const ripples = root.querySelectorAll('.pet-ripple path');
    const bob = Math.sin(t * (Math.PI * 2 / 2.4)) * 3;
    const tilt = Math.sin(t * (Math.PI * 2 / 4.8) + 0.6) * 1.4;
    body.style.transform = `translateY(${bob.toFixed(2)}px) rotate(${tilt.toFixed(2)}deg)`;
    antenna.style.transform = `rotate(${(Math.sin(t * (Math.PI * 2 / 1.6)) * 4.5).toFixed(2)}deg)`;
    const ph = ((t + offset) % 3.4 + 3.4) % 3.4;
    let blink = 1;
    if (ph < 0.1) blink = 0.1;
    else if (ph < 0.16) blink = mix(0.1, 1, (ph - 0.1) / 0.06);
    eyes.style.transform = `scaleY(${blink.toFixed(3)})`;
    ripples.forEach((p, i) => {
      const base = i === 0 ? 0.5 : 0.28;
      p.style.opacity = (base * (0.72 + 0.28 * Math.sin(t * 2.2 - i * 0.7))).toFixed(3);
    });
  }

  /* ---------- scene windows (crossfade + slide) ---------- */
  const SCENES = [
    { el: $('#s1'), start: 0.0, inDur: 0.01, outStart: 2.40, outDur: 0.32 },
    { el: $('#s2'), start: 2.40, inDur: 0.32, outStart: 6.30, outDur: 0.32 },
    { el: $('#s3'), start: 6.30, inDur: 0.32, outStart: 9.05, outDur: 0.32 },
    { el: $('#s4'), start: 9.05, inDur: 0.32, outStart: 11.80, outDur: 0.32 },
    { el: $('#s5'), start: 11.80, inDur: 0.32, outStart: 99, outDur: 0.32 },
  ];

  const smooth = x => x * x * (3 - 2 * x);

  function renderScenes(t) {
    for (const s of SCENES) {
      const lt = t - s.start;
      const pin = s.start <= 0 ? 1 : smooth(clamp(lt / s.inDur));
      const pout = smooth(clamp((t - s.outStart) / s.outDur));
      s.el.style.opacity = String(pin * (1 - pout));
      const y = (1 - pin) * 70 - pout * 70;
      s.el.style.transform = `translate3d(0,${y.toFixed(2)}px,0)`;
    }
  }

  function renderChrome(t) {
    const bar = $('#topbar');
    bar.style.opacity = String(clamp(t / 0.45));
    bar.style.transform = `translate3d(0,${((1 - E.outCubic(clamp(t / 0.5))) * -16).toFixed(2)}px,0)`;
    $('#progress-fill').style.transform = `scaleX(${(t / T).toFixed(4)})`;
  }

  /* ---------- S1 hook ---------- */
  function renderS1(t) {
    const lt = t;
    fadeUp($('#s1-eyebrow'), lt, 0.12, 0.5, 22);
    const p1 = E.outQuart(clamp((lt - 0.26) / 0.62));
    $('#h-l1').style.transform = `translate3d(0,${((1 - p1) * 115).toFixed(2)}%,0)`;
    const p2 = E.outQuart(clamp((lt - 0.44) / 0.66));
    $('#h-l2').style.transform = `translate3d(0,${((1 - p2) * 115).toFixed(2)}%,0)`;
    $('#hl-bar').style.transform = `scaleX(${E.outCubic(clamp((lt - 1.02) / 0.5)).toFixed(3)})`;
    fadeUp($('#s1-sub'), lt, 0.98, 0.55, 26);
    $$('#s1-chips .chip').forEach((c, i) => fadeUp(c, lt, 1.14 + i * 0.075, 0.45, 24, E.outBack, 0.85));

    const pet = $('#s1-pet');
    const pp = E.outBack(clamp((lt - 0.50) / 0.85));
    pet.style.opacity = String(clamp((lt - 0.45) / 0.22));
    pet.style.transform = `translate3d(0,${((1 - pp) * 90).toFixed(2)}px,0) scale(${mix(0.72, 1, pp).toFixed(4)})`;
    renderPet(pet, t, 0.4);

    [
      ['.kc-a', 1.18, 0.0, -8, 9],
      ['.kc-b', 1.32, 1.3, 7, 10],
      ['.kc-c', 1.46, 2.4, -4, 8],
    ].forEach(([sel, st, ph, rot, amp]) => {
      const el = $(sel);
      const q = E.outBack(clamp((lt - st) / 0.45));
      el.style.opacity = String(clamp((lt - st) / 0.15));
      const y = Math.sin(lt * 1.9 + ph) * amp + (1 - q) * 18;
      const r = rot + Math.sin(lt * 1.3 + ph) * 4;
      el.style.transform = `translate3d(0,${y.toFixed(2)}px,0) rotate(${r.toFixed(2)}deg) scale(${mix(0.5, 1, q).toFixed(3)})`;
    });
  }

  /* ---------- S2 typing demo ---------- */
  const S2_START = 2.40;
  const P1 = {
    text: 'ni hao',
    times: [0.62, 0.80, 0.98, 1.16, 1.34, 1.52],
    cands: [['1', '你好'], ['2', '你'], ['3', '尼'], ['4', '呢']],
    candStart: 1.58, pressStart: 1.68, pressDur: 0.18, commit: 1.88, clearStart: 1.90,
  };
  const P2 = {
    text: 'shi jie',
    times: [2.02, 2.16, 2.30, 2.44, 2.58, 2.72, 2.86],
    cands: [['1', '世界'], ['2', '是'], ['3', '时'], ['4', '事']],
    candStart: 2.90, pressStart: 3.00, pressDur: 0.16, commit: 3.18, clearStart: 3.18,
  };
  const s2 = {};

  function initS2() {
    s2.head = [$('#s2-eyebrow'), $('#s2-title'), $('#s2-sub')];
    s2.card = $('#cand');
    s2.typed = $('#typed');
    s2.compText = $('.comp-text');
    s2.caret = $('#caret');
    s2.cands = $$('#cands .cand');
    s2.outText = $('#out-text');
    s2.outLabel = $('.out-label');
    s2.petWrap = $('.cand-pet');
    s2.petA = $('#cand-pet-a');
    s2.petB = $('#cand-pet-b');
    s2.chips = $$('#s2-chips .stat-chip');
    s2.candSet = null;
    s2.outDone = null;
  }

  function renderS2(t) {
    const lt = t - S2_START;
    fadeUp(s2.head[0], lt, 0.06, 0.45, 18);
    fadeUp(s2.head[1], lt, 0.14, 0.6, 40);
    fadeUp(s2.head[2], lt, 0.30, 0.55, 24);
    fadeUp(s2.card, lt, 0.24, 0.68, 64, E.outCubic, 0.96);
    s2.chips.forEach((c, i) => fadeUp(c, lt, 0.48 + i * 0.08, 0.45, 26, E.outBack, 0.86));

    const second = lt >= 2.0;
    const P = second ? P2 : P1;

    let n = 0;
    for (const tt of P.times) if (lt >= tt) n++;
    s2.typed.textContent = P.text.slice(0, n);

    const compO = second
      ? clamp((lt - 2.0) / 0.12)
      : 1 - clamp((lt - P1.clearStart) / 0.12);
    s2.compText.style.opacity = String(clamp(compO));

    const typing = (!second && lt > 0.44 && lt < P1.clearStart) || (second && lt < P2.commit);
    s2.caret.style.opacity = typing ? (Math.floor(lt * 3.4) % 2 === 0 ? '1' : '0.1') : '0';

    if (s2.candSet !== P.cands) {
      s2.cands.forEach((c, i) => { c.innerHTML = `<b>${P.cands[i][0]}</b>${P.cands[i][1]}`; });
      s2.candSet = P.cands;
    }
    const clearO = second ? 1 : 1 - clamp((lt - P1.clearStart) / 0.12);
    s2.cands.forEach((c, i) => {
      const st = P.candStart + i * 0.05;
      const sp = E.outBack(clamp((lt - st) / 0.36));
      const o = clamp((lt - st) / 0.14) * clearO;
      let sc = mix(0.86, 1, sp);
      if (i === 0) {
        const pr = clamp((lt - P.pressStart) / P.pressDur);
        sc *= 1 - 0.10 * Math.sin(pr * Math.PI);
      }
      c.style.opacity = String(clamp(o));
      c.style.transform = `translate3d(0,${((1 - sp) * 14).toFixed(2)}px,0) scale(${sc.toFixed(4)})`;
    });

    const done2 = lt >= P2.commit;
    if (s2.outDone !== done2) {
      s2.outText.innerHTML = done2 ? '你好，<span class="out-new">世界。</span>' : '你好';
      s2.outDone = done2;
    }
    if (!done2) {
      const op = E.outBack(clamp((lt - P1.commit) / 0.38));
      s2.outText.style.opacity = String(clamp((lt - P1.commit) / 0.10));
      s2.outText.style.transform = `scale(${mix(0.45, 1, op).toFixed(4)})`;
    } else {
      const op2 = E.outBack(clamp((lt - P2.commit) / 0.34));
      s2.outText.style.opacity = '1';
      s2.outText.style.transform = `scale(${mix(0.9, 1, op2).toFixed(4)})`;
    }
    s2.outLabel.style.opacity = String(clamp((lt - 1.80) / 0.25) * 0.9);

    const swap = E.outBack(clamp((lt - 1.96) / 0.35));
    s2.petB.style.opacity = String(clamp((lt - 1.96) / 0.12));
    s2.petB.style.transform = `scale(${mix(0.7, 1, swap).toFixed(3)})`;
    s2.petA.style.opacity = lt >= 1.96 ? '0' : '1';
    const hop = Math.sin(Math.PI * clamp((lt - 3.22) / 0.34));
    const bob = Math.sin(lt * 2.6) * 3;
    s2.petWrap.style.transform = `translate3d(0,${(bob - hop * 10).toFixed(2)}px,0) scale(${(1 + hop * 0.08).toFixed(4)})`;
  }

  /* ---------- S3 six platforms ---------- */
  const S3_START = 6.30;
  let s3Tiles = [];
  let s3 = {};

  function initS3() {
    s3 = { eyebrow: $('#s3-eyebrow'), title: $('#s3-title'), engine: $('#engine'), dot: $('#live-dot i') };
    s3Tiles = $$('#ends .end-tile');
  }

  function renderS3(t) {
    const lt = t - S3_START;
    fadeUp(s3.eyebrow, lt, 0.06, 0.45, 18);
    fadeUp(s3.title, lt, 0.14, 0.62, 44);
    fadeUp(s3.engine, lt, 0.36, 0.65, 50, E.outCubic, 0.95);
    const pulse = 0.5 + 0.5 * Math.sin(lt * 2.6);
    s3.engine.style.boxShadow = `0 40px 70px -50px rgba(15,58,39,.4), 0 0 0 ${(pulse * 4).toFixed(2)}px rgba(46,139,128,${(0.05 + pulse * 0.06).toFixed(3)})`;
    s3.dot.style.opacity = String(0.35 + 0.65 * (0.5 + 0.5 * Math.sin(lt * 5)));
    s3Tiles.forEach((el, i) => fadeUp(el, lt, 0.74 + i * 0.11, 0.55, 34, E.outBack, 0.88));
  }

  /* ---------- S4 local-first ---------- */
  const S4_START = 9.05;
  const s4 = {};

  function initS4() {
    s4.eyebrow = $('#s4-eyebrow');
    s4.title = $('#s4-title');
    s4.sub = $('#s4-sub');
    s4.cards = [$('#f-voice'), $('#f-xfer'), $('#f-priv')];
    s4.rec = $('#rec-dot');
    s4.badges = $$('#priv-badges .priv-badge');
    s4.bars = [...Array(30)].map(() => {
      const b = document.createElement('i');
      $('#wave').appendChild(b);
      return b;
    });
    s4.pkts = [$('#pkt1'), $('#pkt2'), $('#pkt3')];
  }

  function renderS4(t) {
    const lt = t - S4_START;
    fadeUp(s4.eyebrow, lt, 0.06, 0.45, 18);
    fadeUp(s4.title, lt, 0.14, 0.6, 40);
    fadeUp(s4.sub, lt, 0.30, 0.5, 22);
    fadeUp(s4.cards[0], lt, 0.32, 0.62, 48, E.outCubic, 0.96);
    fadeUp(s4.cards[1], lt, 0.64, 0.62, 48, E.outCubic, 0.96);
    fadeUp(s4.cards[2], lt, 0.96, 0.62, 48, E.outCubic, 0.96);

    const n = s4.bars.length;
    s4.bars.forEach((b, i) => {
      const env = 0.35 + 0.65 * Math.pow(Math.sin(Math.PI * (i + 0.5) / n), 0.8);
      const a = Math.abs(Math.sin(t * 4.1 + i * 0.62 + Math.sin(i * 0.9) * 1.7));
      const a2 = Math.abs(Math.sin(t * 7.3 - i * 0.35));
      const h = 10 + (0.55 * a + 0.45 * a2) * env * 128;
      b.style.height = h.toFixed(1) + 'px';
      b.style.opacity = String(0.55 + 0.45 * env);
    });
    s4.rec.style.opacity = String(0.55 + 0.45 * (0.5 + 0.5 * Math.sin(t * 5.2)));

    s4.pkts.forEach((p, i) => {
      const prog = ((lt * 0.42 + i / 3) % 1 + 1) % 1;
      p.setAttribute('cx', (112 + prog * 132).toFixed(1));
      p.setAttribute('cy', (76 - Math.sin(prog * Math.PI) * 3).toFixed(1));
      p.style.opacity = String(Math.sin(prog * Math.PI));
    });

    s4.badges.forEach((el, i) => fadeUp(el, lt, 1.16 + i * 0.08, 0.42, 18, E.outBack, 0.8));
  }

  /* ---------- S5 closing ---------- */
  const S5_START = 11.80;
  const s5 = {};

  function initS5() {
    s5.pet = $('#s5-pet');
    s5.brand = $('#end-brand');
    s5.latin = $('#end-latin');
    s5.tagline = $('#end-tagline');
    s5.chips = $$('#end-chips .chip');
    s5.stats = $$('#end-stats .stat');
    s5.nums = $$('#end-stats .stat b').filter(b => b.dataset.count);
    s5.foot = $('#end-foot');
  }

  const fmt = n => String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ',');

  function renderS5(t) {
    const lt = t - S5_START;
    const pp = E.outBack(clamp((lt - 0.14) / 0.85));
    s5.pet.style.opacity = String(clamp((lt - 0.10) / 0.22));
    s5.pet.style.transform = `translate3d(0,${((1 - pp) * 80).toFixed(2)}px,0) scale(${mix(0.70, 1, pp).toFixed(4)})`;
    renderPet(s5.pet, t, 1.7);

    fadeUp(s5.brand, lt, 0.42, 0.62, 40);
    fadeUp(s5.latin, lt, 0.58, 0.5, 24);
    fadeUp(s5.tagline, lt, 0.74, 0.58, 30);
    s5.chips.forEach((c, i) => fadeUp(c, lt, 0.92 + i * 0.06, 0.42, 22, E.outBack, 0.86));
    s5.stats.forEach((el, i) => fadeUp(el, lt, 1.06 + i * 0.06, 0.5, 22));
    s5.nums.forEach((b, i) => {
      const target = Number(b.dataset.count);
      const p = E.outCubic(clamp((lt - 1.16 - i * 0.05) / 0.95));
      b.textContent = fmt(target * p);
    });
    fadeUp(s5.foot, lt, 1.62, 0.5, 20);
  }

  /* ---------- boot ---------- */
  initPet('#s1-pet', 'p1');
  initPet('#s5-pet', 'p5');
  initS2();
  initS3();
  initS4();
  initS5();

  window.render = t => {
    t = clamp(t, 0, T);
    renderChrome(t);
    renderScenes(t);
    renderS1(t);
    renderS2(t);
    renderS3(t);
    renderS4(t);
    renderS5(t);
  };
  window.render(0);
})();
