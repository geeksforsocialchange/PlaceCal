# frozen_string_literal: true

module Admin
  class ChangeLogController < Admin::ApplicationController
    def index
      authorize ChangeLogEntry
      entries = policy_scope(ChangeLogEntry)
      entries = entries.where(event: 'destroy') if params[:deleted]

      log = ChangeLogQuery.new(entries, before: params[:before].presence&.to_i, after: params[:after].presence&.to_i)
      render Views::Admin::ChangeLog::Index.new(log:, deleted: params[:deleted].present?)
    end

    private

    def user_not_authorized
      redirect_to admin_root_path
    end
  end
end
