(function () {
  let resizeObserver = null;
  let checkStuck = null;
  let frameRequested = false;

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
      // .h2 gives it the page heading's size without adding a second <h2>
      stickyTitle.className =
        'sticky-record-toolbar__title h2 m-0 px-2 py-1 text-truncate bg-white shadow-sm';
      stickyTitle.setAttribute('aria-hidden', 'true');
      stickyToolbar.appendChild(stickyTitle);
    }

    const copy = heading.cloneNode(true);
    copy.querySelectorAll('[id]').forEach(el => el.removeAttribute('id'));
    stickyTitle.replaceChildren(...copy.childNodes);
    stickyTitle.title = AS.normalizedText(heading);

    const root = document.documentElement;
    const messages = document.querySelector('.record-pane > .form-messages');
    let toolbarHeight = null;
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
      // Messages stick below the toolbar and the sticky record title
      if (stickyToolbar.offsetHeight !== toolbarHeight) {
        toolbarHeight = stickyToolbar.offsetHeight;
        offset = toolbarHeight + titleHeight(stickyTitle);
        root.style.setProperty('--sticky-record-offset', `${offset}px`);
      }

      root.style.setProperty(
        '--sticky-record-scroll-padding',
        `${offset + (messages?.offsetHeight ?? 0)}px`
      );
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
