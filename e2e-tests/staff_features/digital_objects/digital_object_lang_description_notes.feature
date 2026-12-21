Feature: Digital Object Language of Description notes

  Background:
    Given an administrator user is logged in
      And a Digital Object has been created

  Scenario: Digital Object Languages of Description cannot have notes
     When the Digital Object is opened in edit mode
     Then the 'Add Language of Description Note' button is not present on the page
