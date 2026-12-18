Feature: Resource Language of Description notes

  Background:
    Given an administrator user is logged in
      And a Resource has been created

  Scenario: Add a note to a Language of Description
    Given the Resource is opened in edit mode
     When the user adds the note "Described in English." to Language of Description 1
      And the user clicks on "Save Resource"
     Then the "Resource" updated message is displayed
      And Language of Description 1 has the note "Described in English."
     When the Resource is opened in the view mode
     Then the user sees the Language of Description note "Described in English."

  Scenario: A Language of Description has at most one note, which can be removed
    Given the Resource is opened in edit mode
     When the user adds the note "Described in English." to Language of Description 1
     Then the 'Add Language of Description Note' button of Language of Description 1 is disabled
     When the user clicks on "Save Resource"
     Then the "Resource" updated message is displayed
      And the 'Add Language of Description Note' button of Language of Description 1 is disabled
     When the user removes the note from Language of Description 1
      And the user clicks on "Confirm Removal"
     Then the 'Add Language of Description Note' button of Language of Description 1 is enabled
     When the user clicks on "Save Resource"
     Then the "Resource" updated message is displayed
      And the 'Add Language of Description Note' button of Language of Description 1 is enabled

  @mlc_enabled
  Scenario: Each Language of Description keeps its own note when edited in a non-primary language
    Given a second language of description has been added to the Resource
      And the Resource is opened in edit mode
     When the user switches the Current Language to "German"
      And the user fills in "Title" with "Deutscher Titel"
      And the user adds the note "English note" to Language of Description 1
      And the user adds the note "German note" to Language of Description 2
      And the user clicks on "Save Resource"
     Then the "Resource" updated message is displayed
      And Language of Description 1 has the note "English note"
      And Language of Description 2 has the note "German note"
