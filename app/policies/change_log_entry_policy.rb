# frozen_string_literal: true

# Covers the list of every change. A record's own log is shown to anyone who can edit that record.
class ChangeLogEntryPolicy < ApplicationPolicy
  def index?
    user.root?
  end

  class Scope < Scope
    def resolve
      user.root? ? scope.all : scope.none
    end
  end
end
