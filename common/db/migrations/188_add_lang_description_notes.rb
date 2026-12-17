require_relative 'utils'

Sequel.migration do
  up do
    unless self.schema(:note).flatten.include?(:language_and_script_of_description_id)
      alter_table(:note) do
        add_column(:language_and_script_of_description_id, Integer, :null => true)
        add_foreign_key([:language_and_script_of_description_id], :language_and_script_of_description, :key => :id)
      end
    end

    if self[:enumeration].filter(:name => 'note_langdescription_type').empty?
      create_enum('note_langdescription_type', ['langdescription'])
    end
  end

  down do
  end
end
