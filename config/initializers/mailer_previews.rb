# Rails mounts /rails/mailers only when show_previews is on. That is
# development, and test, where the request spec covers this page. Production
# leaves the flag off, so this override does not load there.
# Rails::MailersController searches railties templates before app/views, so
# this override is skipped until app/views is prepended.
# Rails::ApplicationController already allows inline style and script on this
# page. SecureHeaders does not read that policy, so the preview action appends
# the same sources.
Rails.application.config.after_initialize do
  next unless ActionMailer::Base.show_previews

  Rails::MailersController.prepend_view_path(Rails.root.join('app/views'))
  Rails::MailersController.class_eval do
    before_action :allow_preview_inline_assets

    private

    def allow_preview_inline_assets
      append_content_security_policy_directives(
        script_src: ["'unsafe-inline'"],
        style_src: ["'unsafe-inline'"],
      )
    end
  end
end
