# The people he knows (People): a person's page, and the guests field's
# suggestions as he types.
class PeopleController < ApplicationController
  def show
    people = People.new(Current.user)
    @person = people.find(params[:email]) or return redirect_to(search_path, alert: "That isn't an email address.")
    events = people.events_with(@person.email)
    now = Time.current
    @upcoming = events.select { it.ends_at >= now }.first(3)
    @before = events.select { it.ends_at < now }.reverse
    @usually_with = people.usually_with(@person.email)
  end

  # [{ email, name, detail }] for the guests field (guests_controller.js).
  def suggest
    people = People.new(Current.user).search(params[:q].to_s, limit: 6)
    render json: people.map { { email: it.email, name: it.name, initials: it.initials, detail: helpers.person_detail(it) } }
  end
end
