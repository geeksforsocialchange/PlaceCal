# frozen_string_literal: true

module Admin
  class ChangeLogController < Admin::ApplicationController
    def index
      authorize ChangeLogEntry
      entries = policy_scope(ChangeLogEntry)
      entries = entries.where(event: 'destroy') if params[:deleted]

      render Views::Admin::ChangeLog::Index.new(log: ChangeLogQuery.new(entries, before: params[:before].presence&.to_i), deleted: params[:deleted].present?)
    end

    private

    def user_not_authorized
      redirect_to admin_root_path
    end
  end
end
