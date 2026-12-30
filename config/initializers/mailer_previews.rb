# Rails mounts /rails/mailers only when show_previews is on. That is
# development. Production leaves the flag off, so this does not load there.
# The stock preview page inlines its style and script. SecureHeaders does
# not read the policy Rails::ApplicationController already sets, so the
# preview controller appends those sources itself.
Rails.application.config.to_prepare do
  next unless ActionMailer::Base.show_previews

  Rails::MailersController.include MailerPreviewInlineAssets
end
