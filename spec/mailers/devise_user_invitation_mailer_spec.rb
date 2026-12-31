# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Devise User Invitation Mailer", type: :mailer do
  include EmailHelper

  it "sends an email when inviting a user" do
    user = User.new(email: "user@example.com")
    user.password = user.password_confirmation = "password"
    user.save!
    user.invite!

    last_email = last_email_delivered
    expect(last_email).to be_present
  end

  it "says who sent the invitation when that's recorded" do
    inviter = create(:root, first_name: "Sam", last_name: "Organiser")
    create(:user).invite!(inviter)

    last_email_delivered.parts.each { expect(it.decoded).to include("Sam Organiser has invited you to join PlaceCal!") }
  end

  it "leaves the name out when nobody is recorded" do
    create(:user).invite!

    last_email_delivered.parts.each { expect(CGI.unescapeHTML(it.decoded)).to include("You've been invited to join PlaceCal!") }
  end
end
