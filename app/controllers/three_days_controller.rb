# Three days side by side on the hour grid (design: Calendar · 3 days).
# Swipes by three days.
class ThreeDaysController < DaysController
  def show
    @date = Date.iso8601(params[:date])
    remember_view("three")
    grid_for((@date..@date + 2).to_a)
    @swipe_paths = { prev: three_days_path(@date - 3), next: three_days_path(@date + 3) }
  rescue Date::Error
    redirect_to calendar_path
  end
end
