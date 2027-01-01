class ServiceProviderPolicy < BasePolicy # :nodoc: all
  attr_reader :user, :record

  BASE_PARAMS = [
    :acs_url,
    :active,
    :agency_id,
    :assertion_consumer_logout_service_url,
    :block_encryption,
    :description,
    :friendly_name,
    :group_id,
    :ial,
    :default_aal,
    :identity_protocol,
    :issuer,
    :logo,
    :metadata_url,
    :return_to_sp_url,
    :failure_to_proof_url,
    :post_idv_follow_up_url,
    :push_notification_url,
    :signed_response_message_requested,
    :sp_initiated_login_url,
    :logo_file,
    :app_name,
    :prod_config,
    { attribute_bundle: [],
      redirect_uris: [],
      help_text: {} },
  ].freeze

  ADMIN_PARAMS = (BASE_PARAMS + %i[
    email_nameid_format_allowed
    allow_prompt_login
    approved
  ]).freeze

  def permitted_attributes
    return ADMIN_PARAMS if user_has_login_admin_role?

    params = BASE_PARAMS.dup
    params.delete(:ial) if ial_readonly?
    params.delete(:post_idv_follow_up_url) unless edit_idv_follow_up?
    params
  end

  def index?
    true
  end

  def show?
    team_member_or_staff? && !partner_reports_readonly?
  end

  def new?
    return true if user_has_login_admin_role?
    return false if IdentityConfig.store.prod_like_env

    user_has_login_admin_role? || user.team_memberships.any? do |membership|
      membership.role == Role.find_by(name: 'partner_developer') ||
        membership.role == Role.find_by(name: 'partner_admin')
    end
  end

  def edit?
    return false if record.moved_to_prod?

    user_has_login_admin_role? || (team_membership && !partner_readonly?)
  end

  def create?
    return user_has_login_admin_role? if IdentityConfig.store.prod_like_env

    user_has_login_admin_role? || (team_membership && !partner_readonly?)
  end

  def update?
    return false if record.moved_to_prod?

    user_has_login_admin_role? || (team_membership && !partner_readonly?)
  end

  def destroy?
    return user_has_login_admin_role? if IdentityConfig.store.prod_like_env
    return false if !team_membership && !user_has_login_admin_role?

    user_has_login_admin_role? || partner_admin? || creator?
  end

  def all?
    user_has_login_staff_role?
  end

  def deleted?
    user_has_login_staff_role?
  end

  def prod_request?
    user_has_login_admin_role? || (team_membership && !partner_readonly?)
  end

  def edit_custom_help_text?
    user_has_login_admin_role?
  end

  def edit_idv_follow_up?
    return true if user_has_login_admin_role?
    return false if record == ServiceProvider
    return false unless edit?

    record.post_idv_follow_up_url.present?
  end

  def ial_readonly?
    # Passed the class instead of an instance. This usually happens when creating a new one.
    return false if record.instance_of?(Class)
    # readonly is for Prod edit
    return false if !IdentityConfig.store.prod_like_env || record.ial.blank?

    !user_has_login_admin_role?
  end

  def see_status?
    user_has_login_staff_role?
  end

  class Scope < BasePolicy::Scope
    def resolve
      return scope if user_has_login_staff_role?

      user.scoped_service_providers(scope:).reorder(nil)
    end
  end

  private

  def partner_readonly?
    team_membership.role == Role.find_by(name: 'partner_readonly') || partner_reports_readonly?
  end

  def partner_reports_readonly?
    team_membership && team_membership.role == Role.find_by(name: 'partner_reports_readonly')
  end

  def partner_admin?
    team_membership.role == Role.find_by(name: 'partner_admin')
  end

  def team_member_or_admin?
    user_has_login_admin_role? || !!team_membership
  end

  def team_member_or_staff?
    user_has_login_staff_role? || !!team_membership
  end

  def creator?
    user.id == record.user_id
  end

  def team_membership
    return false unless record.respond_to?(:team)

    team = record.team
    team && TeamMembership.find_by(team:, user:)
  end
end
