//= require clipboard

(function () {
  // Once per page; the delegated listeners also cover forms loaded later, such as tree records.
  if (AS.mlcPreview) return;
  AS.mlcPreview = true;

  const showStatus = (button, status) => {
    const text = button.querySelector('.mlc-preview__copy-text');
    text.textContent = text.dataset[status];
    AS.announce(text.dataset[status]);
  };

  // clipboard.js listens on document.body, which doesn't exist yet while this runs in <head>.
  document.addEventListener('DOMContentLoaded', () => {
    const clipboard = new ClipboardJS('.mlc-preview__copy');

    clipboard.on('success', event => {
      event.clearSelection();
      showStatus(event.trigger, 'copied');
    });

    clipboard.on('error', event => {
      showStatus(event.trigger, 'copyFailed');
    });
  });

  document.addEventListener(
    'toggle',
    event => {
      if (!event.target.matches('.mlc-preview') || event.target.open) return;

      const text = event.target.querySelector('.mlc-preview__copy-text');
      text.textContent = text.dataset.copy;
    },
    true
  );
})();
