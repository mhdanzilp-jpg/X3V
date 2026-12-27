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

  /* Scroll progress bar */
  var progress = document.createElement("div");
  progress.className = "scroll-progress";
  progress.setAttribute("aria-hidden", "true");
  document.body.appendChild(progress);

  /* WhatsApp float + popup + mobile sticky bar (conversion hooks) */
  var WA_NUM = "918921748518";
  var waMsg = "Hi X3V, I saw your website. I need custom marketing services in Calicut for my business. Please suggest a plan.";
  var waHref = "https://wa.me/" + WA_NUM + "?text=" + encodeURIComponent(waMsg);
  var waSvg = '<svg viewBox="0 0 24 24" aria-hidden="true" fill="currentColor"><path d="M12.04 2a9.9 9.9 0 00-8.48 15.06L2.5 21.5l4.56-1.04A9.9 9.9 0 1012.04 2zm0 1.8a8.1 8.1 0 017.02 12.18l-.2.34.64 2.34-2.4-.62-.32.18A8.1 8.1 0 1112.04 3.8zm-3.36 4.07c-.2 0-.52.07-.8.37-.28.3-1.06 1.03-1.06 2.52s1.08 2.93 1.23 3.13c.15.2 2.1 3.35 5.18 4.56 2.56-1.01 3.08.8 3.64.75.56-.05 1.8-.73 2.06-1.44.25-.7.25-1.3.18-1.43-.08-.13-.28-.2-.6-.35-.3-.16-1.28-.47-2.44-1.5-.9-.8-1.5-1.8-1.68-2.1-.18-.3-.02-.46.13-.61.13-.13.3-.36.45-.54.15-.18.2-.3.3-.5.1-.2.05-.38-.02-.54-.08-.16-.68-1.64-.94-2.25-.24-.58-.5-.5-.68-.5z"/></svg>';

  var floatBtn = document.createElement("a");
  floatBtn.className = "wa-float";
  floatBtn.href = waHref;
  floatBtn.target = "_blank";
  floatBtn.rel = "noopener";
  floatBtn.setAttribute("aria-label", "Chat with X3V on WhatsApp");
  floatBtn.innerHTML = waSvg + '<span class="wa-float-label">Chat with us</span>';
  document.body.appendChild(floatBtn);

  var popup = document.createElement("div");
  popup.className = "wa-popup";
  popup.id = "wa-popup";
  popup.setAttribute("role", "complementary");
  popup.setAttribute("aria-label", "Chat with X3V on WhatsApp");
  popup.innerHTML =
    '<button class="wa-close" aria-label="Close popup">&times;</button>' +
    '<div class="wa-step-form">' +
      '<p class="wa-popup-kick">Limited offer · Calicut businesses</p>' +
      "<h3>Get 10% off your first project</h3>" +
      "<p>Share your email and we will give you a discount code for WhatsApp.</p>" +
      '<form class="wa-form" novalidate>' +
        '<label class="sr-only" for="wa-email">Your email address</label>' +
        '<input class="wa-email" id="wa-email" type="email" required placeholder="Your email address" autocomplete="email">' +
        '<p class="wa-error" role="alert" hidden>Please enter a valid email address.</p>' +
        '<button class="btn btn--accent wa-submit" type="submit">Get My 10% Code</button>' +
      "</form>" +
      '<p class="wa-terms">10% off your first service engagement. One code per business. No spam — we reply on WhatsApp during working hours.</p>' +
    "</div>" +
    '<div class="wa-step-code" hidden>' +
      '<p class="wa-popup-kick">Your code is ready</p>' +
      "<h3>Use code at booking</h3>" +
      '<div class="wa-code">X3V10</div>' +
      '<p class="wa-code-note">Tap Next and send the WhatsApp message — your email and code are included automatically.</p>' +
      '<a class="btn btn--accent wa-next wa-cta" href="' + waHref + '" target="_blank" rel="noopener">Next: Claim on WhatsApp <span class="arr" aria-hidden="true">→</span></a>' +
      '<button type="button" class="btn btn--ghost wa-copy">Copy code</button>' +
    "</div>";
  document.body.appendChild(popup);

  var mobileBar = document.createElement("nav");
  mobileBar.className = "mobile-cta";
  mobileBar.setAttribute("aria-label", "Quick contact");
  mobileBar.innerHTML =
    '<a href="tel:+918606068133">Call</a>' +
    '<a class="mc-wa" href="' + waHref + '" target="_blank" rel="noopener">WhatsApp</a>' +
    '<a href="/contact/">Get My Plan</a>';
  document.body.appendChild(mobileBar);

  var dismissed = false;
  try { dismissed = !!window.sessionStorage.getItem("x3v_wa_dismissed"); } catch (e) { dismissed = false; }
  /* Popup opens at most 2 times per browser (persistent), then never again. */
  function getPopupCount() {
    try { return parseInt(window.localStorage.getItem("x3v_wa_popup_count") || "0", 10) || 0; } catch (e) { return 0; }
  }
  function incrPopupCount() {
    try { window.localStorage.setItem("x3v_wa_popup_count", String(getPopupCount() + 1)); } catch (e) { /* private mode */ }
  }
  function dismissPopup() {
    dismissed = true;
    popup.classList.remove("show");
    try { window.sessionStorage.setItem("x3v_wa_dismissed", "1"); } catch (e) { /* private mode */ }
  }
  popup.querySelector(".wa-close").addEventListener("click", dismissPopup);
  popup.querySelector(".wa-cta").addEventListener("click", dismissPopup);

  /* Email -> 10% code (X3V10) -> WhatsApp claim */
  var waForm = popup.querySelector(".wa-form");
  var waStepForm = popup.querySelector(".wa-step-form");
  var waStepCode = popup.querySelector(".wa-step-code");
  var waEmail = popup.querySelector(".wa-email");
  var waError = popup.querySelector(".wa-error");
  var waNext = popup.querySelector(".wa-next");
  function setWaHref(email) {
    var msg = "Hi X3V, I claimed 10% off on your website. Code: X3V10. My email: " + email + ". Please share details.";
    waNext.setAttribute("href", "https://wa.me/" + WA_NUM + "?text=" + encodeURIComponent(msg));
  }
  var savedEmail = "";
  try { savedEmail = window.sessionStorage.getItem("x3v_wa_email") || ""; } catch (e) { savedEmail = ""; }
  if (savedEmail && waStepForm && waStepCode) {
    waStepForm.hidden = true;
    waStepCode.hidden = false;
    setWaHref(savedEmail);
  }
  if (waForm) {
    waForm.addEventListener("submit", function (e) {
      e.preventDefault();
      var email = waEmail.value.trim();
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
        waError.hidden = false;
        waEmail.focus();
        return;
      }
      waError.hidden = true;
      try { window.sessionStorage.setItem("x3v_wa_email", email); } catch (err) { /* private mode */ }
      setWaHref(email);
      waStepForm.hidden = true;
      waStepCode.hidden = false;
    });
  }
  var copyBtn = popup.querySelector(".wa-copy");
  if (copyBtn) {
    copyBtn.addEventListener("click", function () {
      if (navigator.clipboard) { navigator.clipboard.writeText("X3V10"); }
      copyBtn.textContent = "Copied X3V10 ✓";
    });
  }
  document.addEventListener("keydown", function (e) { if (e.key === "Escape") dismissPopup(); });

  var startTime = Date.now();
  var ticking = false;
  function onScrollHooks() {
    var st = window.scrollY || document.documentElement.scrollTop;
    var h = document.documentElement.scrollHeight - window.innerHeight;
    var pct = h > 0 ? (st / h) * 100 : 0;
    progress.style.width = pct + "%";
    if (st > 320) { mobileBar.classList.add("show"); }
    if (!dismissed && !popup.classList.contains("show") && pct >= 35 && Date.now() - startTime > 8000) {
      if (getPopupCount() < 2) {
        incrPopupCount();
        popup.classList.add("show");
      } else {
        dismissed = true; /* 2 opens used up - never show again in this browser */
      }
    }
    ticking = false;
  }
  window.addEventListener("scroll", function () {
    if (!ticking) { ticking = true; window.requestAnimationFrame(onScrollHooks); }
  }, { passive: true });
  onScrollHooks();

  /* Footer year */
  var yr = document.getElementById("year");
  if (yr) yr.textContent = new Date().getFullYear();
})();
