# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Partner Save Bar", :slow, type: :system do
  let!(:root_user) do
    create(:root_user,
           email: "root@placecal.org",
           password: "password",
           password_confirmation: "password")
  end

  let!(:partner) { create(:partner) }

  def visit_partner_edit
    url = admin_url("/partners/#{partner.id}/edit")
    visit url

    # Wait for page to fully load with retries for CI stability
    attempts = 0
    max_attempts = 3

    loop do
      attempts += 1
      break if page.has_css?('input[aria-label="Basic Info"]')

      if attempts >= max_attempts
        # Debug output on final failure
        Rails.logger.error "Partner edit page failed to load after #{attempts} attempts"
        Rails.logger.error "Current URL: #{page.current_url}"
        Rails.logger.error "Page title: #{begin
          page.title
        rescue StandardError
          'unknown'
        end}"
        raise Capybara::ExpectationNotMet, "Partner edit form tabs not found after #{max_attempts} attempts"
      end

      # Retry by reloading the page
      Rails.logger.warn "Retrying partner edit page load (attempt #{attempts})"
      visit url
    end

    # Wait for the Stimulus controllers to connect before interacting —
    # clicks before connect() are reverted or ignored (flaky in CI)
    wait_for_form_tabs
    wait_for_save_bar
  end

  # Types the value as real keystrokes so the save bar sees input events
  def modify_field(selector, value)
    find(selector).set(value)
  end

  it "keeps unsaved changes when a page of the change log is turned" do
    stub_const("ChangeLogQuery::PAGE_SIZE", 2)
    3.times { partner.update!(name: "Name number #{it}") }
    sign_in_as(root_user)
    visit_partner_edit
    click_tab("settings")
    modify_field("#partner_slug", "not-saved-yet")
    expect(page).to have_css("[data-testid='change-log']", text: "to Name number 2")

    click_link "Older changes"
    expect(page).to have_no_css("[data-testid='change-log']", text: "to Name number 2")
    expect(page).to have_link("Newer changes")
    expect(find_field("partner_slug").value).to eq("not-saved-yet")
  end

  describe "tab-aware buttons" do
    before do
      sign_in_as(root_user)
      visit_partner_edit
    end

    it "shows Save and Continue buttons on first tab (Basic Info)" do
      expect(page).to have_button("Save")
      expect(page).to have_button("Continue", visible: :all)
      expect(page).not_to have_button("Back", visible: :visible)
    end

    it "shows Back, Save, and Continue buttons on middle tabs" do
      # go_to_place_tab waits for the tab's :checked state, so the click can't
      # be silently swallowed before the save-bar listeners react (flaky in CI)
      go_to_place_tab

      # Wait for button visibility to update (JavaScript runs on setTimeout)
      expect(page).to have_button("Back")
      expect(page).to have_button("Save")
      expect(page).to have_button("Continue", visible: :all)
    end

    it "shows Back and Save buttons on Preview tab (no Continue)" do
      go_to_partner_tab("Preview")

      expect(page).to have_button("Back")
      expect(page).to have_button("Save")
      expect(page).not_to have_button("Continue", visible: :visible)
    end

    it "shows only Save button on Settings tab" do
      # Go to Settings tab
      click_tab("settings")

      expect(page).to have_button("Save")
      expect(page).not_to have_button("Back", visible: :visible)
      expect(page).not_to have_button("Continue", visible: :visible)
    end
  end

  describe "unsaved changes indicator" do
    before do
      sign_in_as(root_user)
      visit_partner_edit
    end

    it "does not show indicator initially" do
      expect(page).not_to have_selector("[data-save-bar-target='indicator']", visible: :visible)
    end

    it "shows indicator when form field is modified" do
      modify_field('input[name="partner[name]"]', "Modified Partner Name")

      expect(page).to have_text("Unsaved changes")
    end

    it "changes button text to include Save when dirty" do
      # Go to a middle tab first (waits for :checked — a raw click can be
      # swallowed before the save-bar listeners react, flaky in CI)
      go_to_place_tab

      # Initially shows "Back" and "Continue"
      expect(page).to have_button("Back")
      expect(page).to have_button("Continue", visible: :all)

      # Go back to basic and modify
      go_to_basic_info_tab
      modify_field('input[name="partner[name]"]', "Modified Partner Name")

      # Go to location tab again
      # Accept the confirmation dialog
      accept_confirm do
        find('input[aria-label="Location"]').click
      end

      # Wait for the accepted tab switch to land before asserting the buttons
      expect(page).to have_css('input[aria-label="Location"]:checked', visible: :all)

      # Now should show "Save & Back" and "Save & Continue"
      expect(page).to have_button("Save & Back")
      expect(page).to have_button("Save & Continue", visible: :all)
    end
  end

  describe "unsaved changes confirmation" do
    before do
      sign_in_as(root_user)
      visit_partner_edit
    end

    it "prompts when switching tabs with unsaved changes" do
      modify_field('input[name="partner[name]"]', "Modified Partner Name")

      # Try to switch tabs - should prompt
      dismiss_confirm do
        find('input[aria-label="Location"]').click
      end

      # Should still be on Basic Info tab
      expect(page).to have_css('input[aria-label="Basic Info"]:checked', visible: :all)
    end

    it "allows tab switch when confirmed" do
      modify_field('input[name="partner[name]"]', "Modified Partner Name")

      accept_confirm do
        find('input[aria-label="Location"]').click
      end

      # Should now be on Location tab
      expect(page).to have_css('input[aria-label="Location"]:checked', visible: :all)
    end

    it "does not prompt when switching tabs without changes" do
      # Wait for the form to settle into its clean (no unsaved changes) state
      # before switching. While field enhancements initialise, the save bar can
      # briefly read as dirty (its baseline snapshot races the enhancement); a
      # tab click during that window fires the unsaved-changes confirm, which —
      # with no accept_confirm here — is dismissed and cancels the switch, so
      # the Location tab never becomes checked (flaky in CI). A clean save bar
      # shows "Continue" rather than "Save & Continue".
      expect(page).to have_no_button("Save & Continue", visible: :all)

      # Switch tabs without making changes - no prompt expected
      go_to_place_tab
    end

    it "stays clean when a field fires a change event without changing" do
      expect(page).to have_css(".ts-wrapper", visible: :all)
      page.execute_script("document.querySelector('input[name=\"partner[name]\"]').dispatchEvent(new Event('change', { bubbles: true }))")

      go_to_place_tab
    end
  end

  describe "navigation with Continue/Back buttons" do
    before do
      sign_in_as(root_user)
      visit_partner_edit
    end

    it "navigates to next tab when clicking Continue without changes" do
      expect(page).to have_button("Continue", visible: :visible)
      click_button "Continue"

      # Wait for tab navigation and verify Location tab is checked
      expect(page).to have_css('input[aria-label="Location"]:checked', visible: :all)
    end

    it "navigates to previous tab when clicking Back without changes" do
      # Go to Location tab first (re-clicks if the click is dropped, #3341)
      go_to_place_tab
      expect(page).to have_button("Back", visible: :visible)

      click_button "Back"

      # Should be back on Basic Info tab
      expect(page).to have_css('input[aria-label="Basic Info"]:checked', visible: :all)
    end
  end
end
