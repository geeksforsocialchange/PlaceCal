# frozen_string_literal: true

class Views::Sites::Default < Views::Base
  prop :site, Site, reader: :private
  prop :places_to_get_computer_access, ActiveRecord::Relation, reader: :private
  prop :places_with_free_wifi, ActiveRecord::Relation, reader: :private
  prop :region_tags, Array, reader: :private, default: -> { [] }
  prop :selected_region, _Nilable(::Tag), reader: :private, default: nil

  def view_template
    content_for(:description) { site.og_description }

    Sites::HeroSection(
      image_path: site.hero_image.url,
      image_srcset: ("#{site.hero_image.standard.url} 1130w, #{site.hero_image.url} 2260w" if site.hero_image.present?),
      image_webp_srcset: hero_webp_srcset,
      image_credit: site.hero_image_credit,
      title: site.hero_text,
      alttext: site.hero_alttext
    )

    render_region_filter
    render_mission
    render_about
    render_support
  end

  private

  # Only once images:hero_webp or a new upload has made the files, so the browser never picks a missing source
  def hero_webp_srcset
    hero = site.hero_image
    return unless hero.present? && hero.webp.file&.exists? && hero.standard_webp.file&.exists?

    "#{hero.standard_webp.url} 1130w, #{hero.webp.url} 2260w"
  end

  # A site with more than one Partnership tag offers the region filter on its
  # homepage too (#3368 D7); the choice then travels through the site nav.
  def render_region_filter
    return if region_tags.size < 2

    section do
      div(class: 'container-public') do
        Sites::RegionFilter(tags: region_tags, selected: selected_region)
      end
    end
  end

  def render_mission
    section(class: 'bg-rules pt-8 pb-4 mt-4 text-center') do
      div(class: 'container-narrow') do
        UI::Stack(gap: :xl, align: :center) do
          p { raw(mission_sentence) }
          UI::Button(variant: :secondary, href: events_path) { t('sites.home.whats_on') }
        end
      end
    end
  end

  def mission_sentence
    link = view_context.link_to(t('sites.home.mission_link'), partners_path)
    if site.place_name.present?
      t('sites.home.mission_html', link:, place: site.place_name)
    else
      t('sites.home.mission_no_place_html', link:)
    end
  end

  def render_about
    section(class: 'bg-rules text-center pb-4') do
      div(class: 'bg-rules py-2') do
        UI::RuledHeading(caps: true, tone: :background, size: :sm) { t('sites.home.about_us') }
      end
      div(class: 'container-narrow') do
        div(class: 'markdown-content first-p:font-serif first-p:text-xl') { raw safe(OrganiserHtml.call(site.description_html, under: 2)) }
        Sites::Profile(user: site.site_admin) if site.site_admin.present?
      end
    end
  end

  def render_support
    section(class: 'mt-12') do
      div(class: 'container-public') do
        div(class: 'grid gap-4.5 md:grid-cols-2 xl:grid-cols-3') do
          div { Sites::HelpCard(variant: :adding_events, site:) }
          div { Sites::HelpCard(places: places_to_get_computer_access, variant: :computer_access) } if places_to_get_computer_access.present?
          div { Sites::HelpCard(places: places_with_free_wifi, variant: :free_wifi) } if places_with_free_wifi.present?
          div { Sites::HelpCard(variant: :getting_help) }
        end
      end
    end
  end
end
