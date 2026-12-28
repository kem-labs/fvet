// fvet's front page: the tabs and the copy buttons. The page works
// without it, showing each tab group's first tab.
(function () {
  "use strict";
  document.querySelectorAll("[data-tabs]").forEach(function (box) {
    var tabs = Array.prototype.slice.call(box.querySelectorAll('[role="tab"]'));
    function pick(tab, focus) {
      tabs.forEach(function (t) {
        var on = t === tab;
        t.setAttribute("aria-selected", on ? "true" : "false");
        t.tabIndex = on ? 0 : -1;
        var panel = document.getElementById(t.getAttribute("aria-controls"));
        if (panel) panel.hidden = !on;
      });
      if (focus) tab.focus();
    }
    tabs.forEach(function (tab, i) {
      tab.addEventListener("click", function () { pick(tab, false); });
      tab.addEventListener("keydown", function (ev) {
        var next = ev.key === "ArrowRight" ? i + 1 : ev.key === "ArrowLeft" ? i - 1 : ev.key === "Home" ? 0 : ev.key === "End" ? tabs.length - 1 : -2;
        if (next === -2) return;
        pick(tabs[(next + tabs.length) % tabs.length], true);
        ev.preventDefault();
      });
    });
  });
  document.querySelectorAll("button.copy").forEach(function (b) {
    var label = b.getAttribute("aria-label");
    b.addEventListener("click", function () {
      var text = b.getAttribute("data-copy") || "";
      if (!navigator.clipboard || !navigator.clipboard.writeText) return;
      navigator.clipboard.writeText(text).then(function () {
        b.classList.add("done");
        b.setAttribute("aria-label", "Copied");
        setTimeout(function () { b.classList.remove("done"); b.setAttribute("aria-label", label); }, 1600);
      }, function () {});
    });
  });
})();
