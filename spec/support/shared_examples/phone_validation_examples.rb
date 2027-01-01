# frozen_string_literal: true

RSpec.shared_examples "validates a UK phone number" do |build_record:, attribute:, before_validation: nil|
  let(:validate_phone_record) do
    lambda do |record|
      allow(record).to receive(before_validation) if before_validation
      record.valid?
    end
  end

  it "accepts a UK phone number without an international prefix" do
    record = build_record.call("0161 123 4567")

    validate_phone_record.call(record)

    expect(record.errors[attribute]).to be_empty
  end

  it "accepts a UK phone number with a semicolon extension" do
    record = build_record.call("0161 123 4567;123")

    validate_phone_record.call(record)

    expect(record.errors[attribute]).to be_empty
  end

  it "accepts a UK phone number with an ext. extension" do
    record = build_record.call("0161 123 4567 ext. 123")

    validate_phone_record.call(record)

    expect(record.errors[attribute]).to be_empty
  end

  it "rejects an invalid phone number" do
    record = build_record.call("not a phone number")

    validate_phone_record.call(record)

    expect(record.errors[attribute]).to be_present
  end

  it "rejects an invalid phone number when it is changed on a saved record" do
    record = build_record.call("0161 123 4567")
    allow(record).to receive(before_validation) if before_validation
    record.save!
    record[attribute] = "not a phone number"

    validate_phone_record.call(record)

    expect(record.errors[attribute]).to be_present
  end

  it "allows an unchanged invalid phone number on a saved record" do
    record = build_record.call("0161 123 4567")
    allow(record).to receive(before_validation) if before_validation
    record.save!
    record.update_column(attribute, "not a phone number") # rubocop:disable Rails/SkipsModelValidations
    record.reload

    validate_phone_record.call(record)

    expect(record.errors[attribute]).to be_empty
  end

  it "rejects a non-UK phone number" do
    record = build_record.call("+1 212 555 0123")

    validate_phone_record.call(record)

    expect(record.errors[attribute]).to be_present
  end

  it "allows a blank phone number" do
    record = build_record.call(nil)

    validate_phone_record.call(record)

    expect(record.errors[attribute]).to be_empty
  end
end
