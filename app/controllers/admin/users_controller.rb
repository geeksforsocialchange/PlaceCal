# frozen_string_literal: true

module Admin
  class UsersController < Admin::ApplicationController
    before_action :set_user, only: %i[edit update destroy send_login_help]
    before_action :set_user_partners_controller, only: %i[new edit create]
    before_action :validate_partner_relation, only: %i[create]

    def profile
      authorize current_user, :profile?
      render Views::Admin::Users::Profile.new
    end

    def update_profile
      authorize current_user, :update_profile?

      if update_user_profile
        apply_email_subscriptions
        bypass_sign_in(current_user)
        flash[:success] = 'User profile has been updated'
        redirect_to admin_profile_path

      else
        flash.now[:danger] = 'User profile was not updated'
        render Views::Admin::Users::Profile.new, status: :unprocessable_content
      end
    end

    def index
      @users = policy_scope(User)
      authorize current_user

      respond_to do |format|
        format.html do
          @users = @users.order(updated_at: :desc, last_name: :asc, first_name: :asc)
          render Views::Admin::Users::Index.new(users: @users)
        end
        format.json do
          render json: UserDatatable.new(
            params,
            view_context:,
            users: @users.includes(:neighbourhoods, :tags, :partners)
          )
        end
      end
    end

    def new
      @partners = collect_partners

      @user = User.new
      # Preselect partners for new user (needed for StackedListSelectorComponent)
      @user.partners = Partner.where(id: @partners) if @partners.present?
      authorize @user
      render Views::Admin::Users::New.new(user: @user)
    end

    def edit
      @partners = collect_partners

      authorize @user
      render Views::Admin::Users::Edit.new(user: @user)
    end

    def update
      authorize @user

      if @user.update(scope_partner_ids(permitted_attributes(@user)))
        flash[:success] = 'User has been saved'
        redirect_to edit_admin_user_path(@user)

      else
        flash.now[:danger] = 'User was not saved'
        render Views::Admin::Users::Edit.new(user: @user), status: :unprocessable_content
      end
    end

    def create
      @user = User.new(scope_partner_ids(permitted_attributes(User)))

      authorize @user

      @user.skip_password_validation = true

      if @user.valid?
        @user.invite!(current_user)
        flash[:success] = 'User has been created! An invite has been sent'
        redirect_to edit_admin_user_path(@user)
      else
        @partners = collect_partners
        flash.now[:danger] = 'User was not created'
        render Views::Admin::Users::New.new(user: @user), status: :unprocessable_content
      end
    end

    def destroy
      authorize @user
      @user.destroy
      respond_to do |format|
        format.html do
          flash[:success] = 'User has been deleted successfully'
          redirect_to admin_users_url
        end

        format.json { head :no_content }
      end
    end

    # Re-sends the Devise invitation (never accepted) or a password reset
    # (accepted) — existing Devise machinery only, never a parallel flow
    # (#3256 phase 3, from #2278)
    def send_login_help
      authorize @user, :update?

      if @user.created_by_invite? && !@user.invitation_accepted?
        @user.invite!
        flash[:success] = t('.invitation_sent', email: @user.email)
      else
        @user.send_reset_password_instructions
        flash[:success] = t('.reset_sent', email: @user.email)
      end

      redirect_back_or_to(edit_admin_user_path(@user))
    end

    def lookup_email
      authorize User, :new?

      email = params[:email].to_s.strip.downcase
      return render json: { valid: false, available: false } if email.blank?

      # Check format validity
      valid_format = email.match?(/\A[^\s@]+@[^\s@]+\.[^\s@]+\z/)
      return render json: { valid: false, available: false } unless valid_format

      # Check if email is already taken
      existing_user = User.find_by('lower(email) = ?', email)

      render json: {
        valid: true,
        available: existing_user.nil?,
        existing_user: existing_user&.slice(:id, :first_name, :last_name)
      }
    end

    private

    def set_user_partners_controller
      @user_partners_controller =
        if current_user.root?
          'tom-select'
        else
          'user-partners'
        end
    end

    def collect_partners
      return policy_scope(Partner).where(id: params[:partner_id])&.map(&:id) if params[:partner_id]

      @user&.partners&.map(&:id)
    end

    def profile_params
      params.require(:user).permit(:first_name,
                                   :last_name,
                                   :email,
                                   :password,
                                   :password_confirmation,
                                   :current_password,
                                   :phone,
                                   :avatar)
    end

    def email_subscription_params
      params.require(:user)[:email_subscriptions]&.permit(*EmailList.keys) || {}
    end

    def apply_email_subscriptions
      email_subscription_params.each do |list_key, value|
        EmailSubscription.set(current_user, list_key,
                              ActiveModel::Type::Boolean.new.cast(value),
                              source: :profile_page, actor: current_user)
      end
    end

    def update_user_profile
      if profile_params[:current_password].present? ||
         profile_params[:password].present? ||
         profile_params[:password_confirmation].present?

        current_user.update_with_password(profile_params)
      else
        current_user.update_without_password(profile_params)
      end
    end

    # Non-root admins may only add or remove partners they manage; partners
    # outside their scope that the edited user already has are kept.
    def scope_partner_ids(attrs)
      return attrs if current_user.root? || !attrs.key?(:partner_ids)

      manageable = policy_scope(Partner)
      submitted = manageable.where(id: attrs[:partner_ids].compact_blank).pluck(:id)
      kept = @user&.persisted? ? @user.partner_ids - manageable.where(id: @user.partner_ids).pluck(:id) : []
      attrs.merge(partner_ids: submitted + kept)
    end

    def validate_partner_relation
      return if current_user.root?

      attrs = scope_partner_ids(permitted_attributes(User))
      return if attrs[:partner_ids].present?

      # we're about to refresh the page so save the users input
      @user = User.new(attrs)
      flash.now[:danger] = 'User was not created: You must assign a Partner to the User or you will not be able to access it after creation'
      render Views::Admin::Users::New.new(user: @user), status: :unprocessable_content
    end
  end
end
