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

  /* --------------------------------------- Deferred merchant sprite sheets */
  const cast = $('#cast');
  if (cast && 'IntersectionObserver' in window) {
    const near = new IntersectionObserver((entries, obs) => {
      if (entries.some((entry) => entry.isIntersecting)) {
        cast.classList.add('is-near');
        obs.disconnect();
      }
    }, { rootMargin: '600px 0px' });
    near.observe(cast);
  } else if (cast) {
    cast.classList.add('is-near');
  }

  if (!supportsDialog) return; // links fall back to opening the media directly

  /* ------------------------------------------------------------ Lightbox */
  const lightbox = $('#lightbox');
  const shots = $$('[data-open-lightbox]');

  if (lightbox && shots.length) {
    const img = $('.lightbox__img', lightbox);
    const caption = $('.lightbox__caption', lightbox);
    let index = 0;

    const show = (i) => {
      index = (i + shots.length) % shots.length;
      const link = shots[index];
      const thumb = $('img', link);
      img.src = link.getAttribute('href');
      img.alt = thumb ? thumb.alt : '';
      const label = thumb ? thumb.alt.replace(/^Placeholder screenshot:\s*/i, '') : '';
      caption.textContent = `${index + 1} / ${shots.length}${label ? ` — ${label}` : ''}`;
    };

    shots.forEach((link, i) => {
      link.addEventListener('click', (event) => {
        event.preventDefault();
        show(i);
        lightbox.showModal();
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
  }

  /* ------------------------------------------------------------- Trailer */
  const trailer = $('#trailer-dialog');
  const video = trailer ? $('video', trailer) : null;

  if (trailer && video) {
    $$('[data-open-trailer]').forEach((link) => {
      link.addEventListener('click', (event) => {
        event.preventDefault();
        trailer.showModal();
        video.play().catch(() => { /* autoplay refused: the controls are there */ });
      });
    });
    trailer.addEventListener('close', () => {
      video.pause();
      video.currentTime = 0;
    });
  }

  /* Close buttons shared by both dialogs */
  $$('[data-close]').forEach((button) => {
    button.addEventListener('click', () => button.closest('dialog').close());
  });
})();
