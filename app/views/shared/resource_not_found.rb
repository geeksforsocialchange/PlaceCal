# frozen_string_literal: true

class Views::Shared::ResourceNotFound < Views::Base
  theme_scope :not_found,
              parts: {
                root: 'The page\'s column.',
                title: 'The page\'s h1. On the directory the hero band holds it instead.',
                body: 'The line under the title.',
                links: 'The links on to the site\'s home, events and partners.'
              }

  prop :directory, _Boolean, default: false
  # A dormant or ended partner, which the page names
  prop :partner, _Nilable(Partner), default: nil

  def view_template
    Directory::PageHero(title:, kicker: @partner ? Partner.model_name.human : t('shared.resource_not_found.kicker')) if @directory
    div(**part(:root, class: 'container-narrow py-16 text-center')) do
      UI::Stack(gap: :lg, align: :center) do
        UI::Stack(gap: :sm, align: :center) do
          h1(**part(:title, class: 'text-hero')) { title } unless @directory
          p(**part(:body, class: 'text-subhead')) { body }
        end
        @directory ? render_links(:dark, :dark_outline) : render_links(:primary, :outline)
      end
    end
  end

  private

  def title
    @partner ? t("shared.partner_unavailable.#{@partner.status}.title", name: @partner.name) : t('shared.resource_not_found.title')
  end

  def body
    @partner ? t("shared.partner_unavailable.#{@partner.status}.body") : t('shared.resource_not_found.body')
  end

  def render_links(home, others)
    UI::Cluster(as: :ul, gap: :sm, justify: :center, **part(:links)) do
      li { UI::Button(variant: home, href: root_path) { t('shared.resource_not_found.home') } }
      li { UI::Button(variant: others, href: events_path) { t('shared.resource_not_found.events') } }
      li { UI::Button(variant: others, href: partners_path) { t('shared.resource_not_found.partners') } }
    end
  end
end
