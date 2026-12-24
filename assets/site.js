// fvet documentation: the theme switch, the search, the menu and the
// rules index's filters. The pages work without it.
(function () {
  "use strict";
  var root = document.documentElement.getAttribute("data-root") || "./";

  // Light or dark: the reader's choice, else the system's.
  var theme = document.querySelector("button.theme");
  if (theme) theme.addEventListener("click", function () {
    var dark = document.documentElement.getAttribute("data-theme") === "dark" ||
      (!document.documentElement.getAttribute("data-theme") && window.matchMedia("(prefers-color-scheme: dark)").matches);
    var next = dark ? "light" : "dark";
    document.documentElement.setAttribute("data-theme", next);
    try { localStorage.setItem("fvet-theme", next); } catch (e) {}
  });

  var menu = document.querySelector("button.menu");
  if (menu) menu.addEventListener("click", function () {
    var open = document.body.classList.toggle("menu-open");
    menu.setAttribute("aria-expanded", open ? "true" : "false");
  });

  // Search: every page's title, kind, summary and keywords, ranked.
  function entries() { return window.FVET_SEARCH || []; }
  function words(q) { return q.toLowerCase().split(/\s+/).filter(Boolean); }
  function score(e, ws, q) {
    var t = e.t.toLowerCase(), all = (t + " " + (e.d || "") + " " + (e.x || "") + " " + e.k).toLowerCase(), s = 0;
    for (var i = 0; i < ws.length; i++) if (all.indexOf(ws[i]) < 0) return 0;
    var ql = q.toLowerCase().trim();
    if (t === ql) s += 100;
    else if (t.indexOf(ql) === 0) s += 60;
    else if (t.indexOf(ql) >= 0) s += 40;
    for (var j = 0; j < ws.length; j++) {
      if (t.indexOf(ws[j]) >= 0) s += 10;
      if ((e.x || "").toLowerCase().indexOf(ws[j]) >= 0) s += 3;
    }
    if (e.k === "Guide" || e.k === "Command") s += 2;
    return s - t.length / 100;
  }
  function search(q) {
    var ws = words(q);
    if (!ws.length) return [];
    var out = [];
    entries().forEach(function (e) { var s = score(e, ws, q); if (s > 0) out.push([s, e]); });
    out.sort(function (a, b) { return b[0] - a[0]; });
    return out.map(function (x) { return x[1]; });
  }
  function esc(s) { return String(s).replace(/[&<>"]/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]; }); }
  function href(e) { return root + e.u; }

  var q = document.getElementById("q"), box = document.getElementById("results"), sel = -1;
  function show() {
    var found = search(q.value).slice(0, 12);
    sel = -1;
    if (!q.value.trim()) { box.hidden = true; return; }
    box.innerHTML = found.length ? found.map(function (e, i) {
      return '<a href="' + esc(href(e)) + '" role="option" data-i="' + i + '"><span class="k">' + esc(e.k) + '</span><span class="t">' + esc(e.t) + '</span><span class="d">' + esc(e.d || "") + "</span></a>";
    }).join("") + (found.length === 12 ? '<a href="' + esc(root + "search/?q=" + encodeURIComponent(q.value)) + '"><span class="d">All results</span></a>' : "")
      : '<div class="none">Nothing found.</div>';
    box.hidden = false;
  }
  function move(d) {
    var links = box.querySelectorAll("a");
    if (!links.length) return;
    if (sel >= 0) links[sel].removeAttribute("aria-selected");
    sel = (sel + d + links.length) % links.length;
    links[sel].setAttribute("aria-selected", "true");
    links[sel].scrollIntoView({ block: "nearest" });
  }
  if (q && box) {
    q.addEventListener("input", show);
    q.addEventListener("focus", function () { if (q.value) show(); });
    q.addEventListener("keydown", function (ev) {
      if (ev.key === "ArrowDown") { move(1); ev.preventDefault(); }
      else if (ev.key === "ArrowUp") { move(-1); ev.preventDefault(); }
      else if (ev.key === "Escape") { box.hidden = true; q.blur(); }
      else if (ev.key === "Enter") {
        var links = box.querySelectorAll("a");
        if (links.length) location.href = links[Math.max(sel, 0)].getAttribute("href");
      }
    });
    document.addEventListener("click", function (ev) { if (!ev.target.closest(".search")) box.hidden = true; });
    document.addEventListener("keydown", function (ev) {
      if (ev.key === "/" && document.activeElement && !/^(INPUT|SELECT|TEXTAREA)$/.test(document.activeElement.tagName)) { q.focus(); ev.preventDefault(); }
    });
  }

  // The search page.
  var q2 = document.getElementById("q2"), found = document.getElementById("found"), count = document.getElementById("count");
  if (q2 && found) {
    var run = function () {
      var list = search(q2.value);
      count.textContent = q2.value.trim() ? list.length + (list.length === 1 ? " result" : " results") : "";
      found.innerHTML = list.slice(0, 200).map(function (e) {
        return '<li><span class="k">' + esc(e.k) + '</span><a href="' + esc(href(e)) + '">' + esc(e.t) + '</a><span class="d">' + esc(e.d || "") + "</span></li>";
      }).join("");
    };
    var params = new URLSearchParams(location.search);
    if (params.get("q")) q2.value = params.get("q");
    q2.addEventListener("input", function () {
      var u = new URL(location.href); u.searchParams.set("q", q2.value); history.replaceState(null, "", u);
      run();
    });
    run();
  }

  // The rules index: filters on the rows.
  var form = document.getElementById("rule-filters");
  if (form) {
    var get = function (id) { return document.getElementById(id); };
    var filter = function () {
      var text = get("rule-q").value.toLowerCase().trim(), cat = get("rule-cat").value, tag = get("rule-tag").value,
        sev = get("rule-sev").value, fix = get("rule-fix").checked, rec = get("rule-rec").checked, n = 0;
      document.querySelectorAll("section.cat").forEach(function (sec) {
        var shown = 0, sameCat = !cat || sec.getAttribute("data-cat") === cat;
        sec.querySelectorAll("tbody tr").forEach(function (tr) {
          var ok = sameCat && (!sev || tr.getAttribute("data-sev") === sev) && (!fix || tr.getAttribute("data-fix") === "true") &&
            (!rec || tr.getAttribute("data-rec") === "true") && (!tag || (" " + tr.getAttribute("data-tags") + " ").indexOf(" " + tag + " ") >= 0) &&
            (!text || tr.textContent.toLowerCase().indexOf(text) >= 0);
          tr.hidden = !ok;
          if (ok) shown++;
        });
        sec.hidden = shown === 0;
        n += shown;
      });
      get("rule-count").textContent = n + (n === 1 ? " rule" : " rules");
    };
    form.addEventListener("input", filter);
    form.addEventListener("change", filter);
    var h = new URLSearchParams(location.search);
    if (h.get("tag")) get("rule-tag").value = h.get("tag");
    filter();
  }
})();
