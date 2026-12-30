# frozen_string_literal: true

# Changes from the change log, newest first
class Components::Admin::ChangeList < Components::Admin::Base
  include Phlex::Rails::Helpers::L

  prop :log, ChangeLogQuery
  # Names the changed record too, for lists that cover more than one
  prop :show_item, _Boolean, default: false

  register_value_helper :current_user

  EVENT_ICONS = { 'create' => :plus, 'update' => :edit, 'destroy' => :trash }.freeze

  def view_template
    return EmptyState(icon: :clock, message: t('admin.change_log.empty')) if @log.changes.empty?

    ul(class: 'divide-y divide-base-300', data_testid: 'change-log') do
      @log.changes.each { |change| render_change(change) }
    end
  end

  private

  def render_change(change)
    li(class: 'py-4 flex gap-3') do
      span(class: 'mt-0.5 text-gray-600') { icon(EVENT_ICONS.fetch(change.event), size: '4') }
      div(class: 'min-w-0 flex-1') do
        div(class: 'flex flex-wrap items-baseline justify-between gap-x-4') do
          p(class: 'text-sm') { render_summary(change) }
          time(class: 'text-sm text-gray-600', datetime: change.created_at.iso8601) { l(change.created_at, format: :change_log) }
        end
        render_fields(change)
      end
    end
  end

  def render_summary(change)
    render_actor(change)
    whitespace
    plain t("admin.change_log.events.#{change.event}")
    whitespace
    @show_item ? render_item(change) : plain(t('admin.change_log.this_item', item: model_name(change)))
  end

  def render_actor(change)
    if change.user && current_user.root?
      link_to change.user.log_name, edit_admin_user_path(change.user), class: 'link link-hover font-semibold'
    else
      span(class: 'font-semibold') { actor_name(change) }
    end
  end

  def actor_name(change)
    return t('admin.change_log.automatic') if change.whodunnit.nil?

    change.user&.log_name || t('admin.change_log.deleted_account')
  end

  def render_item(change)
    plain "#{model_name(change)} "
    name = @log.item_name(change) || "##{change.item_id}"
    if @log.item_exists?(change)
      link_to name, public_send(:"edit_admin_#{change.item_type.underscore}_path", change.item_id), class: 'link link-hover font-semibold'
    else
      span(class: 'font-semibold') { name }
    end
  end

  def model_name(change)
    change.item_type.constantize.model_name.human.downcase
  end

  def render_fields(change)
    return if change.event == 'destroy' || change.fields.empty?

    ul(class: 'mt-1 space-y-0.5 text-sm text-gray-700') do
      change.fields.each { |field, values| li(class: 'break-words') { field_text(change, field, values) } }
    end
  end

  def field_text(change, field, values)
    label = field_label(change, field)
    return t('admin.change_log.changed', field: label) if values.nil?
    return links_text(label, field, values) if values.is_a?(Hash)

    from, to = values.map { value_text(change, field, it) }
    change.event == 'create' ? t('admin.change_log.set', field: label, to:) : t('admin.change_log.changed_from', field: label, from:, to:)
  end

  def links_text(label, field, values)
    parts = values.map { |direction, ids| t("admin.change_log.#{direction}", names: ids.map { linked_name(field, it) }.to_sentence) }
    "#{label}: #{parts.join('; ')}"
  end

  def value_text(change, field, value)
    return t('admin.change_log.nothing') if value.nil? || value == ''
    return t("admin.change_log.#{value ? 'yes' : 'no'}") if value.in?([true, false])

    return linked_name(field, value) if ChangeLogQuery::LINKED.key?(field)

    enumerized_text(change, field, value) || value.to_s
  end

  def enumerized_text(change, field, value)
    model = change.item_type.constantize
    model.enumerized_attributes[field]&.find_value(value)&.text if model.respond_to?(:enumerized_attributes)
  end

  def linked_name(field, id)
    @log.name_of(field, id) || t('admin.change_log.deleted_item', item: ChangeLogQuery::LINKED.fetch(field).model_name.human.downcase)
  end

  def field_label(change, field)
    t("admin.change_log.fields.#{field}", default: change.item_type.constantize.human_attribute_name(field))
  end
end
