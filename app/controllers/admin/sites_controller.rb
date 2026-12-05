# frozen_string_literal: true

module Admin
  class SitesController < Admin::ApplicationController
    before_action :set_site, only: %i[update destroy show]
    before_action :set_variables_for_sites_neighbourhoods_selection, only: %i[new edit]

    def index
      @sites = policy_scope(Site)
      authorize @sites

      respond_to do |format|
        format.html do
          @sites = @sites.order(updated_at: :desc, name: :asc)
          render Views::Admin::Sites::Index.new(sites: @sites, site_admin_options: build_site_admin_options)
        end
        format.json do
          render json: SiteDatatable.new(
            params,
            view_context:,
            sites: @sites
          )
        end
      end
    end

    def show
      authorize @site
      @calendars = Calendar.that_appear_on_site(@site).order(:name)
      render Views::Admin::Sites::Show.new(site: @site, calendars: @calendars)
    end

    def new
      @site = Site.new
      @site.build_sites_neighbourhood
      authorize @site
      render Views::Admin::Sites::New.new(site: @site, **neighbourhood_props)
    end

    def edit
      authorize @site
      render Views::Admin::Sites::Edit.new(site: @site, **neighbourhood_props)
    end

    def create
      attributes = permitted_attributes(Site)
      @site = Site.new(attributes)
      authorize @site
      authorize_theme!(attributes)
      if @site.save
        flash[:success] = 'Site has been created'
        redirect_to admin_sites_path

      else
        flash.now[:danger] = 'Site was not created'
        set_variables_for_sites_neighbourhoods_selection
        render Views::Admin::Sites::New.new(site: @site, **neighbourhood_props), status: :unprocessable_content
      end
    end

    def update
      authorize @site
      attributes = permitted_attributes(@site)
      authorize_theme!(attributes)
      if @site.update(attributes)
        flash[:success] = 'Site was saved successfully'
        redirect_to edit_admin_site_path(@site)

      else
        flash.now[:danger] = 'Site was not saved'
        set_variables_for_sites_neighbourhoods_selection
        render Views::Admin::Sites::Edit.new(site: @site, **neighbourhood_props), status: :unprocessable_content
      end
    end

    def destroy
      authorize @site
      @site.destroy
      respond_to do |format|
        format.html do
          flash[:success] = 'Site was deleted'
          redirect_to admin_sites_url
        end

        format.json { head :no_content }
      end
    end

    private

    # Extension themes are root's to set (SitePolicy#permitted_themes). The
    # select never offers one to a site admin, so a submitted one is a forged
    # param: reject it rather than let strong params drop it silently and save
    # the rest of the form as if nothing had happened.
    #
    # Takes the whole attribute hash rather than the value, because a submitted
    # blank is a change (it strips the theme) while an absent key is not: a
    # form that edits only the contact email must not have to resend the theme.
    def authorize_theme!(attributes)
      return unless attributes.key?(:theme)
      return if policy(@site).permitted_theme?(attributes[:theme])

      raise Pundit::NotAuthorizedError.new(query: :update?, record: @site, policy: policy(@site))
    end

    def build_site_admin_options
      site_admin_ids = Site.where.not(site_admin_id: nil).distinct.pluck(:site_admin_id)
      User.where(id: site_admin_ids).order(:first_name, :last_name).map do |u|
        { value: u.id.to_s, label: [u.first_name, u.last_name].compact.join(' ') }
      end
    end

    def set_site
      @site ||= Site.friendly.includes(sites_neighbourhoods: :neighbourhood).find(params[:id]) # rubocop:disable Naming/MemoizedInstanceVariableName
    end

    def neighbourhood_props
      { all_neighbourhoods: @all_neighbourhoods, primary_neighbourhood_id: @primary_neighbourhood_id }
    end

    def set_variables_for_sites_neighbourhoods_selection
      @all_neighbourhoods = policy_scope(Neighbourhood).order(:name)
      begin
        set_site
      rescue ActiveRecord::RecordNotFound
        @primary_neighbourhood_id = nil
        @secondary_neighbourhood_ids = []
        @sites_neighbourhoods_ids = {}
      else
        @primary_neighbourhood_id = @site.primary_neighbourhood&.id
        @secondary_neighbourhood_ids = @site.secondary_neighbourhoods.pluck(:id)

        # Make a dictionary of { neighbourhood_id => sites_neighbourhood_id }
        @sites_neighbourhoods_ids =
          @site.sites_neighbourhoods.map { |sn| { sn.neighbourhood_id => sn.id } }
               .reduce({}, :merge)
      end
    end
  end
end
