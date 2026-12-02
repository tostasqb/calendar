# What a new booking link starts with (Settings › Profile): its length, how
# many days it stays open, and whether it adds Google Meet.
class AddLinkDefaultsToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.integer :link_minutes, null: false, default: 30
      t.integer :link_window_days, null: false, default: 14
      t.boolean :link_meet, null: false, default: true
    end
  end
end
