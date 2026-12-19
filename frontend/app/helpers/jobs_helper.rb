module JobsHelper
  def file_label(job_type)
    if job_type == "print_to_pdf_job"
      I18n.t("actions.download_pdf")
    elsif job_type == "report_job"
      I18n.t("actions.download_report")
    elsif job_type == "bulk_import_job"
      I18n.t("actions.download_bulk_import_report")
    else
      "File"
    end
  end

  def job_download_files(job, file_ids)
    filenames = (job.job['filenames'] || [job.job['filename']]).compact.dup

    files = file_ids.map do |file_id|
      ext = File.extname(filenames.shift.to_s)
      [file_id, ext.blank? ? nil : ext]
    end

    # Bulk import lists its uploaded spreadsheet first and report second;
    # only the report is offered for download.
    files.shift if job['job_type'] == 'bulk_import_job' && files.length == 2

    files
  end

  def badge_class_for_status(status)
    if status === "running"
      "badge badge-info"
    elsif status === "completed"
      "text-success"
    elsif status === "queued"
      "badge badge-warning"
    elsif status === "failed"
      "badge badge-important"
    elsif status === "canceled"
      "text-error"
    else
      ""
    end
  end

  def is_global_record?(json_model)
    json_model.match?(/agent|location|subject/)
  end

  def job_file_link(path, filename)
    ext = File.extname(filename.to_s)
    url = staff_url(path)
    ext.empty? ? url : "#{url}?ext=#{ERB::Util.url_encode(ext)}"
  end

  def link_for_resource(uri)
    id = JSONModel(:resource).id_for(uri)
    staff_url("resources/#{id}/edit#tree::resource_#{id}")
  end

  private

  # ANW-2621: URI.join drops the proxy path (e.g. /staff) when the path starts with "/",
  # as the job file routes stored by the indexer do, so append to the proxy URL instead.
  def staff_url(path)
    "#{AppConfig[:frontend_proxy_url].to_s.sub(%r{/+\z}, '')}/#{path.to_s.sub(%r{\A/+}, '')}"
  end
end
