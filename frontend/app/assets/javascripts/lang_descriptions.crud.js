//= require representativemembers.js

$(function () {
  $(document).on('subrecordcreated.aspace', function (event, object_name) {
    if (object_name === 'lang_description') {
      // If this is the first lang_description subrecord, then make sure it's set as primary
      const langDescriptions = document.querySelector(
        '#resource_lang_descriptions_, #accession_lang_descriptions_, #digital_object_lang_descriptions_'
      );
      const ul = langDescriptions.querySelector('ul');
      if (ul.children.length === 1) {
        const toggle = langDescriptions.querySelector(
          '.is-representative-toggle'
        );
        const isPrimary = langDescriptions.querySelector(
          'input[id$="_is_primary_"]'
        );
        const alreadyPrimary = isPrimary?.value === '1';

        if (toggle && !alreadyPrimary) {
          toggle.click();
        }
      }
    }
  });

  const MAX_NOTES_PER_LANG_DESCRIPTION = 1;

  const syncAddNoteButtons = () => {
    document
      .querySelectorAll('section.notes-form[id="lang_description_notes"]')
      .forEach(section => {
        const list = section.querySelector('.subrecord-form-list');
        const noteCount = list ? list.children.length : 0;
        const addButton = section.querySelector('[data-action="add notes"]');
        if (addButton) {
          addButton.disabled = noteCount >= MAX_NOTES_PER_LANG_DESCRIPTION;
        }
      });
  };

  $(document).on(
    'loadedrecordform.aspace subrecordcreated.aspace subrecorddeleted.aspace',
    syncAddNoteButtons
  );
});
