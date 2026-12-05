# frozen_string_literal: true

module Validation
  # Simple URL format check — validates structure, not reachability.
  URL_REGEX = %r{\Ahttps?://[^\s]+\z}i.freeze

  # Calendar sources also accept webcal:// scheme
  CALENDAR_URL_REGEX = %r{\A(https?|webcal)://[^\s]+\z}i.freeze

  EMAIL_REGEX = /\A[\w+\-.]+@[a-z\d-]+(\.[a-z\d-]+)*\.[a-z]+\z/i.freeze
end
