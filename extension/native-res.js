// The site's canvas.js clamps the game canvas to 1920 wide (1080p on a 1440p screen) and the
// engine renders at that fixed size. Size it once to the window's real pixels instead.
(() => {
  const proto = HTMLCanvasElement.prototype;
  const w = Object.getOwnPropertyDescriptor(proto, 'width');
  const h = Object.getOwnPropertyDescriptor(proto, 'height');
  const native = axis => Math.round((axis === 'w' ? innerWidth : innerHeight) * (devicePixelRatio || 1));
  Object.defineProperty(proto, 'width', { ...w, set(v) { w.set.call(this, this.id === 'game' ? native('w') : v); } });
  Object.defineProperty(proto, 'height', { ...h, set(v) { h.set.call(this, this.id === 'game' ? native('h') : v); } });
})();
