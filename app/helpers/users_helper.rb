# frozen_string_literal: true

# app/helpers/users_helper.rb
module UsersHelper
  def gravatar_for(user, size: 240)
    gravatar_id = Digest::MD5.hexdigest(user.email.downcase)
    gravatar_url = "https://secure.gravatar.com/avatar/#{gravatar_id}?s=#{size}"
    image_tag(gravatar_url,
              alt: "A photo of #{user.full_name}",
              class: 'gravatar')
  end

  def options_for_roles
    User.role.values
  end

  def user_has_no_rights?(user)
    return false if user.root?
    return false if user.editor?
    return false if user.partnership_admin?
    return false if user.neighbourhood_admin?
    return false if user.partner_admin?

    true # they have no rights
  end

  def options_for_partners(user = nil)
    options = policy_scope(Partner).all.order(:name).pluck(:name, :id)
    return options unless user

    (options + user&.partners&.pluck(:name, :id)).uniq
  end

  def permitted_options_for_partners
    policy_scope(Partner).all.pluck(:id)
  end
end
