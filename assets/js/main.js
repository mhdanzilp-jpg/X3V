/* X3V fresh redesign — interactions. One driver: selections state -> tape, summary, CTA. */
(function () {
  "use strict";
  var reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  /* Mobile nav */
  var toggle = document.querySelector(".nav-toggle");
  var nav = document.getElementById("site-nav");
  if (toggle && nav) {
    toggle.addEventListener("click", function () {
      var open = nav.classList.toggle("open");
      toggle.setAttribute("aria-expanded", String(open));
      toggle.setAttribute("aria-label", open ? "Close menu" : "Open menu");
    });
    nav.addEventListener("click", function (e) {
      if (e.target.closest("a")) { nav.classList.remove("open"); toggle.setAttribute("aria-expanded", "false"); }
    });
  }

  /* Reveal on scroll (single observer) */
  var revealEls = document.querySelectorAll("[data-reveal]");
  if (reduced || !("IntersectionObserver" in window)) {
    revealEls.forEach(function (el) { el.classList.add("is-in"); });
  } else {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (en) {
        if (en.isIntersecting) { en.target.classList.add("is-in"); io.unobserve(en.target); }
      });
    }, { threshold: 0.12, rootMargin: "0px 0px -6% 0px" });
    revealEls.forEach(function (el) { io.observe(el); });
  }

  /* FAQ accordion */
  document.querySelectorAll(".faq-item").forEach(function (item) {
    var btn = item.querySelector(".faq-q");
    var panel = item.querySelector(".faq-a");
    if (!btn || !panel) return;
    btn.addEventListener("click", function () {
      var isOpen = item.classList.toggle("open");
      btn.setAttribute("aria-expanded", String(isOpen));
      panel.style.maxHeight = isOpen ? panel.scrollHeight + "px" : "0px";
    });
  });

  /* Measure builder driver */
  var WHATSAPP = "918921748518";
  var state = { type: "", goals: [], rhythm: "" };
  var goalStart = {
    "More enquiries": "a custom enquiry-led marketing plan",
    "Better Google visibility (SEO)": "technical + local SEO foundations, starting with a site audit",
    "A website that converts": "a custom-built website designed around enquiries",
    "Social media that brings customers": "a social media system tied to your offers",
    "Ads that bring leads": "a performance marketing setup with clear tracking",
    "A stronger brand": "brand foundations first, then campaigns on top"
  };
  function pct() {
    var n = (state.type ? 1 : 0) + Math.min(state.goals.length, 2) + (state.rhythm ? 1 : 0);
    return 12 + Math.round((n / 4) * 88);
  }
  function renderMeasure() {
    var p = pct();
    document.querySelectorAll(".tape-fill").forEach(function (el) { el.style.width = p + "%"; });
    document.querySelectorAll(".meter-fill").forEach(function (el) { el.style.width = p + "%"; });
    var summary = document.getElementById("measure-summary");
    var cta = document.getElementById("measure-cta");
    var parts = [];
    if (state.type) parts.push(state.type);
    if (state.goals.length) parts.push(state.goals.join(" + "));
    if (state.rhythm) parts.push(state.rhythm);
    if (summary) {
      if (parts.length) {
        var firstGoal = state.goals[0];
        var start = firstGoal && goalStart[firstGoal] ? "Suggested start: " + goalStart[firstGoal] + "." : "Suggested start: a short discovery call to measure what you actually need.";
        summary.innerHTML = "<strong>Your fit so far:</strong> " + parts.join(" · ") + "<br>" + start;
      } else {
        summary.textContent = "Pick your business type and goals — your custom mix appears here.";
      }
    }
    if (cta) {
      var msg = parts.length
        ? "Hi X3V, I am looking for custom marketing services in Calicut. My business: " + (state.type || "not stated") + ". Goals: " + (state.goals.join(", ") || "not stated") + ". Rhythm: " + (state.rhythm || "not stated") + ". Please suggest a custom plan."
        : "Hi X3V, I am looking for custom marketing services in Calicut. Please suggest a custom plan for my business.";
      cta.setAttribute("href", "https://wa.me/" + WHATSAPP + "?text=" + encodeURIComponent(msg));
    }
  }
  document.querySelectorAll("[data-group]").forEach(function (group) {
    var name = group.getAttribute("data-group");
    var multi = name === "goals";
    group.querySelectorAll(".chip").forEach(function (chip) {
      chip.addEventListener("click", function () {
        var val = chip.getAttribute("data-value");
        var pressed = chip.getAttribute("aria-pressed") === "true";
        if (multi) {
          chip.setAttribute("aria-pressed", String(!pressed));
          if (pressed) { state.goals = state.goals.filter(function (g) { return g !== val; }); }
          else { state.goals.push(val); }
        } else {
          group.querySelectorAll(".chip").forEach(function (c) { c.setAttribute("aria-pressed", "false"); });
          chip.setAttribute("aria-pressed", "true");
          state[name] = val;
        }
        renderMeasure();
      });
    });
  });
  if (document.getElementById("measure-summary")) renderMeasure();

  /* Contact form -> WhatsApp (static site: no backend) */
  var form = document.getElementById("contact-form");
  if (form) {
    form.addEventListener("submit", function (e) {
      e.preventDefault();
      var d = new FormData(form);
      var lines = [
        "Hi X3V, I am looking for custom marketing services in Calicut.",
        "Name: " + (d.get("name") || ""),
        "Contact: " + (d.get("contact") || ""),
        "Business: " + (d.get("business") || ""),
        "Goal: " + (d.get("goal") || ""),
        "Message: " + (d.get("message") || "")
      ];
      window.open("https://wa.me/" + WHATSAPP + "?text=" + encodeURIComponent(lines.join("\n")), "_blank", "noopener");
    });
  }

  /* Footer year */
  var yr = document.getElementById("year");
  if (yr) yr.textContent = new Date().getFullYear();
})();
