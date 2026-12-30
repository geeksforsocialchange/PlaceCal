# frozen_string_literal: true

require_relative 'auth_common'

class Users::InvitationsController < Devise::InvitationsController
  include Users::AuthCommon

  before_action :set_site

  # Accounts are only added on the admin's own form, which checks who may add them
  def new
    redirect_to new_admin_user_url(subdomain: Site::ADMIN_SUBDOMAIN)
  end
  alias create new

  def edit
    set_minimum_password_length if respond_to?(:set_minimum_password_length, true)
    resource.invitation_token = params[:invitation_token]
    render Views::Devise::Invitations::Edit.new
  end
end
