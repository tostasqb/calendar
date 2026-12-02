# The open page (/open): his free times, read only, for anyone he gives the
# address to. Off until he turns it on (Settings › Profile).
class AddOpenPageToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.boolean :open_page, null: false, default: false
      t.integer :open_days, null: false, default: 14
    end
  end
end
