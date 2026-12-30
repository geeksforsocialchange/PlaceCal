# frozen_string_literal: true

module Admin
  class ArticlesController < Admin::ApplicationController
    before_action :set_article, only: %i[edit update destroy]

    def index
      @articles = policy_scope(Article)
      authorize @articles

      respond_to do |format|
        format.html do
          @articles = @articles.order(updated_at: :desc, title: :asc)
          render Views::Admin::Articles::Index.new(articles: @articles)
        end
        format.json do
          render json: ArticleDatatable.new(
            params,
            view_context:,
            articles: @articles
          )
        end
      end
    end

    def new
      @article = params[:article] ? Article.new(article_params) : Article.new
      @article.partners = current_user.partners if current_user.partners.one?
      @article.author = current_user unless current_user.root?
      authorize @article
      render Views::Admin::Articles::New.new(article: @article)
    end

    def edit
      authorize @article
      render Views::Admin::Articles::Edit.new(article: @article)
    end

    def create
      @article = Article.new(article_params)
      @article.author ||= current_user unless current_user.root?

      authorize @article

      if @article.save
        flash[:success] = 'Article has been created'
        redirect_to admin_articles_path
      else
        flash.now[:danger] = 'Article has not been created'
        render Views::Admin::Articles::New.new(article: @article), status: :unprocessable_content
      end
    end

    def update
      authorize @article

      if @article.update(article_params)
        flash[:success] = 'Article was saved successfully'
        redirect_to policy(@article).edit? ? edit_admin_article_path(@article) : admin_articles_path
      else
        flash.now[:danger] = 'Article was not saved'
        render Views::Admin::Articles::Edit.new(article: @article), status: :unprocessable_content
      end
    end

    def destroy
      authorize @article
      @article.destroy
      flash[:success] = 'Article was deleted'
      redirect_to admin_articles_url
    end

    private

    def set_article
      @article = Article.friendly.find(params[:id])
    end

    def article_params
      policy = policy(@article || Article.new)
      attrs = permitted_attributes(@article || Article).except(*policy.disabled_fields)
      return attrs if policy.manages_all_articles?

      keep_unmanaged_ids(attrs, :partner_ids, policy_scope(Partner))
      keep_unmanaged_ids(attrs, :tag_ids, policy_scope(Partnership))
    end

    # Submitted ids count only inside +manageable+; ids the article already has outside it stay.
    def keep_unmanaged_ids(attrs, key, manageable)
      return attrs unless attrs.key?(key)

      existing = @article ? @article.public_send(key) : []
      submitted = manageable.where(id: attrs[key].compact_blank).pluck(:id)
      attrs[key] = submitted + (existing - manageable.where(id: existing).pluck(:id))
      attrs
    end
  end
end
