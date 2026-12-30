# frozen_string_literal: true

class Views::Admin::Sites::New < Views::Admin::Base
  prop :site, Site, reader: :private

  def view_template
    PageHeader(model_name: 'Site', new_record: true)
    render Views::Admin::Sites::Form.new(site:)
  end
end
