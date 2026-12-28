# Preview at http://localhost:3001/rails/mailers/test_mailer/test_email
class TestMailerPreview < ActionMailer::Preview
  def test_email
    TestMailer.test_email(to: 'partner@example.com')
  end
end
