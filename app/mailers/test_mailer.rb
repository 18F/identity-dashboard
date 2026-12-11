# Sends a short message, used to verify AWS SES delivery
#
# TestMailer.test_email(to: 'your_email@gsa.gov').deliver_now
class TestMailer < ApplicationMailer
    
    def test_email(to: )
        mail(to:, subject: t('.subject'))
    end 
end
