# frozen_string_literal: true

module Admin
  class ApplicationController < ::ApplicationController
    layout -> { Views::Layouts::Admin::Application }

    before_action :authenticate_user!
    before_action :set_appsignal_namespace
    before_action :set_paper_trail_whodunnit
    before_action { Current.request_id = request.request_id }
    after_action :verify_authorized, except: :index
    after_action :verify_policy_scoped, only: :index
    protect_from_forgery with: :exception

    private

    def set_appsignal_namespace
      Appsignal::Transaction.current.set_namespace('admin')
    end
  end
end
