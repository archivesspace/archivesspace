require 'spec_helper'
require_relative 'factories'

describe 'Custom Report Template model' do

  it 'can create a custom report template' do
    template = JSONModel(:custom_report_template).from_hash(
                          {"name": "Template of identifiers",
                           "limit": 10,
                           "data": {fields: {identifier: {include: 1}}}.to_json
                          })

    expect {
      CustomReportTemplate.create_from_json(template) }.not_to raise_error
  end

  it 'rejects a template with only one narrow by date' do
    template = JSONModel(:custom_report_template).from_hash(
                          {"name": "Template with bad dates",
                           "limit": 10,
                           "data": {fields: {create_time: {include: 1, range_start: "2014-06-12"}}}.to_json
                          })

    expect {
      CustomReportTemplate.create_from_json(template) }.to raise_error(Sequel::ValidationFailed)
  end

  it 'displays human-readable enum values for subject source filter' do
    repo = create(:repo, repo_code: "test_enum_#{Time.now.to_i}")
    RequestContext.put(:repo_id, repo.id)
    JSONModel.set_repository(repo.id)

    subject_source_enum = Enumeration.find(name: 'subject_source')
    enum_values = subject_source_enum.enumeration_value.reject { |v| v.suppressed == 1 }.first(2)

    template_data = {
      "custom_record_type" => "subject",
      "fields" => {
        "title" => {"include" => "1"},
        "source" => {
          "include" => "1",
          "values" => enum_values.map(&:id)
        }
      }
    }

    template = JSONModel(:custom_report_template).from_hash({
      "name" => "Subject Report with Source Filter #{Time.now.to_i}",
      "limit" => 10,
      "data" => template_data.to_json
    })

    template_id = CustomReportTemplate.create_from_json(template).id

    mock_job = double('Job')
    allow(mock_job).to receive(:write_output)

    report = CustomReport.new({'template' => template_id.to_s, :repo_id => repo.id}, mock_job, $testdb)

    source_filter = report.info["source"]
    expect(source_filter).to be_a(String)
    expect(source_filter).not_to match(/^\d+/)

    enum_values.each do |enum_val|
      translated_value = I18n.t("enumerations.subject_source.#{enum_val.value}", :default => enum_val.value)
      expect(source_filter).to include(translated_value)
    end

    enum_values.each do |enum_val|
      expect(source_filter).not_to include(enum_val.id.to_s)
    end
  end

  it 'displays human-readable enum values for accession acquisition_type filter' do
    repo = create(:repo, repo_code: "test_accession_enum_#{Time.now.to_i}")
    RequestContext.put(:repo_id, repo.id)
    JSONModel.set_repository(repo.id)

    acquisition_type_enum = Enumeration.find(:name => 'accession_acquisition_type')
    enum_values = acquisition_type_enum.enumeration_value.reject { |v| v.suppressed == 1 }.first(2)

    template_data = {
      "custom_record_type" => "accession",
      "fields" => {
        "title" => {"include" => "1"},
        "acquisition_type" => {
          "include" => "1",
          "values" => enum_values.map(&:id)
        }
      }
    }

    template = JSONModel(:custom_report_template).from_hash({
      "name" => "Accession Report with Acquisition Type Filter #{Time.now.to_i}",
      "limit" => 10,
      "data" => template_data.to_json
    })

    template_id = CustomReportTemplate.create_from_json(template).id

    mock_job = double('Job')
    allow(mock_job).to receive(:write_output)

    report = CustomReport.new({'template' => template_id.to_s, :repo_id => repo.id}, mock_job, $testdb)

    acquisition_filter = report.info["acquisition_type"]
    expect(acquisition_filter).to be_a(String)
    expect(acquisition_filter).not_to match(/^\d+/)

    enum_values.each do |enum_val|
      translated_value = I18n.t("enumerations.accession_acquisition_type.#{enum_val.value}", :default => enum_val.value)
      expect(acquisition_filter).to include(translated_value)
    end

    enum_values.each do |enum_val|
      expect(acquisition_filter).not_to include(enum_val.id.to_s)
    end
  end

  it 'can filter agents by type' do
    repo = create(:repo, repo_code: "test_agent_type_#{Time.now.to_i}")
    RequestContext.put(:repo_id, repo.id)
    JSONModel.set_repository(repo.id)

    template_data = {
      "custom_record_type" => "agent",
      "fields" => {
        "type" => {
          "include" => "1",
          "values" => ["agent_person"]
        }
      }
    }

    template = JSONModel(:custom_report_template).from_hash({
      "name" => "Agent Report with Type Filter #{Time.now.to_i}",
      "limit" => 10,
      "data" => template_data.to_json
    })

    template_id = CustomReportTemplate.create_from_json(template).id

    mock_job = double('Job')
    allow(mock_job).to receive(:write_output)

    expect {
      CustomReport.new({'template' => template_id.to_s, :repo_id => repo.id}, mock_job, $testdb)
    }.not_to raise_error
  end

  it 'can filter assessments by reviewer and shows sort name in report info' do
    repo = create(:repo, repo_code: "test_reviewer_filter_#{Time.now.to_i}")
    RequestContext.put(:repo_id, repo.id)
    JSONModel.set_repository(repo.id)

    user = create(:user)

    template_data = {
      "custom_record_type" => "assessment",
      "fields" => {
        "reviewer" => {
          "include" => "1",
          "values" => [user.username]
        }
      }
    }

    template = JSONModel(:custom_report_template).from_hash({
      "name" => "Assessment Reviewer Filter #{Time.now.to_i}",
      "limit" => 10,
      "data" => template_data.to_json
    })

    template_id = CustomReportTemplate.create_from_json(template).id

    mock_job = double('Job')
    allow(mock_job).to receive(:write_output)

    report = CustomReport.new({'template' => template_id.to_s, :repo_id => repo.id}, mock_job, $testdb)

    reviewer_filter = report.info["reviewer"]
    expect(reviewer_filter).to be_a(String)
    expect(reviewer_filter).not_to be_empty
  end

  it 'includes reviewer names as a column in assessment report results when reviewer field is included' do
    repo = create(:repo, repo_code: "test_reviewer_col_#{Time.now.to_i}")
    RequestContext.put(:repo_id, repo.id)
    JSONModel.set_repository(repo.id)

    reviewer = create(:json_agent_person)
    create(:json_assessment, 'reviewer' => [{'ref' => reviewer.uri}])

    template_data = {
      "custom_record_type" => "assessment",
      "fields" => {
        "reviewer" => { "include" => "1" }
      }
    }

    template = JSONModel(:custom_report_template).from_hash({
      "name" => "Reviewer Column Test #{Time.now.to_i}",
      "limit" => 10,
      "data" => template_data.to_json
    })

    template_id = CustomReportTemplate.create_from_json(template).id

    mock_job = double('Job')
    allow(mock_job).to receive(:write_output)

    report = CustomReport.new({'template' => template_id.to_s, :repo_id => repo.id}, mock_job, $testdb)

    row = report.query.first
    expect(row[:reviewer]).to include(reviewer.names[0]['sort_name'])
  end

  it 'concatenates multiple reviewer names in assessment report results' do
    repo = create(:repo, repo_code: "test_multi_reviewer_#{Time.now.to_i}")
    RequestContext.put(:repo_id, repo.id)
    JSONModel.set_repository(repo.id)

    reviewer1 = create(:json_agent_person)
    reviewer2 = create(:json_agent_person)
    create(:json_assessment, 'reviewer' => [{'ref' => reviewer1.uri}, {'ref' => reviewer2.uri}])

    template_data = {
      "custom_record_type" => "assessment",
      "fields" => {
        "reviewer" => { "include" => "1" }
      }
    }

    template = JSONModel(:custom_report_template).from_hash({
      "name" => "Multi-Reviewer Column Test #{Time.now.to_i}",
      "limit" => 10,
      "data" => template_data.to_json
    })

    template_id = CustomReportTemplate.create_from_json(template).id

    mock_job = double('Job')
    allow(mock_job).to receive(:write_output)

    report = CustomReport.new({'template' => template_id.to_s, :repo_id => repo.id}, mock_job, $testdb)

    row = report.query.first
    expect(row[:reviewer]).to include(reviewer1.names[0]['sort_name'])
    expect(row[:reviewer]).to include(reviewer2.names[0]['sort_name'])
  end

  it 'returns nil reviewer column in assessment report results when assessment has no reviewer' do
    repo = create(:repo, repo_code: "test_no_reviewer_#{Time.now.to_i}")
    RequestContext.put(:repo_id, repo.id)
    JSONModel.set_repository(repo.id)

    create(:json_assessment, 'reviewer' => [])

    template_data = {
      "custom_record_type" => "assessment",
      "fields" => {
        "reviewer" => { "include" => "1" }
      }
    }

    template = JSONModel(:custom_report_template).from_hash({
      "name" => "No Reviewer Column Test #{Time.now.to_i}",
      "limit" => 10,
      "data" => template_data.to_json
    })

    template_id = CustomReportTemplate.create_from_json(template).id

    mock_job = double('Job')
    allow(mock_job).to receive(:write_output)

    report = CustomReport.new({'template' => template_id.to_s, :repo_id => repo.id}, mock_job, $testdb)

    row = report.query.first
    expect(row[:reviewer]).to be_nil
  end

  describe 'a saved template that uses a field that is no longer available' do
    let(:mock_job) { double('Job', write_output: nil) }
    let(:title) { "Accession with removed report field #{Time.now.to_i}" }
    let(:report) do
      repo = create(:repo, repo_code: "test_removed_field_#{Time.now.to_i}")
      RequestContext.put(:repo_id, repo.id)
      JSONModel.set_repository(repo.id)

      create(:json_accession, 'title' => title)

      template_data = {
        "custom_record_type" => "accession",
        "fields" => {
          "title" => { "include" => "1" },
          "removed_field" => { "include" => "1", "values" => ["eng"] },
          "unused_removed_field" => {}
        },
        "sort_by" => "removed_field"
      }

      template = JSONModel(:custom_report_template).from_hash({
        "name" => "Removed Field Test #{Time.now.to_i}",
        "limit" => 10,
        "data" => template_data.to_json
      })

      template_id = CustomReportTemplate.create_from_json(template).id

      CustomReport.new({'template' => template_id.to_s, :repo_id => repo.id}, mock_job, $testdb)
    end

    it 'still runs without the removed field' do
      expect(report.query.map { |row| row[:record_title] }).to eq([title])
    end

    it 'tells the user the removed field was skipped' do
      report

      expect(mock_job).to have_received(:write_output)
        .with("The field 'removed_field' is no longer available for Accessions and was skipped.")
      expect(mock_job).to have_received(:write_output)
        .with("The sort field 'removed_field' is no longer available for Accessions and was skipped.")
    end

    it 'says nothing about a removed field the template does not use' do
      report

      expect(mock_job).not_to have_received(:write_output).with(/unused_removed_field/)
    end
  end

end
