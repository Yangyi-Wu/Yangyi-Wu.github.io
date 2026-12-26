(function () {
  "use strict";
  // Round-trip only the two public filters. The return destination always
  // comes from the localized template, never from a supplied URL.
  var backLinks = document.querySelectorAll("[data-paper-id]");
  if (backLinks.length) {
    var source = new URLSearchParams(window.location.search);
    var target = new URL(backLinks[0].href);
    ["q", "theme"].forEach(function (key) {
      if (source.get(key)) target.searchParams.set(key, source.get(key));
    });
    if (target.search) {
      target.hash = backLinks[0].dataset.paperId;
      backLinks.forEach(function (link) {
        link.href = target.href;
        link.querySelector("span").textContent = document.documentElement.lang === "zh" ? "返回检索结果" : "Back to results";
      });
    }
    return;
  }
  var search = document.querySelector("[data-publication-search]");
  if (!search) return;
  search.hidden = false;
  var density = document.querySelector('.publication-density');
  if (density) {
    var list = document.querySelector('.group-page--publications');
    var key = 'utsi.compactPublications';
    function setCompact(compact) {
      list.classList.toggle('compact-publications', compact);
      density.setAttribute('aria-pressed', String(compact));
    }
    density.hidden = false;
    try { setCompact(sessionStorage.getItem(key) === 'true'); } catch (error) { /* Session storage is optional. */ }
    density.addEventListener('click', function () {
      var compact = density.getAttribute('aria-pressed') !== 'true';
      setCompact(compact);
      try { sessionStorage.setItem(key, String(compact)); } catch (error) { /* Keep the current view. */ }
    });
  }
  var input = search.querySelector("input");
  var theme = search.querySelector("select");
  var groups = Array.from(document.querySelectorAll(".publication-group"));
  var years = Array.from(document.querySelectorAll("[data-publication-year-group]"));
  var yearNav = document.querySelector("[data-publication-years]");
  var reset = search.querySelector("[data-publication-reset]");
  var paperLinks = Array.from(document.querySelectorAll("[data-paper-link]"));
  function normalize(value) {
    return value.normalize("NFKC").toLocaleLowerCase().trim();
  }
  function restore() {
    var params = new URLSearchParams(window.location.search);
    input.value = params.get("q") || "";
    var selected = params.get("theme") || "";
    theme.value = Array.from(theme.options).some(function (option) { return option.value === selected; }) ? selected : "";
    filter(false);
  }
  function filter(updateUrl) {
    var terms = normalize(input.value).split(/\s+/).filter(Boolean);
    var matches = 0;
    groups.forEach(function (group) {
      var visible = 0;
      group.querySelectorAll(".publication-entry").forEach(function (entry) {
        var topics = (entry.getAttribute("data-publication-themes") || "").split(" ");
        var text = normalize(entry.getAttribute("data-publication-text") || entry.textContent);
        entry.hidden = !terms.every(function (term) { return text.includes(term); }) || (theme.value !== "" && !topics.includes(theme.value));
        if (!entry.hidden) visible++;
      });
      group.hidden = visible === 0;
      matches += visible;
    });
    years.forEach(function (year) {
      year.hidden = !Array.from(year.querySelectorAll(".publication-entry")).some(function (entry) { return !entry.hidden; });
    });
    if (yearNav) {
      var visibleYears = 0;
      yearNav.querySelectorAll("a").forEach(function (link) {
        var target = document.getElementById(link.getAttribute("href").slice(1));
        link.hidden = !target || target.hidden;
        if (!link.hidden) visibleYears++;
      });
      yearNav.hidden = visibleYears === 0;
    }
    document.querySelector("[data-publication-empty]").hidden = matches !== 0;
    document.querySelector("[data-publication-count]").textContent = document.documentElement.lang === "zh" ? matches + " 项成果" : matches + (matches === 1 ? " publication" : " publications");
    if (reset) reset.disabled = input.value === "" && theme.value === "";
    var filters = new URLSearchParams();
    if (input.value.trim()) filters.set("q", input.value.trim());
    if (theme.value) filters.set("theme", theme.value);
    paperLinks.forEach(function (link) {
      var paper = new URL(link.href);
      paper.search = filters.toString();
      link.href = paper.href;
    });
    if (updateUrl !== false) {
      var url = new URL(window.location.href);
      ["q", "theme"].forEach(function (key) {
        if (filters.has(key)) url.searchParams.set(key, filters.get(key));
        else url.searchParams.delete(key);
      });
      if (url.hash.startsWith("#paper-")) url.hash = "";
      try { history.replaceState(history.state, "", url.pathname + url.search + url.hash); } catch (error) { /* Filtering also works without history access. */ }
      document.dispatchEvent(new Event("site:locationchange"));
    }
  }
  input.addEventListener("input", filter);
  theme.addEventListener("change", filter);
  if (reset) reset.addEventListener("click", function () {
    input.value = "";
    theme.value = "";
    filter();
    input.focus();
  });
  window.addEventListener("popstate", restore);
  window.addEventListener("pageshow", restore);
  restore();
})();
