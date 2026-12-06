class ChatsController < ApplicationController
  include MessageHelper
  before_action :require_login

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
        delete_after_units: "minutes"
      )
    else
      # Geocoding failed, show empty state
      @channel = nil
      @channels = []
      @messages = []
      @new_message = nil
    end
  end
end
