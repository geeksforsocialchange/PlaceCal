# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin::Articles", type: :request do
  let!(:root_user) { create(:root_user) }
  let!(:editor_user) { create(:editor_user) }
  let!(:citizen_user) { create(:citizen_user) }
  let!(:partner_admin) { create(:partner_admin) }
  let(:partner) { partner_admin.partners.first }

  # Neighbourhood admin with partner in their district
  let!(:neighbourhood_admin) do
    admin = create(:neighbourhood_admin)
    # Put the partner's address in the admin's neighbourhood
    partner.address.update!(neighbourhood: admin.neighbourhoods.first)
    admin
  end

  describe "GET /admin/articles/new" do
    context "as a root user" do
      before { sign_in root_user }

      it "offers only partnerships in the partnerships picker" do
        partnership = create(:partnership)
        category = create(:category)
        facility = create(:facility)
        get new_admin_article_url(host: admin_host)

        options = Nokogiri::HTML(response.body).css(".article_tags select option").map(&:text)
        expect(options).to include(partnership.name)
        expect(options).not_to include(category.name, facility.name)
      end
    end

    context "as a neighbourhood admin" do
      before { sign_in neighbourhood_admin }

      it "shows partner in partner selector" do
        get new_admin_article_url(host: admin_host)
        expect(response).to be_successful
        expect(response.body).to include(partner.name)
      end

      it "preselects author as current user" do
        get new_admin_article_url(host: admin_host)
        expect(response).to be_successful
        # admin_name uses angle brackets which are HTML-escaped
        expect(response.body).to include(CGI.escapeHTML(neighbourhood_admin.admin_name))
      end
    end

    context "as a partner admin" do
      before { sign_in partner_admin }

      it "preselects their partner" do
        get new_admin_article_url(host: admin_host)
        expect(response).to be_successful
        # Partner should be in the selector
        expect(response.body).to include(partner.name)
      end

      it "preselects author as current user" do
        get new_admin_article_url(host: admin_host)
        expect(response).to be_successful
        # admin_name uses angle brackets which are HTML-escaped
        expect(response.body).to include(CGI.escapeHTML(partner_admin.admin_name))
      end
    end

    context "as an editor" do
      before { sign_in editor_user }

      it "preselects author as current user" do
        get new_admin_article_url(host: admin_host)
        expect(response).to be_successful
        # admin_name uses angle brackets which are HTML-escaped
        expect(response.body).to include(CGI.escapeHTML(editor_user.admin_name))
      end
    end
  end

  describe "POST /admin/articles" do
    context "with bad image upload" do
      before { sign_in root_user }

      it "shows error for invalid image type" do
        new_article_params = {
          title: "a new article",
          body: "alpha beta cappa delta epsilon foxtrot etc",
          author_id: root_user.id,
          article_image: fixture_file_upload("bad-cat-picture.bmp")
        }

        post admin_articles_url(host: admin_host), params: { article: new_article_params }

        expect(response).not_to be_redirect
        expect(response.body).to include("error prohibited this Article from being saved")
        expect(response.body).to include("Article image")
        expect(response.body).to include("not allowed to upload")
        expect(response.body).to include("bmp")
      end
    end
  end

  describe "PUT /admin/articles/:id" do
    let(:article) { create(:article) }

    context "with bad image upload" do
      before { sign_in root_user }

      it "shows error for invalid image type" do
        article_params = {
          title: article.title,
          body: article.body,
          author_id: article.author_id,
          article_image: fixture_file_upload("bad-cat-picture.bmp")
        }

        put admin_article_url(article, host: admin_host), params: { article: article_params }

        expect(response).not_to be_redirect
        expect(response.body).to include("error prohibited this Article from being saved")
        expect(response.body).to include("Article image")
        expect(response.body).to include("not allowed to upload")
        expect(response.body).to include("bmp")
      end
    end
  end

  describe "articles belonging to another organisation" do
    let(:other_partner) { create(:partner, name: "Other Organisation") }
    let!(:other_article) do
      create(:draft_article, title: "Their draft", body: "Unpublished text").tap { |a| a.partners << other_partner }
    end

    shared_examples "an admin without access" do
      it "refuses the edit page" do
        get edit_admin_article_url(other_article, host: admin_host)

        expect(response).to be_redirect
        expect(response.body).not_to include("Unpublished text")
      end

      it "refuses to change it" do
        put admin_article_url(other_article, host: admin_host), params: { article: { title: "Changed" } }

        expect(other_article.reload.title).to eq("Their draft")
      end

      it "refuses to delete it" do
        expect { delete admin_article_url(other_article, host: admin_host) }.not_to change(Article, :count)
      end
    end

    context "as a partner admin" do
      before { sign_in partner_admin }

      it_behaves_like "an admin without access"
    end

    context "as a neighbourhood admin" do
      before { sign_in neighbourhood_admin }

      it_behaves_like "an admin without access"
    end

    it "lets an editor change it" do
      sign_in editor_user
      put admin_article_url(other_article, host: admin_host), params: { article: { title: "Edited" } }

      expect(other_article.reload.title).to eq("Edited")
    end
  end

  describe "assigning partners, partnerships and author" do
    let(:other_partner) { create(:partner) }
    let(:other_partnership) { create(:partnership) }
    let(:new_article_params) { { title: "New article", body: "Some text" } }

    context "as a partner admin" do
      before { sign_in partner_admin }

      it "drops partners and partnerships they do not manage when creating" do
        post admin_articles_url(host: admin_host),
             params: { article: new_article_params.merge(partner_ids: [partner.id, other_partner.id], tag_ids: [other_partnership.id]) }

        article = Article.find_by!(title: "New article")
        expect(article.partners).to contain_exactly(partner)
        expect(article.tags).to be_empty
      end

      it "makes them the author, whoever they submit" do
        post admin_articles_url(host: admin_host),
             params: { article: new_article_params.merge(partner_ids: [partner.id], author_id: root_user.id) }

        expect(Article.find_by!(title: "New article").author).to eq(partner_admin)
      end

      it "keeps the existing author and the partners and partnerships they do not manage when updating" do
        article = create(:article, author: editor_user, partners: [partner, other_partner], tags: [other_partnership])

        put admin_article_url(article, host: admin_host),
            params: { article: { title: "Updated", author_id: root_user.id, partner_ids: [partner.id], tag_ids: [""] } }

        article.reload
        expect(article.title).to eq("Updated")
        expect(article.author).to eq(editor_user)
        expect(article.partners).to contain_exactly(partner, other_partner)
        expect(article.tags).to contain_exactly(other_partnership)
      end

      it "locks the partners and partnerships they do not manage" do
        article = create(:article, partners: [partner, other_partner], tags: [other_partnership])

        get edit_admin_article_url(article, host: admin_host)

        page = Nokogiri::HTML(response.body)
        locked = page.css("[data-item-id]").select { |item| item.text.include?("Locked") }.pluck("data-item-name")
        expect(locked).to contain_exactly(other_partner.name, other_partnership.name)
      end

      it "returns to the list after removing the article from their only partner" do
        article = create(:article, partners: [partner, other_partner])

        put admin_article_url(article, host: admin_host), params: { article: { partner_ids: [""] } }

        expect(article.reload.partners).to contain_exactly(other_partner)
        expect(response).to redirect_to(admin_articles_url(host: admin_host))
      end
    end

    it "lets an editor assign any partner, partnership and author" do
      sign_in editor_user
      post admin_articles_url(host: admin_host),
           params: { article: new_article_params.merge(partner_ids: [other_partner.id], tag_ids: [other_partnership.id], author_id: root_user.id) }

      article = Article.find_by!(title: "New article")
      expect(article.partners).to contain_exactly(other_partner)
      expect(article.tags).to contain_exactly(other_partnership)
      expect(article.author).to eq(root_user)
    end
  end
end
