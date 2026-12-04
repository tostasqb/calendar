require "rails_helper"

RSpec.describe ContactsSync do
  let(:account) { create(:google_account, :connected, email: "me@example.com") }
  let(:url) { "https://people.googleapis.com/v1/people/me/connections" }

  def person(id, name, *emails, organization: nil)
    { "resourceName" => "people/#{id}", "names" => [ { "displayName" => name, "metadata" => { "primary" => true } } ],
      "emailAddresses" => emails.map { { "value" => it } }, "organizations" => (organization ? [ { "name" => organization } ] : []) }
  end

  def stub_contacts(*pages)
    stub = stub_request(:get, url).with(query: hash_including({}))
    pages.each { |page| stub = stub.to_return(status: 200, body: page.to_json, headers: { "Content-Type" => "application/json" }) }
  end

  it "copies the contacts that have an address, page by page, and drops the ones deleted in Google" do
    account.contacts.create!(resource_name: "people/gone", email: "gone@example.com", emails: [ "gone@example.com" ])
    stub_contacts({ "connections" => [ person(1, "Sofia Marques", "Sofia@Atlas.example", organization: "Atlas") ], "nextPageToken" => "p2" },
      { "connections" => [ person(2, "Rita", "rita@example.com", "rita@example.org"), person(3, "No address") ] })
    described_class.new(account).run
    expect(account.contacts.order(:email).pluck(:name, :email, :emails, :organization)).to eq([
      [ "Rita", "rita@example.com", [ "rita@example.com", "rita@example.org" ], nil ],
      [ "Sofia Marques", "sofia@atlas.example", [ "sofia@atlas.example" ], "Atlas" ]
    ])
    expect(account.contacts.find_by(email: "sofia@atlas.example").search_text).to include("sofia marques atlas")
    expect(account.reload.contacts_synced_at).to be_present
  end

  it "remembers that an account connected before contacts needs signing in again" do
    stub_request(:get, url).with(query: hash_including({}))
      .to_return(status: 403, body: { "error" => { "message" => "Request had insufficient authentication scopes." } }.to_json, headers: { "Content-Type" => "application/json" })
    described_class.new(account).run
    expect(account.reload).to be_contacts_need_consent
  end

  it "leaves demo accounts alone" do
    demo = create(:google_account)
    described_class.new(demo).run
    expect(demo.reload.contacts_synced_at).to be_nil
  end
end
