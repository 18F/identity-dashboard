# Shared sender and layout for portal mail.
class ApplicationMailer < ActionMailer::Base
  include MailerHelper

  default from: -> { from_address }

  layout 'mailer'
  helper MailerHelper

  before_action :attach_images

  private

  def attach_images
    attachments.inline['logo.png'] = Rails.root.join('app/assets/images/email/logo.png').read
  end

  def from_address
    address = Mail::Address.new
    address.address = IdentityConfig.store.email_from
    address.display_name = IdentityConfig.store.email_from_display_name
    address.to_s
  end
end
