AS.gateAgentCrossRepoDelete = function (confirmButton, checkbox) {
  confirmButton.disabled = true;
  checkbox.addEventListener('change', function () {
    confirmButton.disabled = !checkbox.checked;
  });
};

$(document).on('shown.bs.modal', function () {
  const confirmButton = document.querySelector(
    '#confirmButton.agent-cross-repo-delete'
  );
  const checkbox = document.getElementById('agentCrossRepoConfirm');

  if (!confirmButton || !checkbox) {
    return;
  }

  AS.gateAgentCrossRepoDelete(confirmButton, checkbox);
});
