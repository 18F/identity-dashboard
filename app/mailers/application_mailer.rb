# Shared sender and layout for dashboard mail
class ApplicationMailer < ActionMailer::Base
    default from: -> { from_address }

    layout 'mailer'

    private

    def from_address
        address = Mail::Address.new
        address.address = IdentityConfig.store.email_from
        address.display_name = IdentityConfig.store.email_from_display_name
        address.to_s
    end 
end
