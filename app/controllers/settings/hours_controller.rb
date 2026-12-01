# Settings › Hours & limits: when booking links may offer time.
class Settings::HoursController < ApplicationController
  WEEKDAYS = [ 1, 2, 3, 4, 5, 6, 0 ].freeze

  def edit
    @user = Current.user
  end

  def update
    @user = Current.user
    @user.assign_attributes(params.expect(user: %i[buffer_minutes min_notice_minutes max_per_day second_time_zone]))
    @user.working_hours = parsed_hours
    if @user.errors.empty? && @user.save
      redirect_to settings_hours_path, notice: "Saved.", status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  # Each weekday arrives as text: "10:00-12:30, 15:00-18:00", or blank for
  # a day off. Simple to read back, simple to type.
  def parsed_hours
    WEEKDAYS.each_with_object({}) do |wday, hours|
      text = params.dig(:hours, wday.to_s).to_s.strip
      next if text.empty?
      ranges = text.split(",").map { parse_range(it.strip) }
      if ranges.all? && ranges.sort.each_cons(2).all? { |(_, a_end), (b_start, _)| a_end <= b_start }
        hours[wday.to_s] = ranges.sort
      else
        @user.errors.add(:working_hours, "for #{Date::DAYNAMES[wday]} aren't like “10:00-12:30, 15:00-18:00”")
      end
    end
  end

  def parse_range(text)
    match = text.match(/\A(\d{1,2}):(\d{2})\s*[-–]\s*(\d{1,2}):(\d{2})\z/) or return
    from = match[1].to_i * 60 + match[2].to_i
    to = match[3].to_i * 60 + match[4].to_i
    [ from, to ] if from < to && to <= 1440
  end
end
