//= require agents.cross_repo_delete_confirm

$(document).on('shown.bs.modal', function () {
  const confirmButton = document.querySelector(
    '#confirmButton.agent-bulk-cross-repo-check'
  );
  const trigger = document.querySelector('[data-cross-repo-check-url]');
  const template = document.getElementById('agentBulkCrossRepoWarning');

  if (!confirmButton || !trigger || !template) {
    return;
  }

  confirmButton.disabled = true;

  const spinner = document.createElement('span');
  spinner.className = 'spinner-border spinner-border-sm mr-1';
  spinner.setAttribute('aria-hidden', 'true');
  confirmButton.prepend(spinner);

  const liveRegion = document.createElement('div');
  liveRegion.setAttribute('aria-live', 'polite');
  confirmButton
    .closest('.modal-content')
    .querySelector('.modal-body')
    .appendChild(liveRegion);

  // search.js stores the selection in jQuery's data store, not a DOM attribute
  const recordUris = ($(trigger).data('form-data') || {}).record_uris || [];
  const query = new URLSearchParams();
  recordUris.forEach(uri => query.append('record_uris[]', uri));

  const showWarning = function (titles) {
    const warning = template.content.firstElementChild.cloneNode(true);
    const list = warning.querySelector('.agent-bulk-cross-repo-list');

    if (titles) {
      titles.forEach(title => {
        const item = document.createElement('li');
        item.textContent = title;
        list.appendChild(item);
      });
      warning.querySelector('.agent-bulk-cross-repo-check-failed').remove();
    } else {
      list.remove();
      warning.querySelector('.agent-bulk-cross-repo-found').remove();
    }

    liveRegion.replaceChildren(warning);
    AS.gateAgentCrossRepoDelete(
      confirmButton,
      warning.querySelector('#agentCrossRepoConfirm')
    );
  };

  fetch(`${trigger.dataset.crossRepoCheckUrl}?${query}`, {
    headers: { Accept: 'application/json' },
  })
    .then(response => (response.ok ? response.json() : Promise.reject()))
    .then(
      flagged => {
        if (flagged.length === 0) {
          confirmButton.disabled = false;
        } else {
          showWarning(flagged.map(agent => agent.title));
        }
      },
      () => showWarning(null)
    )
    .finally(() => spinner.remove());
});
