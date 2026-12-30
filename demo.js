(() => {
  const K = 0.1;
  const CF = 0.1;
  const DT = 0.1;
  const HW = 3.6;
  const EPSILON = 1e-9;

  let n = 20;
  let particles = [];
  let bestParticles = [];
  let running = true;
  let iter = 0;
  let bestEp = Infinity;
  let bestIter = 0;
  let lastStats = null;
  let errorMessage = '';
  let random = Math.random;

  const views = [
    { cv: document.getElementById('cv-xy'), ax: [0, 1], depth: 2 },
    { cv: document.getElementById('cv-yz'), ax: [1, 2], depth: 0 },
    { cv: document.getElementById('cv-xz'), ax: [0, 2], depth: 1 },
  ].map(v => ({ ...v, ctx: v.cv.getContext('2d') }));

  const statsEl = document.getElementById('stats');
  const nRange = document.getElementById('n-range');
  const nVal = document.getElementById('n-val');
  const initSel = document.getElementById('init-sel');
  const seedInput = document.getElementById('seed-input');
  const btnSeed = document.getElementById('btn-seed');
  const btnRun = document.getElementById('btn-run');
  const btnReset = document.getElementById('btn-reset');
  const showBestInput = document.getElementById('show-best');

  function mulberry32(seed) {
    let state = seed >>> 0;
    return () => {
      state = (state + 0x6D2B79F5) >>> 0;
      let t = state;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function freshSeed() {
    if (globalThis.crypto && globalThis.crypto.getRandomValues) {
      const values = new Uint32Array(1);
      globalThis.crypto.getRandomValues(values);
      return values[0];
    }
    return (Date.now() ^ Math.floor(Math.random() * 4294967296)) >>> 0;
  }

  function selectedSeed() {
    const value = Number(seedInput.value);
    return Number.isInteger(value) && value >= 0 && value <= 4294967295
      ? value >>> 0
      : 0;
  }

  const rand = (a, b) => a + random() * (b - a);

  function measure(configuration = particles) {
    let ep = 0;
    let dmin = Infinity;
    for (let i = 0; i < configuration.length; i++) {
      const a = configuration[i].p;
      for (let j = i + 1; j < configuration.length; j++) {
        const b = configuration[j].p;
        const dx = a[0] - b[0], dy = a[1] - b[1], dz = a[2] - b[2];
        const r = Math.hypot(dx, dy, dz);
        if (r < dmin) dmin = r;
        ep += r < EPSILON ? Infinity : 1 / r;
      }
    }
    return { ep, dmin };
  }

  function copyParticles(configuration = particles) {
    return configuration.map(pt => ({ p: [...pt.p], v: [...pt.v] }));
  }

  function considerBest(stats, iteration) {
    if (stats.ep < bestEp) {
      bestEp = stats.ep;
      bestIter = iteration;
      bestParticles = copyParticles();
    }
  }

  function initRandom() {
    particles = [];
    for (let i = 0; i < n; i++) {
      const z = rand(-1, 1);
      const phi = rand(0, 2 * Math.PI);
      const radius = Math.sqrt(Math.max(0, 1 - z * z));
      particles.push({
        p: [radius * Math.cos(phi), radius * Math.sin(phi), z],
        v: [0, 0, 0],
      });
    }
  }

  function initCube() {
    particles = [];
    for (let i = 0; i < n; i++) {
      let x, y, z, l2;
      do {
        x = rand(-1, 1); y = rand(-1, 1); z = rand(-1, 1);
        l2 = x*x + y*y + z*z;
      } while (l2 < EPSILON * EPSILON);
      const l = Math.sqrt(l2);
      particles.push({ p: [x/l, y/l, z/l], v: [0, 0, 0] });
    }
  }

  function initAngles() {
    particles = [];
    for (let i = 0; i < n; i++) {
      const theta = Math.PI * random();
      const phi = 2 * Math.PI * random();
      particles.push({
        p: [Math.sin(theta) * Math.cos(phi),
            Math.sin(theta) * Math.sin(phi), Math.cos(theta)],
        v: [0, 0, 0],
      });
    }
  }

  function initSpiral() {
    particles = [];
    const k = HW / Math.sqrt(n);
    let phi = 0;
    for (let i = 0; i < n; i++) {
      const h = n > 1 ? (2 * i) / (n - 1) - 1 : 1;
      const teta = Math.acos(Math.max(-1, Math.min(1, h)));
      if (i === 0 || i === n - 1) phi = 0;
      else phi = (phi + k / Math.sqrt(Math.max(1e-12, 1 - h * h))) % (2 * Math.PI);
      particles.push({
        p: [Math.sin(teta) * Math.cos(phi),
            Math.sin(teta) * Math.sin(phi), Math.cos(teta)],
        v: [0, 0, 0],
      });
    }
  }

  function formatNumber(value) {
    return Number.isFinite(value) ? value.toFixed(6) : String(value);
  }

  function updateStats() {
    if (errorMessage) {
      statsEl.textContent = errorMessage;
      return;
    }
    if (!lastStats) return;
    statsEl.textContent =
      `Ep = ${formatNumber(lastStats.ep)}  ·  best Ep = ${formatNumber(bestEp)} (iteration ${bestIter})  ·  min distance = ${formatNumber(lastStats.dmin)}  ·  iterations = ${iter}  ·  seed = ${seedInput.value}`;
  }

  function reset() {
    iter = 0;
    errorMessage = '';
    const seed = selectedSeed();
    seedInput.value = String(seed);
    random = mulberry32(seed);
    if (initSel.value === 'spiral') initSpiral();
    else if (initSel.value === 'cube') initCube();
    else if (initSel.value === 'angles') initAngles();
    else initRandom();
    lastStats = measure();
    bestEp = lastStats.ep;
    bestIter = 0;
    bestParticles = copyParticles();
    updateStats();
    render();
  }

  function step() {
    const F = particles.map(() => [0, 0, 0]);
    let ep = 0;
    let dmin = Infinity;
    for (let i = 0; i < n; i++) {
      const a = particles[i].p;
      for (let j = i + 1; j < n; j++) {
        const b = particles[j].p;
        const dx = a[0] - b[0], dy = a[1] - b[1], dz = a[2] - b[2];
        const r2 = dx*dx + dy*dy + dz*dz;
        const r = Math.sqrt(r2);
        if (r < EPSILON) {
          throw new Error(`Particles ${i} and ${j} are coincident; choose a new seed.`);
        }
        ep += 1 / r;
        if (r < dmin) dmin = r;
        const f = K / (r2 * r);
        F[i][0] += f * dx; F[i][1] += f * dy; F[i][2] += f * dz;
        F[j][0] -= f * dx; F[j][1] -= f * dy; F[j][2] -= f * dz;
      }
    }
    considerBest({ ep, dmin }, iter);
    for (let i = 0; i < n; i++) {
      const p = particles[i].p, v = particles[i].v, f = F[i];
      const oldP = [...p];
      const oldV = [...v];
      f[0] -= CF * oldV[0]; f[1] -= CF * oldV[1]; f[2] -= CF * oldV[2];
      const positionLength = Math.hypot(...oldP);
      if (positionLength <= EPSILON) {
        throw new Error(`Particle ${i} has an invalid position; choose a new seed.`);
      }
      const normal = oldP.map(value => value / positionLength);
      const dot = f[0]*normal[0] + f[1]*normal[1] + f[2]*normal[2];
      f[0] -= dot * normal[0]; f[1] -= dot * normal[1]; f[2] -= dot * normal[2];
      p[0] += oldV[0] * DT; p[1] += oldV[1] * DT; p[2] += oldV[2] * DT;
      v[0] = oldV[0] + f[0] * DT;
      v[1] = oldV[1] + f[1] * DT;
      v[2] = oldV[2] + f[2] * DT;
      const l = Math.hypot(...p);
      if (l > EPSILON) {
        p[0] /= l; p[1] /= l; p[2] /= l;
      } else {
        p[0] = oldP[0]; p[1] = oldP[1]; p[2] = oldP[2];
      }
      const radialVelocity = v[0]*p[0] + v[1]*p[1] + v[2]*p[2];
      v[0] -= radialVelocity * p[0];
      v[1] -= radialVelocity * p[1];
      v[2] -= radialVelocity * p[2];
    }
    iter++;
  }

  function depthColor(d) {
    const t = (d + 1) / 2;
    const rC = Math.round(40 + t * (255 - 40));
    const gC = Math.round(70 + t * (110 - 70));
    const bC = Math.round(140 + t * (70 - 140));
    return `rgb(${rC},${gC},${bC})`;
  }

  function render() {
    const displayed = showBestInput.checked ? bestParticles : particles;
    const R = 95, C = 110;
    for (const view of views) {
      const ctx = view.ctx;
      ctx.clearRect(0, 0, 220, 220);
      ctx.strokeStyle = '#2d333b';
      ctx.beginPath(); ctx.arc(C, C, R, 0, 2 * Math.PI); ctx.stroke();
      for (const pt of displayed) {
        const u = pt.p[view.ax[0]], w = pt.p[view.ax[1]], d = pt.p[view.depth];
        ctx.fillStyle = depthColor(d);
        ctx.beginPath();
        ctx.arc(C + u * R, C - w * R, n > 120 ? 2 : 3, 0, 2 * Math.PI);
        ctx.fill();
      }
    }
  }

  function frame() {
    if (running && !errorMessage) {
      try {
        const steps = n <= 50 ? 10 : n <= 120 ? 5 : n <= 250 ? 3 : 2;
        for (let s = 0; s < steps; s++) step();
        lastStats = measure();
        considerBest(lastStats, iter);
      } catch (error) {
        running = false;
        btnRun.textContent = 'Run';
        errorMessage = error instanceof Error ? error.message : String(error);
      }
    }
    render();
    updateStats();
    requestAnimationFrame(frame);
  }

  nRange.addEventListener('input', () => {
    n = parseInt(nRange.value, 10);
    nVal.textContent = n;
    reset();
  });
  initSel.addEventListener('change', reset);
  seedInput.addEventListener('change', reset);
  btnSeed.addEventListener('click', () => {
    seedInput.value = String(freshSeed());
    reset();
  });
  btnReset.addEventListener('click', reset);
  showBestInput.addEventListener('change', render);
  btnRun.addEventListener('click', () => {
    if (errorMessage) {
      reset();
      running = true;
    } else {
      running = !running;
    }
    btnRun.textContent = running ? 'Pause' : 'Run';
  });

  seedInput.value = String(freshSeed());
  reset();
  requestAnimationFrame(frame);
})();
