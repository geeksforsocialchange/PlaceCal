# frozen_string_literal: true

class Views::Admin::Articles::FormTabText < Views::Admin::Base
  prop :form, ActionView::Helpers::FormBuilder, reader: :private

  def view_template
    article = form.object
    disabled_fields = policy(article).disabled_fields

    div(class: 'space-y-6') do
      render_details_section(article, disabled_fields)
      render_body_section
      render_pull_quote_section
    end
  end

  private

  def render_details_section(article, disabled_fields)
    div(class: 'space-y-3') do
      h2(class: 'text-base font-semibold flex items-center gap-2') do
        raw icon(:edit, size: '4')
        plain t('admin.articles.sections.details')
      end

      div(class: 'space-y-4') do
        render_title_field
        render_author_and_date(article, disabled_fields)
      end
    end
  end

  def render_title_field
    Field(for: 'article_title', label: attr_label(:article, :title), required: true) do |f|
      raw form.input_field(:title, as: :string, class: 'input input-bordered w-full text-xl font-semibold', **f.aria,
                                   id: 'article_title',
                                   placeholder: t('admin.articles.fields.title_placeholder'))
    end
  end

  def render_author_and_date(article, disabled_fields)
    div(class: 'flex flex-col sm:flex-row sm:items-end gap-4') do
      render_author_field(article, disabled_fields)
      render_publication_date(article) unless article.new_record?
    end
  end

  def render_author_field(article, disabled_fields)
    fieldset(class: 'fieldset min-w-64 article_author') do
      raw form.label(:author_id, attr_label(:article, :author), class: 'fieldset-legend')

      if disabled_fields.include?(:author_id)
        div(class: 'text-base-content font-medium') { article.author&.admin_name || 'Unknown' }
      else
        raw form.select(
          :author_id,
          User.order(:last_name, :first_name).map { |u| [u.admin_name, u.id] },
          { include_blank: t('admin.placeholders.select_model', model: attr_label(:article, :author).downcase) },
          {
            class: 'select select-bordered w-full',
            id: 'article_author_id',
            'aria-label': attr_label(:article, :author),
            data: { controller: 'tom-select' }
          }
        )
      end
    end
  end

  def render_publication_date(article)
    fieldset(class: 'fieldset w-auto') do
      legend(class: 'fieldset-legend') { t('admin.articles.fields.published') }
      div(class: 'input input-bordered h-9 flex items-center gap-2 bg-base-200/50 cursor-default') do
        raw icon(:calendar, size: '4', css_class: 'text-gray-600')

        if article.published_at.present?
          span(class: 'text-base-content') { article.published_at.strftime('%d %b %Y') }
          span(class: 'text-gray-600 text-sm') do
            plain "(#{t('admin.time.ago', time: time_ago_in_words(article.published_at))})"
          end
        else
          span(class: 'text-gray-600 italic') { t('admin.articles.fields.not_published') }
        end
      end
    end
  end

  def render_body_section
    div do
      raw form.label(:body, class: 'fieldset-legend') {
        "#{attr_label(:article, :body)} <span class=\"text-error\" aria-hidden=\"true\">#{t('admin.labels.required')}</span>".html_safe
      }

      p(class: 'text-sm text-gray-600 mb-3') do
        plain 'This field accepts '
        a(
          href: 'https://www.markdownguide.org/basic-syntax/',
          class: 'link underline text-placecal-teal-dark hover:no-underline',
          target: '_blank'
        ) { 'Markdown syntax' }
        plain '.'
      end

      MarkdownEditor(form:, body_field_name: :body, body_field_id: :article_body, aria: { 'aria-required': true })
    end
  end

  def render_pull_quote_section
    fieldset(class: 'fieldset') do
      raw form.label(:pull_quote, t('admin.articles.fields.pull_quote_label'), class: 'fieldset-legend')
      p(class: 'text-sm text-gray-600 mb-2') { t('admin.articles.fields.pull_quote_hint') }
      raw form.input_field(:pull_quote, as: :text, class: 'textarea textarea-bordered w-full',
                                        placeholder: t('admin.articles.fields.pull_quote_placeholder'))
    end
  end
end
