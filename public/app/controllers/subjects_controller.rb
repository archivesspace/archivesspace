class SubjectsController < ApplicationController

  include ResultInfo

  skip_before_action :verify_authenticity_token
  DEFAULT_SUBJ_TYPES = %w{repository resource accession archival_object digital_object agent}
  DEFAULT_SUBJ_FACET_TYPES = %w{primary_type published_agents used_within_published_repository}
  DEFAULT_SUBJ_SEARCH_OPTS = {
    'sort' => 'title_sort asc',
    'resolve[]' => ['repository:id', 'resource:id@compact_resource', 'ancestors:id@compact_resource'],
    'facet.mincount' => 1
   }
  DEFAULT_SUBJ_SEARCH_PARAMS = {
    :q => ['*'],
    :limit => 'subject',
    :op => ['OR'],
    :field => ['title']
  }

  before_action(:only => [:show]) {
    process_slug_or_id(params)
  }

  def index
    repo_id = params.fetch(:rid, nil)
    if !params.fetch(:q, nil)
      DEFAULT_SUBJ_SEARCH_PARAMS.each do |k, v|
        params[k] = v unless params.fetch(k, nil)
      end
    end
    search_opts = default_search_opts(DEFAULT_SUBJ_SEARCH_OPTS)
    search_opts['fq'] = ["used_within_published_repository:\"/repositories/#{repo_id}\""] if repo_id
    @base_search = repo_id ? "/repositories/#{repo_id}/subjects?" : '/subjects?'
    default_facets = repo_id ? [] : ['used_within_published_repository']
    page = Integer(params.fetch(:page, "1"))
    begin
      set_up_and_run_search(['subject'], default_facets, search_opts, params)
    rescue NoResultsError
      flash[:error] = I18n.t('search_results.no_results')
      redirect_back(fallback_location: repository_or_root_path(repo_id)) and return
    rescue Exception => error
      flash[:error] = I18n.t('errors.unexpected_error')
      redirect_back(fallback_location: repository_or_root_path(repo_id)) and return
    end

    @context = repo_context(repo_id, 'subject')
    if @results['total_hits'] > 1
      @search[:dates_within] = false
      @search[:text_within] = true
    end

    @page_title = I18n.t('subject._plural')
    @results_type = @page_title
    all_sorts = Search.get_sort_opts
    @sort_opts = []
    %w(title_sort_asc title_sort_desc).each do |type|
      @sort_opts.push(all_sorts[type])
    end

    if params[:q].size > 1 || params[:q][0] != '*'
      @sort_opts.unshift(all_sorts['relevance'])
    end
    @no_statement = true
    render 'search/search_results'
  end

  def search
    Rails.logger.debug("we hit search!")
  # need at least q[]=WHATEVER&op[]=OR&field[]=title&from_year[]=&to_year[]=&limit=subject
    @base_search = "/subjects/search?"
    page = Integer(params.fetch(:page, "1"))
    begin
      set_up_and_run_search(['subject'], DEFAULT_SUBJ_FACET_TYPES, DEFAULT_SUBJ_SEARCH_OPTS, params)
    rescue NoResultsError
      flash[:error] = I18n.t('search_results.no_results')
      redirect_back(fallback_location: subjects_path) and return
    rescue Exception => error
      flash[:error] = I18n.t('errors.unexpected_error')
      redirect_back(fallback_location: subjects_path) and return
    end
    @page_title = I18n.t('subject._plural')
    @results_type = @page_title
    @search_title = I18n.t('search_results.search_for', {:type => I18n.t('subject._plural'), :term => params.fetch(:q)[0]})
    @sort_opts = []
    %w(relevance title_sort_asc title_sort_desc).each do |type|
      @sort_opts.push(all_sorts[type])
    end
    @no_statement = true
    render 'search/search_results'
  end

  RETAINED_PARAMETERS = ['filter_fields', 'filter_values']

  def show
    sid = params.require(:id)
    uri = "/subjects/#{sid}"
    @criteria = {}
    @criteria['resolve[]'] = ['repository:id', 'resource:id@compact_resource']
    begin
      @result =  archivesspace.get_record(uri, @criteria)
      @results = fetch_subject_results(@result['title'], uri, params)
      if !@results.blank?

        extra_params = Hash[RETAINED_PARAMETERS.map {|f|
          if params[f]
            [f, params[f]]
          end
        }.compact].to_query

        @pager = Pager.new("#{uri}?#{extra_params}", @results['this_page'], @results['last_page'])
      else
        @pager = nil
      end
      @page_title = strip_mixed_content(@result.display_string) || "#{I18n.t('subject._singular')} #{uri}"
      @context = []
    rescue RecordNotFound
      record_not_found(uri, 'subject')
    end
  end

  private

  def fetch_subject_results(title, uri, params)
    @results = []
    qry = "subjects:\"#{title.to_s.gsub(/["\\]/) { |c| "\\#{c}" }}\" AND types:pui"
    @base_search = "#{uri}?"
    search_opts =  default_search_opts(DEFAULT_SUBJ_SEARCH_OPTS)
    search_opts['fq']=[qry]
    set_up_search(DEFAULT_SUBJ_TYPES, DEFAULT_SUBJ_FACET_TYPES, search_opts, params, qry)
   # we do this to compensate for the way @base_search gets munged in the setup
    @base_search= @base_search.sub("q=#{qry}", '')
    page = Integer(params.fetch(:page, "1"))
    @results = archivesspace.search(@query, page, @criteria)
    if @results['total_hits'] > 0
      process_search_results(@base_search)
    else
      @results = []
    end
    @results
  end

end
