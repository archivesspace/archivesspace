(function () {
  const announced = new WeakSet();

  function announce(messages) {
    if (announced.has(messages)) return;
    announced.add(messages);

    const text = Array.from(messages.querySelectorAll('.alert'))
      .map(alert => alert.dataset.announce || AS.normalizedText(alert))
      .filter(Boolean)
      .join('. ');

    AS.announce(text);
  }

  function init() {
    document.querySelectorAll('.form-messages').forEach(announce);
  }

  document.addEventListener('DOMContentLoaded', init);
  $(document).on('loadedrecordform.aspace', init);
})();
