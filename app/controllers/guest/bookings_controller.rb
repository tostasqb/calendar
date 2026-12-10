# The guest's side of an invite (design: GuestTime → GuestDetails →
# GuestDone). No sign-in: the token in /b/<token> is the credential.
#
# Their time zone comes from the browser (timezone_controller.js sets the
# guest_tz cookie) or their own pick; times are shown in it, with the owner's
# beside them. Their language comes from the browser or ?lang=.
class Guest::BookingsController < ApplicationController
  include GuestLocale
  include GuestZone

  allow_unauthenticated_access
  # No sign-in here, so cap what one address can do: plenty for a person
  # picking a time, too little to guess tokens or flood his calendar. The
  # counters live in memory: production is one Puma process.
  RATE_LIMITS = ActiveSupport::Cache::MemoryStore.new
  rate_limit to: 120, within: 1.minute, name: "guest-reads", store: RATE_LIMITS,
    only: %i[show confirm change ics], with: -> { head :too_many_requests }
  rate_limit to: 10, within: 1.minute, name: "guest-writes", store: RATE_LIMITS,
    only: %i[create update destroy], with: -> { head :too_many_requests }
  skip_around_action :in_owner_zone
  around_action :in_link_owner_zone
  before_action :set_link
  helper_method :owner

  layout "guest"

  def show
    remember_zone
    # An expired link has no days to offer (set_link): it shows that it closed.
    @day = picked_day || @days_with_slots.find { |_, slots| slots.any? }&.first if @link.open? && !@link.expired?
  end

  def confirm
    @start = parse_start
    @moving = params[:move].present? && @link.changeable?
    return redirect_to guest_booking_path(@link) unless @start && (@link.open? || @moving)
    @name = @link.guest_name
    @email = @link.guest_email
  end

  def create
    return redirect_to guest_booking_path(@link) unless @link.open? && !@link.expired?
    start = parse_start or return redirect_to(guest_booking_path(@link))
    name = params[:name].to_s.strip
    email = params[:email].to_s.strip
    others = others_param(email)
    problem = if !(name.present? && email.match?(URI::MailTo::EMAIL_REGEXP)) then "guest.missing"
    elsif !others.all? { it["email"].match?(URI::MailTo::EMAIL_REGEXP) } then "guest.others_invalid"
    end
    if problem
      @start, @name, @email, @message, @others = start, name, email, params[:message], others
      flash.now[:alert] = t(problem)
      return render :confirm, status: :unprocessable_entity
    end
    Booker.new(@link).book(starts_at: start, name:, email:, message: params[:message].to_s.strip.first(2000),
      time_zone: guest_zone.tzinfo.name, others:)
    BookingAlerts.say(@link, "booked")
    redirect_to guest_booking_path(@link), status: :see_other
  rescue Booker::Taken
    redirect_to guest_booking_path(@link), alert: t("guest.taken"), status: :see_other
  rescue Booker::Failed
    redirect_to guest_booking_path(@link), alert: t("guest.failed"), status: :see_other
  end

  def change
    return redirect_to guest_booking_path(@link) unless @link.changeable?
    @moving = true
    @day = picked_day || @days_with_slots.find { |_, slots| slots.any? }&.first
    render :show
  end

  def update
    return redirect_to guest_booking_path(@link) unless @link.changeable?
    start = parse_start or return redirect_to(guest_booking_path(@link))
    Booker.new(@link).reschedule(starts_at: start)
    BookingAlerts.say(@link, "rebooked")
    redirect_to guest_booking_path(@link), notice: t("guest.moved"), status: :see_other
  rescue Booker::Taken
    redirect_to guest_booking_change_path(@link), alert: t("guest.taken"), status: :see_other
  rescue Booker::Failed
    redirect_to guest_booking_path(@link), alert: t("guest.failed"), status: :see_other
  end

  def destroy
    if @link.changeable?
      Booker.new(@link).cancel
      BookingAlerts.say(@link, "guest_cancelled")
    end
    redirect_to guest_booking_path(@link), status: :see_other
  rescue Booker::Failed
    redirect_to guest_booking_path(@link), alert: t("guest.failed"), status: :see_other
  end

  def ics
    return head :not_found unless @link.booked?
    send_data GuestInvite.new(@link).to_ics, filename: "call-with-#{owner.display_name.parameterize}.ics", type: "text/calendar", disposition: "attachment"
  end

  private

  # The people the guest invites along, at most BookingLink::MAX_OTHERS.
  # Empty rows are dropped, and so are repeats and the guest's own address.
  def others_param(email)
    rows = Array(params.permit(others: %i[name email])[:others])
    rows.map { { "name" => it[:name].to_s.strip.first(120), "email" => it[:email].to_s.strip.downcase } }
      .reject { it["name"].empty? && it["email"].empty? }
      .uniq { it["email"] }.reject { it["email"] == email.downcase }
      .first(BookingLink::MAX_OTHERS)
  end

  def set_link
    @link = BookingLink.includes(:user).find_by!(token: params[:token])
    if (@link.open? && !@link.expired?) || action_name == "change"
      @days_with_slots = @link.days.index_with do |day|
        Availability.new(owner, day, ignoring: (@link if @link.booked?)).slots_for(@link.duration_minutes)
      end
    end
  end

  def owner = @link.user

  def in_link_owner_zone(&)
    link = BookingLink.includes(:user).find_by(token: params[:token])
    Time.use_zone(link&.user&.zone || Time.zone, &)
  end


  def picked_day
    day = Date.iso8601(params[:day].to_s) rescue nil
    day if day && @days_with_slots&.key?(day)
  end

  # Only a start some day of the window still offers; anything else is a
  # stale or edited URL.
  def parse_start
    start = Time.iso8601(params[:start].to_s) rescue nil
    return unless start
    start = start.in_time_zone(owner.zone)
    slots = Availability.new(owner, start.to_date, ignoring: (@link if @link.booked?)).slots_for(@link.duration_minutes)
    start if slots.include?(start) && start.to_date.in?(@link.days)
  end
end
