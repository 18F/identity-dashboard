# Rails mounts /rails/mailers only when show_previews is on. That is
# development, and test, where the request spec covers this page. Production
# leaves the flag off, so this override does not load there.
# Rails::MailersController searches railties templates before app/views, so
# this override is skipped until app/views is prepended.
Rails.application.config.after_initialize do
  next unless ActionMailer::Base.show_previews

  Rails::MailersController.prepend_view_path(Rails.root.join('app/views'))
  Rails::MailersController.include MailerPreviewInlineAssets
end
