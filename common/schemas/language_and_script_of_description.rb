{
  :schema => {
    "$schema" => "http://www.archivesspace.org/archivesspace.json",
    "version" => 1,
    "type" => "object",

    "properties" => {
      "language"   => {"type" => "string", "dynamic_enum" => "language_iso639_2", "ifmissing" => "error"},
      "script"     => {"type" => "string", "dynamic_enum" => "script_iso15924", "ifmissing" => "error"},
      "is_primary" => {"type" => "boolean", "default" => false},
      "notes" => {
        "type" => "array",
        "items" => {"type" => "JSONModel(:note_langdescription) object"},
        "maxItems" => 1,
      },
    },
  },
}
