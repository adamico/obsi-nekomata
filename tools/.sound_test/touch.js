{
  const canvas = document.getElementById("canvas");
  const MIN_PRESS = 70;
  let finger = null, pressedAt = 0, release = 0;
  const mouse = (type, touch) => canvas.dispatchEvent(new MouseEvent(type, {
    bubbles: true, cancelable: true, view: window, button: 0, buttons: type === "mouseup" ? 0 : 1,
    clientX: touch.clientX, clientY: touch.clientY, screenX: touch.screenX, screenY: touch.screenY,
  }));
  const find = (list) => [...list].find((touch) => touch.identifier === finger);
  const take = (event) => {
    if (event.target !== canvas) return false;
    event.preventDefault();
    event.stopImmediatePropagation();
    return true;
  };
  const options = {capture: true, passive: false};
  window.addEventListener("touchstart", (event) => {
    if (!take(event)) return;
    const touch = event.changedTouches[0];
    if (release) { clearTimeout(release.timer); release.run(); }
    else if (finger !== null) return;
    finger = touch.identifier;
    pressedAt = performance.now();
    mouse("mousemove", touch);
    mouse("mousedown", touch);
  }, options);
  window.addEventListener("touchmove", (event) => {
    if (!take(event)) return;
    const touch = find(event.changedTouches);
    if (touch) mouse("mousemove", touch);
  }, options);
  const end = (event) => {
    if (!take(event)) return;
    const touch = find(event.changedTouches);
    if (!touch || release) return;
    const run = () => { release = 0; finger = null; mouse("mouseup", touch); };
    const left = MIN_PRESS - (performance.now() - pressedAt);
    if (left > 0) release = {run, timer: setTimeout(run, left)}; else run();
  };
  window.addEventListener("touchend", end, options);
  window.addEventListener("touchcancel", end, options);
}
