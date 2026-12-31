# frozen_string_literal: true

module Admin
  class PartnersController < Admin::ApplicationController
    include LoadUtilities

    before_action :set_partner, only: %i[show edit update destroy clear_address send_verification_invite]
    before_action :set_tags, only: %i[new create edit]
    before_action :set_neighbourhoods, only: %i[new edit]
    before_action :set_partner_tags_controller, only: %i[create new edit update]

    def index
      @partners = policy_scope(Partner).includes(:address)

      respond_to do |format|
        format.html do
          @partners = @partners.order(updated_at: :desc, name: :asc)
          render Views::Admin::Partners::Index.new(
            partners: @partners,
            partnership_options: build_partnership_options,
            category_options: build_category_options
          )
        end
        format.json do
          render json: PartnerDatatable.new(params,
                                            view_context:,
                                            partners: @partners)
        end
      end
    end

    def new
      @partner = params[:partner] ? Partner.new(permitted_attributes(Partner)) : Partner.new
      @partner.partnerships = current_user.partnerships

      authorize @partner
      render Views::Admin::Partners::New.new(partner: @partner)
    end

    def show
      authorize @partner
      redirect_to edit_admin_partner_path(@partner)
    end

    # Sends (or re-sends) the verify-before-visible invitation to the
    # partner's named contact (#3256 phase 5)
    def send_verification_invite
      authorize @partner, :update?

      email = @partner.verification_contact_email
      if email.blank?
        flash[:danger] = t('.no_contact_email')
      else
        @partner.update_columns(verification_invite_sent_at: Time.current, verification_invite_email: email) # rubocop:disable Rails/SkipsModelValidations
        PartnerVerificationMailer.invite(@partner, email:, invited_by: current_user).deliver_later
        flash[:success] = t('.sent', email:)
      end

      redirect_back_or_to(edit_admin_partner_path(@partner))
    end

    def create
      @partner = Partner.new(permitted_attributes(Partner))
      @partner.accessed_by_user = current_user

      authorize @partner

      # prevent someone trying to add the same service_area twice by mistake and causing a crash
      @partner.service_areas = @partner.service_areas.uniq(&:neighbourhood_id)

      respond_to do |format|
        if @partner.save
          record_consent_basis(@partner)
          invitation_result = invite_partner_admin(@partner) if invited_admin_params[:email].present?

          format.html do
            flash[:success] = build_success_flash(invitation_result)
            redirect_to after_create_redirect_path(@partner)
          end

          format.json { render :show, status: :created, location: @partner }
        else
          format.html do
            flash.now[:danger] = 'Partner was not saved.'
            set_neighbourhoods
            render Views::Admin::Partners::New.new(partner: @partner), status: :unprocessable_content
          end
          format.json { render json: @partner.errors, status: :unprocessable_content }
        end
      end
    end

    def edit
      authorize @partner
      @sites = Site.sites_that_contain_partner(@partner)
      render Views::Admin::Partners::Edit.new(partner: @partner)
    end

    def update
      authorize @partner

      mutated_params = permitted_attributes(@partner)

      @partner.accessed_by_user = current_user

      # prevent someone trying to add the same service_area twice by mistake and causing a crash
      uniq_service_areas = mutated_params[:service_areas_attributes]
                           .to_h
                           .map { |_, val| val }
                           .uniq { |service_area| service_area[:neighbourhood_id] }

      mutated_params[:service_areas_attributes] = uniq_service_areas

      hidden_in_this_edit = mutated_params[:hidden] == '1' && !@partner.hidden

      mutated_params[:hidden_blame_id] = current_user.id  if hidden_in_this_edit

      if @partner.update(mutated_params)
        # have to redirect on associated service area errors or form breaks
        if @partner.errors[:service_areas].any?
          flash[:danger] = @partner.errors[:service_areas][0]
        else
          flash[:success] = 'Partner was successfully updated.'
        end

        # important this needs to only fire on change to hidden
        if hidden_in_this_edit
          @partner.users.each do |user|
            ModerationMailer.hidden_message(
              user,
              @partner
            ).deliver
          end
          ModerationMailer.hidden_staff_alert(
            @partner
          ).deliver
        end

        redirect_to edit_admin_partner_path(@partner)
      else
        flash.now[:danger] = 'Partner was not saved.'
        set_neighbourhoods
        render Views::Admin::Partners::Edit.new(partner: @partner), status: :unprocessable_content
      end
    end

    def destroy
      authorize @partner
      if @partner.destroy
        respond_to do |format|
          format.html do
            flash[:success] = t('.success')
            redirect_to admin_partners_url
          end
          format.json { head :no_content }
        end
      else
        respond_to do |format|
          format.html do
            flash[:danger] = t('.failure', errors: @partner.errors.full_messages.to_sentence)
            redirect_to edit_admin_partner_path(@partner)
          end
          format.json { render json: { errors: @partner.errors.full_messages }, status: :unprocessable_content }
        end
      end
    end

    def clear_address
      authorize @partner

      if @partner.can_clear_address?(current_user)
        @partner.clear_address!
        render json: { message: 'Address cleared' }

      else
        render json: { message: 'Could not clear address' },
               status: :unprocessable_content
      end
    end

    def lookup_name
      authorize Partner, :create?
      return render json: { name_available: true, similar: [] } if params[:name].blank?

      name = params[:name].downcase
      exact_match = Partner.where('lower(name) = ?', name).first

      # Find similar partners (fuzzy match) - limit to 5 for performance
      similar = Partner.where('lower(name) LIKE ?', "%#{Partner.sanitize_sql_like(name)}%")
                       .or(Partner.where('lower(name) LIKE ?', "%#{Partner.sanitize_sql_like(name.split.first)}%"))
                       .where.not(id: exact_match&.id)
                       .limit(5)
                       .pluck(:id, :name)
                       .map { |id, n| { id:, name: n } }

      render json: {
        name_available: exact_match.nil?,
        exact_match: exact_match&.slice(:id, :name),
        similar:
      }
    end

    private

    def after_create_redirect_path(partner)
      case params[:after_create]
      when 'add_calendar'
        new_admin_calendar_path(partner_id: partner.id)
      else
        edit_admin_partner_path(partner)
      end
    end

    def invited_admin_params
      params.dig(:partner, :invited_admin) || {}
    end

    def invite_partner_admin(partner)
      admin_params = invited_admin_params
      email = admin_params[:email]&.strip&.downcase
      return { status: :skipped } if email.blank?

      user = User.find_by(email:)

      if user
        # Existing user - just add as partner admin
        user.partners << partner unless user.partners.include?(partner)
        { status: :existing_user, email: }
      else
        # New user - create and invite
        user = User.new(
          email:,
          first_name: admin_params[:first_name],
          last_name: admin_params[:last_name],
          phone: admin_params[:phone],
          role: 'citizen'
        )
        user.skip_password_validation = true
        user.partners << partner

        if user.valid?
          # In development, skip sending email so Letter Opener doesn't interrupt the flow
          # Instead, we'll show the invitation link in the flash message
          user.skip_invitation = Rails.env.development?
          user.invite!(current_user)
          invitation_url = accept_user_invitation_url(invitation_token: user.raw_invitation_token)
          { status: :invited, email:, invitation_url: }
        else
          Rails.logger.warn "Failed to invite partner admin: #{user.errors.full_messages.join(', ')}"
          { status: :failed, email:, errors: user.errors.full_messages }
        end
      end
    end

    def build_success_flash(invitation_result)
      message = 'Partner was successfully created.'
      return message unless invitation_result

      message + case invitation_result[:status]
                when :invited then invitation_flash(invitation_result)
                when :existing_user then " #{invitation_result[:email]} has been added as an admin."
                when :failed then " However, the admin invitation failed: #{invitation_result[:errors].join(', ')}"
                else ''
                end
    end

    def invitation_flash(result)
      msg = " Invitation sent to #{result[:email]}."
      msg += " <a href=\"#{result[:invitation_url]}\" target=\"_blank\" class=\"underline\">View invitation</a>" if Rails.env.development? && result[:invitation_url]
      msg
    end

    def build_partnership_options
      counts = Partnership.joins(:partners).group('tags.id').count
      Partnership.where(id: counts.keys).order(:name).map do |p|
        { value: p.id.to_s, label: "#{p.name} (#{counts[p.id]})" }
      end
    end

    def build_category_options
      counts = Category.joins(:partners).group('tags.id').count
      Category.where(id: counts.keys).order(:name).map do |c|
        { value: c.id.to_s, label: "#{c.name} (#{counts[c.id]})" }
      end
    end

    def set_partner_tags_controller
      @partner_tags_controller =
        if current_user.root? || (@partner.present? && current_user.admin_for_partner?(@partner.id))
          'tom-select'
        else
          'partner-tags'
        end
    end

    def set_neighbourhoods
      if current_user.root? || (@partner.present? && current_user.admin_for_partner?(@partner.id))
        @all_neighbourhoods = Neighbourhood.order(:name)
      elsif @partner.present? && current_user.neighbourhood_admin_for_partner?(@partner.id)
        ids = @partner.owned_neighbourhood_ids | current_user.owned_neighbourhood_ids
        @all_neighbourhoods = Neighbourhood.where(id: ids)
      else
        ids = current_user.owned_neighbourhood_ids
        @all_neighbourhoods = Neighbourhood.where(id: ids)
      end
    end

    def record_consent_basis(partner)
      return if partner.consent_basis.blank?

      PartnerConsent.create!(partner:, basis: partner.consent_basis, recorded_by: current_user)
    end

    # Override ApplicationController#set_partner with eager loading for admin forms
    def set_partner
      partners = Partner.friendly.includes(:service_areas, address: :neighbourhood)
      # Only the edit form's tabs list these; saving never reads them
      partners = partners.includes(:calendars, :users, :facilities, :categories) if action_name == 'edit'
      @partner = partners.find(params[:id])
    end

    def user_not_authorized
      flash[:alert] = 'Unable to access'
      redirect_to admin_partners_url
    end

    def setup_params
      params.require(:partner).permit(:name, address_attributes: %i[street_address postcode])
    end
  end
end
