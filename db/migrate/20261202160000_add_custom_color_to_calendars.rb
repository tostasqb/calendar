# His own colour for a calendar, in this app only; Google's stays in `color`
# and keeps syncing.
class AddCustomColorToCalendars < ActiveRecord::Migration[8.1]
  def change
    add_column :calendars, :custom_color, :string
  end
end
