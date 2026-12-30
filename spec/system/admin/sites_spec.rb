# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin Sites", :slow, type: :system do
  include_context "admin login"

  let!(:partnership) { create(:partnership) }
  let!(:site) { create(:site) }
  let!(:riverside_ward) { create(:riverside_ward) }
  let!(:oldtown_ward) { create(:oldtown_ward) }
  let!(:sites_neighbourhood) do
    create(:sites_neighbourhood, site:, neighbourhood: riverside_ward)
  end

  describe "tom-select inputs on site form" do
    # Helper to click site form tabs (daisyUI radio tab inputs)
    # Accepts any unsaved changes confirmation that may appear
    def click_site_tab(tab_name)
      tab = find("input.tab[aria-label*='#{tab_name}']")
      begin
        accept_confirm { tab.click }
      rescue Capybara::ModalNotFound
        # No confirmation dialog appeared, which is fine
      end
      # Wait for tab panel to be visible
      tab_hash = tab["data-hash"]
      expect(page).to have_css("[data-section='#{tab_hash}']", visible: true) if tab_hash
    end

    it "allows adding neighbourhoods via cascading picker", :aggregate_failures do
      click_link "Sites"
      click_link "Add Site"

      # Navigate to Neighbourhoods tab
      click_site_tab "Neighbourhoods"

      # Add additional neighbourhood via nested form
      click_link "Add neighbourhood"

      # Should see cascading neighbourhood controller initialized
      expect(page).to have_css('[data-controller="cascading-neighbourhood"]')

      # The country selector should be present
      within(all('[data-controller="cascading-neighbourhood"]').last) do
        expect(page).to have_css('[data-cascading-neighbourhood-target="country"]')
      end
    end

    it "allows selecting partnerships", :aggregate_failures do
      click_link "Sites"
      click_link "Add Site"

      # Select tags - need to navigate to Partnerships tab
      click_site_tab "Partnerships"
      tags_node = tom_select_node("site_tags")
      tom_select partnership.name, xpath: tags_node.path
      assert_tom_select_multiple [partnership.name], tags_node
    end
  end

  describe "neighbourhoods list" do
    it "removes the only neighbourhood and saves", :aggregate_failures do
      click_link "Sites"
      await_datatables
      click_link site.name
      find("button", text: "Save")

      # Re-clicks if the click is dropped (#3341)
      click_tab_matching("input.tab[aria-label*='Neighbourhoods']")

      within(".nested-form-sites-neighbourhoods") do
        expect(page).to have_css(".nested-fields.card", text: riverside_ward.shortname, count: 1)
        expect(page).to have_link("Add neighbourhood")
        find(".nested-fields.card a[data-action*='nested-form#remove']").click
        expect(page).to have_no_css(".nested-fields.card")
      end

      click_button "Save"

      expect(page).to have_text("Site was saved successfully")
      expect(site.reload.neighbourhoods).to be_empty
    end
  end
end
