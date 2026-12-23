# frozen_string_literal: true

require 'spec_helper'
require 'rails_helper'

describe JobsHelper do
  describe '#job_download_files' do
    def job_with(job_type, job_data)
      job = JSONModel(:job).from_hash({ uri: '/jobs/1', job_type: job_type })
      allow(job).to receive(:job).and_return(job_data)
      job
    end

    it 'pairs each file with the extension of its original filename' do
      job = job_with('import_job', { 'filenames' => ['ead.xml', 'data.CSV'] })

      expect(helper.job_download_files(job, [10, 11])).to eq([[10, '.xml'], [11, '.CSV']])
    end

    it 'gives no extension to a filename that has none' do
      job = job_with('import_job', { 'filenames' => ['myEAD', '.xml'] })

      expect(helper.job_download_files(job, [10, 11])).to eq([[10, nil], [11, nil]])
    end

    it 'gives no extension to files without a matching filename' do
      job = job_with('import_job', { 'filenames' => ['ead.xml'] })

      expect(helper.job_download_files(job, [10, 11])).to eq([[10, '.xml'], [11, nil]])
    end

    it 'uses the single filename of jobs that record one' do
      job = job_with('top_container_linker_job', { 'filename' => 'links.csv' })

      expect(helper.job_download_files(job, [3])).to eq([[3, '.csv']])
    end

    it 'gives no extension to jobs that record no filenames' do
      job = job_with('report_job', { 'format' => 'csv' })

      expect(helper.job_download_files(job, [5])).to eq([[5, nil]])
    end

    it 'hides the uploaded spreadsheet of a bulk import once its report exists' do
      job = job_with('bulk_import_job', { 'filename' => 'sheet.xlsx', 'format' => 'csv' })

      # the report must not inherit the spreadsheet's extension
      expect(helper.job_download_files(job, [1, 2])).to eq([[2, nil]])
    end

    it 'keeps the uploaded spreadsheet of a bulk import when it is the only file' do
      job = job_with('bulk_import_job', { 'filename' => 'sheet.xlsx', 'format' => 'csv' })

      expect(helper.job_download_files(job, [1])).to eq([[1, '.xlsx']])
    end
  end

  describe 'staff links behind a frontend proxy' do
    def proxy_url(url)
      allow(AppConfig).to receive(:[]).and_call_original
      allow(AppConfig).to receive(:[]).with(:frontend_proxy_url).and_return(url)
    end

    before do
      proxy_url('https://our.custom.domain/staff')
    end

    describe '#job_file_link' do
      it 'keeps the proxy path on the absolute file route stored by the indexer' do
        expect(helper.job_file_link('/jobs/15/file/16', 'ead.xml'))
          .to eq('https://our.custom.domain/staff/jobs/15/file/16?ext=.xml')
      end

      it 'keeps a single proxy path when the configured URL already ends with a slash' do
        proxy_url('https://our.custom.domain/staff/')

        expect(helper.job_file_link('/jobs/15/file/16', 'ead.xml'))
          .to eq('https://our.custom.domain/staff/jobs/15/file/16?ext=.xml')
      end

      it 'keeps every segment of a nested proxy path' do
        proxy_url('https://our.custom.domain/aspace/staff')

        expect(helper.job_file_link('/jobs/15/file/16', 'ead.xml'))
          .to eq('https://our.custom.domain/aspace/staff/jobs/15/file/16?ext=.xml')
      end

      it 'keeps a proxy path that has the same name as the first segment of the route' do
        proxy_url('https://our.custom.domain/jobs')

        expect(helper.job_file_link('/jobs/15/file/16', 'ead.xml'))
          .to eq('https://our.custom.domain/jobs/jobs/15/file/16?ext=.xml')
      end

      it 'keeps the configured host and port and leaves a deployment with no path unchanged' do
        proxy_url('http://localhost:8080')

        expect(helper.job_file_link('/jobs/15/file/16', 'ead.xml'))
          .to eq('http://localhost:8080/jobs/15/file/16?ext=.xml')
      end

      it 'keeps a port on a proxy URL that also has a path' do
        proxy_url('https://ex.edu:8443/staff')

        expect(helper.job_file_link('/jobs/15/file/16', 'ead.xml'))
          .to eq('https://ex.edu:8443/staff/jobs/15/file/16?ext=.xml')
      end

      it 'accepts a file route that is already relative' do
        expect(helper.job_file_link('jobs/15/file/16', 'ead.xml'))
          .to eq('https://our.custom.domain/staff/jobs/15/file/16?ext=.xml')
      end

      it 'preserves the extension characters, including case' do
        expect(helper.job_file_link('/jobs/2/file/9', 'data.CSV'))
          .to eq('https://our.custom.domain/staff/jobs/2/file/9?ext=.CSV')
      end

      it 'omits the extension query when the filename has none' do
        expect(helper.job_file_link('/jobs/15/file/16', 'myEAD'))
          .to eq('https://our.custom.domain/staff/jobs/15/file/16')
      end

      it 'does not treat a leading-dot filename as an extension' do
        expect(helper.job_file_link('/jobs/15/file/16', '.xml'))
          .to eq('https://our.custom.domain/staff/jobs/15/file/16')
      end

      it 'omits the extension query when the filename is missing' do
        expect(helper.job_file_link('/jobs/15/file/16', nil))
          .to eq('https://our.custom.domain/staff/jobs/15/file/16')
      end

      it 'omits the extension query when the indexed label is the file route itself' do
        expect(helper.job_file_link('/jobs/15/file/16', '/jobs/15/file/16'))
          .to eq('https://our.custom.domain/staff/jobs/15/file/16')
      end

      it 'encodes reserved characters in the extension query' do
        expect(helper.job_file_link('/jobs/15/file/16', 'report.x&y'))
          .to eq('https://our.custom.domain/staff/jobs/15/file/16?ext=.x%26y')
      end
    end

    describe '#link_for_resource' do
      it 'keeps the proxy path and the tree fragment for a resource cited by a job' do
        expect(helper.link_for_resource('/repositories/2/resources/34'))
          .to eq('https://our.custom.domain/staff/resources/34/edit#tree::resource_34')
      end

      it 'keeps the same absolute resource URL when the proxy URL has no path' do
        proxy_url('http://localhost:8080')

        expect(helper.link_for_resource('/repositories/2/resources/34'))
          .to eq('http://localhost:8080/resources/34/edit#tree::resource_34')
      end

      it 'keeps a proxy path that is already written with a trailing slash' do
        proxy_url('https://our.custom.domain/staff/')

        expect(helper.link_for_resource('/repositories/2/resources/34'))
          .to eq('https://our.custom.domain/staff/resources/34/edit#tree::resource_34')
      end
    end
  end
end
