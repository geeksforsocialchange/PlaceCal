# frozen_string_literal: true

require "rails_helper"

RSpec.describe Components::Admin::MarkdownEditor, type: :component do
  let(:form) { SimpleForm::FormBuilder.new(:article, Article.new, view_context, {}) }

  before do
    render_inline(described_class.new(form:, body_field_name: "body", body_field_id: "article_body"))
  end

  it "renders the editor textarea with its configured id and preview actions" do
    expect(page).to have_css("textarea#article_body[name='article[body]']")
    expect(page).to have_css("[data-controller='auto-expand']")
    expect(page).to have_css("[data-markdown-preview-target='input']")
    expect(page).to have_css("[data-action='input->markdown-preview#updatePreview keydown->markdown-preview#handleKeydown']")
  end

  it "forwards ARIA attributes to the editor textarea" do
    render_inline(described_class.new(
                    form:,
                    body_field_name: "body",
                    body_field_id: "article_body",
                    aria: { "aria-label": I18n.t("admin.markdown_editor.write"), "aria-describedby": "article_body_hint" }
                  ))

    expect(page).to have_css(
      "textarea#article_body[aria-label='#{I18n.t('admin.markdown_editor.write')}']" \
      "[aria-describedby='article_body_hint']"
    )
  end

  it "renders toolbar buttons for each markdown action" do
    {
      bold: "insertBold",
      italic: "insertItalic",
      link: "insertLink",
      h2: "insertH2",
      h3: "insertH3",
      bullet_list: "insertBulletList",
      blockquote: "insertBlockquote",
      code: "insertCode"
    }.each do |key, action|
      expect(page).to have_css(
        "button[type='button'][title='#{I18n.t("admin.markdown_editor.toolbar.#{key}")}']" \
        "[data-action='click->markdown-preview##{action}']"
      )
    end
  end

  it "renders localized editor and preview labels and the preview placeholder" do
    expect(page).to have_text(I18n.t("admin.markdown_editor.write"))
    expect(page).to have_text(I18n.t("admin.markdown_editor.preview"))
    expect(page).to have_css(
      "[data-markdown-preview-target='output']",
      text: I18n.t("admin.markdown_editor.preview_placeholder")
    )
  end

  it "wires the toolbar, editor, and preview panes to the controller" do
    %w[container editorPane previewPane toolbar resizer output].each do |target|
      expect(page).to have_css("[data-markdown-preview-target='#{target}']")
    end

    expect(page).to have_css("[data-markdown-preview-target='resizer'][data-action='mousedown->markdown-preview#startResize']")
  end

  it "resizes the text and the preview, and leaves the toolbar out of both panes", :aggregate_failures do
    expect(page).to have_css("[data-markdown-preview-target='editorPane'] textarea#article_body")
    expect(page).to have_css("[data-markdown-preview-target='previewPane'] [data-markdown-preview-target='output']")
    expect(page).to have_no_css("[data-markdown-preview-target='container'] [data-markdown-preview-target='toolbar']")
  end

  it "renders the Markdown hint with its syntax link in sentence order" do
    expect(page).to have_css("p", text: "This field accepts Markdown syntax.")
    expect(page).to have_css("p a[href='https://www.markdownguide.org/basic-syntax/'][target='_blank']", text: "Markdown syntax")
  end
end
