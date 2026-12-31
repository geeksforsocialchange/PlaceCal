# frozen_string_literal: true

class Views::Sites::News::Show < Views::Base
  theme_scope :article,
              parts: {
                divider: 'The rule under the breadcrumb.',
                root: 'The article under the hero: the date column, then the main column.',
                aside: 'The date column.',
                published: 'The publication date.',
                main: 'The main column: byline, partners, image, text and the back link.',
                author: 'The byline. Only when the article has an author.',
                partners: 'The partners the article is about, linked. Only when it names some.',
                image: 'The article\'s image and its credit. Only when it has an image.',
                image_credit: 'The image\'s credit. Only when it has one.',
                content: 'The article\'s text, with the pull quote.',
                back: 'The link back to the news index.'
              }

  register_output_helper :article_partner_links
  register_value_helper :article_date

  # The pull quote sits after the third paragraph of the body, or at the end
  # when the body has fewer than three.
  PULL_QUOTE_PARAGRAPH = 3

  prop :article, Article, reader: :private
  prop :site, Site, reader: :private
  # Computed in NewsController#show, by publish date within this site's own
  # articles. Either may be nil at either end of the list.
  prop :previous_article, _Nilable(::Article), reader: :private, default: nil
  prop :next_article, _Nilable(::Article), reader: :private, default: nil

  def view_template
    content_for(:title) { article.title }

    div(vocab: 'http://schema.org/', typeof: 'Article') do
      Shared::Hero(article.title, site.tagline, schema: 'name', section: t('news.show.section'))
      div(class: 'container-public mb-32') do
        Sites::Breadcrumb(
          trail: [[t('navigation.site.news'), news_index_path], [article.title, news_path(article)]],
          site_name: site.name
        )
        hr(**part(:divider, class: 'mt-1'))
        render_article_body
        render_page_actions
      end
    end
  end

  private

  def render_article_body
    div(**part(:root, class: 'grid gap-x-4.5 lg:grid-cols-aside-main')) do
      div(**part(:aside)) do
        p(**part(:published, class: 'm-0 font-bold text-right'), title: article.published_at.to_s) do
          plain article_date(article.published_at, t('news.show.date_format'))
        end
      end

      div(**part(:main, class: 'pr-40 max-md:px-2')) do
        if article.author&.full_name.present?
          # A byline, not a section heading: as an h3 straight after the
          # hero h1 it failed axe's heading-order rule on every article.
          p(**part(:author, class: 'mt-0 text-base')) do
            plain t('news.show.by')
            em { article.author.full_name }
          end
        end

        if article.partners.any?(&:visible?)
          p(**part(:partners, class: 'text-sm')) do
            article_partner_links(article)
            plain '.'
          end
        end

        render_image

        div(**part(:content, class: 'markdown-content')) { render_body_with_pull_quote }

        div(**part(:back)) do
          link_to t('news.show.back'), news_index_path
        end
      end
    end
  end

  # Page actions row (Components::Sites::PageActions, #3368): previous/next article
  # by publish date within this site, either of which may not exist at the
  # ends of the list, then back to the index.
  def render_page_actions
    links = []
    links << [t('news.show.previous'), news_path(previous_article)] if previous_article
    links << [t('news.show.next'), news_path(next_article)] if next_article
    links << [t('news.show.go_back'), news_index_path]
    Sites::PageActions(links:)
  end

  def render_image
    return if article.article_image.blank?

    div(**part(:image)) do
      image_tag article.article_image.url, class: 'border rounded-card overflow-hidden'
      p(**part(:image_credit)) { article.image_credit } if article.image_credit.present?
    end
  end

  # The cached body HTML is a sequence of sanitised <p>...</p> paragraphs
  # (see HtmlRenderCache). Splitting on the closing tag lets us drop the pull
  # quote in after the third paragraph, or at the end if there are fewer.
  #
  # Kramdown separates paragraphs with a blank line, so unless the body ends
  # exactly on a closing tag, the split leaves a trailing whitespace fragment
  # that is not itself a paragraph and must not be treated as one.
  def render_body_with_pull_quote
    html = article.body_html.to_s
    fragments = html.split('</p>')
    trailing = html.end_with?('</p>') ? '' : fragments.pop.to_s

    paragraphs = fragments.map { |paragraph| "#{paragraph}</p>" }
    insert_after = article.pull_quote.present? ? [PULL_QUOTE_PARAGRAPH, paragraphs.length].min - 1 : nil

    if paragraphs.empty?
      render_pull_quote if insert_after
    else
      paragraphs.each_with_index do |paragraph, index|
        raw safe(paragraph)
        render_pull_quote if index == insert_after
      end
    end

    raw safe(trailing) if trailing.present?
  end

  def render_pull_quote
    Sites::PullQuote(source: '', quote_context: '') { article.pull_quote }
  end
end
