(function () {
  "use strict";

  const params = new URLSearchParams(window.location.search);
  const initialLanguage = params.get("lang") === "de" ? "de" : "en";

  function setLanguage(language) {
    const selected = language === "de" ? "de" : "en";
    document.documentElement.lang = selected;
    document.querySelectorAll("[data-language-content]").forEach((element) => {
      element.hidden = element.dataset.languageContent !== selected;
    });
    document.querySelectorAll("[data-copy-en]").forEach((element) => {
      element.textContent =
        selected === "de" ? element.dataset.copyDe : element.dataset.copyEn;
    });
    document.querySelectorAll("[data-language-switch]").forEach((button) => {
      const nextLanguage = selected === "en" ? "de" : "en";
      button.textContent = nextLanguage === "de" ? "DE" : "EN";
      button.setAttribute(
        "aria-label",
        nextLanguage === "de"
          ? "Deutsche Version anzeigen"
          : "Show English version",
      );
      button.dataset.nextLanguage = nextLanguage;
    });
    document.querySelectorAll("[data-menu-toggle]").forEach((button) => {
      button.setAttribute(
        "aria-label",
        selected === "de" ? "Navigation öffnen" : "Open navigation",
      );
    });

    const url = new URL(window.location.href);
    if (selected === "de") {
      url.searchParams.set("lang", "de");
    } else {
      url.searchParams.delete("lang");
    }
    window.history.replaceState({}, "", url);

    document.querySelectorAll("a[data-keep-language]").forEach((link) => {
      const target = new URL(link.href, window.location.href);
      if (selected === "de") {
        target.searchParams.set("lang", "de");
      } else {
        target.searchParams.delete("lang");
      }
      link.href = target.href;
    });
  }

  document.querySelectorAll("[data-language-switch]").forEach((button) => {
    button.addEventListener("click", () => {
      setLanguage(button.dataset.nextLanguage);
    });
  });

  document.querySelectorAll("[data-menu-toggle]").forEach((button) => {
    button.addEventListener("click", () => {
      const navigation = document.querySelector("[data-site-nav]");
      if (!navigation) return;
      const isOpen = navigation.dataset.open === "true";
      navigation.dataset.open = String(!isOpen);
      button.setAttribute("aria-expanded", String(!isOpen));
    });
  });

  document.querySelectorAll("[data-current-year]").forEach((element) => {
    element.textContent = String(new Date().getFullYear());
  });

  setLanguage(initialLanguage);
})();
