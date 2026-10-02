(function () {
  /**
   * Speaks a message through the persistent live regions in the layout.
   * Polite for user-initiated outcomes; assertive for changes the user
   * didn't cause (e.g. another user editing the record).
   */
  AS.announce = function (text, { assertive = false } = {}) {
    const region = document.getElementById(
      assertive ? 'as-announcer-assertive' : 'as-announcer-polite'
    );
    if (!region || !text) return;

    // Clear first so an identical repeat message is still announced
    region.textContent = '';
    requestAnimationFrame(() => {
      region.textContent = text;
    });
  };

  AS.normalizedText = function (el) {
    return el.textContent.replace(/\s+/g, ' ').trim();
  };
})();
