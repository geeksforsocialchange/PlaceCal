# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin Articles", :slow, type: :system do
  include_context "admin login"

  let!(:partner) { create(:riverside_community_hub) }
  let!(:partner_two) { create(:oldtown_library) }
  let!(:partnership) { create(:partnership) }
  let!(:article) { create(:article) }

  describe "article form inputs" do
    it "allows selecting author, partners and tags", :aggregate_failures do
      click_link "Articles"
      await_datatables

      click_link article.title

      # Select author (on Text tab, which is default)
      author_node = tom_select_node("article_author")
      tom_select admin_user.to_s, xpath: author_node.path
      assert_tom_select_single admin_user.to_s, author_node

      # Navigate to References tab for partners and tags
      accept_confirm do
        find('input[aria-label*="References"]').click
      end

      # Select partners using stacked list selector
      stacked_list_select partner.name, partner_two.name, wrapper_class: "article_partners"
      assert_stacked_list_items [partner.name, partner_two.name], "article_partners"

      # Select tags using stacked list selector
      stacked_list_select partnership.name, wrapper_class: "article_tags"
      assert_stacked_list_items [partnership.name], "article_tags"

      click_button "Save"
      assert_has_flash(:success)

      # Verify data persists
      click_link "Articles"
      await_datatables
      click_link article.title

      # Ensure we're on the Text tab (tab state may be stored)
      find('input[aria-label*="Text"]').click

      author_node = tom_select_node("article_author")
      assert_tom_select_single admin_user.to_s, author_node

      # Navigate to References tab to verify partners and tags
      find('input[aria-label*="References"]').click

      assert_stacked_list_items [partner.name, partner_two.name], "article_partners"
      assert_stacked_list_items [partnership.name], "article_tags"
    end
  end

  describe "dragging the divider between Write and Preview" do
    def width_of(selector) = page.evaluate_script("document.querySelector(#{selector.to_json}).offsetWidth")

    def height_of(selector) = page.evaluate_script("document.querySelector(#{selector.to_json}).offsetHeight")

    it "resizes the text and preview and keeps the formatting buttons on one line", :aggregate_failures do
      article.update!(body: "Community is at the heart of what we do. " * 40)
      visit admin_url("/articles/#{article.id}/edit")
      expect(page).to have_css(".markdown-preview", text: "Community is at the heart")

      toolbar = "[data-markdown-preview-target='toolbar']"
      text_width = width_of("#article_body")
      preview_width = width_of(".markdown-preview")
      toolbar_height = height_of(toolbar)

      page.execute_script(<<~JS)
        const divider = document.querySelector("[data-markdown-preview-target='resizer']");
        const { left } = divider.getBoundingClientRect();
        const drag = (type, clientX) => divider.dispatchEvent(new MouseEvent(type, { clientX, bubbles: true, cancelable: true }));
        drag("mousedown", left);
        drag("mousemove", left - 100);
        drag("mouseup", left - 100);
      JS

      expect(width_of("#article_body")).to be_within(2).of(text_width - 100)
      expect(width_of(".markdown-preview")).to be_within(2).of(preview_width + 100)
      expect(height_of(toolbar)).to eq(toolbar_height)
      hidden_text = page.evaluate_async_script(<<~JS)
        const [done] = arguments;
        requestAnimationFrame(() => requestAnimationFrame(() => {
          const text = document.querySelector("#article_body");
          done(text.scrollHeight - text.clientHeight);
        }));
      JS
      expect(hidden_text).to eq(0)
    end
  end

  describe "names and markdown containing HTML" do
    let(:script) { "window.injected = true" }

    it "previews markdown without running anything in it", :aggregate_failures do
      article.update!(body: <<~MARKDOWN)
        **Bold "quoted"** and [a link](https://example.com)

        ![x" onload="#{script}](/apple-touch-icon-precomposed.png)

        ![https://a/onload=#{script.delete(' ')}//](/apple-touch-icon-precomposed.png)

        ![y" data-action="load->form-tabs#connect" style="position:fixed](/apple-touch-icon-precomposed.png)

        [bad link](javascript:#{script.delete(' ')})
      MARKDOWN
      visit admin_url("/articles/#{article.id}/edit")

      within ".markdown-preview" do
        expect(page).to have_css("strong", text: 'Bold "quoted"')
        expect(page).to have_css('a[href="https://example.com"][target="_blank"]', text: "a link")
        expect(page).to have_css("a:not([href])", text: "bad link")
        expect(page).to have_css("img")
        expect(page).to have_no_css("[onload], [data-action], [style]")
      end
      expect(page.evaluate_script("window.injected")).to be_nil
    end

    it "adds a partner to the list by its name as typed", :aggregate_failures do
      name = %(Tea & Cake <img src=x onerror="#{script}">)
      partner.update!(name:)
      visit admin_url("/articles/#{article.id}/edit")
      find('input[aria-label*="References"]').click

      stacked_list_select name, wrapper_class: "article_partners"

      assert_stacked_list_items [name], "article_partners"
      expect(page.evaluate_script("window.injected")).to be_nil
    end
  end
end
