class AddOtherGuestsToBookingLinks < ActiveRecord::Migration[8.1]
  def change
    # People the guest invited along: [{ "name" => …, "email" => … }].
    add_column :booking_links, :other_guests, :jsonb, default: [], null: false
  end
end
