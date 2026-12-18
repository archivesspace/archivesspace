Feature: Accession Language of Description notes

  Background:
    Given an administrator user is logged in
      And an Accession has been created

  Scenario: Accession Languages of Description cannot have notes
     When the Accession is opened in edit mode
     Then the 'Add Language of Description Note' button is not present on the page
