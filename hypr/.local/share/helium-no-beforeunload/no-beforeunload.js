// Runs in the page's main world before any page script. Registers the first
// beforeunload listener on window and stops every later one, then neuters the
// two ways a page can still request the dialog.
(() => {
  window.addEventListener(
    "beforeunload",
    (event) => event.stopImmediatePropagation(),
    true,
  );

  // `window.onbeforeunload = fn` returning a string also triggers the dialog.
  Object.defineProperty(window, "onbeforeunload", {
    configurable: false,
    get: () => null,
    set: () => {},
  });

  const proto = BeforeUnloadEvent.prototype;
  proto.preventDefault = function () {};
  Object.defineProperty(proto, "returnValue", {
    configurable: false,
    get: () => "",
    set: () => {},
  });
})();
