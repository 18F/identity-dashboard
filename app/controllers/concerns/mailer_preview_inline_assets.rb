# The mailer preview page inlines its own style and script. SecureHeaders
# does not read the policy Rails::ApplicationController already sets, so the
# preview action appends those sources itself.
module MailerPreviewInlineAssets
  extend ActiveSupport::Concern

  included do
    before_action :allow_preview_inline_assets
  end

  private

  def allow_preview_inline_assets
    append_content_security_policy_directives(
      script_src: ["'unsafe-inline'"],
      style_src: ["'unsafe-inline'"],
    )
  end
end
