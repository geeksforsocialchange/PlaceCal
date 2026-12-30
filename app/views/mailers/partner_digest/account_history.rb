# frozen_string_literal: true

# When the account was set up, and by whom if we know
module Views::Mailers::PartnerDigest::AccountHistory
  private

  def account_history
    date = I18n.l(digest.user.created_at.to_date, format: :day_month_year)
    scope = 'mailers.partner_digest.first_contact'
    name = digest.user.inviter_name

    [
      name ? t("#{scope}.set_up_by", name:, date:) : t("#{scope}.set_up", date:),
      (t("#{scope}.long_standing") if digest.long_standing_account?),
      t("#{scope}.not_sure")
    ].compact.join(' ')
  end
end
