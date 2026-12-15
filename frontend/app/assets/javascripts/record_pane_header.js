(function () {
  let resizeObserver = null;
  let checkStuck = null;
  let frameRequested = false;
  let scrollSpyOffset = null;

  // Highlight the sidebar section that lands below the sticky area, not the
  // one hidden behind it. Bootstrap 4 reads the offset only on creation.
  function syncScrollSpy() {
    const offset =
      (parseFloat(
        getComputedStyle(document.documentElement).scrollPaddingTop
      ) || 0) + 10;
    if (offset === scrollSpyOffset) return;
    scrollSpyOffset = offset;
    const $body = $(document.body);
    if ($body.data('bs.scrollspy')) $body.scrollspy('dispose');
    $body.scrollspy({ target: document.body.dataset.target, offset });
  }

  // `extra` is the bottom padding beyond the top padding: whitespace under the
  // title text, not part of the heading's height.
  function titleMetrics(stuckTitle) {
    const { display } = stuckTitle.style;
    stuckTitle.style.display = 'block';
    const style = getComputedStyle(stuckTitle);
    const height = stuckTitle.offsetHeight;
    const extra =
      parseFloat(style.paddingBottom) - parseFloat(style.paddingTop) || 0;
    stuckTitle.style.display = display;
    return { height, extra };
  }

  function init() {
    resizeObserver?.disconnect();
    resizeObserver = null;
    checkStuck = null;

    const paneHeader = document.querySelector('.record-pane-header');
    const heading = document.querySelector('.record-pane h2');
    if (!paneHeader || !heading) return;

    let stuckTitle = paneHeader.querySelector('.record-pane-header__title');
    if (!stuckTitle) {
      stuckTitle = document.createElement('div');
      stuckTitle.className =
        'record-pane-header__title h2 m-0 text-truncate bg-white shadow-sm';
      stuckTitle.setAttribute('aria-hidden', 'true');
      paneHeader.appendChild(stuckTitle);
    }

    const copy = heading.cloneNode(true);
    copy.querySelectorAll('[id]').forEach(el => el.removeAttribute('id'));
    stuckTitle.replaceChildren(...copy.childNodes);
    stuckTitle.title = AS.normalizedText(heading);

    const root = document.documentElement;
    const messages = document.querySelector('.record-pane > .form-messages');
    let offset = 0;
    let stuckOffset = 0;

    // Measured rather than observed: an IntersectionObserver misses jumps
    // that carry the heading from below the viewport to above the toolbar
    checkStuck = () => {
      paneHeader.classList.toggle(
        'is-stuck',
        heading.getBoundingClientRect().bottom <= stuckOffset
      );
    };

    const update = () => {
      const top = parseFloat(getComputedStyle(paneHeader).top) || 0;
      const metrics = titleMetrics(stuckTitle);
      const newOffset = top + paneHeader.offsetHeight + metrics.height;
      // Swap in the title as the heading passes under the title text, not
      // under the whitespace below it, so the title text doesn't jump up
      stuckOffset = newOffset - metrics.extra;
      if (newOffset !== offset) {
        offset = newOffset;
        root.style.setProperty('--record-pane-header-offset', `${offset}px`);
      }

      root.style.setProperty(
        '--record-pane-header-scroll-padding',
        `${offset + (messages?.offsetHeight ?? 0)}px`
      );
      syncScrollSpy();
      checkStuck();
    };

    resizeObserver = new ResizeObserver(update);
    resizeObserver.observe(paneHeader);
    if (messages) resizeObserver.observe(messages);
  }

  window.addEventListener(
    'scroll',
    () => {
      if (!checkStuck || frameRequested) return;
      frameRequested = true;
      requestAnimationFrame(() => {
        frameRequested = false;
        checkStuck?.();
      });
    },
    { passive: true }
  );

  document.addEventListener('DOMContentLoaded', init);
  $(document).on('loadedrecordform.aspace', init);
})();
