# Controller for ServiceProviders pages
# Pages include the legacy Long Form, and newer Guided Flow for #new/edit
class ServiceProvidersController < AuthenticatedController
  include ModelChanges

  before_action -> { authorize ServiceProvider }, only: %i[index all deleted]
  before_action -> { authorize service_provider }, only: %i[show edit update destroy]
  before_action :verify_environment_permissions, only: %i[new create]

  after_action :verify_authorized
  after_action :verify_policy_scoped,
               except: :publish # `#publish` is currently an API call only, so no DB scope required
  before_action :log_change, only: %i[destroy]

  helper_method :service_provider, :help_text_presenter

  rescue_from ActiveRecord::RecordNotFound do
    render file: 'public/404.html', status: :not_found, layout: false
  end

  def index
    skip_policy_scope # The #scoped_service_providers scope is good enough for now
    all_apps = current_user.scoped_service_providers

    prod_apps = all_apps.select { |sp| sp.prod_config == true }
    sandbox_apps = all_apps.select { |sp| sp.prod_config == false }

    @service_providers = build_service_provider_array(prod_apps, sandbox_apps)
  end

  def show
    errors = flash[:error]

    # This works around flaky limitations of long flash strings that don't show up in the test suite
    # TODO: refactor this error handling into a component that replaces
    #       the `_messages.html.erb` template
    if errors.present? && errors.respond_to?(:each_with_object)
      initial = errors.shift
      # fall back to the literal value if a string doesn't exist
      initial = helpers.wrap_in_p_tag(
        I18n.t(initial, default: initial),
        css_class: 'usa-alert__text',
      )
      rest = errors.map do |str|
        if I18n.exists?(str)

          I18n.t(str, url: ZendeskRequest.link_to_show_partners)
        else
          # To be safe, don't mark `html_safe` strings from outside our locale file
          ERB::Util.html_escape(str)
        end
      end.join('. ').html_safe
      flash.now[:error] = initial + helpers.wrap_in_p_tag(rest)
    end

    @service_provider_versions = policy_scope(@service_provider.versions).reverse_order
    @show_status_indicator = IdentityConfig.store.prod_like_env &&
                             service_provider.prod_config? &&
                             policy(service_provider).see_status?
  end

  def new
    redirect_to new_service_config_wizard_url if IdentityConfig.store.prod_like_env

    @service_provider = policy_scope(ServiceProvider).new
    authorize @service_provider
  end

  def edit; end

  def create
    @service_provider = policy_scope(ServiceProvider).new
    @service_provider.uuid = SecureRandom.uuid

    cert = params[:service_provider].delete(:cert)
    @service_provider.assign_attributes(permitted_attributes(service_provider))
    # We can't properly check authorization until after the user has a chance to assign a team.
    # Without a team the config can't be saved, so show the form's errors to anyone who may open it.
    authorize @service_provider, (@service_provider.group_id.present? ? :create? : :new?)

    # Probably better to only attach a cert after checking the user has permission
    attach_cert(cert)

    attach_logo_file if logo_file_param
    service_provider.agency_id &&= service_provider.agency.id
    service_provider.user = current_user

    service_provider.help_text = if policy(@service_provider).edit_custom_help_text?
                                   help_text_presenter.database_format
                                 else
                                   help_text_presenter.revert_unless_presets_only.database_format
                                 end
    log_change
    validate_and_save_service_provider(:new)
  end

  def update
    cert = params[:service_provider].delete(:cert)
    attach_cert(cert)
    remove_certificates

    unless help_text_presenter.edit_custom_help_text?
      @help_text_presenter = help_text_presenter.revert_unless_presets_only
    end

    service_provider.assign_attributes(permitted_attributes(service_provider))
    attach_logo_file if logo_file_param
    service_provider.help_text = @help_text_presenter.database_format
    service_provider.agency_id &&= service_provider.agency.id
    log_change
    validate_and_save_service_provider(:edit)
  end

  def destroy
    service_provider.destroy
    flash[:success] = I18n.t('notices.service_provider_deleted', issuer: service_provider.issuer)
    redirect_to service_providers_path
  end

  def all
    all_apps = policy_scope(ServiceProvider).order(created_at: :desc)

    prod_apps = all_apps.select { |sp| sp.prod_config == true }
    sandbox_apps = all_apps.select { |sp| sp.prod_config == false }

    @service_providers = build_service_provider_array(prod_apps, sandbox_apps)
  end

  def publish
    authorize ServiceProviderUpdater
    if ServiceProviderUpdater.post_update == 200
      flash[:notice] = I18n.t('notices.service_providers_refresh_only')
    else
      flash[:error] = I18n.t('notices.service_providers_refresh_failed')
    end
    redirect_to service_providers_path
  end

  def deleted
    @service_providers = deleted_service_providers
  end

  private

  def service_provider
    # rubocop:disable Rails/DynamicFindBy
    @service_provider ||= policy_scope(ServiceProvider).find_by_id_or_uuid(params[:id])
    # rubocop:enable Rails/DynamicFindBy
    return @service_provider if @service_provider

    raise(ActiveRecord::RecordNotFound) if current_user.logingov_staff?

    raise(Pundit::NotAuthorizedError, I18n.t('errors.not_authorized'))
  end

  def help_text_presenter
    @help_text_presenter ||= begin
      if params.key?(:service_provider)
        text_params = permitted_attributes(service_provider)[:help_text]
      end
      HelpTextPresenter.new(
        HelpText.lookup(params: text_params, service_provider: service_provider),
        current_user,
      )
    end
  end

  def validate_and_save_service_provider(initial_action)
    form = ServiceProviderForm.new(@service_provider, current_user, log)
    form.current_user_id = current_user.id
    form.validate_and_save

    if form.saved?
      if IdentityConfig.store.prod_like_env
        flash[:notice] = I18n.t('notices.service_provider_saved', issuer: service_provider.issuer)
      else
        publish_service_provider(initial_action)
      end
      redirect_to service_provider_path(service_provider)
    else
      flash[:error] = form.compile_errors
      render initial_action
    end
  end

  def publish_service_provider(initial_action)
    if ServiceProviderUpdater.post_update(body_attributes) == 200
      flash[:notice] = if initial_action == :edit
                         I18n.t('notices.service_providers_refreshed')
                       else
                         I18n.t('notices.service_providers_refreshed_new')
                       end
    else
      flash[:error] = I18n.t('notices.service_providers_refresh_failed')
    end
  end

  # relies on ServiceProvider#certs_are_pems for validation
  def attach_cert(cert)
    return if cert.blank?

    service_provider.certs ||= []
    crt = cert.read
    service_provider.certs << crt if crt.present?
  end

  def remove_certificates
    return if params.dig(:service_provider, :remove_certificates).blank?

    to_remove_serials = params[:service_provider].delete(:remove_certificates)

    to_remove_serials.each do |serial|
      service_provider.remove_certificate(serial)
    end
  end

  def logo_file_param
    permitted_attributes(service_provider)[:logo_file]
  end

  def attach_logo_file
    return unless logo_file_param

    service_provider.logo_file.attach(logo_file_param)
    cache_logo_info
  end

  def cache_logo_info
    service_provider.logo = service_provider.logo_file.filename.to_s
    service_provider.remote_logo_key = service_provider.logo_file.key
  end

  def body_attributes
    {
      service_provider: ServiceProviderSerializer.new(service_provider),
    }
  end

  def build_service_provider_array(prod_apps, sandbox_apps)
    if IdentityConfig.store.prod_like_env
      [{ type: 'Production', apps: prod_apps + sandbox_apps }]
    else
      [{ type: 'Production', apps: prod_apps }, { type: 'Sandbox', apps: sandbox_apps }]
    end
  end

  def deleted_service_providers
    dsp = policy_scope(PaperTrail::Version).where(item_type: 'ServiceProvider')
      .where(event: 'destroy')
      .where('created_at > ?', 12.months.ago)
      .order(created_at: :desc)
    # ensure that we associate an agency if possible
    dsp.each do |sp|
      if !sp.object['agency_id'] && sp.object['group_id']
        sp.object['agency_id'] = Team.find_by(id: sp.object['group_id'])&.agency_id
      end
    end

    dsp
  end

  def log_change
    # TODO: Log error if service_provider is not valid
    return unless service_provider.present?

    if action_name == 'create'
      log.sp_created(changes:)
    elsif action_name == 'destroy'
      log.sp_destroyed(changes:)
    else
      log.sp_updated(changes:)
    end
  end

  def changes
    changes_to_log(service_provider)
  end

  def verify_environment_permissions
    return if policy(ServiceProvider.new).new?

    redirect_to service_providers_path
  end
end
