Feature: MLC content display

  Background:
    Given an administrator user is logged in
      And a Resource with an Archival Object has been created

  @mlc_enabled
  Scenario: Current Language dropdown shows the selected language on an Archival Object
    Given a second language of description has been added to the Resource
      And the Resource is opened in edit mode
     When the user switches the Current Language to "German"
      And the user selects the Archival Object in edit mode
     Then the Current Language dropdown shows "German"

  Scenario Outline: MLC badge appears on fields marked with mlc_content_badge across form contexts
    Given the Resource is opened in edit mode
      And the user selects the Archival Object in edit mode
     Then the user sees the MLC default language preview below the "<record_type>" "<field>" field
      And the MLC default language preview below the "<record_type>" "<field>" field shows "Show SPA"
      And the MLC default language preview content below the "<record_type>" "<field>" field is hidden
      And the user sees a globe icon on the "<record_type>" "<field>" label

        Examples:
          | record_type     | field |
          | archival_object | title |

  Scenario Outline: MLC badge does not appear in read mode
    Given the Resource is opened in the view mode
      And the user selects the Archival Object in view mode
     Then the user should not see the MLC default language preview below the "<record_type>" "<field>" field
      And the user should not see a globe icon on the "<record_type>" "<field>" label

        Examples:
          | record_type     | field |
          | archival_object | title |

  @mlc_enabled
  Scenario: Current language badge appears on all subrecords when mlc enabled
    Given a second language of description has been added to the Resource
      And the Resource is opened in edit mode
      And the user selects the Archival Object in edit mode
     Then the user should see language badges on all subrecords

  Scenario: Current language badge does not appear when mlc disabled
    Given the Resource is opened in edit mode
      And the user selects the Archival Object in edit mode
     Then the user should not see a language badge
