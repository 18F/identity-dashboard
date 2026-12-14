require 'rails'

# Zendesk ticket Request to deploy configuration to Production
class ZendeskRequest
  ZENDESK_BASE_URL = if Rails.env.development?
                       'https://logingov1774020027.zendesk.com'.freeze
                     else
                       'https://logingov.zendesk.com'.freeze
                     end
  ZENDESK_POST_PATH = '/api/v2/requests.json'.freeze

  ZENDESK_NEW_DEPLOY_FORM_ID = 5663417357332
  ZENDESK_TICKET_UPDATE_EXISTING_FORM_ID = 5664085973908

  # TODO: ask the OEs if we can consolidate this
  ZENDESK_AGENCY_FIELD = Rails.env.development? ? 47413048107668 : 4418412738836

  ZENDESK_TICKET_FIELD_FUNCTIONS = {
    ZENDESK_AGENCY_FIELD => lambda { |record|
      record.agency.name.parameterize.underscore
    }, # Agency
    4417492827796 => ->(record) { record.app_name }, # Application Name
    5064895580308 => ->(record) { record.description }, # Ticket Description
    23180053076628 => ->(record) { record.issuer }, # Issuer
    20697165967508 => ->(record) { record.logo.present? }, # Logo attestation
    4417169610388 => lambda { |_record|
      IdentityConfig.store.prod_like_env ? 'integration_change' : 'new_integration'
    }, # Request type
    4418367585684 => ->(_record) { 'on' }, # Ready to move to production attestation
    47413067795604 => proc { 'on' }, # I am a partner
  }.freeze

  # This is separete because the host isn't available in the model
  ZENDESK_PORTAL_URL_ID = 4417948129556
  ZENDESK_IAL_VALUE_ID = 4417494977300

  ZENDESK_TICKET_FIELD_INFORMATION = {
    4417940288916 => { label: 'application_url',
                       placeholder: 'https://yourapp.gov/',
                       input_type: 'text' },
    14323206118676 => {
      label: 'audience',
      placeholder: nil,
      input_type: 'select',
      options: [
        { label: 'General public', value: 'general_public' },
        { label: 'Federal civilian employee', value: 'federal_civilian_employee' },
        { label: 'Active duty U.S. military', value: 'active_duty_u.s._military' },
        { label: 'U.S. veteran', value: 'u.s._veteran' },
        { label: 'State or local employee', value: 'state_or_local_employee' },
        { label: 'Other', value: 'other' },
      ],
    },
    4417547364628 => {
      label: 'billing_pocs',
      placeholder: 'First Last - Director, Department - first.last@agency.gov - (555) 555-5555',
      input_type: 'text',
    },
    4417514509076 => {
      label: 'est_annual_reg',
      placeholder: 100000,
      input_type: 'number',
    },
    4417513940756 => {
      label: 'est_auths',
      placeholder: 50000,
      input_type: 'number',
    },
    4975909708564 => {
      label: 'help_desk_contact_info',
      placeholder: '(555) 555-5555 - support@agency.gov',
      input_type: 'text',
    },
    4417546214292 => {
      label: 'iaa_number',
      placeholder: 'LGABCFY210001-0001-0000',
      input_type: 'text',
    },
    4417512374548 => {
      label: 'launch_date',
      placeholder: nil,
      input_type: 'date',
    },
    14323273767572 => {
      label: 'monthly_active_users',
      placeholder: 20000,
      input_type: 'number',
    },
    4417948190868 => {
      label: 'pm_pocs',
      placeholder: 'First Last - Program Manager - first.last@agency.gov - (555) 555-5555',
      input_type: 'text',
    },
    14326923502100 => {
      label: 'seasonality',
      placeholder: nil,
      input_type: 'text',
    },
    4417940248340 => {
      label: 'tech_support_pocs',
      placeholder: 'First Last - Technical Lead - first.last@agency.gov - (555) 555-5555',
      input_type: 'text',
    },
  }.freeze

  attr_reader :portal_url, :requestor, :service_provider, :custom_fields

  def self.link_to_show_partners
    "https://partners.login.gov/hc/en-us/requests/new?ticket_form_id=#{
      if IdentityConfig.store.prod_like_env
        ZENDESK_TICKET_UPDATE_EXISTING_FORM_ID
      else
        ZENDESK_NEW_DEPLOY_FORM_ID
      end
    }"
  end

  def initialize(user, portal_url, service_provider)
    @requestor = user
    @portal_url = portal_url
    @custom_fields = {}
    add_fields_from_config(service_provider)
  end

  def add_fields_from_config(service_provider)
    @service_provider = service_provider
    ZendeskRequest::ZENDESK_TICKET_FIELD_FUNCTIONS.each do |id, proc|
      @custom_fields[id] = proc.call(service_provider)
    end
    @custom_fields[ZENDESK_IAL_VALUE_ID] = ial_value

    # There's an extra checkbox in the sandbox at the moment
    @custom_fields[47413067795604] = 'on' if Rails.env.development?
  end

  def add_fields_from_params(params)
    ZENDESK_TICKET_FIELD_INFORMATION.each_key do |key|
      @custom_fields[key] = params[:service_provider][key.to_s.to_sym]
    end
  end

  def fields
    @custom_fields[ZENDESK_PORTAL_URL_ID] = edit_portal_url!

    {
      request: {
        requester: {
          name: "#{@requestor.first_name} #{@requestor.last_name}",
          email: @requestor.email,
        },
        subject: ticket_subject,
        comment: {
          body: ticket_body,
        },
        ticket_form_id: ZENDESK_NEW_DEPLOY_FORM_ID,
        custom_fields: custom_fields.map { |id, value| { id:, value: } },
      },
    }
  end

  # @return [Hash<Symbol=>Symbol,String>] Always includes a `status:` key that has value `:success`
  # if the ticket was created.
  def create_ticket
    resp = connection.post(ZENDESK_POST_PATH) { |req| req.body = fields.to_json }
    response = JSON.parse(resp.body)

    if resp.status == 201
      { status: :success, ticket_message: ticket_message(response), id: ticket_id(response) }
    else
      errors = ZendeskErrors.new(response.dig('details', 'base'))
      return { status: :error, errors: errors } if errors.any?

      errors = ZendeskErrors.new([response.slice('description')])
      { status: :error, errors: errors }
    end
  end

  def connection
    @connection ||= Faraday.new(
      url: ZENDESK_BASE_URL,
      headers: { 'Content-Type' => 'application/json' },
    )
  end

  private

  def ticket_subject
    "Deploy #{@service_provider.friendly_name} to Production"
  end

  def ticket_body
    "Please deploy #{@service_provider.friendly_name} to the Login.gov Production Environment"
  end

  def ial_value
    case service_provider.ial
    when 1, nil
      I18n.t('service_provider_form.zendesk_ticket.ial_option_1')
    when 2
      I18n.t('service_provider_form.zendesk_ticket.ial_option_2')
    end
  end

  def ticket_id(response)
    response.dig('request', 'id')
  end

  def ticket_message(response)
    if response['suspended_ticket'].present?
      return I18n.t('service_provider_form.zendesk_ticket.suspended_warning')
    end

    if ticket_id(response).present?
      I18n.t('service_provider_form.zendesk_ticket.ticket_created', id: ticket_id(response))
    else
      I18n.t('service_provider_form.zendesk_ticket.ticket_unkonwn')
    end
  end

  # This method replaces `http` url schemes with `https`. Our Rails servers usually don't own the
  # SSL cert, so they assume `http`. This is incorrect for public-facing links, though.
  # @return [String|nil] returns a URL with `"https"`, or returns nil for unexpected URL types
  def edit_portal_url!
    parsed_url = URI.parse portal_url
    return @portal_url = nil unless parsed_url.scheme
    return @portal_url if parsed_url.scheme == 'https'

    @portal_url = if parsed_url.scheme == 'http'
                    parsed_url.scheme = 'https'
                    parsed_url.to_s
                  end
  rescue URI::InvalidURIError
    @portal_url = nil
  end
end
