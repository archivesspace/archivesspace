Feature: MLC content display

  Background:
    Given an administrator user is logged in
      And a Digital Object has been created

  @mlc_enabled
  Scenario: Current Language selector from edit mode resource toolbar
    Given a second language of description has been added to the Digital Object
      And the Digital Object is opened in edit mode
     When the user opens the Current Language dropdown
     Then the user sees the "English" option in the Current Language dropdown
      And the user sees the "German" option in the Current Language dropdown

  Scenario Outline: MLC default language preview appears on mlc content fields
    Given the Digital Object is opened in edit mode
     Then the user sees the MLC default language preview below the "<record_type>" "<field>" field
      And the MLC default language preview below the "<record_type>" "<field>" field shows "Show SPA"
      And the MLC default language preview content below the "<record_type>" "<field>" field is hidden
      And the user sees a globe icon on the "<record_type>" "<field>" label

        Examples:
          | record_type    | field |
          | digital_object | title |

  @mlc_enabled
  Scenario: Current Language selector from view mode resource toolbar
    Given a second language of description has been added to the Digital Object
      And the Digital Object is opened in the view mode
     When the user opens the Current Language dropdown
     Then the user sees the "English" option in the Current Language dropdown
      And the user sees the "German" option in the Current Language dropdown

  Scenario Outline: MLC badge does not appear in read mode
    Given the Digital Object is opened in the view mode
     Then the user should not see the MLC default language preview below the "<record_type>" "<field>" field
      And the user should not see a globe icon on the "<record_type>" "<field>" label

        Examples:
          | record_type    | field |
          | digital_object | title |

  @mlc_enabled
  Scenario: Current language badge appears on all subrecords when mlc enabled
    Given a second language of description has been added to the Digital Object
      And the Digital Object is opened in edit mode
     Then the user should see language badges on all subrecords

  Scenario: Current Language selector does not appear when mlc disabled
    Given the Digital Object is opened in edit mode
     Then the user should not see the Current Language dropdown

  Scenario: Current language badge does not appear when mlc disabled
    Given the Digital Object is opened in edit mode
     Then the user should not see a language badge
