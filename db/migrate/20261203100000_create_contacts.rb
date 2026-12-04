# His saved Google contacts, one row per contact per account (Google's
# People API, read only). People he has only met come from the events
# themselves (People), so they need no table.
class CreateContacts < ActiveRecord::Migration[8.1]
  def change
    create_table :contacts do |t|
      t.references :google_account, null: false, foreign_key: true
      t.string :resource_name, null: false
      t.string :name
      t.string :organization
      t.string :email, null: false
      t.jsonb :emails, null: false, default: []
      t.string :search_text, null: false, default: ""
      t.timestamps
    end
    add_index :contacts, %i[google_account_id resource_name], unique: true
    add_index :contacts, :email

    add_column :google_accounts, :contacts_error, :string
    add_column :google_accounts, :contacts_synced_at, :datetime
  end
end
