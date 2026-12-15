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

  function titleHeight(stickyTitle) {
    const { display } = stickyTitle.style;
    stickyTitle.style.display = 'block';
    const height = stickyTitle.offsetHeight;
    stickyTitle.style.display = display;
    return height;
  }

  function init() {
    resizeObserver?.disconnect();
    resizeObserver = null;
    checkStuck = null;

    const stickyToolbar = document.querySelector('.sticky-record-toolbar');
    const heading = document.querySelector('.record-pane h2');
    if (!stickyToolbar || !heading) return;

    let stickyTitle = stickyToolbar.querySelector(
      '.sticky-record-toolbar__title'
    );
    if (!stickyTitle) {
      stickyTitle = document.createElement('div');
      stickyTitle.className =
        'sticky-record-toolbar__title h2 m-0 text-truncate bg-white shadow-sm';
      stickyTitle.setAttribute('aria-hidden', 'true');
      stickyToolbar.appendChild(stickyTitle);
    }

    const copy = heading.cloneNode(true);
    copy.querySelectorAll('[id]').forEach(el => el.removeAttribute('id'));
    stickyTitle.replaceChildren(...copy.childNodes);
    stickyTitle.title = AS.normalizedText(heading);

    const root = document.documentElement;
    const messages = document.querySelector('.record-pane > .form-messages');
    let offset = 0;

    // Measured rather than observed: an IntersectionObserver misses jumps
    // that carry the heading from below the viewport to above the toolbar
    checkStuck = () => {
      stickyToolbar.classList.toggle(
        'is-stuck',
        heading.getBoundingClientRect().bottom <= offset
      );
    };

    const update = () => {
      const top = parseFloat(getComputedStyle(stickyToolbar).top) || 0;
      const newOffset =
        top + stickyToolbar.offsetHeight + titleHeight(stickyTitle);
      if (newOffset !== offset) {
        offset = newOffset;
        root.style.setProperty('--sticky-record-offset', `${offset}px`);
      }

      root.style.setProperty(
        '--sticky-record-scroll-padding',
        `${offset + (messages?.offsetHeight ?? 0)}px`
      );
      syncScrollSpy();
      checkStuck();
    };

    resizeObserver = new ResizeObserver(update);
    resizeObserver.observe(stickyToolbar);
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
