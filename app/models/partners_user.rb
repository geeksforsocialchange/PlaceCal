# frozen_string_literal: true

# == Schema Information
#
# Table name: partners_users
#
#  id         :integer          not null, primary key
#  partner_id :integer
#  user_id    :integer
#
# Indexes
#
#  index_partners_users_partner_id_user_id  (partner_id,user_id) UNIQUE
#  index_partners_users_user_id_partner_id  (user_id,partner_id)
#
# Foreign Keys
#
#  fk_rails_...  (partner_id => partners.id)
#  fk_rails_...  (user_id => users.id)
#
# Makes a user an admin of a partner.
class PartnersUser < ApplicationRecord
  include ChangeLoggedLink

  # ==== Associations ====
  belongs_to :partner
  belongs_to :user

  # ==== Validations ====
  validates :partner_id, uniqueness: { scope: :user_id }

  private

  def change_log_links
    [[partner, 'users', :user_id], [user, 'partners', :partner_id]]
  end
end
