Feature: MLC content display

  Background:
    Given an administrator user is logged in
    Given a Resource has been created

  @mlc_enabled
  Scenario: Current Language selector from edit mode resource toolbar
    Given a second language of description has been added to the Resource
      And the Resource is opened in edit mode
     When the user opens the Current Language dropdown
     Then the user sees the "English" option in the Current Language dropdown
      And the user sees the "German" option in the Current Language dropdown

  @mlc_enabled
  Scenario: Current Language dropdown shows the selected language
    Given a second language of description has been added to the Resource
      And the Resource is opened in edit mode
     Then the Current Language dropdown shows "English"
     When the user switches the Current Language to "German"
     Then the Current Language dropdown shows "German"

  Scenario Outline: MLC default language preview appears on mlc content fields
    Given the Resource is opened in edit mode
     Then the user sees the MLC default language preview below the "<record_type>" "<field>" field
      And the MLC default language preview below the "<record_type>" "<field>" field shows "Show SPA"
      And the MLC default language preview content below the "<record_type>" "<field>" field is hidden
      And the user sees a globe icon on the "<record_type>" "<field>" label

        Examples:
          | record_type | field                         |
          | resource    | title                         |
          | resource    | finding_aid_title             |
          | resource    | finding_aid_subtitle          |
          | resource    | finding_aid_author            |
          | resource    | finding_aid_sponsor           |
          | resource    | finding_aid_edition_statement |
          | resource    | finding_aid_series_statement  |
          | resource    | finding_aid_note              |
          | resource    | repository_processing_note    |
          | resource    | finding_aid_filing_title      |

  Scenario: MLC default language preview can be expanded, copied, and collapsed
    Given the Resource is opened in edit mode
     When the user clicks the MLC default language preview toggle below the "resource" "title" field
     Then the MLC default language preview below the "resource" "title" field shows "Hide SPA"
      And the MLC default language preview content below the "resource" "title" field is visible
     When the user clicks the copy button in the MLC default language preview below the "resource" "title" field
     Then the copy button in the MLC default language preview below the "resource" "title" field shows "Copied"
     When the user clicks the MLC default language preview toggle below the "resource" "title" field
     Then the MLC default language preview below the "resource" "title" field shows "Show SPA"
     When the user clicks the MLC default language preview toggle below the "resource" "title" field
     Then the copy button in the MLC default language preview below the "resource" "title" field shows "Copy"

  @mlc_enabled
  Scenario: Current Language selector from view mode resource toolbar
    Given a second language of description has been added to the Resource
      And the Resource is opened in the view mode
     When the user opens the Current Language dropdown
     Then the user sees the "English" option in the Current Language dropdown
      And the user sees the "German" option in the Current Language dropdown

  Scenario Outline: MLC badge does not appear in read mode
    Given the Resource is opened in the view mode
     Then the user should not see the MLC default language preview below the "<record_type>" "<field>" field
      And the user should not see a globe icon on the "<record_type>" "<field>" label

        Examples:
          | record_type | field                         |
          | resource    | title                         |
          | resource    | finding_aid_title             |
          | resource    | finding_aid_subtitle          |
          | resource    | finding_aid_author            |
          | resource    | finding_aid_sponsor           |
          | resource    | finding_aid_edition_statement |
          | resource    | finding_aid_series_statement  |
          | resource    | finding_aid_note              |
          | resource    | repository_processing_note    |
          | resource    | finding_aid_filing_title      |

  @mlc_enabled
  Scenario: Current language badge appears on all subrecords when mlc enabled
    Given a second language of description has been added to the Resource
      And the Resource is opened in edit mode
     Then the user should see language badges on all subrecords

  Scenario: Current Language selector does not appear when mlc disabled
    Given the Resource is opened in edit mode
     Then the user should not see the Current Language dropdown

  Scenario: Current language badge does not appear when mlc disabled
    Given the Resource is opened in edit mode
     Then the user should not see a language badge
