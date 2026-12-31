/* ==========================================================================
   FEEDBACK — website script
   Progressive enhancement only: navigation, scroll-spy, reveal-on-scroll and
   the lightbox/trailer dialogs. The page is fully usable without this file.
   ========================================================================== */
(() => {
  'use strict';

  const $ = (selector, root = document) => root.querySelector(selector);
  const $$ = (selector, root = document) => Array.from(root.querySelectorAll(selector));
  const supportsDialog = typeof HTMLDialogElement !== 'undefined' && 'showModal' in HTMLDialogElement.prototype;

  /* -------------------------------------------------- Localization */
  const translations = window.FEEDBACK_TRANSLATIONS || {};

  const languageButtons = $$('[data-language]');
  const setLanguage = (language) => {
    const languageTranslations = translations[language];
    if (!languageTranslations) {
      console.error(`Missing translation dictionary for language: ${language}`);
      return;
    }
    document.documentElement.lang = language;
    localStorage.setItem('feedback-language', language);
    languageButtons.forEach((button) => button.setAttribute('aria-pressed', String(button.dataset.language === language)));

    for (const element of $$('[data-i18n-key]')) {
      const translated = languageTranslations[element.dataset.i18nKey];
      if (!translated) continue;
      const attribute = element.dataset.i18nAttr;
      if (attribute === 'data-label') {
        element.dataset.label = translated;
      } else if (attribute) {
        element.setAttribute(attribute, translated);
      } else {
        element.textContent = translated;
      }
    }
  };

  languageButtons.forEach((button) => button.addEventListener('click', () => setLanguage(button.dataset.language)));
  const savedLanguage = localStorage.getItem('feedback-language');
  if (savedLanguage && translations[savedLanguage]) setLanguage(savedLanguage);

  /* ------------------------------------------------- Mobile navigation */
  const nav = $('.nav');
  const toggle = $('.nav__toggle');
  const menu = $('#nav-menu');

  if (toggle && menu) {
    const setOpen = (open) => toggle.setAttribute('aria-expanded', String(open));

    toggle.addEventListener('click', () => setOpen(toggle.getAttribute('aria-expanded') !== 'true'));
    menu.addEventListener('click', (event) => {
      if (event.target.closest('a')) setOpen(false);
    });
    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape') setOpen(false);
    });
    document.addEventListener('click', (event) => {
      if (!nav.contains(event.target)) setOpen(false);
    });
  }

  /* --------------------------------------------------------- Scroll spy */
  const navLinks = $$('#nav-menu a[href^="#"]').filter((a) => a.hash.length > 1);
  const sections = navLinks
    .map((a) => document.getElementById(a.hash.slice(1)))
    .filter(Boolean);

  const updateSpy = () => {
    const line = window.innerHeight * 0.4;
    let current = null;
    for (const section of sections) {
      if (section.getBoundingClientRect().top <= line) current = section;
    }
    for (const link of navLinks) {
      link.classList.toggle('is-active', current !== null && link.hash === `#${current.id}`);
    }
  };

  let ticking = false;
  const onScroll = () => {
    if (ticking) return;
    ticking = true;
    requestAnimationFrame(() => {
      updateSpy();
      ticking = false;
    });
  };

  if (sections.length) {
    window.addEventListener('scroll', onScroll, { passive: true });
    window.addEventListener('resize', onScroll);
    updateSpy();
  }

  /* -------------------------------------------------- Reveal on scroll */
  const reveals = $$('.reveal');
  if ('IntersectionObserver' in window) {
    const observer = new IntersectionObserver((entries, obs) => {
      for (const entry of entries) {
        if (!entry.isIntersecting) continue;
        entry.target.classList.add('is-visible');
        obs.unobserve(entry.target);
      }
    }, { threshold: 0.12, rootMargin: '0px 0px -8% 0px' });
    reveals.forEach((el) => observer.observe(el));
  } else {
    reveals.forEach((el) => el.classList.add('is-visible'));
  }

  if (!supportsDialog) return; // links fall back to opening the media directly

  /* ------------------------------------------------------------ Lightbox */
  const lightbox = $('#lightbox');
  const shots = $$('[data-open-lightbox]');

  if (lightbox && shots.length) {
    const img = $('.lightbox__img', lightbox);
    const caption = $('.lightbox__caption', lightbox);
    let index = 0;
    let scrollPosition = null;
    let opener = null;
    let overflowStyles = null;

    const lockScroll = () => {
      if (!scrollPosition) return;
      overflowStyles = {
        html: document.documentElement.style.overflow
      };
      document.documentElement.style.overflow = 'hidden';
    };

    const restorePosition = () => {
      if (!scrollPosition) return;
      const previousBehavior = document.documentElement.style.scrollBehavior;
      document.documentElement.style.scrollBehavior = 'auto';
      window.scrollTo(scrollPosition.x, scrollPosition.y);
      document.documentElement.style.scrollBehavior = previousBehavior;
    };

    const restoreScroll = () => {
      if (!scrollPosition) return;
      if (overflowStyles) {
        document.documentElement.style.overflow = overflowStyles.html;
        overflowStyles = null;
      }
      restorePosition();
      scrollPosition = null;
    };

    const show = (i) => {
      index = (i + shots.length) % shots.length;
      const link = shots[index];
      const thumb = $('img', link);
      img.src = link.getAttribute('href');
      img.alt = thumb ? thumb.alt : '';
      const label = thumb ? thumb.alt.replace(/^(?:Placeholder screenshot|Przykładowy zrzut):\s*/i, '') : '';
      caption.textContent = `${index + 1} / ${shots.length}${label ? ` — ${label}` : ''}`;
    };

    shots.forEach((link, i) => {
      link.addEventListener('pointerdown', () => {
        scrollPosition = { x: window.scrollX, y: window.scrollY };
      });
      link.addEventListener('click', (event) => {
        event.preventDefault();
        show(i);
        opener = link;
        if (!scrollPosition) scrollPosition = { x: window.scrollX, y: window.scrollY };
        lockScroll();
        lightbox.showModal();
        document.documentElement.style.overflow = 'hidden';
        restorePosition();
      });
    });
    $('[data-prev]', lightbox).addEventListener('click', () => show(index - 1));
    $('[data-next]', lightbox).addEventListener('click', () => show(index + 1));
    lightbox.addEventListener('keydown', (event) => {
      if (event.key === 'ArrowLeft') { event.preventDefault(); show(index - 1); }
      if (event.key === 'ArrowRight') { event.preventDefault(); show(index + 1); }
    });
    lightbox.addEventListener('click', (event) => {
      if (event.target === lightbox) lightbox.close();
    });
    lightbox.addEventListener('close', () => {
      const position = scrollPosition;
      restoreScroll();
      requestAnimationFrame(() => {
        if (!position) return;
        const previousBehavior = document.documentElement.style.scrollBehavior;
        document.documentElement.style.scrollBehavior = 'auto';
        window.scrollTo(position.x, position.y);
        document.documentElement.style.scrollBehavior = previousBehavior;
        opener?.focus({ preventScroll: true });
      });
    });
  }

  /* ------------------------------------------------------------- Trailer */
  const trailer = $('#trailer-dialog');
  const video = trailer ? $('video', trailer) : null;

  if (trailer && video) {
    let trailerScrollPosition = null;
    let trailerOverflow = null;

    const lockTrailerScroll = () => {
      trailerScrollPosition = { x: window.scrollX, y: window.scrollY };
      trailerOverflow = document.documentElement.style.overflow;
      document.documentElement.style.overflow = 'hidden';
    };

    const restoreTrailerScroll = () => {
      if (!trailerScrollPosition) return;
      document.documentElement.style.overflow = trailerOverflow;
      const previousBehavior = document.documentElement.style.scrollBehavior;
      document.documentElement.style.scrollBehavior = 'auto';
      window.scrollTo(trailerScrollPosition.x, trailerScrollPosition.y);
      document.documentElement.style.scrollBehavior = previousBehavior;
      trailerScrollPosition = null;
      trailerOverflow = null;
    };

    $$('[data-open-trailer]').forEach((link) => {
      link.addEventListener('click', (event) => {
        event.preventDefault();
        lockTrailerScroll();
        trailer.showModal();
        document.documentElement.style.overflow = 'hidden';
        video.play().catch((error) => console.error('Unable to autoplay trailer', error));
      });
    });
    trailer.addEventListener('close', () => {
      video.pause();
      video.currentTime = 0;
      requestAnimationFrame(restoreTrailerScroll);
    });
  }

  /* Close buttons shared by both dialogs */
  $$('[data-close]').forEach((button) => {
    button.addEventListener('click', () => button.closest('dialog').close());
  });
})();
