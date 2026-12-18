class ApplicationController < ActionController::Base
  class_attribute :json_auth_actions, default: []

  # JSON-only actions (tree/waypoint data) get a 401, not the HTML login screen.
  def self.json_response_for(*actions)
    self.json_auth_actions = actions.map(&:to_sym)
  end

  include ManipulateNode

  helper_method :process_mixed_content
  helper_method :process_mixed_content_title
  helper_method :strip_mixed_content
  helper_method :inheritance

  include HandleFaceting

  helper_method :get_pretty_facet_value
  helper_method :fetch_only_facets
  helper_method :strip_facets

  include Searchable

  helper_method :set_up_search
  helper_method :process_search_results
  helper_method :handle_results
  helper_method :process_results
  helper_method :repositories_sort_by

  include JsonHelper

  helper_method :process_json_notes

  protect_from_forgery with: :exception

  rescue_from LoginFailedException, :with => :render_backend_failure
  rescue_from RequestFailedException, :with => :render_backend_failure
  rescue_from NoResultsError, :with => :render_no_results_found

  # Session key marking that #redirect_back has already sent this client to its Referer once
  REDIRECTED_BACK_KEY = 'pui_redirected_back'

  before_action :authenticate_user!
  before_action :reject_invalid_page_param
  around_action :set_locale
  after_action :clear_redirected_back


  # Allow overriding of templates via the local folder(s)
  if not ASUtils.find_local_directories.blank?
    append_view_path(File.absolute_path(ASUtils.plugin_base_directory))
    ASUtils.find_local_directories.map {|local_dir| File.join(local_dir, 'public', 'views')}.reject { |dir| !Dir.exist?(dir) }.each do |template_override_directory|
      prepend_view_path(template_override_directory)
    end
  end

  ArchivesSpaceClient.init

  def archivesspace
    ArchivesSpaceClient.instance
  end

  # allow_other_host defaults to false so a Referer cannot redirect off-site.
  # Rails 6.1 hard-codes it in the signature; on Rails 7 set
  # config.action_controller.raise_on_open_redirects and drop the default here.
  def redirect_back(fallback_location:, allow_other_host: false, **options)
    fallback_location = keep_on_site(fallback_location)
    referer = followable_referer(allow_other_host)
    redirected_before = session[REDIRECTED_BACK_KEY]
    session[REDIRECTED_BACK_KEY] = true

    if referer.nil? || redirected_before
      redirect_to(fallback_location, **options)
    else
      super(fallback_location: fallback_location, allow_other_host: allow_other_host, **options)
    end
  end

  private

  def authenticate_user!
    return unless AppConfig[:pui_require_authentication]

    status = pui_auth_status
    return if status == :ok

    if status == :forbidden
      flash.now[:error] = I18n.t('login.pui_permission_denied', username: session[:pui_username])
    end

    session[:session] = nil
    session[:pui_username] = nil

    if json_auth_actions.include?(action_name.to_sym)
      render json: { error: 'authentication_required' }, status: :unauthorized
    else
      @skip_pui_autocheck = skip_pui_autocheck?
      render 'shared/login', layout: 'login', status: :unauthorized
    end
  end

  # Answer 400 when page is present (a bare ?page included) and is not a positive integer,
  # before any action reaches its Integer(params.fetch(:page, "1")) call and raises.
  def reject_invalid_page_param
    return unless params.key?(:page)

    head :bad_request unless params[:page].to_s.match?(/\A[1-9]\d*\z/)
  end

  def skip_pui_autocheck?
    session.delete(:skip_pui_autocheck).present?
  end

  def pui_auth_status
    return :unauthenticated if session[:session].blank?

    parsed_body = get_json_as_backend_session('/users/current-user', session[:session])
    session[:pui_username] = parsed_body['username']
    parsed_body['is_pui_viewer'] ? :ok : :forbidden
  rescue StandardError => e
    Rails.logger.error("pui_auth_status: could not verify the session with the backend (#{e.class}: #{e.message})")
    Rails.logger.error("Stacktrace:\n%s" % [e.backtrace.join("\n")])
    :unauthenticated
  end

  def get_json_as_backend_session(uri, token)
    with_backend_session(token) { JSONModel::HTTP.get_json(uri) }
  end

  # Run the block authenticated as `token` rather than whatever session (if
  # any) is already active on this thread, restoring the prior value
  # afterwards so we don't leak `token` into unrelated requests on a
  # threaded server.
  def with_backend_session(token)
    original_session = JSONModel::HTTP.current_backend_session
    JSONModel::HTTP.current_backend_session = token
    yield
  ensure
    JSONModel::HTTP.current_backend_session = original_session
  end

  def render_backend_failure(exception)
    Rails.logger.error(exception)
    render :template => '/error/backend_request_failure', :status => 500
  end

  def render_no_results_found(exception)
    Rails.logger.error(exception)
    flash[:error] = I18n.t('search_results.no_results')
    redirect_back(fallback_location: root_path)
  end

  def repository_or_root_path(repo_id)
    repo_id.present? ? PrefixHelper.app_prefix("/repositories/#{repo_id}") : root_path
  end

  def keep_on_site(location)
    return location unless location.is_a?(String)
    return location if location.start_with?('/') && !location.start_with?('//')

    _url_host_allowed?(location) ? location : root_path
  end

  def followable_referer(allow_other_host)
    referer = request.referer
    return nil if referer.blank?
    return nil if URI.join(request.original_url, referer).to_s == request.original_url
    return nil if !allow_other_host && !_url_host_allowed?(referer)

    referer
  rescue URI::Error, ArgumentError
    nil
  end

  def clear_redirected_back
    return if response.redirect?

    session.delete(REDIRECTED_BACK_KEY) if session.key?(REDIRECTED_BACK_KEY)
  end

  def process_slug_or_id(params)
    # we may have an id param. If so, use it. Short circuit processing to come.
    if params[:id]
      true # do nothing

    # if we have 'slug' strings that are integers, treat them like IDs.
    elsif params[:slug_or_id].match(/^(\d)+$/)
      params[:id] = params[:slug_or_id]

      if params[:repo_slug] && params[:repo_slug].match(/^(\d)+$/)
        params[:rid] = params[:repo_slug]
      end

    # if it looks like a slug, and slugs are enabled, send it to the backend to resolve ids and other params we need.
    elsif AppConfig[:use_human_readable_urls]
      added_params = resolve_ids_with_slugs(params)

      params.merge!(added_params)
    end
  end

  def set_locale(&action)
    if session[:locale]
      locale = session[:locale]
    else
      locale = I18n.default_locale
    end

    I18n.with_locale(locale, &action)
  end

  private

  def resolve_ids_with_slugs(params)
    # look up slug value via HTTP request to backend to find actual id
    uri = "/slug?slug=#{params[:slug_or_id]}&controller=#{params[:controller]}&action=#{params[:action]}"

    json_response = send_slug_request(uri)

    return params_from_response(params, json_response)
  end

  def send_slug_request(uri)
    url = URI("#{JSONModel::HTTP.backend_url}#{uri}")
    response = JSONModel::HTTP.get_response(url)

    if response
      return JSON.parse(response.body)
    else
      return {"id" => -1, "repo_id" => -1}
    end
  end

    # parse response from backend and create a hash of additional params needed to process the request
  def params_from_response(params, json_response)
    added_params = {}

    #this is what we came here for!
    added_params[:id] = json_response["id"]
    added_params[:rid] = json_response["repo_id"] if json_response["repo_id"]

    if params[:controller] == "agents"
      case json_response["table"]
      when "agent_person"
        added_params[:eid] = "people"
      when "agent_family"
        added_params[:eid] = "families"
      when "agent_corporate_entity"
        added_params[:eid] = "corporate_entities"
      when "agent_software"
        added_params[:eid] = "software"
      end
    end

    if params[:controller] == "objects"
      case json_response["table"]
      when "digital_object"
        added_params[:obj_type] = "digital_objects"
      when "archival_object"
        added_params[:obj_type] = "archival_objects"
      when "digital_object_component"
        added_params[:obj_type] = "digital_object_components"
      end
    end

    return added_params
  end

  def record_not_found(uri, type)
    @page_title = I18n.t('errors.error_404', :type => I18n.t("#{type}._singular"))
    @uri = uri
    @back_url = request.referer || ''
    render 'shared/not_found', :status => 404
  end

  def record_not_resolved(uri, type)
    @page_title = I18n.t('errors.error_404', :type => I18n.t("#{type}._singular"))
    @uri = uri
    @back_url = request.referer || ''
    render 'shared/not_found', :status => 404
  end

  def ark_not_resolved(uri)
    @page_title = I18n.t('errors.error_404', :type => 'ARK')
    @uri = uri
    @back_url = request.referer || ''
    render 'shared/not_found', :status => 404
  end
end
