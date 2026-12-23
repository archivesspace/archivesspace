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

  INDEXED_JOB_FILE_ROUTE = %r{\A/jobs/(?<job_id>\d+)/file/(?<file_id>\d+)\z}

  def indexed_job_file_path(route, filename)
    ids = route.match(INDEXED_JOB_FILE_ROUTE)
    ext = File.extname(filename.to_s)

    url_for(controller: :jobs, action: :download_file, job_id: ids[:job_id], id: ids[:file_id], ext: ext.presence)
  end

  def link_for_resource(uri)
    id = JSONModel(:resource).id_for(uri)
    edit_resource_path(id, anchor: "tree::resource_#{id}")
  end
end
