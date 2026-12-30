// Virtual clock, loaded before the page: every frame is exact, whatever the machine's speed. Even chance is the same each time.
(() => {
  let now = 0, id = 0, seed = 11;
  const timers = new Map(), frames = new Map();
  performance.now = () => now; Date.now = () => now;
  Math.random = () => (seed = seed * 16807 % 2147483647) / 2147483647;
  setTimeout = (f, d = 0) => (timers.set(++id, {f, at: now + d}), id);
  setInterval = (f, d) => (timers.set(++id, {f, at: now + d, every: d}), id);
  clearTimeout = clearInterval = i => timers.delete(i);
  requestAnimationFrame = f => (frames.set(++id, f), id); cancelAnimationFrame = i => frames.delete(i);
  window.__tick = t => {
    now = t;
    for (const [i, x] of [...timers]) if (x.at <= now) { if (x.every) x.at += x.every; else timers.delete(i); x.f(); }
    const due = [...frames.values()]; frames.clear(); due.forEach(f => f(now));
  };
})();
