# the owner's invites: make one (he knows what it's about and how long), copy or
# send it, see who booked, cancel.
class BookingLinksController < ApplicationController
  before_action :set_link, only: %i[show edit update destroy]
  before_action :still_open!, only: %i[edit update]

  def index
    links = Current.user.booking_links.includes(:calendar).recent_first
    @waiting = links.select { it.open? && !it.expired? }
    @upcoming = links.select { it.booked? && !it.past? }.sort_by(&:starts_at)
    @done = links - @waiting - @upcoming
  end

  def new
    user = Current.user
    # From a person's "Send a link": their name and address already in.
    @link = user.booking_links.new(calendar: user.booking_calendar, duration_minutes: user.link_minutes, meet: user.link_meet,
      closes_on: Date.current + user.link_window_days, guest_email: params[:guest_email].presence, guest_name: params[:guest_name].presence)
  end

  def create
    @link = Current.user.booking_links.new(link_params)
    if @link.save
      # From the dialog or sheet: on to the new link's page, out of the frame.
      if turbo_frame_request?
        render turbo_stream: helpers.turbo_stream_action_tag(:visit, url: link_path(@link))
      else
        redirect_to link_path(@link)
      end
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
  end

  # Before anyone books, everything about the link can change; the address
  # stays the same, so what he sent still works.
  def edit
  end

  def update
    if @link.update(link_params)
      redirect_to link_path(@link), notice: "Saved.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  # An open link stops working; a booked one is cancelled in Google too, and
  # Google tells the guest.
  def destroy
    if @link.booked?
      Booker.new(@link).cancel
    else
      @link.update!(status: "cancelled", cancelled_at: Time.current)
    end
    redirect_to links_path, notice: "Cancelled.", status: :see_other
  rescue Booker::Failed => error
    redirect_to link_path(@link), alert: "Google didn't take the cancellation: #{error.message}", status: :see_other
  end

  private

  def set_link
    @link = Current.user.booking_links.find_by!(token: params[:token])
  end

  def still_open!
    redirect_to link_path(@link), alert: "Booked already: move or cancel the call instead." unless @link.open?
  end

  def link_params
    params.expect(booking_link: %i[title duration_minutes notes guest_name guest_email opens_on closes_on meet calendar_id]).tap do |p|
      p[:calendar_id] = nil unless Current.user.calendars.writable.exists?(id: p[:calendar_id])
    end
  end
end
