class ChatsController < ApplicationController
  include MessageHelper
  before_action :require_login
  before_action :cleanup

  def index
    x, y, z = current_location
    # Check if geocoding was successful (coordinates are not nil)
    if x && y && z
      @channel = nil
      @channels = Channel.within_radius(x, y, z)
      @messages = Message.global_within_radius(x, y, z)
      @new_message = Message.build(
        ecef_x: x,
        ecef_y: y,
        ecef_z: z,
        delete_after: 30,
        delete_after_units: 1
      )
    else
      # Geocoding failed, show empty state
      @channel = nil
      @channels = []
      @messages = []
      @new_message = nil
    end
  end

  private

  def current_user
    @current_user ||= User.find_by(id: session[:user_id])
  end
  helper_method :current_user

  def cleanup
    Channel.cleanup_expired
    Message.cleanup_expired
  end
end
