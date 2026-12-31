# frozen_string_literal: true

class Components::Admin::MarkdownEditor < Components::Admin::Base
  register_value_helper :link_to

  prop :form, ActionView::Helpers::FormBuilder, reader: :private
  prop :body_field_name, _Union(String, Symbol), reader: :private
  prop :body_field_id, _Union(String, Symbol), reader: :private
  prop :aria, _Nilable(Hash), reader: :private

  def view_template
    div(data: { controller: 'markdown-preview' }) do
      render_markdown_hint
      render_markdown_header
      render_markdown_content
    end
  end

  private

  def render_markdown_hint
    markdown_link = link_to(
      t('admin.markdown_editor.hint_link'),
      'https://www.markdownguide.org/basic-syntax/',
      class: 'link underline text-placecal-teal-dark hover:no-underline',
      target: '_blank',
      rel: 'noopener noreferrer'
    )

    p(class: 'text-sm text-gray-600 mb-3') do
      raw safe(t('admin.markdown_editor.hint_html', markdown_syntax: markdown_link))
    end
  end

  def render_markdown_header
    div(class: 'flex items-center gap-0 mb-2', data: { markdown_preview_target: 'container' }) do
      div(class: 'flex-1 min-w-64 flex items-center justify-between', data: { markdown_preview_target: 'editorPane' }) do
        div(class: 'text-xs font-medium text-gray-600 flex items-center gap-1') do
          raw icon(:edit, size: '3')
          plain t('admin.markdown_editor.write')
        end

        render_markdown_toolbar
      end

      div(class: 'hidden lg:block w-4')

      div(class: 'hidden lg:flex flex-1 min-w-64 items-center', data: { markdown_preview_target: 'previewPane' }) do
        div(class: 'text-xs font-medium text-gray-600 flex items-center gap-1') do
          raw icon(:eye, size: '3')
          plain t('admin.markdown_editor.preview')
        end
      end
    end
  end

  def render_markdown_toolbar
    div(class: 'flex flex-wrap items-center gap-0.5', data: { markdown_preview_target: 'toolbar' }) do
      toolbar_button('click->markdown-preview#insertBold', t('admin.markdown_editor.toolbar.bold')) do
        strong { 'B' }
      end
      toolbar_button('click->markdown-preview#insertItalic', t('admin.markdown_editor.toolbar.italic')) do
        em { 'I' }
      end
      toolbar_button('click->markdown-preview#insertLink', t('admin.markdown_editor.toolbar.link')) do
        raw icon(:link, size: '4')
      end

      div(class: 'divider divider-horizontal mx-0.5 h-4')

      toolbar_button('click->markdown-preview#insertH2', t('admin.markdown_editor.toolbar.h2')) { 'H2' }
      toolbar_button('click->markdown-preview#insertH3', t('admin.markdown_editor.toolbar.h3')) { 'H3' }

      div(class: 'divider divider-horizontal mx-0.5 h-4')

      toolbar_button('click->markdown-preview#insertBulletList', t('admin.markdown_editor.toolbar.bullet_list')) do
        raw icon(:list, size: '4')
      end
      toolbar_button('click->markdown-preview#insertBlockquote', t('admin.markdown_editor.toolbar.blockquote')) do
        raw safe('&ldquo;')
      end
      toolbar_button('click->markdown-preview#insertCode', t('admin.markdown_editor.toolbar.code')) do
        code(class: 'text-xs') { raw safe('&lt;/&gt;') }
      end
    end
  end

  def render_markdown_content
    div(class: 'flex gap-0', data: { markdown_preview_target: 'contentContainer' }) do
      # Editor
      div(class: 'flex-1 min-w-64', data: { markdown_preview_target: 'editorContent' }) do
        raw form.input_field(
          body_field_name,
          as: :text,
          class: 'textarea textarea-bordered w-full min-h-96 font-mono text-sm resize-none',
          data: {
            controller: 'auto-expand',
            markdown_preview_target: 'input',
            action: 'input->markdown-preview#updatePreview keydown->markdown-preview#handleKeydown'
          },
          id: body_field_id,
          **aria
        )
      end

      # Resizer handle
      div(
        class: 'hidden lg:flex w-4 cursor-col-resize items-center justify-center group hover:bg-base-200 transition-colors',
        data: { markdown_preview_target: 'resizer', action: 'mousedown->markdown-preview#startResize' }
      ) do
        div(class: 'w-1 h-8 rounded-full bg-base-300 group-hover:bg-placecal-orange transition-colors')
      end

      # Preview
      div(class: 'hidden lg:block flex-1 min-w-64', data: { markdown_preview_target: 'previewContent' }) do
        div(class: 'border border-base-300 rounded-lg px-6 py-2 min-h-96 bg-base-100 overflow-y-auto') do
          div(data: { markdown_preview_target: 'output' }, class: 'markdown-preview wrap-anywhere') do
            p(class: 'text-gray-500 italic') { t('admin.markdown_editor.preview_placeholder') }
          end
        end
      end
    end
  end

  def toolbar_button(action, title, &)
    button(type: 'button', class: 'btn btn-ghost btn-xs px-2', data: { action: }, title:, &)
  end
end
