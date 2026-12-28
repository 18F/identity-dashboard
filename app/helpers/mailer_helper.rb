# Shared portal naming for mailer templates and subjects.
module MailerHelper
  def portal_name
    key = if IdentityConfig.store.prod_like_env
            'mailer.portal_name_production'
          else
            'mailer.portal_name_sandbox'
          end
    t(key)
  end

  def portal_label
    t('mailer.portal_label', portal_name:)
  end

  # Compiled email CSS, embedded in the message. Mail clients drop linked stylesheets.
  def email_css
    asset = Rails.application.assets.load_path.find('email.css')
    raise ArgumentError, 'email.css is missing. Run npm run build:css.' if asset.nil?

    asset.content
  end
end
